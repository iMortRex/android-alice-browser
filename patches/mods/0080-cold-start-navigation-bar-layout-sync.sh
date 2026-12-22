#!/bin/bash
# 导航栏运行时布局同步：系统导航栏 inset 或工具栏容器布局变化时，
# 同步模拟导航栏、底置工具栏偏移和 WebContents viewport。

set -e

path1="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/ToolbarPositionController.java"
path2="chrome/android/java/src/org/chromium/chrome/browser/compositor/CompositorViewHolder.java"
path3="chrome/android/java/src/org/chromium/chrome/browser/toolbar/ToolbarManager.java"

if grep -q 'Alice patch start 0080' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 系统导航栏不可见时不能继续使用 chin 的缓存高度，否则隐藏后的旧导航栏
# 区域仍会覆盖底置工具栏。
sed -i '/^    private int getNavigationBarHeight() {$/,/^    }$/ s|^        \/\/ Alice patch end 0057$|&\
        // Alice patch start 0080\
        WindowInsetsCompat aliceNavigationBarVisibilityInsets =\
                androidx.core.view.ViewCompat.getRootWindowInsets(aliceRoot);\
        if (aliceNavigationBarVisibilityInsets != null\
                \&\& !aliceNavigationBarVisibilityInsets.isVisible(\
                        WindowInsetsCompat.Type.navigationBars())\
                \&\& !mKeyboardVisibilityDelegate.isKeyboardObscuring(aliceRoot)\
                \&\& !FullscreenManager.FullscreenTransitionState\
                        .isExitingFullscreen()) {\
            return 0;\
        }\
        // Alice patch end 0080|' "$path1"

sed -i '/^    private int mNavigationBarBackgroundColor = Integer.MIN_VALUE;$/a\
    // Alice patch start 0080\
    private boolean mAliceNavigationBarLayoutSyncPosted;\
    private boolean mAliceDestroyed;\
    private int mAliceLastObservedNavigationBarInset = Integer.MIN_VALUE;\
    private boolean mAliceLastNavigationBarsVisible;\
    private boolean mAliceLayoutAnimationActive;\
    private boolean mAliceNavigationBarLayoutSyncDeferred;\
    private @Nullable View mAliceNavigationBarFallbackView;\
    private final ViewTreeObserver.OnWindowFocusChangeListener mAliceWindowFocusListener =\
            this::onAliceWindowFocusChanged;\
    private final InsetObserver.WindowInsetObserver mAliceNavigationBarInsetObserver =\
            new InsetObserver.WindowInsetObserver() {\
                @Override\
                public void onInsetChanged() {\
                    onAliceNavigationBarInsetsChanged();\
                }\
            };\
    private final View.OnLayoutChangeListener mAliceNavigationBarLayoutListener =\
            new View.OnLayoutChangeListener() {\
                @Override\
                public void onLayoutChange(\
                        View view,\
                        int left,\
                        int top,\
                        int right,\
                        int bottom,\
                        int oldLeft,\
                        int oldTop,\
                        int oldRight,\
                        int oldBottom) {\
                    if (mAliceLayoutAnimationActive) {\
                        mAliceNavigationBarLayoutSyncDeferred = true;\
                        return;\
                    }\
                    if (mAliceDestroyed || mAliceNavigationBarLayoutSyncPosted) return;\
                    int aliceNavigationBarHeight = getNavigationBarHeight();\
                    ViewGroup aliceBackgroundContainer = mNavigationBarBackgroundContainer;\
                    if (aliceBackgroundContainer == null) {\
                        if (aliceNavigationBarHeight <= 0) return;\
                    } else {\
                        ViewGroup.LayoutParams aliceBackgroundParams =\
                                aliceBackgroundContainer.getLayoutParams();\
                        if (aliceBackgroundParams != null\
                                \&\& aliceBackgroundParams.height\
                                        == aliceNavigationBarHeight) {\
                            return;\
                        }\
                    }\
                    scheduleAliceNavigationBarLayoutSync();\
                }\
            };\
    // Alice patch end 0080' "$path1"

# 底层 chin 在 Activity 的 XML 布局阶段就已进入 View 树，比运行时动态创建的
# 模拟导航栏更早参与 measure/draw。工具栏颜色到达时同步它的底色，使冷启动
# 首帧也有稳定的安全区背景；模拟导航栏创建后继续正常覆盖。
sed -i '/^    public void setNavigationBarBackgroundColor(int color) {$/a\
        // Alice patch start 0080\
        if (mAliceNavigationBarFallbackView == null\
                || !mAliceNavigationBarFallbackView.isAttachedToWindow()) {\
            mAliceNavigationBarFallbackView =\
                    mControlContainer\
                            .getView()\
                            .getRootView()\
                            .findViewById(R.id.edge_to_edge_bottom_chin);\
        }\
        View aliceNavigationBarFallbackView = mAliceNavigationBarFallbackView;\
        if (aliceNavigationBarFallbackView != null) {\
            aliceNavigationBarFallbackView.setBackgroundColor(color);\
        }\
        // Alice patch end 0080' "$path1"

sed -i '/^            updateCurrentPosition(\/\* prefStateChanged= \*\/ true);$/a\
            // Alice patch start 0080\
            scheduleAliceNavigationBarLayoutSync();\
            // Alice patch end 0080' "$path1"

sed -i '/^                \.postOnAnimation(ToolbarPositionController.this::updateNavigationBarBackground);$/a\
        // Alice patch start 0080\
        InsetObserver aliceNavigationBarInsetObserver =\
                mWindowAndroid.getInsetObserver();\
        if (aliceNavigationBarInsetObserver != null) {\
            aliceNavigationBarInsetObserver.addObserver(\
                    mAliceNavigationBarInsetObserver);\
        }\
        mControlContainer\
                .getView()\
                .addOnLayoutChangeListener(mAliceNavigationBarLayoutListener);\
        mControlContainer.getView().getViewTreeObserver()\
                .addOnWindowFocusChangeListener(mAliceWindowFocusListener);\
        scheduleAliceNavigationBarLayoutSync();\
        // Alice patch end 0080' "$path1"

sed -i '/^        mControlContainer.removeTouchEventObserver(mToolbarTouchObserver);$/a\
        // Alice patch start 0080\
        mAliceDestroyed = true;\
        mControlContainer\
                .getView()\
                .removeOnLayoutChangeListener(mAliceNavigationBarLayoutListener);\
        ViewTreeObserver aliceTree = mControlContainer.getView().getViewTreeObserver();\
        if (aliceTree.isAlive()) {\
            aliceTree.removeOnWindowFocusChangeListener(mAliceWindowFocusListener);\
        }\
        InsetObserver aliceNavigationBarInsetObserver =\
                mWindowAndroid.getInsetObserver();\
        if (aliceNavigationBarInsetObserver != null) {\
            aliceNavigationBarInsetObserver.removeObserver(\
                    mAliceNavigationBarInsetObserver);\
        }\
        // Alice patch end 0080' "$path1"

sed -i '/^    private void updateNavigationBarBackground() {$/i\
    // Alice patch start 0080\
    private void onAliceWindowFocusChanged(boolean hasFocus) {\
        // Switching panes with the keyboard open may not change any inset values.\
        if (mAliceDestroyed || !isAliceMultiWindow()) return;\
        mControlContainer.getView().getRootView().requestApplyInsets();\
        scheduleAliceNavigationBarLayoutSync();\
    }\
\
    private void onAliceNavigationBarInsetsChanged() {\
        WindowInsetsCompat aliceInsets =\
                androidx.core.view.ViewCompat.getRootWindowInsets(\
                        mControlContainer.getView());\
        if (aliceInsets == null) return;\
        if (mAliceLayoutAnimationActive) {\
            mAliceNavigationBarLayoutSyncDeferred = true;\
            return;\
        }\
        int aliceNavigationBarInset =\
                aliceInsets\
                        .getInsets(\
                                WindowInsetsCompat.Type.navigationBars())\
                        .bottom;\
        boolean aliceNavigationBarsVisible =\
                aliceInsets.isVisible(\
                        WindowInsetsCompat.Type.navigationBars());\
        if (aliceNavigationBarInset\
                        == mAliceLastObservedNavigationBarInset\
                \&\& aliceNavigationBarsVisible\
                        == mAliceLastNavigationBarsVisible) {\
            return;\
        }\
        mAliceLastObservedNavigationBarInset =\
                aliceNavigationBarInset;\
        mAliceLastNavigationBarsVisible =\
                aliceNavigationBarsVisible;\
        mControlContainer.getView().requestApplyInsets();\
        mControlContainer.getView().requestLayout();\
        scheduleAliceNavigationBarLayoutSync();\
    }\
\
    private void scheduleAliceNavigationBarLayoutSync() {\
        if (mAliceLayoutAnimationActive) {\
            mAliceNavigationBarLayoutSyncDeferred = true;\
            return;\
        }\
        if (mAliceDestroyed || mAliceNavigationBarLayoutSyncPosted) return;\
        View aliceToolbarView = mControlContainer.getView();\
        mAliceNavigationBarLayoutSyncPosted = true;\
        aliceToolbarView.postOnAnimation(\
                () -> {\
                    mAliceNavigationBarLayoutSyncPosted = false;\
                    if (mAliceDestroyed) return;\
                    if (mAliceLayoutAnimationActive) {\
                        mAliceNavigationBarLayoutSyncDeferred = true;\
                        return;\
                    }\
                    updateNavigationBarBackground();\
                    mBottomControlsStacker.requestLayerUpdate(false);\
                    updateImeLayerOffsets();\
                });\
    }\
    \
    public void setAliceLayoutAnimationActive(boolean active) {\
        if (mAliceLayoutAnimationActive == active) return;\
        mAliceLayoutAnimationActive = active;\
        if (!active \&\& mAliceNavigationBarLayoutSyncDeferred) {\
            mControlContainer\
                    .getView()\
                    .postOnAnimation(\
                            () -> {\
                                mAliceNavigationBarLayoutSyncDeferred = false;\
                                scheduleAliceNavigationBarLayoutSync();\
                            });\
        }\
    }\
    // Alice patch end 0080\
\
' "$path1"

sed -i '/^import org\.chromium\.ui\.base\.WindowAndroid;$/a\
// Alice patch start 0080\
import org.chromium.ui.insets.InsetObserver;\
// Alice patch end 0080' "$path2"

sed -i '/^    private boolean mControlsResizeView;$/a\
    // Alice patch start 0080\
    private @Nullable InsetObserver mAliceViewportInsetObserver;\
    private int mAliceLastObservedNavigationBarInset = Integer.MIN_VALUE;\
    private boolean mAliceLastNavigationBarsVisible;\
    private boolean mAliceNavigationBarViewportSyncPosted;\
    private boolean mAliceShutDown;\
    private boolean mAliceLayoutAnimationActive;\
    private boolean mAliceNavigationBarViewportSyncDeferred;\
    private final InsetObserver.WindowInsetObserver mAliceViewportInsetObserverCallback =\
            new InsetObserver.WindowInsetObserver() {\
                @Override\
                public void onInsetChanged() {\
                    onAliceViewportWindowInsetsChanged();\
                }\
            };\
    // Alice patch end 0080' "$path2"

sed -i '/^    private void handleWindowInsetChanged() {$/i\
    // Alice patch start 0080\
    private void onAliceViewportWindowInsetsChanged() {\
        WindowInsetsCompat aliceInsets =\
                ViewCompat.getRootWindowInsets(getRootView());\
        if (aliceInsets == null) return;\
        if (mAliceLayoutAnimationActive) {\
            mAliceNavigationBarViewportSyncDeferred = true;\
            return;\
        }\
        int aliceNavigationBarInset =\
                aliceInsets\
                        .getInsets(\
                                WindowInsetsCompat.Type.navigationBars())\
                        .bottom;\
        boolean aliceNavigationBarsVisible =\
                aliceInsets.isVisible(\
                        WindowInsetsCompat.Type.navigationBars());\
        if (aliceNavigationBarInset\
                        == mAliceLastObservedNavigationBarInset\
                \&\& aliceNavigationBarsVisible\
                        == mAliceLastNavigationBarsVisible) {\
            return;\
        }\
        mAliceLastObservedNavigationBarInset =\
                aliceNavigationBarInset;\
        mAliceLastNavigationBarsVisible =\
                aliceNavigationBarsVisible;\
        if (mAliceShutDown || mAliceNavigationBarViewportSyncPosted) return;\
        mAliceNavigationBarViewportSyncPosted = true;\
        postOnAnimation(\
                () -> {\
                    mAliceNavigationBarViewportSyncPosted = false;\
                    if (mAliceShutDown) return;\
                    if (mAliceLayoutAnimationActive) {\
                        mAliceNavigationBarViewportSyncDeferred = true;\
                        return;\
                    }\
                    onViewportChanged();\
                    tryUpdateControlsAndWebContentsSizing();\
                    updateWebContentsSize(getCurrentTab());\
                    requestRender();\
                });\
    }\
    \
    public void setAliceLayoutAnimationActive(boolean active) {\
        if (mAliceLayoutAnimationActive == active) return;\
        mAliceLayoutAnimationActive = active;\
        if (!active \&\& mAliceNavigationBarViewportSyncDeferred) {\
            mAliceNavigationBarViewportSyncDeferred = false;\
            postOnAnimation(this::onAliceViewportWindowInsetsChanged);\
        }\
    }\
    // Alice patch end 0080\
\
' "$path2"

sed -i '/^        mCompositorView\.initNativeCompositor(windowAndroid, tabContentManager);$/a\
        // Alice patch start 0080\
        mAliceShutDown = false;\
        mAliceViewportInsetObserver = windowAndroid.getInsetObserver();\
        if (mAliceViewportInsetObserver != null) {\
            mAliceViewportInsetObserver.addObserver(\
                    mAliceViewportInsetObserverCallback);\
        }\
        // Alice patch end 0080' "$path2"

sed -i '/^        mCompositorView\.shutDown();$/i\
        // Alice patch start 0080\
        mAliceShutDown = true;\
        if (mAliceViewportInsetObserver != null) {\
            mAliceViewportInsetObserver.removeObserver(\
                    mAliceViewportInsetObserverCallback);\
            mAliceViewportInsetObserver = null;\
        }\
        // Alice patch end 0080' "$path2"

sed -i '/^                    public void onStartedShowing(@LayoutType int layoutType) {$/a\
                        // Alice patch start 0080\
                        mCompositorViewHolder.setAliceLayoutAnimationActive(true);\
                        if (mToolbarPositionController != null) {\
                            mToolbarPositionController.setAliceLayoutAnimationActive(true);\
                        }\
                        // Alice patch end 0080' "$path3"

sed -i '/^                    public void onFinishedShowing(int layoutType) {$/a\
                        // Alice patch start 0080\
                        mCompositorViewHolder.setAliceLayoutAnimationActive(false);\
                        if (mToolbarPositionController != null) {\
                            mToolbarPositionController.setAliceLayoutAnimationActive(false);\
                        }\
                        // Alice patch end 0080' "$path3"

sed -i '/^                    public void onStartedHiding(@LayoutType int layoutType) {$/a\
                        // Alice patch start 0080\
                        mCompositorViewHolder.setAliceLayoutAnimationActive(true);\
                        if (mToolbarPositionController != null) {\
                            mToolbarPositionController.setAliceLayoutAnimationActive(true);\
                        }\
                        // Alice patch end 0080' "$path3"

sed -i '/^                    public void onFinishedHiding(@LayoutType int layoutType) {$/a\
                        // Alice patch start 0080\
                        mCompositorViewHolder.setAliceLayoutAnimationActive(false);\
                        if (mToolbarPositionController != null) {\
                            mToolbarPositionController.setAliceLayoutAnimationActive(false);\
                        }\
                        // Alice patch end 0080' "$path3"

# 颜色回调只会改写已经创建的导航栏 View，不能修正冷启动首帧里尚未创建
# 或仍为 INVISIBLE 的模拟导航栏。底部工具栏切换为可见时立即补一次创建和
# 可见性刷新，不等待布局动画结束后投递的下一帧任务。
sed -i '/^        if (changed) {$/,/^        return changed;$/ s|^            mLayerVisibility = targetVisibility;$|            mLayerVisibility = targetVisibility;\
            // Alice patch start 0080\
            if (targetVisibility != LayerVisibility.HIDDEN\
                    \&\& mCurrentPosition.get() == ControlsPosition.BOTTOM) {\
                updateNavigationBarBackground();\
            }\
            // Alice patch end 0080|' "$path1"
