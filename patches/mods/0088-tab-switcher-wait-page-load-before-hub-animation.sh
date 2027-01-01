#!/bin/bash
# 横向牌堆点击非当前标签时，让标签切换的布局和绘制先完成，再启动 Hub 收起动画。
# 收起动画优先复用进入 Hub 时已经捕获的当前页快照。
# 两种样式入场共用短截图时限，超时优先采用同一标签的旧图。
# 从横向牌堆返回时跳过已隐藏旧标签的重复截图。
# 依赖 0036-tab-switcher-horizontal.sh、0040-tab-preview-browser-ui.sh。

set -e

path1="chrome/android/java/src/org/chromium/chrome/browser/hub/HubLayout.java"
path2="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandHubLayoutAnimatorProvider.java"
path3="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabContentManager.java"
path4="chrome/android/java/src/org/chromium/chrome/browser/tabmodel/TabModelSelectorImpl.java"
path5="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/MultiThumbnailCardProvider.java"

# 检测是否已应用
if grep -q 'Alice patch start 0088' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 记录每个新标签页最新的预抓任务；后续事件会取消旧任务，避免过早截图。
sed -i '/^import java\.util\.Collections;$/a\
// Alice patch start 0088\
import java.util.HashMap;\
// Alice patch end 0088\
' "$path4"

sed -i '/^import java\.util\.List;$/a\
// Alice patch start 0088\
import java.util.Map;\
// Alice patch end 0088\
' "$path4"

sed -i '/^    private @Nullable Tab mVisibleTab;$/a\
    // Alice patch start 0088\
    private final Map<Integer, Runnable> mAliceScheduledPreviewCaptures = new HashMap<>();\
    private final Handler mAlicePreviewCaptureHandler;\
    // Alice patch end 0088\
' "$path4"

sed -i '/^        mContext = context;$/a\
        // Alice patch start 0088\
        mAlicePreviewCaptureHandler = new Handler(mContext.getMainLooper());\
        // Alice patch end 0088
' "$path4"

# 横向样式从标签管理页切换时，原标签此前已经隐藏并捕获过预览，
# 不再在返回路径上重复发起整页回读和工具栏合成。
sed -i '/^                if (!mVisibleTab\.isClosing()$/,/^                }$/c\
                // Alice patch start 0088\
                boolean aliceCanCacheVisibleTab =\
                        !org.chromium.chrome.browser.hub.HubAnimationConstants\
                                        .isAliceHorizontalStyle()\
                                || !mVisibleTab.isHidden();\
                if (!mVisibleTab.isClosing()\
                        \&\& (!isFromExternalApp || type != TabSelectionType.FROM_NEW)\
                        \&\& aliceCanCacheVisibleTab) {\
                    cacheTabBitmap(mVisibleTab);\
                }\
                // Alice patch end 0088
' "$path4"

# 卡片刷新合并正在进行的捕获，或复用刚完成的快照。
sed -i '/^    private final boolean mSnapshotsEnabled;$/i\
    // Alice patch start 0088\
    private final Map<Integer, Long> mAliceFreshThumbnailTimes = new HashMap<>();\
    // Alice patch end 0088
' "$path3"

sed -i '/^    public void getEtc1TabThumbnailWithCallback(int tabId, Callback<@Nullable Bitmap> callback) {$/i\
    // Alice patch start 0088\
    public boolean hasFreshAliceThumbnail(int tabId, long maxAgeMs) {\
        final @Nullable Long capturedAt = mAliceFreshThumbnailTimes.get(tabId);\
        return !mAliceCaptureWaiters.containsKey(tabId)\
                \&\& !mAliceCompositingTabIds.contains(tabId)\
                \&\& capturedAt != null\
                && SystemClock.elapsedRealtime() - capturedAt <= maxAgeMs;\
    }\
\
    /** 直接读取上一次落盘的预览，绕过等待本轮截图完成的 JPEG 队列。 */\
    public void prefetchAliceHubFallback(int tabId) {\
        List<AliceCaptureWaiter> capture = mAliceCaptureWaiters.get(tabId);\
        if (capture == null || getAliceCachedThumbnail(tabId) != null) return;\
        Callback<@Nullable Bitmap> accept =\
                bitmap -> {\
                    if (bitmap == null || mAliceCaptureWaiters.get(tabId) != capture\
                            || getAliceCachedThumbnail(tabId) != null) return;\
                    mAlicePrefetchedThumbnails.put(tabId, bitmap);\
                };\
        getJpegForTabNoRefetch(\
                tabId, new Size(0, 0),\
                bitmap -> {\
                    if (mAliceCaptureWaiters.get(tabId) != capture) return;\
                    JniUniquePtr<NativeTabContentManager> nativePtr = mNativeTabContentManager;\
                    if (bitmap == null \&\& nativePtr != null) {\
                        TabContentManagerJni.get().getEtc1TabThumbnail(nativePtr, tabId, accept);\
                    } else {\
                        accept.onResult(bitmap);\
                    }\
                });\
    }\
\
    /** 入场超时后解除卡片等待，实际截图仍会正常写入缓存。 */\
    public void useAliceHubFallback(int tabId, Bitmap fallback) {\
        if (!mAliceCompositingTabIds.remove(tabId)) return;\
        if (getAliceCachedThumbnail(tabId) == null) {\
            mAlicePrefetchedThumbnails.put(tabId, fallback);\
        }\
        List<AlicePendingThumbnailRequest> pending = mAlicePendingThumbnailRequests.remove(tabId);\
        if (pending == null) return;\
        for (AlicePendingThumbnailRequest request : pending) {\
            request.mCallback.onResult(fallback);\
        }\
    }\
\
    private static int getAliceNativeBottomOverlap(\
            Tab tab, AliceToolbarComposition composition, Bitmap toolbarBitmap) {\
        if (!composition.mToolbarOnBottom || composition.mNavigationBarsBottomInsetPx <= 0) {\
            return 0;\
        }\
        @Nullable NativePage page = tab.getNativePage();\
        if (page == null || page instanceof FrozenNativePage) return 0;\
        @Nullable View view = page.getView();\
        if (view == null || !view.isAttachedToWindow()) return 0;\
        int windowHeight = view.getRootView().getHeight();\
        if (windowHeight <= 0) return 0;\
        int[] location = new int[2];\
        view.getLocationInWindow(location);\
        int pageBottom = location[1] + view.getMeasuredHeight();\
        int toolbarTop = windowHeight - composition.mNavigationBarsBottomInsetPx\
                - toolbarBitmap.getHeight();\
        return Math.max(0, pageBottom - toolbarTop);\
    }\
\
    private void composeAliceToolbarForHub(\
            Tab tab,\
            Bitmap bitmap,\
            Callback<@Nullable Bitmap> callback) {\
        @Nullable View toolbarView = getAliceToolbarView(tab);\
        @Nullable Bitmap toolbarBitmap =\
                captureAliceToolbarBitmap(toolbarView);\
        @Nullable AliceToolbarComposition toolbarComposition =\
                createAliceToolbarComposition(toolbarView);\
        if (toolbarBitmap == null || toolbarComposition == null) {\
            if (toolbarBitmap != null) toolbarBitmap.recycle();\
            callback.onResult(bitmap);\
            return;\
        }\
\
        // 在 UI 线程读取与原生页截图同一帧的窗口坐标。\
        int nativeBottomOverlapPx =\
                getAliceNativeBottomOverlap(tab, toolbarComposition, toolbarBitmap);\
        mAliceThumbnailCopyTaskRunner.execute(\
                () -> {\
                    @Nullable Bitmap composited =\
                            addAliceToolbarToThumbnail(\
                                    bitmap, toolbarComposition, toolbarBitmap, nativeBottomOverlapPx);\
                    toolbarBitmap.recycle();\
                    PostTask.postTask(\
                            TaskTraits.UI_USER_VISIBLE,\
                            () -> {\
                                if (composited == null) {\
                                    callback.onResult(bitmap);\
                                } else {\
                                    markAliceToolbarComposited(composited);\
                                    cacheAliceCapturedThumbnail(tab.getId(), composited);\
                                    bitmap.recycle();\
                                    callback.onResult(composited);\
                                }\
                            });\
                });\
    }\
    // Alice patch end 0088\
\
' "$path3"

# 记录刚刚完成的缩略图捕获，入场后刷新卡片时不再重复抓取整页。
sed -i '/^        mAliceCompositedThumbnails\.put(tabId, bitmap);$/a\
        // Alice patch start 0088\
        mAliceFreshThumbnailTimes.put(tabId, SystemClock.elapsedRealtime());\
        // Alice patch end 0088' "$path3"

# NativePage 不走 WebContents 的工具栏合成分支；在统一等待者出口前完成合成并写入缓存，
# 保证 Hub 动画和卡片刷新拿到同一张完整预览，不再出现先无工具栏、后整卡替换的闪动。
sed -i '/^    private void captureTabThumbnailForAliceWaiters(Tab tab, boolean returnBitmap) {$/,/^    }$/c\
    // Alice patch start 0088\
    private void captureTabThumbnailForAliceWaiters(Tab tab, boolean returnBitmap) {\
        int tabId = tab.getId();\
        captureThumbnail(\
                tab,\
                /* returnBitmap= */ true,\
                /* aliceIncludeToolbar= */ true,\
                (bitmap) -> {\
                    if (bitmap != null\
                            \&\& shouldCaptureAliceToolbar()\
                            \&\& !isAliceToolbarComposited(bitmap)) {\
                        composeAliceToolbarForHub(\
                                tab,\
                                bitmap,\
                                (composited) ->\
                                        finishAliceCaptureWaiters(\
                                                tabId, composited));\
                        return;\
                    }\
                    finishAliceCaptureWaiters(tabId, bitmap);\
                });\
    }\
\
    private void finishAliceCaptureWaiters(\
            int tabId, @Nullable Bitmap bitmap) {\
        List<AliceCaptureWaiter> aliceWaiters =\
                mAliceCaptureWaiters.remove(tabId);\
        if (aliceWaiters == null) return;\
\
        boolean aliceNeedsBitmap = false;\
        for (AliceCaptureWaiter aliceWaiter : aliceWaiters) {\
            if (aliceWaiter.returnBitmap \&\& aliceWaiter.callback != null) {\
                aliceNeedsBitmap = true;\
                break;\
            }\
        }\
        if (bitmap == null \&\& aliceNeedsBitmap) {\
            List<AliceCaptureWaiter> fallbackWaiters = new ArrayList<>();\
            for (AliceCaptureWaiter aliceWaiter : aliceWaiters) {\
                if (aliceWaiter.returnBitmap\
                        \&\& aliceWaiter.callback != null\
                        \&\& aliceWaiter.allowCachedFallback) {\
                    fallbackWaiters.add(aliceWaiter);\
                } else {\
                    Callback.runNullSafe(aliceWaiter.callback, null);\
                }\
            }\
            if (!fallbackWaiters.isEmpty()) {\
                getEtc1TabThumbnailWithCallback(\
                        tabId,\
                        (cachedBitmap) ->\
                                deliverAliceCaptureWaiters(\
                                        fallbackWaiters, cachedBitmap));\
            }\
            return;\
        }\
        deliverAliceCaptureWaiters(aliceWaiters, bitmap);\
    }\
    // Alice patch end 0088
' "$path3"

sed -i '/^        mAlicePrefetchedThumbnails\.evictAll();$/a\
        // Alice patch start 0088\
        mAliceFreshThumbnailTimes.clear();\
        // Alice patch end 0088
' "$path3"

sed -i '/^        mAliceCompositedThumbnails\.remove(tabId);$/a\
        // Alice patch start 0088\
        mAliceFreshThumbnailTimes.remove(tabId);\
        // Alice patch end 0088
' "$path3"

# 进入 Hub 时刚捕获过当前页，不再在入场动画结束后重复抓取。
sed -i '/^    private final TabListFaviconProvider mTabListFaviconProvider;$/a\
    // Alice patch start 0088\
    private static final long ALICE_FRESH_THUMBNAIL_MAX_AGE_MS = 3000L;\
    // Alice patch end 0088
' "$path5"

sed -i '/^        mTabContentManager\.captureFreshTabThumbnailWithCallback($/,/^                tab, ignored -> onFinished\.run());$/c\
        // Alice patch start 0088\
        if (mTabContentManager.hasFreshAliceThumbnail(\
                tab.getId(), ALICE_FRESH_THUMBNAIL_MAX_AGE_MS)) {\
            onFinished.run();\
            return;\
        }\
        mTabContentManager.captureFreshTabThumbnailWithCallback(\
                tab, ignored -> onFinished.run());\
        // Alice patch end 0088
' "$path5"

# 横向样式的新标签页加载稳定后延迟预抓；新事件覆盖旧任务，隐藏标签不抢当前工具栏。
sed -i '/^    private void cacheTabBitmap(Tab tabToCache) {$/i\
    // Alice patch start 0088\
    private void scheduleAliceNewTabPreviewCapture(Tab tab) {\
        int tabId = tab.getId();\
        @Nullable Runnable capture = mAliceScheduledPreviewCaptures.get(tabId);\
        if (capture != null) {\
            mAlicePreviewCaptureHandler.removeCallbacks(capture);\
        } else {\
            capture =\
                    () -> {\
                        mAliceScheduledPreviewCaptures.remove(tabId);\
                        if (tab.isDestroyed()\
                                || tab.isClosing()\
                                || tab.isHidden()\
                                || getCurrentModel().getTabById(tabId) != tab\
                                || mVisibleTab != tab) {\
                            return;\
                        }\
                        mTabContentManager.cacheTabThumbnailWithCallback(\
                                tab,\
                                /* returnBitmap= */ false,\
                                null);\
                    };\
            mAliceScheduledPreviewCaptures.put(tabId, capture);\
        }\
        mAlicePreviewCaptureHandler.postDelayed(assumeNonNull(capture), 700L);\
    }\
    // Alice patch end 0088\
\
' "$path4"

sed -i '/^                    @Override$/{
    N
    /^                    @Override\n                    public void onCrash(Tab tab) {$/i\
                    // Alice patch start 0088\
                    @Override\
                    public void onContentChanged(Tab tab) {\
                        if (getCurrentModel().getTabById(tab.getId()) != tab) return;\
                        if (tab.isLoading()) return;\
                        int alicePreviewStyle =\
                                ContextUtils.getAppSharedPreferences()\
                                        .getInt(\
                                                "alice_tab_switcher_style",\
                                                3);\
                        if (alicePreviewStyle == 2 || alicePreviewStyle == 3) {\
                            scheduleAliceNewTabPreviewCapture(tab);\
                        }\
                    }\
                    // Alice patch end 0088\
\
                    // Alice patch start 0088\
                    @Override\
                    public void onPageLoadFinished(Tab tab, GURL url) {\
                        if (getCurrentModel().getTabById(tab.getId()) != tab) return;\
                        int alicePreviewStyle =\
                                ContextUtils.getAppSharedPreferences()\
                                        .getInt(\
                                                "alice_tab_switcher_style",\
                                                3);\
                        if (alicePreviewStyle == 2 || alicePreviewStyle == 3) {\
                            scheduleAliceNewTabPreviewCapture(tab);\
                        }\
                    }\
                    // Alice patch end 0088
}' "$path4"

# 延迟约一帧启动收起动画，供标签切换产生的布局和绘制任务先落地。
sed -i '/^public class HubLayout extends Layout implements HubLayoutController, AppHeaderObserver {$/a\
    // Alice patch start 0088\
    private static final long ALICE_TAB_SWITCH_ANIMATION_DELAY_MS = 16L;\
    private static final long ALICE_HUB_CAPTURE_TIMEOUT_MS = 100L;\
    private int mAliceHubCaptureGeneration;\
    private final Runnable mAliceDeferredHubHide = this::startHiding;\
    private @Nullable Bitmap mAliceLastShownTabBitmap;\
    private int mAliceLastShownTabBitmapId = Tab.INVALID_TAB_ID;\
    private @Nullable Bitmap mAliceHidePlaceholderBitmap;\
    private @Nullable Callback<@Nullable Bitmap> mAlicePendingHideThumbnailCallback;\
    private int mAlicePendingHideThumbnailTabId = Tab.INVALID_TAB_ID;\
    // Alice patch end 0088
' "$path1"

# 横向样式选择非当前标签时延后动画；连续点击会取消上一条待启动任务。
sed -i '/^    public void selectTabAndHideHubLayout(@TabId int tabId) {$/,/^    }$/c\
    // Alice patch start 0088\
    public void selectTabAndHideHubLayout(@TabId int tabId) {\
        assumeNonNull(mTabModelSelector);\
        int alicePreviousTabId = mTabModelSelector.getCurrentTabId();\
        TabModelUtils.selectTabById(\
                mTabModelSelector, tabId, TabSelectionType.FROM_USER);\
        if (HubAnimationConstants.isAliceHorizontalStyle()\
                \&\& tabId != alicePreviousTabId) {\
            mRootView.removeCallbacks(mAliceDeferredHubHide);\
            mRootView.postOnAnimationDelayed(\
                    mAliceDeferredHubHide,\
                    ALICE_TAB_SWITCH_ANIMATION_DELAY_MS);\
            return;\
        }\
        startHiding();\
    }\
\
    private void rememberAliceShownTabBitmap(int tabId, @Nullable Bitmap bitmap) {\
        if (bitmap == null || bitmap.isRecycled()) return;\
        mAliceLastShownTabBitmap = bitmap;\
        mAliceLastShownTabBitmapId = tabId;\
        resolveAlicePendingHideThumbnail(tabId, bitmap);\
    }\
\
    private void resolveAlicePendingHideThumbnail(\
            int tabId, @Nullable Bitmap bitmap) {\
        if (mAlicePendingHideThumbnailTabId != tabId) return;\
        @Nullable Callback<@Nullable Bitmap> callback =\
                mAlicePendingHideThumbnailCallback;\
        mAlicePendingHideThumbnailCallback = null;\
        mAlicePendingHideThumbnailTabId = Tab.INVALID_TAB_ID;\
        if (callback != null \&\& bitmap != null) callback.onResult(bitmap);\
    }\
\
    private Bitmap getAliceHidePlaceholderBitmap() {\
        @Nullable Bitmap placeholder = mAliceHidePlaceholderBitmap;\
        if (placeholder == null \|\| placeholder.isRecycled()) {\
            placeholder =\
                    Bitmap.createBitmap(\
                            1, 1, Bitmap.Config.ARGB_8888);\
            placeholder.eraseColor(Color.TRANSPARENT);\
            mAliceHidePlaceholderBitmap = placeholder;\
        }\
        return placeholder;\
    }\
\
    private void deferAliceHideThumbnail(\
            int tabId, Callback<@Nullable Bitmap> callback) {\
        @Nullable Callback<@Nullable Bitmap> previous =\
                mAlicePendingHideThumbnailCallback;\
        if (previous != null \&\& previous != callback) previous.onResult(null);\
        mAlicePendingHideThumbnailCallback = callback;\
        mAlicePendingHideThumbnailTabId = tabId;\
    }\
\
    private void clearAliceHideThumbnailState() {\
        mAliceHubCaptureGeneration++;\
        mAlicePendingHideThumbnailCallback = null;\
        mAlicePendingHideThumbnailTabId = Tab.INVALID_TAB_ID;\
    }\
\
    // Alice patch end 0088
' "$path1"

# 其他路径主动开始收起时取消待启动任务，避免重复播放。
sed -i '/^    public void startHiding() {$/a\
        // Alice patch start 0088\
        mRootView.removeCallbacks(mAliceDeferredHubHide);\
        // Alice patch end 0088
' "$path1"

# 销毁时清除待执行动画。
sed -i '/^    public void destroy() {$/a\
        // Alice patch start 0088\
        mRootView.removeCallbacks(mAliceDeferredHubHide);\
        clearAliceHideThumbnailState();\
        mAliceLastShownTabBitmap = null;\
        mAliceLastShownTabBitmapId = Tab.INVALID_TAB_ID;\
        if (mAliceHidePlaceholderBitmap != null) {\
            mAliceHidePlaceholderBitmap.recycle();\
            mAliceHidePlaceholderBitmap = null;\
        }\
        // Alice patch end 0088
' "$path1"

# 记录进入 Hub 时捕获的当前页快照，供立即返回时反向缩放。
# 入场只等一次，迟到的截图可以更新卡片缓存，但不能再次完成动画的 Promise。
sed -i '/^    private void captureTabThumbnail($/,/^    }$/c\
    // Alice patch start 0088\
    private void captureTabThumbnail(\
            @Nullable Tab currentTab, Promise<@Nullable Bitmap> bitmapPromise) {\
        if (currentTab == null) {\
            bitmapPromise.fulfill(null);\
            return;\
        }\
\
        TabContentManager manager = assumeNonNull(mTabContentManager);\
        int tabId = currentTab.getId();\
        int generation = ++mAliceHubCaptureGeneration;\
        Callback<@Nullable Bitmap> finish =\
                bitmap -> {\
                    if (generation != mAliceHubCaptureGeneration || bitmapPromise.isFulfilled()) {\
                        return;\
                    }\
                    @Nullable Bitmap result = bitmap;\
                    if (result == null || result.isRecycled()) {\
                        result = manager.getAliceCachedThumbnail(tabId);\
                    }\
                    if (result == null \&\& mAliceLastShownTabBitmapId == tabId\
                            \&\& mAliceLastShownTabBitmap != null\
                            \&\& !mAliceLastShownTabBitmap.isRecycled()) {\
                        result = mAliceLastShownTabBitmap;\
                    }\
                    if (result == null) {\
                        resolveAlicePendingHideThumbnail(tabId, null);\
                    } else {\
                        if (bitmap == null) manager.useAliceHubFallback(tabId, result);\
                        rememberAliceShownTabBitmap(tabId, result);\
                    }\
                    bitmapPromise.fulfill(result);\
                };\
        PostTask.postDelayedTask(\
                TaskTraits.UI_USER_VISIBLE, () -> finish.onResult(null), ALICE_HUB_CAPTURE_TIMEOUT_MS);\
        manager.cacheTabThumbnailWithCallback(\
                currentTab,\
                /* returnBitmap= */ true,\
                bitmap -> {\
                    if (generation != mAliceHubCaptureGeneration || bitmapPromise.isFulfilled()) {\
                        return;\
                    }\
                    if (bitmap == null \&\& currentTab.isNativePage()) {\
                        manager.getEtc1TabThumbnailWithCallback(tabId, finish);\
                    } else {\
                        finish.onResult(bitmap);\
                    }\
                });\
        if (!bitmapPromise.isFulfilled()) manager.prefetchAliceHubFallback(tabId);\
    }\
    // Alice patch end 0088
' "$path1"

# 加载中的横向标签优先复用进入时快照，并只短暂等待仍在进行的捕获。
sed -i '/^                    mTabContentManager\.getEtc1TabThumbnailWithCallback(tabId, thumbnailCallback);$/c\
                    // Alice patch start 0088\
                    if (HubAnimationConstants.isAliceHorizontalStyle() \&\& currentTab != null) {\
                        @Nullable Bitmap aliceShownBitmap = mAliceLastShownTabBitmap;\
                        if (mAliceLastShownTabBitmapId == tabId\
                                \&\& aliceShownBitmap != null\
                                \&\& !aliceShownBitmap.isRecycled()) {\
                            thumbnailCallback.onResult(aliceShownBitmap);\
                        } else if (currentTab.isLoading()) {\
                            thumbnailCallback.onResult(\
                                    getAliceHidePlaceholderBitmap());\
                            deferAliceHideThumbnail(tabId, thumbnailCallback);\
                        } else {\
                            mTabContentManager.getEtc1TabThumbnailWithCallback(\
                                    tabId, thumbnailCallback);\
                        }\
                    } else {\
                        mTabContentManager.getEtc1TabThumbnailWithCallback(\
                                tabId, thumbnailCallback);\
                    }\
                    // Alice patch end 0088' "$path1"

# 动画结束时清除等待状态，迟到的进入捕获不得再驱动已结束的动画。
sed -i '/^    public void doneHiding() {$/a\
        // Alice patch start 0088\
        clearAliceHideThumbnailState();\
        // Alice patch end 0088
' "$path1"

# 动画提供者存活时保留完成动作，避免等待截图期间弱引用被回收。
sed -i '/^    private final @Nullable ImageViewWeakRefBitmapCallback mBitmapCallback;$/a\
    // Alice patch start 0088\
    private final Runnable mAliceBitmapReady = this::maybeSupplyAnimation;\
    // Alice patch end 0088' "$path2"

sed -i '/^                                mShrinkExpandImageView, this::maybeSupplyAnimation)$/c\
                                // Alice patch start 0088\
                                mShrinkExpandImageView, mAliceBitmapReady)\
                                // Alice patch end 0088' "$path2"

# 记录缩略图回调返回的具体结果，区分“尚未返回”和“没有快照”。
sed -i '/^        private final WeakReference<Runnable> mOnFinishedRunnableRef;$/a\
        // Alice patch start 0088\
        private boolean mAliceBitmapUnavailable;\
        // Alice patch end 0088
' "$path2"

sed -i '/^        public void onResult(@Nullable Bitmap bitmap) {$/a\
            // Alice patch start 0088\
            mAliceBitmapUnavailable = bitmap == null;\
            // Alice patch end 0088
' "$path2"

sed -i '/^        boolean bitmapSatisfied =$/,/^        if (!bitmapSatisfied || !mLayoutSatisfied) return;$/c\
        // Alice patch start 0088\
        boolean bitmapSatisfied =\
                mBitmapCallback == null || mShrinkExpandImageView.getBitmap() != null;\
        if (!bitmapSatisfied\
                \&\& mBitmapCallback != null\
                \&\& mBitmapCallback.mAliceBitmapUnavailable\
                \&\& (mAnimationType == HubLayoutAnimationType.SHRINK_TAB\
                        || (mAnimationType == HubLayoutAnimationType.EXPAND_TAB\
                                \&\& HubAnimationConstants.isAliceHorizontalStyle()))) {\
            supplyFallbackAnimator();\
            return;\
        }\
        if (!bitmapSatisfied || !mLayoutSatisfied) return;\
        // Alice patch end 0088' "$path2"
