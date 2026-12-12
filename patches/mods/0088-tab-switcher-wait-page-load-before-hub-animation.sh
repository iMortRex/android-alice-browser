#!/bin/bash
# 横向牌堆点击非当前标签时，让标签切换的布局和绘制先完成，再启动 Hub 收起动画。
# 收起动画优先复用进入 Hub 时已经捕获的当前页快照。
# 进入 Hub 时等待当前标签完成捕获和工具栏合成，再启动入场动画。
# 当前标签和默认标签网格样式保持原有时序。
# 依赖 0036-tab-switcher-horizontal.sh、0040-tab-preview-browser-ui.sh。

set -e

path1="chrome/android/java/src/org/chromium/chrome/browser/hub/HubLayout.java"
path2="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandHubLayoutAnimatorProvider.java"
path3="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabContentManager.java"
path4="chrome/android/java/src/org/chromium/chrome/browser/tabmodel/TabModelSelectorImpl.java"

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
    // Alice patch end 0088\
' "$path4"

# 与默认网格共用捕获时序；未合成工具栏的预览图在回调前补合成。
sed -i '/^    public void getEtc1TabThumbnailWithCallback(int tabId, Callback<@Nullable Bitmap> callback) {$/i\
    // Alice patch start 0088\
    private static final int ALICE_HUB_THUMBNAIL_MAX_RETRIES = 4;\
    private static final long ALICE_HUB_THUMBNAIL_RETRY_DELAY_MS = 64L;\
\
    public void getAliceTabThumbnailForHub(\
            Tab tab, Callback<@Nullable Bitmap> callback) {\
        getAliceTabThumbnailForHub(tab, callback, /* retryCount= */ 0);\
    }\
\
    private void getAliceTabThumbnailForHub(\
            Tab tab, Callback<@Nullable Bitmap> callback, int retryCount) {\
        if (!mSnapshotsEnabled) {\
            callback.onResult(null);\
            return;\
        }\
\
        captureFreshTabThumbnailWithCallback(\
                tab,\
                (capturedBitmap) -> {\
                    if (capturedBitmap == null) {\
                        retryAliceHubThumbnail(tab, callback, retryCount);\
                    } else if (!isAliceToolbarComposited(capturedBitmap)) {\
                        composeAliceToolbarForHub(tab, capturedBitmap, callback);\
                    } else {\
                        callback.onResult(capturedBitmap);\
                    }\
                });\
    }\
\
    private void retryAliceHubThumbnail(\
            Tab tab, Callback<@Nullable Bitmap> callback, int retryCount) {\
        if (tab.isDestroyed()\
                || tab.isClosing()\
                || retryCount >= ALICE_HUB_THUMBNAIL_MAX_RETRIES) {\
            getCachedAliceTabThumbnailForHub(tab, callback);\
            return;\
        }\
        PostTask.postDelayedTask(\
                TaskTraits.UI_USER_VISIBLE,\
                () -> getAliceTabThumbnailForHub(tab, callback, retryCount + 1),\
                ALICE_HUB_THUMBNAIL_RETRY_DELAY_MS * (retryCount + 1));\
    }\
\
    private void getCachedAliceTabThumbnailForHub(\
            Tab tab, Callback<@Nullable Bitmap> callback) {\
        int tabId = tab.getId();\
        @Nullable Bitmap cached = mAliceCompositedThumbnails.get(tabId);\
        if (cached != null\
                \&\& !cached.isRecycled()\
                \&\& (!shouldCaptureAliceToolbar()\
                        || isAliceToolbarComposited(cached))) {\
            copyAliceCompositedThumbnailAsync(cached, callback);\
            return;\
        }\
        if (!shouldCaptureAliceToolbar()) {\
            getEtc1TabThumbnailWithCallback(tabId, callback);\
            return;\
        }\
\
        @Nullable Bitmap prefetched = mAlicePrefetchedThumbnails.get(tabId);\
        if (prefetched != null \&\& !prefetched.isRecycled()) {\
            composeAliceToolbarForHub(tab, prefetched, callback);\
            return;\
        }\
        getEtc1TabThumbnailWithCallback(\
                tabId,\
                (bitmap) -> {\
                    if (bitmap == null) {\
                        callback.onResult(null);\
                    } else {\
                        composeAliceToolbarForHub(tab, bitmap, callback);\
                    }\
                });\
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
        mAliceThumbnailCopyTaskRunner.execute(\
                () -> {\
                    @Nullable Bitmap composited =\
                            addAliceToolbarToThumbnail(\
                                    bitmap, toolbarComposition, toolbarBitmap);\
                    toolbarBitmap.recycle();\
                    @Nullable Bitmap cacheCopy =\
                            composited == null\
                                    ? null\
                                    : copyAliceCompositedThumbnail(composited);\
                    PostTask.postTask(\
                            TaskTraits.UI_USER_VISIBLE,\
                            () -> {\
                                if (cacheCopy != null) {\
                                    mAliceCompositedThumbnails.put(\
                                            tab.getId(), cacheCopy);\
                                    markAliceToolbarComposited(cacheCopy);\
                                }\
                                if (composited == null) {\
                                    callback.onResult(bitmap);\
                                } else {\
                                    bitmap.recycle();\
                                    callback.onResult(composited);\
                                }\
                            });\
                });\
    }\
    // Alice patch end 0088\
\
' "$path3"

# 横向样式的新标签页加载稳定后延迟预抓；新事件覆盖旧任务，隐藏标签不抢当前工具栏。
sed -i '/^    private void cacheTabBitmap(Tab tabToCache) {$/i\
    // Alice patch start 0088\
    private void scheduleAliceNewTabPreviewCapture(Tab tab) {\
        int tabId = tab.getId();\
        Handler handler = new Handler(mContext.getMainLooper());\
        @Nullable Runnable previous = mAliceScheduledPreviewCaptures.remove(tabId);\
        if (previous != null) handler.removeCallbacks(previous);\
\
        Runnable capture =\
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
        handler.postDelayed(capture, 700L);\
    }\
    // Alice patch end 0088\
\
' "$path4"

sed -i '/^                    public void onCrash(Tab tab) {$/i\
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
                    // Alice patch end 0088\
\
' "$path4"

# 延迟约一帧启动收起动画，供标签切换产生的布局和绘制任务先落地。
sed -i '/^public class HubLayout extends Layout implements HubLayoutController, AppHeaderObserver {$/a\
    // Alice patch start 0088\
    private static final long ALICE_TAB_SWITCH_ANIMATION_DELAY_MS = 16L;\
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
        @Nullable Bitmap previous = mAliceLastShownTabBitmap;\
        mAliceLastShownTabBitmap = bitmap;\
        mAliceLastShownTabBitmapId = tabId;\
        if (previous != null \&\& previous != bitmap \&\& !previous.isRecycled()) {\
            previous.recycle();\
        }\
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
        if (mAliceLastShownTabBitmap != null) {\
            mAliceLastShownTabBitmap.recycle();\
            mAliceLastShownTabBitmap = null;\
            mAliceLastShownTabBitmapId = Tab.INVALID_TAB_ID;\
        }\
        if (mAliceHidePlaceholderBitmap != null) {\
            mAliceHidePlaceholderBitmap.recycle();\
            mAliceHidePlaceholderBitmap = null;\
        }\
        // Alice patch end 0088
' "$path1"

# 记录进入 Hub 时捕获的当前页快照，供立即返回时反向缩放。
# 横向样式优先复用仍有效的 ETC1，只有缓存缺失时才强制重新捕获，避免长静置后唤醒页面抓图。
sed -i '/^    private void captureTabThumbnail($/,/^    }$/c\
    // Alice patch start 0088\
    private void captureTabThumbnail(\
            @Nullable Tab currentTab, Promise<@Nullable Bitmap> bitmapPromise) {\
        if (currentTab == null) {\
            bitmapPromise.fulfill(null);\
            return;\
        }\
\
        assumeNonNull(mTabContentManager);\
        int aliceTabId = currentTab.getId();\
        if (HubAnimationConstants.isAliceHorizontalStyle()) {\
            mTabContentManager.getAliceTabThumbnailForHub(\
                    currentTab,\
                    (bitmap) -> {\
                        if (bitmap != null) {\
                            rememberAliceShownTabBitmap(aliceTabId, bitmap);\
                            bitmapPromise.fulfill(bitmap);\
                            return;\
                        }\
                        resolveAlicePendingHideThumbnail(aliceTabId, null);\
                        bitmapPromise.fulfill(getAliceHidePlaceholderBitmap());\
                    });\
            return;\
        }\
        captureAliceTabThumbnailFresh(currentTab, bitmapPromise);\
    }\
\
    private void captureAliceTabThumbnailFresh(\
            Tab currentTab, Promise<@Nullable Bitmap> bitmapPromise) {\
        assumeNonNull(mTabContentManager);\
        int aliceTabId = currentTab.getId();\
        mTabContentManager.cacheTabThumbnailWithCallback(\
                currentTab,\
                /* returnBitmap= */ true,\
                (bitmap) -> {\
                    if (bitmap != null) {\
                        rememberAliceShownTabBitmap(aliceTabId, bitmap);\
                        bitmapPromise.fulfill(bitmap);\
                        return;\
                    }\
                    if (!currentTab.isNativePage()) {\
                        resolveAlicePendingHideThumbnail(aliceTabId, null);\
                        bitmapPromise.fulfill(null);\
                        return;\
                    }\
\
                    assumeNonNull(mTabContentManager);\
                    mTabContentManager.getEtc1TabThumbnailWithCallback(\
                            aliceTabId,\
                            (cachedBitmap) -> {\
                                rememberAliceShownTabBitmap(\
                                        aliceTabId, cachedBitmap);\
                                if (cachedBitmap == null) {\
                                    resolveAlicePendingHideThumbnail(\
                                            aliceTabId, null);\
                                }\
                                bitmapPromise.fulfill(cachedBitmap);\
                            });\
                });\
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
                        || mAnimationType == HubLayoutAnimationType.EXPAND_TAB)\
                \&\& HubAnimationConstants.isAliceHorizontalStyle()) {\
            supplyFallbackAnimator();\
            return;\
        }\
        if (!bitmapSatisfied || !mLayoutSatisfied) return;\
        // Alice patch end 0088' "$path2"
