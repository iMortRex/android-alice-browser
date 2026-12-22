#!/bin/bash
# 底部 edge-to-edge chin：启用 3 键导航、从 Blink 视口排除 chin，保留 Hub 底部高度，
# 并在搜索页隐藏 chin 但保留其布局高度。

set -e

path1="chrome/browser/ui/android/edge_to_edge/java/src/org/chromium/chrome/browser/ui/edge_to_edge/EdgeToEdgeUtils.java"
path2="chrome/browser/ui/android/edge_to_edge/internal/java/src/org/chromium/chrome/browser/ui/edge_to_edge/EdgeToEdgeControllerImpl.java"
path3="chrome/browser/ui/android/edge_to_edge/java/src/org/chromium/chrome/browser/ui/edge_to_edge/EdgeToEdgeControllerCreator.java"
path4="chrome/browser/browser_controls/android/java/src/org/chromium/chrome/browser/browser_controls/BottomControlsStacker.java"
path5="chrome/browser/ui/android/edge_to_edge/internal/java/src/org/chromium/chrome/browser/ui/edge_to_edge/EdgeToEdgeBottomChinMediator.java"
path6="chrome/browser/ui/android/edge_to_edge/internal/java/src/org/chromium/chrome/browser/ui/edge_to_edge/EdgeToEdgeBottomChinCoordinator.java"
path7="chrome/android/java/src/org/chromium/chrome/browser/tabbed_mode/TabbedRootUiCoordinator.java"
path8="ui/edge_to_edge/android/java/src/org/chromium/ui/edge_to_edge/SystemBarColorHelper.java"

# 检测是否已应用
if grep -q 'Alice patch start 0032' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 3 键导航也启用底部 edge-to-edge。
sed -i 's|^        return !DeviceInfo\.isAutomotive() \&\& !hasTappableNavigationBar(activity\.getWindow());$|        // Alice patch start 0032\n        return !DeviceInfo.isAutomotive();\n        // Alice patch end 0032|' "$path1"

# 底部 chin 支持检查改为按设备配置判断。
sed -i '/^    static boolean isBottomChinSupportedByConfiguration(/,/^    }$/c\
    static boolean isBottomChinSupportedByConfiguration(\
            Activity activity, InsetObserver insetObserver) {\
        // Alice patch start 0032\
        return EdgeToEdgeUtils.isEdgeToEdgeBottomChinSupportedByDevice(activity);\
        // Alice patch end 0032\
    }' "$path2"

# 移除仅允许手势导航的提前退出逻辑。
sed -i '/^        \/\/ Exit early if there is a tappable navbar (3-button) as bottom edge to edge should not$/,/^        }$/c\
        // Alice patch start 0032\
        // 3-button navigation is handled by the patched configuration check.\
        // Alice patch end 0032' "$path2"

# 进出分屏时，即使导航栏高度没变，也要重新交接根布局和底部 chin 的占位。
sed -i '/^    private boolean mIsBottomChinEnabled;$/a\
    // Alice patch start 0032\
    private boolean mAliceLastMultiWindowMode;\
    // Alice patch end 0032' "$path2"

sed -i '/^        boolean changedWindowState = false;$/c\
        // Alice patch start 0032\
        boolean aliceMultiWindow = mActivity.isInMultiWindowMode();\
        boolean changedWindowState = mAliceLastMultiWindowMode != aliceMultiWindow;\
        mAliceLastMultiWindowMode = aliceMultiWindow;\
        // Alice patch end 0032' "$path2"

# 底置工具栏使用 ADJUST_NOTHING，自行读取原始 IME 帧。保留系统栏 inset，
# 只阻止下游 EdgeToEdgeLayoutCoordinator 再给整个分屏窗口加键盘高度。
sed -i '/^        boolean consumeBottomInsets = mAppliedContentViewPadding.bottom == 0;$/a\
        // Alice patch start 0032\
        if (aliceMultiWindow && !consumeBottomInsets && newKeyboardInsets.bottom > 0) {\
            int aliceAdjustMode = mActivity.getWindow().getAttributes().softInputMode\
                    & android.view.WindowManager.LayoutParams.SOFT_INPUT_MASK_ADJUST;\
            if (aliceAdjustMode == android.view.WindowManager.LayoutParams.SOFT_INPUT_ADJUST_NOTHING) {\
                windowInsets = new WindowInsetsCompat.Builder(windowInsets)\
                        .setInsets(WindowInsetsCompat.Type.ime(), Insets.NONE)\
                        .build();\
            }\
        }\
        // Alice patch end 0032' "$path2"

# 是否为底部绘制统一使用新的 edge-to-edge 判断。
sed -i '/^        boolean shouldDrawToBottomEdge =$/,/^                        pageOptedIntoBottomEdgeToEdge, currentLayoutType, mSystemInsets.bottom);$/c\
        // Alice patch start 0032\
        boolean shouldDrawToBottomEdge =\
                !org.chromium.ui.UiUtils\
                        .isInMultiWindowOrNarrowWindow(mActivity)\
                        \&\& EdgeToEdgeUtils.shouldDrawToBottomEdge(\
                                pageOptedIntoBottomEdgeToEdge,\
                                currentLayoutType,\
                                mSystemInsets.bottom);\
        // Alice patch end 0032' "$path2"

# 移除只接受手势导航 insets 的配置保护。
sed -i '/^                && EdgeToEdgeUtils\.doAllInsetsIndicateGestureNavigation(insets)$/c\
// Alice patch start 0032\
// Removed the gesture-only configuration guard.\
// Alice patch end 0032' "$path3"

# bottom controls 高度不计入 chin，避免 Blink 视口重复避让。
sed -i '/^        mBrowserControlsSizer\.setBottomControlsHeight(mTotalHeight, mTotalMinHeight);$/c\
        // Alice patch start 0032\
        int aliceChinHeight = 0;\
        BottomControlsLayer aliceChin = mLayers.get(LayerType.BOTTOM_CHIN);\
        if (aliceChin != null && mLayerVisibilities.get(LayerType.BOTTOM_CHIN)) {\
            aliceChinHeight = aliceChin.getHeight();\
        }\
        mBrowserControlsSizer.setBottomControlsHeight(\
                Math.max(0, mTotalHeight - aliceChinHeight), mTotalMinHeight);\
        // Alice patch end 0032' "$path4"

# 首次布局没有 controls offset 时按 resting offset 主动重排一次。
sed -i '/^        if (mBrowserControlsSizer\.offsetOverridden()) {$/,/^        }$/c\
        // Alice patch start 0032\
        if (mBrowserControlsSizer.offsetOverridden()) {\
            repositionLayers(\
                    mBrowserControlsSizer.getBottomControlOffset(),\
                    mBrowserControlsSizer.getBottomControlsMinHeightOffset(),\
                    animate,\
                    isVisibilityForced());\
        } else {\
            repositionLayers(\
                    /* bottomOffset= */ 0,\
                    /* bottomControlsMinHeightOffset= */ 0,\
                    /* animated= */ false,\
                    isVisibilityForced());\
        }\
        // Alice patch end 0032' "$path4"

# 非 edge-to-edge 状态下 chin 不占高度。
sed -i 's|^        int newHeight = mEdgeToEdgeBottomInsetPx;$|        // Alice patch start 0032\n        int newHeight = mIsDrawingToEdge ? mEdgeToEdgeBottomInsetPx : 0;\n        // Alice patch end 0032|' "$path5"

# Hub 布局也保留底部 chin 高度，避免进入和退出动画高度变化。
sed -i 's|^\( *\)layoutType == LayoutType.BROWSING$|\1layoutType == LayoutType.BROWSING\n\1// Alice patch start 0032\n\1        \|\| layoutType == LayoutType.HUB\n\1// Alice patch end 0032|' "$path1"

# 搜索页只隐藏 chin 的合成绘制和占位 View，保留图层高度供底置工具栏避让。
sed -i '/^    private boolean mHasSafeAreaConstraint;$/a\
    // Alice patch start 0032\
    private boolean mAliceSearchPageFocused;\
    // Alice patch end 0032' "$path5"

sed -i '/^        boolean heightChanged = mModel.get(HEIGHT) != newHeight;$/i\
        // Alice patch start 0032\
        if (mAliceSearchPageFocused) newVisibility = false;\
        // Alice patch end 0032\
' "$path5"

sed -i 's|^        mModel\.set(IS_VISIBLE, isVisibleBasedOnOffset());$|        // Alice patch start 0032\n        mModel.set(\n                IS_VISIBLE,\n                isVisibleBasedOnOffset() \&\& !mAliceSearchPageFocused);\n        // Alice patch end 0032|' "$path5"

sed -i '/^    private void updateHeightAndVisibility() {$/i\
    // Alice patch start 0032\
    void setSearchPageFocused(boolean focused) {\
        if (mAliceSearchPageFocused == focused) return;\
        mAliceSearchPageFocused = focused;\
        updateHeightAndVisibility();\
    }\
    // Alice patch end 0032\
\
' "$path5"

sed -i '/^    \/\/ SystemBarColorHelper$/i\
    // Alice patch start 0032\
    @Override\
    public void setSearchPageFocused(boolean focused) {\
        mMediator.setSearchPageFocused(focused);\
    }\
    // Alice patch end 0032\
\
' "$path6"

sed -i '/^    void setNavigationBarColor(@ColorInt int color);$/i\
    // Alice patch start 0032\
    /** Sets whether the search page is focused and decorative bottom bars should be hidden. */\
    default void setSearchPageFocused(boolean focused) {}\
    // Alice patch end 0032\
\
' "$path8"

sed -i '/^        mSystemBarColorHelperSupplier\.set(bottomChinColorHelper);$/a\
        // Alice patch start 0032\
        if (mToolbarManager != null\
                \&\& mToolbarManager.isUrlBarFocused()) {\
            bottomChinColorHelper.setSearchPageFocused(true);\
        }\
        // Alice patch end 0032' "$path7"

sed -i '/^    private void initStatusIndicatorCoordinator(LayoutManagerImpl layoutManager) {$/i\
    // Alice patch start 0032\
    private void updateAliceSearchPageBottomChin(boolean hasFocus) {\
        SystemBarColorHelper aliceColorHelper = mSystemBarColorHelperSupplier.get();\
        if (aliceColorHelper != null) {\
            aliceColorHelper.setSearchPageFocused(hasFocus);\
        }\
    }\
    // Alice patch end 0032\
' "$path7"

sed -i '/^        mUrlFocusChangeListener =$/,/^                };$/c\
        // Alice patch start 0032\
        mUrlFocusChangeListener =\
                new UrlFocusChangeListener() {\
                    @Override\
                    public void onUrlFocusChange(boolean hasFocus) {\
                        // Offline indicator should assume the UrlBar is focused if it is focusing.\
                        if (hasFocus) {\
                            isUrlBarFocusedSupplier.set(true);\
                            updateAliceSearchPageBottomChin(true);\
                        }\
                    }\
\
                    @Override\
                    public void onUrlAnimationFinished(boolean hasFocus) {\
                        // Wait for the animation to finish before notifying that UrlBar is\
                        // unfocused.\
                        if (!hasFocus) {\
                            isUrlBarFocusedSupplier.set(false);\
                            updateAliceSearchPageBottomChin(false);\
                        }\
                    }\
                };\
        // Alice patch end 0032' "$path7"
