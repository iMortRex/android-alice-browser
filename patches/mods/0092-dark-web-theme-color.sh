#!/bin/bash
# 深色模式下允许采用网页的深色主题色，使状态栏和工具栏随之着色。

set -e

# 主题色提供者
path1="chrome/browser/ui/android/theme/java/src/org/chromium/chrome/browser/theme/TopUiThemeColorProvider.java"

# 检测是否已应用
if grep -q 'Alice patch start 0092' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 夜间采用深灰网页主题色，同时排除 Bing 这类偏亮的深灰主题。
sed -i '/^public class TopUiThemeColorProvider extends ThemeColorProvider {$/a\
    // Alice patch start 0092\
    private static final float ALICE_MAX_NIGHT_WEB_THEME_LIGHTNESS = 0.30f;\
    // Alice patch end 0092' "$path1"

# 深色模式使用独立的夜间亮度上限，浅色模式继续沿用 Chromium 原规则。
sed -i '/^    private boolean isUsingTabThemeColor(Tab tab, @ColorInt int themeColor) {$/,/^    }$/c\
    // Alice patch start 0092\
    private boolean isUsingTabThemeColor(Tab tab, @ColorInt int themeColor) {\
        boolean isDarkEnoughWebThemeColor =\
                themeColor != TabState.UNSPECIFIED_THEME_COLOR\
                        \&\& ColorUtils.getLightnessForColor(themeColor)\
                                <= ALICE_MAX_NIGHT_WEB_THEME_LIGHTNESS;\
        return isThemingAllowed(tab, isDarkEnoughWebThemeColor)\
                \&\& themeColor != TabState.UNSPECIFIED_THEME_COLOR\
                \&\& (mAllowBrightThemeColors || !ColorUtils.isThemeColorTooBright(themeColor));\
    }\
    // Alice patch end 0092' "$path1"

# 保留原有夜间模式判定入口；新增可放行深色网页主题的重载。
sed -i '/^    private boolean isThemingAllowed(Tab tab) {$/,/^    }$/c\
    // Alice patch start 0092\
    private boolean isThemingAllowed(Tab tab) {\
        return isThemingAllowed(tab, /* allowWebThemeInNightMode= */ false);\
    }\
\
    private boolean isThemingAllowed(Tab tab, boolean allowWebThemeInNightMode) {\
        boolean disallowDueToNightMode =\
                !mAllowThemingInNightMode\
                        \&\& !allowWebThemeInNightMode\
                        \&\& ColorUtils.inNightMode(tab.getContext());\
        final boolean isEligibleFormFactor = mAllowThemingOnTablets || !mIsTablet;\
\
        return tab.isThemingAllowed()\
                \&\& isEligibleFormFactor\
                \&\& !disallowDueToNightMode\
                \&\& !tab.isNativePage()\
                \&\& !tab.isIncognito();\
    }\
    // Alice patch end 0092' "$path1"
