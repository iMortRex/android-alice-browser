#!/bin/bash
# 标签预览：在网页快照中合成底部工具栏和系统导航栏区域，合成和异步任务放到后台串行执行，
# 缓存按像素内存限额淘汰，并避免横向预览重复复制全尺寸位图。

set -e

path1="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabContentManager.java"
path2="chrome/browser/android/compositor/tab_content_manager.cc"
path3="chrome/browser/android/compositor/tab_content_manager.h"
path4="chrome/browser/thumbnail/cc/jpeg_thumbnail_helper.cc"

# 检测是否已应用
if grep -q 'Alice patch start 0040' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 补充工具栏合成所需的 Android import。
# 导入 Activity，用于从 Context 定位当前浏览器窗口。
sed -i '/^import android\.content\.Context;$/i\
// Alice patch start 0040\
import android.app.Activity;\
// Alice patch end 0040' "$path1"

# 导入绘图、区域和按压态处理类型。
sed -i '/^import android\.graphics\.Matrix;$/a\
// Alice patch start 0040\
import android.graphics.Paint;\
import android.graphics.Rect;\
import android.graphics.drawable.RippleDrawable;\
// Alice patch end 0040' "$path1"

# 导入 ViewGroup，用于递归遍历工具栏视图树。
sed -i '/^import android\.view\.View;$/a\
// Alice patch start 0040\
import android.view.ViewGroup;\
// Alice patch end 0040' "$path1"

# 导入窗口 inset 兼容接口，用于同步导航栏高度。
sed -i '/^import androidx\.annotation\.VisibleForTesting;$/a\
// Alice patch start 0040\
import androidx.core.view.ViewCompat;\
import androidx.core.view.WindowInsetsCompat;\
// Alice patch end 0040' "$path1"

# 导入 ContextUtils，用于从上下文获取 Activity。
sed -i '/^import org\.chromium\.base\.CommandLine;$/a\
// Alice patch start 0040\
import org.chromium.base.ContextUtils;\
// Alice patch end 0040' "$path1"

# 导入 ViewUtils，用于离屏捕获工具栏视图。
sed -i '/^import org\.chromium\.ui\.base\.DeviceFormFactor;$/a\
// Alice patch start 0040\
import org.chromium.ui.base.ViewUtils;\
// Alice patch end 0040' "$path1"

# 导入集合类型，用于跟踪合成状态和等待中的请求。
sed -i '/^import java\.util\.List;$/i\
// Alice patch start 0040\
import java.util.HashMap;\
import java.util.HashSet;\
// Alice patch end 0040\
' "$path1"

sed -i '/^import java\.util\.List;$/a\
// Alice patch start 0040\
import java.util.Map;\
import java.util.Set;\
import java.util.WeakHashMap;\
// Alice patch end 0040' "$path1"

sed -i '/^import org\.chromium\.base\.task\.PostTask;$/a\
// Alice patch start 0040\
import org.chromium.base.task.SequencedTaskRunner;\
// Alice patch end 0040' "$path1"

# 导入有界缓存，用于按标签页保存最近合成结果。
sed -i '/^import android\.util\.Size;$/i\
// Alice patch start 0040\
import android.util.LruCache;\
// Alice patch end 0040' "$path1"

# 保持原 JPEG 质量参数不变，只把编码降到后台优先级，避免抢前台动画的 CPU。
sed -i '/^      {base::TaskPriority::USER_VISIBLE,$/,/^       base::TaskShutdownBehavior::CONTINUE_ON_SHUTDOWN},$/c\
      // Alice patch start 0040\
      {base::TaskPriority::BEST_EFFORT,\
       base::TaskShutdownBehavior::CONTINUE_ON_SHUTDOWN},\
      // Alice patch end 0040' "$path4"

# 声明工具栏预览的垂直拉伸常量。
sed -i '/^    private final ArrayList<ThumbnailChangeListener> mListeners = new ArrayList<>();$/i\
    // Alice patch start 0040\
    public static final float ALICE_TOOLBAR_SWIPE_VERTICAL_STRETCH_PX = 8.0f;\
    // Alice patch end 0040\
' "$path1"

# 增加合成中的标签、待处理请求和最近快照缓存字段。
sed -i '/^    private final ArrayList<ThumbnailChangeListener> mListeners = new ArrayList<>();$/a\
    // Alice patch start 0040\
    private static class AliceBitmapLruCache extends LruCache<Integer, Bitmap> {\
        AliceBitmapLruCache(int maxSizeBytes) {\
            super(maxSizeBytes);\
        }\
\
        @Override\
        protected int sizeOf(Integer key, Bitmap value) {\
            return Math.max(1, value.getAllocationByteCount());\
        }\
    }\
\
    private final Set<Integer> mAliceCompositingTabIds = new HashSet<>();\
    private final Map<Integer, List<AlicePendingThumbnailRequest>>\
            mAlicePendingThumbnailRequests = new HashMap<>();\
    private final Map<AliceThumbnailReadKey, List<Callback<@Nullable Bitmap>>>\
            mAlicePendingDiskThumbnailRequests = new HashMap<>();\
    private final SequencedTaskRunner mAliceThumbnailReadTaskRunner =\
            PostTask.createSequencedTaskRunner(TaskTraits.BEST_EFFORT_MAY_BLOCK);\
    private final SequencedTaskRunner mAliceThumbnailCopyTaskRunner =\
            PostTask.createSequencedTaskRunner(TaskTraits.USER_VISIBLE_MAY_BLOCK);\
    private static final int ALICE_COMPOSITED_THUMBNAIL_CACHE_MAX_BYTES = 48 * 1024 * 1024;\
    private static final int ALICE_PREFETCHED_THUMBNAIL_CACHE_MAX_BYTES = 64 * 1024 * 1024;\
    private final LruCache<Integer, Bitmap> mAliceCompositedThumbnails =\
            new AliceBitmapLruCache(ALICE_COMPOSITED_THUMBNAIL_CACHE_MAX_BYTES);\
    private final LruCache<Integer, Bitmap> mAlicePrefetchedThumbnails =\
            new AliceBitmapLruCache(ALICE_PREFETCHED_THUMBNAIL_CACHE_MAX_BYTES);\
    // 只有这些 Bitmap 已完成工具栏离屏合成；弱键随缓存替换自然失效。\
    private final Map<Bitmap, Boolean> mAliceToolbarCompositedBitmaps =\
            new WeakHashMap<>();\
    private java.lang.ref.@Nullable WeakReference<View> mAliceToolbarViewRef;\
    // Alice patch end 0040' "$path1"

# 注入工具栏查找、捕获、合成和异步回读辅助方法。
sed -i '/^    private @Nullable Bitmap cacheNativeTabThumbnail(/i\
    // Alice patch start 0040\
    private static class AliceToolbarComposition {\
        final int mNavigationBarsBottomInsetPx;\
        final int mToolbarBackgroundColor;\
        final boolean mToolbarOnBottom;\
\
        AliceToolbarComposition(\
                int navigationBarsBottomInsetPx,\
                int toolbarBackgroundColor,\
                boolean toolbarOnBottom) {\
            mNavigationBarsBottomInsetPx = navigationBarsBottomInsetPx;\
            mToolbarBackgroundColor = toolbarBackgroundColor;\
            mToolbarOnBottom = toolbarOnBottom;\
        }\
    }\
\
    private static class AliceToolbarCaptureState {\
        @Nullable Bitmap mBitmap;\
        @Nullable AliceToolbarComposition mComposition;\
        boolean mPrepared;\
    }\
\
    private static class AlicePendingThumbnailRequest {\
        final Size mThumbnailSize;\
        final Callback<@Nullable Bitmap> mCallback;\
\
        AlicePendingThumbnailRequest(\
                Size thumbnailSize, Callback<@Nullable Bitmap> callback) {\
            mThumbnailSize = thumbnailSize;\
            mCallback = callback;\
        }\
    }\
\
    private static class AliceThumbnailReadKey {\
        final int mTabId;\
        final int mWidth;\
        final int mHeight;\
\
        AliceThumbnailReadKey(int tabId, Size size) {\
            mTabId = tabId;\
            mWidth = size.getWidth();\
            mHeight = size.getHeight();\
        }\
\
        @Override\
        public boolean equals(Object other) {\
            if (!(other instanceof AliceThumbnailReadKey key)) return false;\
            return mTabId == key.mTabId\
                    \&\& mWidth == key.mWidth\
                    \&\& mHeight == key.mHeight;\
        }\
\
        @Override\
        public int hashCode() {\
            int result = mTabId;\
            result = 31 * result + mWidth;\
            result = 31 * result + mHeight;\
            return result;\
        }\
    }\
\
    private void getAliceThumbnailFromDisk(\
            int tabId,\
            Size thumbnailSize,\
            Callback<@Nullable Bitmap> callback,\
            boolean returnSharedBitmap) {\
        AliceThumbnailReadKey key = new AliceThumbnailReadKey(tabId, thumbnailSize);\
        List<Callback<@Nullable Bitmap>> pending =\
                mAlicePendingDiskThumbnailRequests.get(key);\
        if (pending != null) {\
            pending.add(callback);\
            return;\
        }\
\
        pending = new ArrayList<>();\
        pending.add(callback);\
        mAlicePendingDiskThumbnailRequests.put(key, pending);\
        getTabThumbnailFromDisk(\
                tabId,\
                thumbnailSize,\
                (bitmap) -> {\
                    if (bitmap == null) {\
                        JniUniquePtr<NativeTabContentManager> nativePtr =\
                                mNativeTabContentManager;\
                        if (nativePtr == null) {\
                            finishAliceThumbnailRead(key, callback, null);\
                            return;\
                        }\
                        TabContentManagerJni.get()\
                                .getEtc1TabThumbnail(\
                                        nativePtr,\
                                        tabId,\
                                        (fallbackBitmap) ->\
                                                cacheAliceDiskThumbnail(\
                                                        tabId,\
                                                        key,\
                                                        callback,\
                                                        returnSharedBitmap,\
                                                        fallbackBitmap));\
                        return;\
                    }\
                    cacheAliceDiskThumbnail(\
                            tabId,\
                            key,\
                            callback,\
                            returnSharedBitmap,\
                            bitmap);\
                });\
    }\
\
    private void cacheAliceDiskThumbnail(\
            int tabId,\
            AliceThumbnailReadKey key,\
            Callback<@Nullable Bitmap> callback,\
            boolean returnSharedBitmap,\
            @Nullable Bitmap bitmap) {\
        if (bitmap == null) {\
            finishAliceThumbnailRead(key, callback, null);\
            return;\
        }\
        // 预览位图生成后只读使用，缓存和调用方可以共享同一份像素内存。\
        PostTask.postTask(\
                TaskTraits.UI_USER_VISIBLE,\
                () -> {\
                    if (returnSharedBitmap) {\
                        mAlicePrefetchedThumbnails.put(tabId, bitmap);\
                    } else {\
                        mAliceCompositedThumbnails.put(tabId, bitmap);\
                    }\
                    finishAliceThumbnailRead(key, callback, bitmap);\
                });\
    }\
\
    private void finishAliceThumbnailRead(\
            AliceThumbnailReadKey key,\
            Callback<@Nullable Bitmap> fallbackCallback,\
            @Nullable Bitmap bitmap) {\
        List<Callback<@Nullable Bitmap>> callbacks =\
                mAlicePendingDiskThumbnailRequests.remove(key);\
        if (callbacks == null) {\
            fallbackCallback.onResult(bitmap);\
            return;\
        }\
        for (Callback<@Nullable Bitmap> pendingCallback : callbacks) {\
            pendingCallback.onResult(bitmap);\
        }\
    }\
\
    /** 预览位图只读使用，直接共享缓存并交付，避免额外复制整图或延迟一帧。 */\
    private void deliverAliceCompositedThumbnail(\
            Bitmap bitmap, Callback<@Nullable Bitmap> callback) {\
        if (bitmap.isRecycled()) {\
            Callback.runNullSafe(callback, null);\
            return;\
        }\
        if (isAliceToolbarComposited(bitmap)) markAliceToolbarComposited(bitmap);\
        callback.onResult(bitmap);\
    }\
\
    private @Nullable Bitmap copyAliceCompositedThumbnail(Bitmap bitmap) {\
        try {\
            Bitmap.@Nullable Config config = bitmap.getConfig();\
            if (config == null) return null;\
            return bitmap.copy(config, false);\
        } catch (OutOfMemoryError ex) {\
            return null;\
        }\
    }\
\
    private @Nullable Bitmap createAliceEtc1CacheBitmap(@Nullable Bitmap bitmap) {\
        if (bitmap == null || bitmap.getConfig() == Bitmap.Config.ARGB_8888) {\
            return bitmap;\
        }\
        try {\
            return bitmap.copy(Bitmap.Config.ARGB_8888, false);\
        } catch (OutOfMemoryError ex) {\
            return null;\
        }\
    }\
\
    private void recycleAliceEtc1CacheBitmap(\
            @Nullable Bitmap source, @Nullable Bitmap etc1CacheBitmap) {\
        if (etc1CacheBitmap == null\
                || etc1CacheBitmap == source\
                || etc1CacheBitmap.isRecycled()) {\
            return;\
        }\
        mAliceThumbnailCopyTaskRunner.execute(etc1CacheBitmap::recycle);\
    }\
\
    private void markAliceToolbarComposited(Bitmap bitmap) {\
        mAliceToolbarCompositedBitmaps.put(bitmap, true);\
    }\
\
    private boolean isAliceToolbarComposited(@Nullable Bitmap bitmap) {\
        return bitmap != null \&\& mAliceToolbarCompositedBitmaps.containsKey(bitmap);\
    }\
\
    private void completeAliceThumbnailAsync(\
            Tab tab,\
            @Nullable Bitmap bitmap,\
            @Nullable AliceToolbarComposition toolbarComposition,\
            @Nullable Bitmap toolbarBitmap,\
            boolean deferCache,\
            float thumbnailScale,\
            long startTime,\
            boolean returnBitmap,\
            @Nullable Callback<@Nullable Bitmap> callback) {\
        mAliceThumbnailCopyTaskRunner.execute(\
                () -> {\
                    @Nullable Bitmap finalBitmap = bitmap;\
                    boolean aliceToolbarComposed = false;\
                    if (bitmap != null\
                            \&\& toolbarComposition != null\
                            \&\& toolbarBitmap != null) {\
                        @Nullable Bitmap composited =\
                                addAliceToolbarToThumbnail(\
                                        bitmap, toolbarComposition, toolbarBitmap);\
                        if (composited != null) {\
                            bitmap.recycle();\
                            finalBitmap = composited;\
                            aliceToolbarComposed = true;\
                        }\
                    }\
                    if (toolbarBitmap != null) toolbarBitmap.recycle();\
                    @Nullable Bitmap result = finalBitmap;\
                    @Nullable Bitmap etc1CacheBitmap =\
                            deferCache ? createAliceEtc1CacheBitmap(result) : null;\
                    boolean toolbarComposed = aliceToolbarComposed;\
                    PostTask.postTask(\
                            TaskTraits.UI_USER_VISIBLE,\
                            () ->\
                                    finishAliceCompositedThumbnail(\
                                            tab,\
                                            result,\
                                            etc1CacheBitmap,\
                                            deferCache,\
                                            toolbarComposed,\
                                            thumbnailScale,\
                                            startTime,\
                                            returnBitmap,\
                                            callback));\
                });\
    }\
\
    private void finishAliceCompositedThumbnail(\
            Tab tab,\
            @Nullable Bitmap bitmap,\
            @Nullable Bitmap etc1CacheBitmap,\
            boolean deferCache,\
            boolean toolbarComposed,\
            float thumbnailScale,\
            long startTime,\
            boolean returnBitmap,\
            @Nullable Callback<@Nullable Bitmap> callback) {\
        int tabId = tab.getId();\
        mAliceCompositingTabIds.remove(tabId);\
        List<AlicePendingThumbnailRequest> requests =\
                mAlicePendingThumbnailRequests.remove(tabId);\
        boolean tabExists = mTabFinder == null || mTabFinder.getTabById(tabId) != null;\
        if (!tabExists) {\
            if (requests != null) {\
                for (AlicePendingThumbnailRequest request : requests) {\
                    Callback.runNullSafe(request.mCallback, null);\
                }\
            }\
            Callback.runNullSafe(callback, null);\
            recycleAliceEtc1CacheBitmap(bitmap, etc1CacheBitmap);\
            if (bitmap != null) {\
                mAliceThumbnailCopyTaskRunner.execute(bitmap::recycle);\
            }\
            return;\
        }\
        boolean cacheOwnsBitmap = false;\
        boolean cachedSharedBitmap = false;\
        boolean deliveredSharedBitmap = false;\
        boolean requiresToolbar = shouldCaptureAliceToolbar();\
        if (bitmap != null \&\& deferCache) {\
            if (!requiresToolbar || toolbarComposed) {\
                mAliceCompositedThumbnails.put(tabId, bitmap);\
                cachedSharedBitmap = true;\
                if (toolbarComposed) markAliceToolbarComposited(bitmap);\
            }\
            JniUniquePtr<NativeTabContentManager> nativePtr = mNativeTabContentManager;\
            if (nativePtr != null) {\
                Bitmap nativeCacheBitmap =\
                        etc1CacheBitmap != null\
                                ? etc1CacheBitmap\
                                : assumeNonNull(bitmap);\
                TabContentManagerJni.get()\
                        .cacheTabWithBitmap(\
                                nativePtr, tab, nativeCacheBitmap, thumbnailScale);\
            }\
            cacheOwnsBitmap = true;\
        }\
        recycleAliceEtc1CacheBitmap(bitmap, etc1CacheBitmap);\
        if (requests != null) {\
            for (AlicePendingThumbnailRequest request : requests) {\
                if (bitmap == null) {\
                    getTabThumbnailFromDisk(\
                            tabId, request.mThumbnailSize, request.mCallback);\
                } else {\
                    deliverAliceCompositedThumbnail(bitmap, request.mCallback);\
                    deliveredSharedBitmap = true;\
                }\
            }\
        }\
        if (bitmap != null) {\
            long durationMs = SystemClock.elapsedRealtime() - startTime;\
            RecordHistogram.recordTimesHistogram(\
                    String.format(UMA_THUMBNAIL_CAPTURE_DURATION_FORMAT, "WebContent"),\
                    durationMs);\
        }\
        if (returnBitmap \&\& bitmap != null) {\
            if (!cachedSharedBitmap \&\& (!requiresToolbar || toolbarComposed)) {\
                mAliceCompositedThumbnails.put(tabId, bitmap);\
                cacheOwnsBitmap = true;\
            }\
            if (callback != null) {\
                deliverAliceCompositedThumbnail(bitmap, callback);\
                deliveredSharedBitmap = true;\
            } else {\
                Callback.runNullSafe(callback, null);\
            }\
        } else {\
            Callback.runNullSafe(callback, null);\
        }\
        if (bitmap != null \&\& !cacheOwnsBitmap \&\& !deliveredSharedBitmap) {\
            mAliceThumbnailCopyTaskRunner.execute(bitmap::recycle);\
        }\
    }\
\
    private @Nullable AliceToolbarComposition createAliceToolbarComposition(\
            @Nullable View toolbarView) {\
        Activity activity = ContextUtils.activityFromContext(mContext);\
        if (activity == null) return null;\
        @Nullable View insetRoot =\
                toolbarView != null\
                        ? toolbarView.getRootView()\
                        : activity.getWindow().getDecorView();\
        WindowInsetsCompat insets =\
                insetRoot == null ? null : ViewCompat.getRootWindowInsets(insetRoot);\
        int navigationBarsBottomInsetPx =\
                insets == null\
                        ? 0\
                        : insets.getInsets(WindowInsetsCompat.Type.navigationBars()).bottom;\
        int toolbarBackgroundColor = 0;\
        if (toolbarView != null\
                \&\& toolbarView.getBackground()\
                        instanceof android.graphics.drawable.ColorDrawable) {\
            toolbarBackgroundColor =\
                    ((android.graphics.drawable.ColorDrawable) toolbarView.getBackground())\
                            .getColor();\
        }\
        boolean toolbarOnBottom =\
                mBrowserControlsStateProvider != null\
                        \&\& mBrowserControlsStateProvider.getControlsPosition()\
                                == BrowserControlsStateProvider.ControlsPosition.BOTTOM;\
        return new AliceToolbarComposition(\
                navigationBarsBottomInsetPx, toolbarBackgroundColor, toolbarOnBottom);\
    }\
\
    private @Nullable View findAliceToolbarView(View view) {\
        @Nullable View best = null;\
        long bestArea = 0;\
        if (view.getClass().getName().endsWith(".ToolbarControlContainer")\
                \&\& view.isAttachedToWindow()\
                \&\& view.isShown()\
                \&\& view.getWidth() > 0\
                \&\& view.getHeight() > 0) {\
            best = view;\
            bestArea = (long) view.getWidth() * view.getHeight();\
        }\
        if (!(view instanceof ViewGroup)) return best;\
        ViewGroup group = (ViewGroup) view;\
        for (int i = 0; i < group.getChildCount(); i++) {\
            @Nullable View result = findAliceToolbarView(group.getChildAt(i));\
            if (result == null) continue;\
            long area = (long) result.getWidth() * result.getHeight();\
            if (area > bestArea) {\
                best = result;\
                bestArea = area;\
            }\
        }\
        return best;\
    }\
\
    private boolean isAliceToolbarBitmapUsable(Bitmap bitmap) {\
        if (bitmap.getWidth() <= 0 || bitmap.getHeight() <= 0) return false;\
        int firstColor = 0;\
        boolean hasFirst = false;\
        boolean hasVisible = false;\
        boolean hasVariation = false;\
        for (int y = 0; y < 3; y++) {\
            int sampleY = Math.min(bitmap.getHeight() - 1, y * bitmap.getHeight() / 2);\
            for (int x = 0; x < 5; x++) {\
                int sampleX = Math.min(bitmap.getWidth() - 1, x * bitmap.getWidth() / 4);\
                int color = bitmap.getPixel(sampleX, sampleY);\
                if (android.graphics.Color.alpha(color) == 0) continue;\
                hasVisible = true;\
                if (!hasFirst) {\
                    firstColor = color;\
                    hasFirst = true;\
                } else if (color != firstColor) {\
                    hasVariation = true;\
                }\
            }\
        }\
        return hasVisible \&\& hasVariation;\
    }\
\
    private void prepareAliceToolbarForCapture(View view, List<View> pressedViews) {\
        boolean wasPressed = view.isPressed();\
        if (wasPressed) {\
            view.setPressed(false);\
            pressedViews.add(view);\
        }\
        if (wasPressed\
                || view.getBackground() instanceof RippleDrawable\
                || view.getForeground() instanceof RippleDrawable) {\
            view.jumpDrawablesToCurrentState();\
        }\
        if (!(view instanceof ViewGroup)) return;\
        ViewGroup group = (ViewGroup) view;\
        for (int i = 0; i < group.getChildCount(); i++) {\
            prepareAliceToolbarForCapture(group.getChildAt(i), pressedViews);\
        }\
    }\
\
    private void restoreAliceToolbarPressState(List<View> pressedViews) {\
        for (View view : pressedViews) {\
            view.setPressed(true);\
        }\
    }\
\
    private boolean shouldCaptureAliceToolbar() {\
        return mBrowserControlsStateProvider != null\
                \&\& mBrowserControlsStateProvider.getControlsPosition()\
                        == BrowserControlsStateProvider.ControlsPosition.BOTTOM;\
    }\
\
    private @Nullable View getAliceToolbarView(Tab tab) {\
        if (!shouldCaptureAliceToolbar()) return null;\
        Activity activity = ContextUtils.activityFromContext(mContext);\
        if (activity == null) return null;\
        View decorView = activity.getWindow().getDecorView();\
        @Nullable View cached =\
                mAliceToolbarViewRef == null ? null : mAliceToolbarViewRef.get();\
        if (cached != null\
                \&\& cached.isAttachedToWindow()\
                \&\& cached.getRootView() == decorView) {\
            return cached;\
        }\
        @Nullable View toolbar = findAliceToolbarView(decorView);\
        mAliceToolbarViewRef =\
                toolbar == null ? null : new java.lang.ref.WeakReference<>(toolbar);\
        return toolbar;\
    }\
\
    private @Nullable Bitmap captureAliceToolbarBitmap(@Nullable View toolbar) {\
        if (toolbar == null\
                || !toolbar.isAttachedToWindow()\
                || toolbar.getWidth() <= 0\
                || toolbar.getHeight() <= 0) {\
            return null;\
        }\
        try {\
            Bitmap bitmap =\
                    Bitmap.createBitmap(\
                            toolbar.getWidth(), toolbar.getHeight(), Bitmap.Config.ARGB_8888);\
            // Do not persist pressed/ripple effects from the click that opens the switcher.\
            List<View> pressedViews = new ArrayList<>();\
            prepareAliceToolbarForCapture(toolbar, pressedViews);\
            try {\
                ViewUtils.captureBitmap(toolbar, new Canvas(bitmap));\
                if (isAliceToolbarBitmapUsable(bitmap)) return bitmap;\
                bitmap.recycle();\
                return null;\
            } finally {\
                restoreAliceToolbarPressState(pressedViews);\
            }\
        } catch (OutOfMemoryError ex) {\
            return null;\
        }\
    }\
\
    private @Nullable Bitmap addAliceToolbarToThumbnail(\
            Bitmap thumbnail,\
            AliceToolbarComposition toolbarComposition,\
            Bitmap toolbarBitmap) {\
        try {\
            float scale = thumbnail.getWidth() / (float) toolbarBitmap.getWidth();\
            int navigationHeight =\
                    Math.round(toolbarComposition.mNavigationBarsBottomInsetPx * scale);\
            navigationHeight = Math.min(navigationHeight, thumbnail.getHeight());\
\
            int toolbarHeight =\
                    Math.max(1, Math.round(toolbarBitmap.getHeight() * scale));\
            boolean toolbarOnBottom = toolbarComposition.mToolbarOnBottom;\
            if (!toolbarOnBottom) navigationHeight = 0;\
            int alicePageBottom = thumbnail.getHeight();\
            int contentTop = toolbarOnBottom ? 0 : toolbarHeight;\
            int toolbarTop = toolbarOnBottom ? alicePageBottom : 0;\
            int resultHeight =\
                    toolbarOnBottom\
                            ? toolbarTop + toolbarHeight + navigationHeight\
                            : toolbarHeight + alicePageBottom;\
\
            int navigationColor = 0;\
            if (toolbarOnBottom \&\& navigationHeight > 0) {\
                navigationColor = toolbarComposition.mToolbarBackgroundColor;\
                if (android.graphics.Color.alpha(navigationColor) == 0) {\
                    navigationColor =\
                            toolbarBitmap.getPixel(\
                                    0, Math.max(0, toolbarBitmap.getHeight() - 1));\
                }\
            }\
\
            Bitmap result =\
                    Bitmap.createBitmap(\
                            thumbnail.getWidth(), resultHeight, Bitmap.Config.ARGB_8888);\
            result.eraseColor(\
                    toolbarOnBottom \&\& navigationHeight > 0\
                            ? navigationColor\
                            : toolbarBitmap.getPixel(\
                                    0, Math.max(0, toolbarBitmap.getHeight() - 1)));\
            Canvas canvas = new Canvas(result);\
            Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);\
            // 页面内容按 1:1 拷贝，避免不必要的双线性采样；只有缩放工具栏时使用过滤。\
            canvas.drawBitmap(thumbnail, 0, contentTop, null);\
            Rect destination = new Rect();\
            destination.set(0, toolbarTop, thumbnail.getWidth(), toolbarTop + toolbarHeight);\
            canvas.drawBitmap(toolbarBitmap, null, destination, paint);\
\
            if (navigationHeight > 0) {\
                paint.setColor(navigationColor);\
                canvas.drawRect(\
                        0,\
                        resultHeight - navigationHeight,\
                        thumbnail.getWidth(),\
                        resultHeight,\
                        paint);\
            }\
            return result;\
        } catch (OutOfMemoryError ex) {\
            return null;\
        }\
    }\
    // Alice patch end 0040\
\
' "$path1"

# 底置工具栏动画优先使用带工具栏的合成缩略图，避免退回旧的 ETC1。
sed -i '/^    public void getEtc1TabThumbnailWithCallback(int tabId, Callback<@Nullable Bitmap> callback) {$/,/^    }$/c\
    public void getEtc1TabThumbnailWithCallback(int tabId, Callback<@Nullable Bitmap> callback) {\
        JniUniquePtr<NativeTabContentManager> nativePtr = mNativeTabContentManager;\
        if (!mSnapshotsEnabled || nativePtr == null) {\
            callback.onResult(null);\
            return;\
        }\
\
        // Alice patch start 0040\
        @Nullable Bitmap compositedThumbnail = mAliceCompositedThumbnails.get(tabId);\
        if (compositedThumbnail != null \&\& !compositedThumbnail.isRecycled()) {\
            deliverAliceCompositedThumbnail(compositedThumbnail, callback);\
            return;\
        }\
        @Nullable Bitmap prefetchedThumbnail = mAlicePrefetchedThumbnails.get(tabId);\
        if (prefetchedThumbnail != null \&\& !prefetchedThumbnail.isRecycled()) {\
            deliverAliceCompositedThumbnail(prefetchedThumbnail, callback);\
            return;\
        }\
        if (shouldCaptureAliceToolbar()) {\
            getTabThumbnailWithCallback(\
                    tabId,\
                    new Size(0, 0),\
                    (bitmap) -> {\
                        if (bitmap != null) {\
                            callback.onResult(bitmap);\
                            return;\
                        }\
                        TabContentManagerJni.get()\
                                .getEtc1TabThumbnail(\
                                        nativePtr, tabId, callback);\
                    });\
            return;\
        }\
        // Alice patch end 0040\
\
        // Do not capture a JPEG here because we likely already created one when capturing. We just\
        // want to fetch the ETC1 off of disk for a higher resolution image to use for animations.\
        TabContentManagerJni.get().getEtc1TabThumbnail(nativePtr, tabId, callback);\
    }' "$path1"

# 拦截缩略图读取：合成期间排队请求，优先返回最近合成结果。
sed -i '/^        getTabThumbnailFromDisk(tabId, thumbnailSize, callback);$/c\
        // Alice patch start 0040\
        if (mAliceCompositingTabIds.contains(tabId)) {\
            List<AlicePendingThumbnailRequest> requests =\
                    mAlicePendingThumbnailRequests.get(tabId);\
            if (requests == null) {\
                requests = new ArrayList<>();\
                mAlicePendingThumbnailRequests.put(tabId, requests);\
            }\
            requests.add(new AlicePendingThumbnailRequest(thumbnailSize, callback));\
            return;\
        }\
        @Nullable Bitmap compositedThumbnail = mAliceCompositedThumbnails.get(tabId);\
        if (compositedThumbnail != null \&\& !compositedThumbnail.isRecycled()) {\
            if (thumbnailSize.getWidth() > 0 \&\& thumbnailSize.getHeight() > 0) {\
                callback.onResult(compositedThumbnail);\
            } else {\
                deliverAliceCompositedThumbnail(compositedThumbnail, callback);\
            }\
            return;\
        }\
        @Nullable Bitmap prefetchedThumbnail = mAlicePrefetchedThumbnails.get(tabId);\
        if (prefetchedThumbnail != null \&\& !prefetchedThumbnail.isRecycled()) {\
            if (thumbnailSize.getWidth() > 0 \&\& thumbnailSize.getHeight() > 0) {\
                callback.onResult(prefetchedThumbnail);\
            } else {\
                deliverAliceCompositedThumbnail(prefetchedThumbnail, callback);\
            }\
            return;\
        }\
        getAliceThumbnailFromDisk(\
                tabId,\
                thumbnailSize,\
                callback,\
                /* returnSharedBitmap= */ thumbnailSize.getWidth() > 0\
                        \&\& thumbnailSize.getHeight() > 0);\
        // Alice patch end 0040' "$path1"

# 原生初始化前的磁盘回退同样避免以用户可见优先级阻塞首帧。
sed -i '/^                TaskTraits.USER_VISIBLE_MAY_BLOCK,$/c\
                // Alice patch start 0040\
                TaskTraits.BEST_EFFORT_MAY_BLOCK,\
                // Alice patch end 0040' "$path1"

# 缩略图解码串行执行，避免多个线程同时分配全尺寸 Bitmap。
sed -i '/^    private void getJpegForTabNoRefetch($/,/^    }$/c\
    // Alice patch start 0040\
    private void getJpegForTabNoRefetch(\
            int tabId, Size thumbnailSize, Callback<@Nullable Bitmap> callback) {\
        mAliceThumbnailReadTaskRunner.execute(\
                () -> {\
                    Bitmap bitmap = getJpegForTab(tabId, thumbnailSize);\
                    PostTask.postTask(\
                            TaskTraits.UI_USER_VISIBLE,\
                            () -> {\
                                if (bitmap == null) {\
                                    recordThumbnailFetchingResult(\
                                            ThumbnailFetchingResult.GOT_NOTHING);\
                                } else {\
                                    recordThumbnailFetchingResult(\
                                            ThumbnailFetchingResult.GOT_JPEG);\
                                }\
                                callback.onResult(bitmap);\
                            });\
                });\
    }\
    // Alice patch end 0040' "$path1"

# 销毁时清理合成状态、缓存位图和等待中的请求。
sed -i '/^    public void destroy() {$/,/^    }$/c\
    // Alice patch start 0040\
    public void destroy() {\
        mListeners.clear();\
        mAliceCompositingTabIds.clear();\
        mAlicePendingThumbnailRequests.clear();\
        mAlicePendingDiskThumbnailRequests.clear();\
        mAliceCompositedThumbnails.evictAll();\
        mAlicePrefetchedThumbnails.evictAll();\
        mAliceToolbarCompositedBitmaps.clear();\
        mAliceToolbarViewRef = null;\
\
        JniUniquePtr<NativeTabContentManager> nativePtr = mNativeTabContentManager;\
        if (nativePtr != null) {\
            mNativeTabContentManager = null;\
            nativePtr.destroy();\
        }\
    }\
    // Alice patch end 0040' "$path1"

# 网页内容回读完成后在后台合成工具栏，并在 UI 线程刷新缩略图缓存。
sed -i '/^            Callback<@Nullable Bitmap> wrappedCallback =$/,/^                            nativePtr, tab, thumbnailScale, returnBitmap, wrappedCallback);$/c\
            // Alice patch start 0040\
            final boolean aliceRequiresToolbar = shouldCaptureAliceToolbar();\
            final boolean aliceCaptureToolbarForTab =\
                    aliceIncludeToolbar \&\& aliceRequiresToolbar \&\& !tab.isHidden();\
            if (aliceIncludeToolbar \&\& aliceRequiresToolbar \&\& !aliceCaptureToolbarForTab) {\
                Callback.runNullSafe(callback, null);\
                return;\
            }\
            @Nullable View toolbarView =\
                    aliceCaptureToolbarForTab ? getAliceToolbarView(tab) : null;\
            final AliceToolbarCaptureState aliceToolbarCapture =\
                    new AliceToolbarCaptureState();\
            final boolean deferCache = toolbarView != null;\
            if (deferCache) {\
                mAliceCompositingTabIds.add(tab.getId());\
            }\
            // Alice patch end 0040\
            Callback<@Nullable Bitmap> wrappedCallback =\
                    (@Nullable Bitmap bitmap) -> {\
                        // Alice patch start 0040\
                        if (!aliceIncludeToolbar) {\
                            Callback.runNullSafe(callback, bitmap);\
                            return;\
                        }\
                        boolean aliceCaptureToolbar =\
                                aliceCaptureToolbarForTab \&\& shouldCaptureAliceToolbar();\
                        @Nullable Bitmap aliceToolbarForComposition = null;\
                        @Nullable AliceToolbarComposition aliceToolbarComposition = null;\
                        if (aliceCaptureToolbar) {\
                            if (!aliceToolbarCapture.mPrepared \&\& toolbarView != null) {\
                                aliceToolbarCapture.mBitmap =\
                                        captureAliceToolbarBitmap(toolbarView);\
                                aliceToolbarCapture.mComposition =\
                                        createAliceToolbarComposition(toolbarView);\
                                aliceToolbarCapture.mPrepared = true;\
                            }\
                            aliceToolbarForComposition = aliceToolbarCapture.mBitmap;\
                            aliceToolbarComposition = aliceToolbarCapture.mComposition;\
                        } else if (aliceToolbarCapture.mBitmap != null) {\
                            aliceToolbarCapture.mBitmap.recycle();\
                            aliceToolbarCapture.mBitmap = null;\
                        }\
                        completeAliceThumbnailAsync(\
                                tab,\
                                bitmap,\
                                aliceToolbarComposition,\
                                aliceToolbarForComposition,\
                                deferCache,\
                                thumbnailScale,\
                                startTime,\
                                returnBitmap,\
                                callback);\
                        // Alice patch end 0040\
                    };\
            TabContentManagerJni.get()\
                    .captureThumbnail(\
                            assertNonNull(mNativeTabContentManager),\
                            tab,\
                            thumbnailScale,\
                            /* returnBitmap= */ deferCache || returnBitmap,\
                            /* deferCache= */ deferCache,\
                            wrappedCallback);\
            if (aliceCaptureToolbarForTab\
                    \&\& shouldCaptureAliceToolbar()\
                    \&\& toolbarView != null\
                    \&\& !aliceToolbarCapture.mPrepared) {\
                aliceToolbarCapture.mBitmap =\
                        captureAliceToolbarBitmap(toolbarView);\
                aliceToolbarCapture.mComposition =\
                        createAliceToolbarComposition(toolbarView);\
                aliceToolbarCapture.mPrepared = true;\
            }' "$path1"

# 删除缩略图时同步移除该标签的合成状态和等待请求。
sed -i '/^        if (!forceRemoval \&\& !mTabWindowManager\.canTabThumbnailBeDeleted(tabId)) {$/,/^        }$/c\
        if (!forceRemoval \&\& !mTabWindowManager.canTabThumbnailBeDeleted(tabId)) {\
            return;\
        }\
        // Alice patch start 0040\
        mAliceCompositingTabIds.remove(tabId);\
        mAliceCompositedThumbnails.remove(tabId);\
        mAlicePrefetchedThumbnails.remove(tabId);\
        List<AlicePendingThumbnailRequest> pendingRequests =\
                mAlicePendingThumbnailRequests.remove(tabId);\
        if (pendingRequests != null) {\
            for (AlicePendingThumbnailRequest request : pendingRequests) {\
                Callback.runNullSafe(request.mCallback, null);\
            }\
        }\
        List<Callback<@Nullable Bitmap>> pendingDiskReads = new ArrayList<>();\
        mAlicePendingDiskThumbnailRequests\
                .entrySet()\
                .removeIf(\
                        entry -> {\
                            if (entry.getKey().mTabId != tabId) return false;\
                            pendingDiskReads.addAll(entry.getValue());\
                            return true;\
                        });\
        for (Callback<@Nullable Bitmap> pendingDiskRead : pendingDiskReads) {\
            pendingDiskRead.onResult(null);\
        }\
        // Alice patch end 0040' "$path1"

# 为 JNI 捕获接口增加延迟缓存参数。
sed -i '/^        void captureThumbnail($/,/^                        Callback<@Nullable Bitmap> callback);$/c\
        // Alice patch start 0040\
        void captureThumbnail(\
                JniPtr<NativeTabContentManager> self,\
                @JniType("TabAndroid*") Tab tab,\
                float thumbnailScale,\
                boolean returnBitmap,\
                boolean deferCache,\
                @JniType("base::OnceCallback<void(const base::android::JavaRef<jobject>&)>")\
                        Callback<@Nullable Bitmap> callback);\
        // Alice patch end 0040' "$path1"

# 同步 C++ 捕获接口签名。
sed -i '/^void TabContentManager::CaptureThumbnail(TabAndroid\* tab_android,$/,/^                                         JavaBitmapCallback callback) {$/c\
  // Alice patch start 0040\
void TabContentManager::CaptureThumbnail(\
    TabAndroid* tab_android,\
    float thumbnail_scale,\
    bool return_bitmap,\
    bool defer_cache,\
    JavaBitmapCallback callback) {\
  // Alice patch end 0040' "$path2"

# 将延迟缓存参数绑定到网页内容回读完成回调。
sed -i '/^  TabReadbackCallback readback_done_callback = base::BindOnce($/,/^      std::move(tracker), std::move(callback), return_bitmap);$/c\
  // Alice patch start 0040\
  TabReadbackCallback readback_done_callback =\
      base::BindOnce(&TabContentManager::OnTabReadback,\
                     weak_factory_.GetWeakPtr(), tab_id, std::move(tracker),\
                     std::move(callback),\
                     return_bitmap, defer_cache);\
  // Alice patch end 0040' "$path2"

# 合成后的 Bitmap 强制替换未带工具栏的原始回读快照。
sed -i '/^void TabContentManager::CacheTabWithBitmap(TabAndroid\* tab_android,$/,/^}$/c\
  // Alice patch start 0040\
void TabContentManager::CacheTabWithBitmap(\
    TabAndroid* tab_android,\
    const JavaRef<jobject>& bitmap,\
    float thumbnail_scale) {\
  CHECK(tab_android, base::NotFatalUntil::M161);\
  int tab_id = tab_android->GetAndroidId();\
  GURL url = tab_android->GetURL();\
\
  gfx::JavaBitmap java_bitmap_lock(bitmap);\
  SkBitmap skbitmap = gfx::CreateSkBitmapFromJavaBitmap(java_bitmap_lock);\
  skbitmap.setImmutable();\
\
  auto deferred_it = deferred_capture_trackers_.find(tab_id);\
  bool is_deferred = deferred_it != deferred_capture_trackers_.end();\
  if (thumbnail_cache_.CheckAndUpdateThumbnailMetaData(\
          tab_id, url, /*force_update=*/true)) {\
    ThumbnailCaptureTrackerPtr tracker =\
        is_deferred ? std::move(deferred_it->second) : TrackCapture(tab_id);\
    if (is_deferred) {\
      deferred_capture_trackers_.erase(deferred_it);\
    }\
    OnTabReadback(tab_id, std::move(tracker), JavaBitmapCallback(),\
                  /*return_bitmap=*/false,\
                  /*defer_cache=*/false, thumbnail_scale, skbitmap);\
    OnFinishedThumbnailRead(tab_id);\
  } else if (is_deferred) {\
    deferred_it->second->MarkCaptureFailed();\
    deferred_capture_trackers_.erase(deferred_it);\
  }\
}\
  // Alice patch end 0040' "$path2"

# 延迟缓存时保留完整分辨率，并交给 Java 合成工具栏。
sed -i '/^void TabContentManager::OnTabReadback(int tab_id,$/,/^}$/c\
  // Alice patch start 0040\
void TabContentManager::OnTabReadback(\
    int tab_id,\
    ThumbnailCaptureTrackerPtr tracker,\
    JavaBitmapCallback callback,\
    bool return_bitmap,\
    bool defer_cache,\
    float thumbnail_scale,\
    const SkBitmap& bitmap) {\
  pending_tab_readbacks_.erase(tab_id);\
\
  if (defer_cache) {\
    if (tracker) {\
      if (bitmap.empty()) {\
        tracker->MarkCaptureFailed();\
      } else {\
        deferred_capture_trackers_.insert_or_assign(tab_id, std::move(tracker));\
      }\
    }\
    SendThumbnailToJava(std::move(callback), /*need_downsampling=*/false,\
                        return_bitmap, bitmap);\
    return;\
  }\
\
  SendThumbnailToJava(std::move(callback), /*need_downsampling=*/true,\
                      return_bitmap, bitmap);\
  if (thumbnail_scale > 0 \&\& !bitmap.empty()) {\
    thumbnail_cache_.Put(tab_id, std::move(tracker), bitmap, thumbnail_scale);\
  } else if (tracker) {\
    tracker->MarkCaptureFailed();\
  }\
}\
  // Alice patch end 0040' "$path2"

# 同步 C++ 头文件中的 CaptureThumbnail 声明。
sed -i '/^  void CaptureThumbnail(TabAndroid\* tab_android,$/,/^                        JavaBitmapCallback callback);$/c\
  // Alice patch start 0040\
  void CaptureThumbnail(TabAndroid* tab_android,\
                        float thumbnail_scale,\
                        bool return_bitmap,\
                        bool defer_cache,\
                        JavaBitmapCallback callback);\
  // Alice patch end 0040' "$path3"

# 同步 C++ 头文件中的 OnTabReadback 声明和延迟 tracker 字段。
sed -i '/^  void OnTabReadback(int tab_id,$/,/^                     const SkBitmap& bitmap);$/c\
  // Alice patch start 0040\
  void OnTabReadback(int tab_id,\
                     ThumbnailCaptureTrackerPtr tracker,\
                     JavaBitmapCallback callback,\
                     bool return_bitmap,\
                     bool defer_cache,\
                     float thumbnail_scale,\
                     const SkBitmap& bitmap);\
  absl::flat_hash_map<thumbnail::TabId, ThumbnailCaptureTrackerPtr>\
      deferred_capture_trackers_;\
  // Alice patch end 0040' "$path3"

# 导入四舍五入函数，用于按整数目标宽度计算缩略图尺寸。
sed -i '/^#include <cstdint>$/i\
// Alice patch start 0040\
#include <cmath>\
// Alice patch end 0040' "$path2"

# 用整数目标宽度的实际比例计算缩略图宽高，统一网页和工具栏缩放基准。
sed -i '/^    gfx::Size thumbnail_size($/,/^        gfx::ScaleToCeiledSize(view_size_in_pixels, thumbnail_scale_));$/c\
        // Alice patch start 0040\
        const int thumbnail_width =\
            std::lround(view_size_in_pixels.width() * thumbnail_scale_);\
        const float aligned_scale =\
            static_cast<float>(thumbnail_width) / view_size_in_pixels.width();\
        const int thumbnail_height =\
            std::lround(view_size_in_pixels.height() * aligned_scale);\
        gfx::Size thumbnail_size(thumbnail_width, thumbnail_height);\
        // Alice patch end 0040' "$path2"

# 不降采样时直接桥接原始 Bitmap，避免同尺寸 Resize 让网页底边发糊。
sed -i '/^    SkIRect dest_subset = {0, 0, width, height};$/,/^    j_bitmap = gfx::ConvertToJavaBitmap(result_bitmap);$/c\
    // Alice patch start 0040\
    bool needs_resize = width != bitmap.width() || height != bitmap.height();\
    if (!needs_resize) {\
      j_bitmap = gfx::ConvertToJavaBitmap(bitmap);\
    } else {\
      SkIRect dest_subset = {0, 0, width, height};\
      j_bitmap = gfx::ConvertToJavaBitmap(skia::ImageOperations::Resize(\
          bitmap, skia::ImageOperations::RESIZE_BETTER, width, height,\
          dest_subset));\
    }\
    // Alice patch end 0040' "$path2"

# 删除标签时清理等待 Java 合成的 capture tracker。
sed -i '/^  in_flight_captures_\.erase(tab_id);$/a\
  // Alice patch start 0040\
  deferred_capture_trackers_.erase(tab_id);\
  // Alice patch end 0040' "$path2"
