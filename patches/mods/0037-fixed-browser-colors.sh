#!/bin/bash
# 固定浏览器配色：停止应用 Android 动态取色（Monet），使用不受壁纸影响的
# 中性白/深灰色阶，避免浏览器表层颜色偏蓝或偏紫。

set -e

# 动态取色开关和主题覆盖
path1="components/browser_ui/styles/android/java/res/values/themes.xml"
path2="chrome/android/java/src/org/chromium/chrome/browser/ChromeBaseAppCompatActivity.java"
path3="chrome/android/java/src/org/chromium/chrome/browser/ChromeTabbedActivity.java"
path4="chrome/android/java/src/org/chromium/chrome/browser/document/ChromeLauncherActivity.java"
path5="chrome/android/java/src/org/chromium/chrome/browser/media/AutoPictureInPicturePermissionController.java"

# 启动页背景
path6="components/browser_ui/theme/android/java/res/values/colors.xml"
path7="components/browser_ui/theme/android/java/res/values-night/colors.xml"

# 固定中性表层色，并关闭蓝色 surface tint
path8="ui/android/java/res/values/color_palette.xml"

# 日间和夜间固定 Surface 色值
path9="components/browser_ui/styles/android/java/res/values/colors.xml"
path10="components/browser_ui/styles/android/java/res/values-night/colors.xml"

# Android 12+ 小组件仍直接继承 Material 动态主题
path11="chrome/android/java/res/values-v31/styles.xml"

# 系统强调色仍会同步到 Chromium 原生 UI
path12="chrome/android/java/src/org/chromium/chrome/browser/init/ProcessInitializationHandler.java"

# 链接颜色语义与 colorPrimary 解耦
path13="components/browser_ui/styles/android/java/res/values/semantic_colors_dynamic.xml"

# 焦点框直接引用 colorPrimary 的资源
path14="chrome/android/features/tab_ui/java/res/drawable/tab_grid_focus_ring.xml"
path15="chrome/android/java/res/drawable/focusable_item_foreground.xml"

# 单选控件直接引用 colorPrimary 的图形
path16="components/browser_ui/widget/android/java/res/layout/rich_radio_button.xml"

# 翻译、下载等消息气泡共用的背景
path17="components/messages/android/internal/java/res/drawable/message_bg_tinted.xml"

# 低内存设备会覆盖消息气泡背景，需沿用同一 highest 背景
path18="components/messages/android/internal/java/src/org/chromium/components/messages/MessageBannerView.java"

# 检测是否已应用
if grep -q 'Alice patch start 0037' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 1) 建立不继承 Material 动态取色的固定 Surface Overlay。
sed -i '/^    <style name="ThemeOverlay\.BrowserUI\.DynamicColors" parent="ThemeOverlay\.Material3Expressive\.DynamicColors\.DayNight">$/,/^    <\/style>$/c\
    <!-- Alice patch start 0037 -->\
    <style name="ThemeOverlay.BrowserUI.DynamicColors" parent="">\
        <item name="android:colorBackground">@color/alice_fixed_browser_background</item>\
        <item name="android:windowBackground">@color/alice_fixed_browser_background</item>\
        <item name="colorPrimary">@color/alice_fixed_browser_primary</item>\
        <item name="colorOnPrimary">@color/alice_fixed_browser_on_primary</item>\
        <item name="colorControlActivated">@color/alice_fixed_browser_control</item>\
        <item name="colorAccent">@color/alice_fixed_browser_control</item>\
        <item name="globalLinkTextColor">@color/alice_fixed_browser_link</item>\
        <item name="globalClickableSpanColor">@color/alice_fixed_browser_link</item>\
        <item name="android:textColorLink">@color/alice_fixed_browser_link</item>\
        <item name="colorSurface">@color/alice_fixed_browser_surface</item>\
        <item name="colorSurfaceContainerLowest">@color/alice_fixed_browser_surface_lowest</item>\
        <item name="colorSurfaceContainerLow">@color/alice_fixed_browser_surface_low</item>\
        <item name="colorSurfaceContainer">@color/alice_fixed_browser_surface_container</item>\
        <item name="colorSurfaceContainerHigh">@color/alice_fixed_browser_surface_high</item>\
        <item name="colorSurfaceContainerHighest">@color/alice_fixed_browser_surface_highest</item>\
        <item name="colorSurfaceBright">@color/alice_fixed_browser_surface_bright</item>\
        <item name="colorSurfaceDim">@color/alice_fixed_browser_surface_dim</item>\
        <item name="colorSurfaceVariant">@color/alice_fixed_browser_surface_variant</item>\
        <item name="elevationOverlayEnabled">false</item>\
        <item name="elevationOverlayColor">@android:color/transparent</item>\
        <item name="elevationOverlayAccentColor">@android:color/transparent</item>\
        <item name="android:textColorHighlight">@color/text_highlight_color</item>\
        <item name="android:textColorHint">@color/default_text_color_hint_list</item>\
    </style>\
    <!-- Alice patch end 0037 -->' "$path1"

# 2) 每个 Chrome Activity 都主动应用固定 Surface Overlay，而不依赖生成主题是否覆盖目标属性。
sed -i '/^    protected void applyThemeOverlays() {$/a\
        // Alice patch start 0037\
        applySingleThemeOverlay(R.style.ThemeOverlay_BrowserUI_DynamicColors);\
        // Alice patch end 0037' "$path2"

# 3) 所有 Activity 都不再应用动态取色。
sed -i '/^    protected boolean shouldApplyDynamicColors() {$/,/^    }$/c\
    protected boolean shouldApplyDynamicColors() {\
        // Alice patch start 0037\
        return false;\
        // Alice patch end 0037\
    }' "$path2"

# 4) 标签页 Activity 的覆盖实现同样关闭，包括普通窗口。
sed -i '/^    \/\/ Applies dynamic colors based on incognito windowing status\.$/,/^    }$/c\
    // Alice patch start 0037\
    @Override\
    protected boolean shouldApplyDynamicColors() {\
        return false;\
    }\
    // Alice patch end 0037' "$path3"

# 5) 启动 Activity 不再主动应用动态取色。
sed -i '/^import com\.google\.android\.material\.color\.DynamicColors;$/c\
// Alice patch start 0037\
// Material dynamic colors are not applied by the browser.\
// Alice patch end 0037' "$path4"
sed -i '/^    private void applyThemeOverlays() {$/,/^    }$/c\
    private void applyThemeOverlays() {\
        // Alice patch start 0037\
        // Fixed browser colors must not be replaced by Material dynamic colors.\
        // Alice patch end 0037\
    }' "$path4"

# 6) 画中画权限弹窗不包装动态取色上下文。
sed -i '/^import com\.google\.android\.material\.color\.DynamicColors;$/c\
// Alice patch start 0037\
// Fixed browser colors are used instead of Material dynamic colors.\
// Alice patch end 0037' "$path5"
sed -i '/^        themedContext = DynamicColors\.wrapContextIfAvailable(themedContext);$/c\
        // Alice patch start 0037\
        // Fixed browser colors must not be replaced by Material dynamic colors.\
        // Alice patch end 0037' "$path5"

# 7) 启动页背景跟随固定浏览器背景，而不是 Android 系统调色板。
sed -i '/^    <!-- This points to a system color resource in API 31+\. However, it.s unclear what its value is$/,/^    <color name="splash_screen_bg">@color\/system_neutral1_10<\/color>$/c\
    <!-- Alice patch start 0037 -->\
    <color name="splash_screen_bg">@color/default_bg_color_baseline</color>\
    <!-- Alice patch end 0037 -->' "$path6"
sed -i '/^    <!-- This points to a system color resource in API 31+\. However, it.s unclear what its value is$/,/^    <color name="splash_screen_bg">@color\/system_neutral1_900<\/color>$/c\
    <!-- Alice patch start 0037 -->\
    <color name="splash_screen_bg">@color/default_bg_color_baseline</color>\
    <!-- Alice patch end 0037 -->' "$path7"

# 8) 将 Material 基线表层改成纯中性灰阶。所有值均满足 R=G=B，
#    深色模式主背景和工具栏使用 #141414，而不是略偏蓝的 Material 基色。
sed -i '/^    <color name="gm3_baseline_surface_tint_light">#6991D6<\/color>$/,/^    <color name="gm3_baseline_surface_dim_dark">@color\/gm3_baseline_surface_dark<\/color>$/c\
    <!-- Alice patch start 0037 -->\
    <color name="gm3_baseline_surface_tint_light">@android:color/transparent</color>\
    <color name="gm3_baseline_surface_tint_dark">@android:color/transparent</color>\
    <color name="gm3_baseline_surface_container_light">#F5F5F5</color>\
    <color name="gm3_baseline_surface_container_dark">#242424</color>\
    <color name="gm3_baseline_surface_light">#FFFFFF</color>\
    <color name="gm3_baseline_surface_dark">#141414</color>\
    <color name="gm3_baseline_surface_container_low_light">#FAFAFA</color>\
    <color name="gm3_baseline_surface_container_low_dark">#1B1B1B</color>\
    <color name="gm3_baseline_surface_container_high_light">#F0F0F0</color>\
    <color name="gm3_baseline_surface_container_high_dark">#141414</color>\
    <color name="gm3_baseline_surface_container_highest_light">#E7E7E7</color>\
    <color name="gm3_baseline_surface_container_highest_dark">#2d2d2d</color>\
    <color name="gm3_baseline_surface_bright_light">@color/gm3_baseline_surface_light</color>\
    <color name="gm3_baseline_surface_bright_dark">#2d2d2d</color>\
    <color name="gm3_baseline_surface_dim_light">#E8E8E8</color>\
    <color name="gm3_baseline_surface_dim_dark">#1B1B1B</color>\
    <!-- Alice patch end 0037 -->' "$path8"

# 9) 固定日间 Surface 色值。
sed -i '/^<resources xmlns:tools="http:\/\/schemas.android.com\/tools">$/a\
    <!-- Alice patch start 0037 -->\
    <color name="alice_fixed_browser_background">#FFFFFF</color>\
    <color name="alice_fixed_browser_text">@color/baseline_neutral_10</color>\
    <color name="alice_fixed_browser_primary">@color/alice_fixed_browser_surface_bright</color>\
    <color name="alice_fixed_browser_on_primary">@color/alice_fixed_browser_text</color>\
    <color name="alice_fixed_browser_control">@color/alice_fixed_browser_text</color>\
    <color name="alice_fixed_browser_link">@color/alice_fixed_browser_text</color>\
    <color name="alice_fixed_browser_surface">#FFFFFF</color>\
    <color name="alice_fixed_browser_surface_lowest">#FFFFFF</color>\
    <color name="alice_fixed_browser_surface_low">#FAFAFA</color>\
    <color name="alice_fixed_browser_surface_container">#F5F5F5</color>\
    <color name="alice_fixed_browser_surface_high">#F0F0F0</color>\
    <color name="alice_fixed_browser_surface_highest">#E7E7E7</color>\
    <color name="alice_fixed_browser_surface_bright">#FFFFFF</color>\
    <color name="alice_fixed_browser_surface_dim">#E8E8E8</color>\
    <color name="alice_fixed_browser_surface_variant">#E3E3E3</color>\
    <!-- Alice patch end 0037 -->' "$path9"

# 10) 固定夜间 Surface 色值。所有颜色均满足 R=G=B。
sed -i '/^<resources>$/a\
    <!-- Alice patch start 0037 -->\
    <color name="alice_fixed_browser_background">#141414</color>\
    <color name="alice_fixed_browser_text">@color/baseline_neutral_90</color>\
    <color name="alice_fixed_browser_primary">@color/alice_fixed_browser_surface_bright</color>\
    <color name="alice_fixed_browser_on_primary">@color/alice_fixed_browser_text</color>\
    <color name="alice_fixed_browser_control">@color/alice_fixed_browser_text</color>\
    <color name="alice_fixed_browser_link">@color/alice_fixed_browser_text</color>\
    <color name="alice_fixed_browser_surface">#141414</color>\
    <color name="alice_fixed_browser_surface_lowest">#141414</color>\
    <color name="alice_fixed_browser_surface_low">#1B1B1B</color>\
    <color name="alice_fixed_browser_surface_container">#242424</color>\
    <color name="alice_fixed_browser_surface_high">#141414</color>\
    <color name="alice_fixed_browser_surface_highest">#2d2d2d</color>\
    <color name="alice_fixed_browser_surface_bright">#2d2d2d</color>\
    <color name="alice_fixed_browser_surface_dim">#1B1B1B</color>\
    <color name="alice_fixed_browser_surface_variant">#474747</color>\
    <!-- Alice patch end 0037 -->' "$path10"

# 11) Android 12+ 小组件不再继承 Material 动态取色主题。
sed -i '/^    <style name="Theme\.Chromium\.Widget" parent="Theme\.Material3Expressive\.DynamicColors\.DayNight" \/>$/c\
    <!-- Alice patch start 0037 -->\
    <style name="Theme.Chromium.Widget" parent="Theme.BrowserUI.DayNight" />\
    <!-- Alice patch end 0037 -->' "$path11"

# 12) 原生 UI 不再监听并采用 Android 系统强调色，避免固定灰阶被壁纸色彩染色。
sed -i '/^import com\.google\.android\.material\.color\.DynamicColors;$/c\
// Alice patch start 0037\
// Fixed browser colors do not follow the system accent color.\
// Alice patch end 0037' "$path12"
sed -i '/^        if (DynamicColors\.isDynamicColorAvailable()) {$/,/^        }$/c\
        // Alice patch start 0037\
        // Fixed browser colors must not follow the system accent color.\
        // Alice patch end 0037' "$path12"

# 13) 链接使用独立的固定主文本色，不再跟随 colorPrimary。
sed -i '/^    <macro name="default_text_color_link">?attr\/colorPrimary<\/macro>$/c\
    <!-- Alice patch start 0037 -->\
    <macro name="default_text_color_link">@color/alice_fixed_browser_link</macro>\
    <!-- Alice patch end 0037 -->' "$path13"

# 14) 激活控件、强调图标和强调文本使用固定的主文本色。
sed -i '/^    <macro name="default_control_color_active">?attr\/colorPrimary<\/macro>$/c\
    <!-- Alice patch start 0037 -->\
    <macro name="default_control_color_active">@color/alice_fixed_browser_control</macro>\
    <!-- Alice patch end 0037 -->' "$path13"
sed -i '/^    <macro name="default_icon_color_accent1">?attr\/colorPrimary<\/macro>$/c\
    <!-- Alice patch start 0037 -->\
    <macro name="default_icon_color_accent1">@color/alice_fixed_browser_control</macro>\
    <!-- Alice patch end 0037 -->' "$path13"
sed -i '/^    <macro name="default_text_color_accent1">?attr\/colorPrimary<\/macro>$/c\
    <!-- Alice patch start 0037 -->\
    <macro name="default_text_color_accent1">@color/alice_fixed_browser_control</macro>\
    <!-- Alice patch end 0037 -->' "$path13"
sed -i '/^    <macro name="checkmark_icon_bg_color">?attr\/colorSecondary<\/macro>$/c\
    <!-- Alice patch start 0037 -->\
    <macro name="checkmark_icon_bg_color">@color/alice_fixed_browser_control</macro>\
    <!-- Alice patch end 0037 -->' "$path13"

# 15) 两个直接使用 colorPrimary 的焦点框改用固定主文本色。
sed -i '/^        <stroke android:width="2dp" android:color="?attr\/colorPrimary" \/>$/c\
        <!-- Alice patch start 0037 -->\
        <stroke android:width="2dp" android:color="@color/alice_fixed_browser_control" />\
        <!-- Alice patch end 0037 -->' "$path14"
sed -i '/^        <stroke$/,/^            android:color="?attr\/colorPrimary" \/>$/c\
        <!-- Alice patch start 0037 -->\
        <stroke\
            android:width="2dp"\
            android:color="@color/alice_fixed_browser_control" />\
        <!-- Alice patch end 0037 -->' "$path15"

# 16) 单选按钮的直接图形 tint 同样使用固定主文本色。
sed -i '/^    <RadioButton$/,/^        android:layout_marginStart="@dimen\/rich_radio_button_radio_button_margin_start"\/>$/c\
    <!-- Alice patch start 0037 -->\
    <RadioButton\
        android:id="@+id/rich_radio_button_radio_button"\
        android:layout_width="wrap_content"\
        android:layout_height="wrap_content"\
        android:clickable="false"\
        android:focusable="false"\
        android:button="@null"\
        android:layout_marginEnd="@dimen/rich_radio_button_radio_button_margin_end"\
        android:drawableEnd="@drawable/rich_radio_button_selector"\
        android:drawableTint="@color/alice_fixed_browser_control"\
        app:layout_constraintTop_toTopOf="parent"\
        app:layout_constraintBottom_toBottomOf="parent"\
        app:layout_constraintStart_toEndOf="@+id/rich_radio_button_text_container"\
        app:layout_constraintEnd_toEndOf="parent"\
        app:layout_constraintHorizontal_chainStyle="packed"\
        android:layout_marginStart="@dimen/rich_radio_button_radio_button_margin_start"/>\
    <!-- Alice patch end 0037 -->' "$path16"

# 17) 翻译、下载等消息气泡统一使用固定 highest 表层色。
sed -i 's|^            <solid android:color="@color/dialog_bg_color_baseline"/>$|            <!-- Alice patch start 0037 -->\
            <solid android:color="@color/alice_fixed_browser_surface_highest"/>\
            <!-- Alice patch end 0037 -->|' "$path17"

# 18) 消息气泡直接使用固定的 highest 圆角背景，不再依赖 XML 或资源名解析。
sed -i '/^import android\.content\.res\.ColorStateList;$/a\
// Alice patch start 0037\
import android.content.res.Configuration;\
// Alice patch end 0037' "$path18"

sed -i '/^import android\.graphics\.drawable\.Drawable;$/a\
// Alice patch start 0037\
import android.graphics.drawable.GradientDrawable;\
// Alice patch end 0037' "$path18"

sed -i '/^        int radius = getResources()\.getDimensionPixelOffset(R\.dimen\.message_close_button_size) \/ 2;$/i\
        // Alice patch start 0037\
        GradientDrawable aliceMessageSurface = new GradientDrawable();\
        aliceMessageSurface.setColor(\
                (getResources().getConfiguration().uiMode\
                                        \& Configuration.UI_MODE_NIGHT_MASK)\
                                == Configuration.UI_MODE_NIGHT_YES\
                        ? 0xFF2D2D2D\
                        : 0xFFE7E7E7);\
        aliceMessageSurface.setCornerRadius(\
                getResources().getDimension(R.dimen.message_banner_radius));\
        mMessageBanner.setBackground(aliceMessageSurface);\
        // Alice patch end 0037' "$path18"
