#!/bin/bash
# 标签管理页默认网格样式：预览图进入时前慢后快、退出时前快后慢，
# 并使用独立的非线性曲线，把动画速度提高到原来的 1.2 倍。

set -e

path1="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandHubLayoutAnimatorProvider.java"

# 检测是否已应用
if grep -q 'Alice patch start 0100' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 单独声明默认网格预览动画的速度倍率和曲线，不复用横向样式的动画常量。
sed -i '/^    private final boolean mIsIncognito;$/a\
    // Alice patch start 0100\
    private static final long ALICE_DEFAULT_GRID_PREVIEW_BASE_DURATION_MS = 325L;\
    private static final float ALICE_DEFAULT_GRID_PREVIEW_SPEED_MULTIPLIER = 1.2f;\
    private static final Interpolator ALICE_DEFAULT_GRID_PREVIEW_EXIT_INTERPOLATOR =\
            androidx.core.view.animation.PathInterpolatorCompat.create(\
                    0.12f, 0.58f, 0.30f, 1.0f);\
    private static final Interpolator ALICE_DEFAULT_GRID_PREVIEW_ENTER_INTERPOLATOR =\
            input ->\
                    1f\
                            - ALICE_DEFAULT_GRID_PREVIEW_EXIT_INTERPOLATOR\
                                    .getInterpolation(1f - input);\
    private static final String ALICE_TAB_SWITCHER_STYLE_PREF = "alice_tab_switcher_style";\
    private static final int ALICE_TAB_SWITCHER_STYLE_HORIZONTAL = 2;\
    private static final int ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER = 3;\
    // Alice patch end 0100\
' "$path1"

# 只判断默认网格是否生效，避免依赖横向样式补丁中的动画辅助类。
sed -i '/^    private static Interpolator getInterpolator(/i\
    // Alice patch start 0100\
    private static boolean isAliceDefaultGridStyle() {\
        int style =\
                org.chromium.base.ContextUtils.getAppSharedPreferences()\
                        .getInt(\
                                ALICE_TAB_SWITCHER_STYLE_PREF,\
                                ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER);\
        return style != ALICE_TAB_SWITCHER_STYLE_HORIZONTAL\
                \&\& style != ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER;\
    }\
    // Alice patch end 0100\
\
' "$path1"

# 仅缩短默认网格的进入和退出动画；横向样式和新标签页动画保持原时长。
sed -i '/^        mDurationMs = durationMs;$/c\
        // Alice patch start 0100\
        mDurationMs =\
                ((animationType == HubLayoutAnimationType.SHRINK_TAB\
                                || animationType == HubLayoutAnimationType.EXPAND_TAB)\
                        \&\& isAliceDefaultGridStyle())\
                ? Math.round(\
                        ALICE_DEFAULT_GRID_PREVIEW_BASE_DURATION_MS\
                                / ALICE_DEFAULT_GRID_PREVIEW_SPEED_MULTIPLIER)\
                : durationMs;\
        // Alice patch end 0100' "$path1"

# 默认网格进入时前慢后快，退出时保持前快后慢。
sed -i '/^        return Interpolators\.EMPHASIZED;$/c\
        // Alice patch start 0100\
        return animationType == HubLayoutAnimationType.SHRINK_TAB\
                ? ALICE_DEFAULT_GRID_PREVIEW_ENTER_INTERPOLATOR\
                : ALICE_DEFAULT_GRID_PREVIEW_EXIT_INTERPOLATOR;\
        // Alice patch end 0100' "$path1"
