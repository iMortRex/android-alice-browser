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

# 复选框和开关共享样式
path19="components/browser_ui/styles/android/java/res/values/styles.xml"

# 搜索页搜索框和建议列表
path20="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/styles/OmniboxResourceProvider.java"

# 地址栏输入光标
path21="chrome/android/java/res/layout/url_bar.xml"
path22="chrome/android/java/res/drawable/text_cursor_lowend.xml"
path23="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/UrlBar.java"

# 设置页开关直接在绑定后覆盖 MaterialSwitch 的状态色
path24="components/browser_ui/settings/android/widget/java/src/org/chromium/components/browser_ui/settings/ChromeSwitchPreference.java"

# 地址栏运行时对光标和文本选择手柄的着色
path25="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/UrlBarViewBinder.java"

# 标签管理页激活卡片背景
path26="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabCardThemeUtil.java"

# Hub 工具栏中的真实新建标签按钮背景色
path27="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/HubColors.java"

# 下载页继续/暂停按钮的图标着色
path28="chrome/browser/download/internal/android/java/src/org/chromium/chrome/browser/download/home/list/view/CircularProgressView.java"

# 下载完成条目的文件图标背景
path29="chrome/browser/download/internal/android/java/src/org/chromium/chrome/browser/download/home/list/holder/GenericViewHolder.java"

# 普通网页下拉刷新图标
path30="chrome/android/java/src/org/chromium/chrome/browser/SwipeRefreshHandler.java"

# 翻译消息右侧加载圆圈的非激活轨道
path31="components/messages/android/internal/java/res/layout/message_banner_view.xml"

# 网页加载进度条
path32="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/ToolbarProgressBar.java"

# 标签管理页网格卡片背景
path33="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabGridViewBinder.java"

# 下载位置和关闭窗口对话框的复选框
path34="chrome/browser/download/android/java/res/layout/download_location_dialog.xml"
path35="chrome/browser/ui/android/multiwindow/java/res/layout/close_confirmation_dialog.xml"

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
    <style name="ThemeOverlay.BrowserUI.DefaultThemeColor" parent="ThemeOverlay.Material3Expressive.DynamicColors.DayNight" />\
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
    <color name="alice_fixed_browser_text_secondary">@color/baseline_neutral_40</color>\
    <color name="alice_fixed_browser_text_highlight">#335E5E5E</color>\
    <color name="alice_tab_management_selected_surface">#F0F0F0</color>\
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
    <color name="alice_fixed_browser_text_secondary">@color/baseline_neutral_70</color>\
    <color name="alice_fixed_browser_text_highlight">#99ABABAB</color>\
    <color name="alice_tab_management_selected_surface">@color/alice_fixed_browser_surface_bright</color>\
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

# 17) 翻译、下载等消息气泡浅色使用固定 bright 表层色，深色使用 highest。
sed -i 's|^            <solid android:color="@color/dialog_bg_color_baseline"/>$|            <!-- Alice patch start 0037 -->\
            <solid android:color="@color/alice_fixed_browser_surface_bright"/>\
            <!-- Alice patch end 0037 -->|' "$path17"

# 18) 消息气泡直接使用固定的圆角背景，浅色 bright、深色 highest。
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
                        : 0xFFFFFFFF);\
        aliceMessageSurface.setCornerRadius(\
                getResources().getDimension(R.dimen.message_banner_radius));\
        mMessageBanner.setBackground(aliceMessageSurface);\
        // Alice patch end 0037' "$path18"

# 19) 复选框始终使用空心描边，勾选时单独叠加主文本色的勾。
sed -i '/^    <style name="Widget\.BrowserUI\.CheckBox" parent="Widget\.Material3\.CompoundButton\.CheckBox">$/a\
        <!-- Alice patch start 0037 -->\
        <item name="android:background">@android:color/transparent</item>\
        <item name="android:button">@drawable/mtrl_ic_checkbox_unchecked</item>\
        <item name="buttonIcon">@drawable/mtrl_checkbox_button_icon</item>\
        <item name="buttonIconTint">@color/alice_fixed_browser_text</item>\
        <!-- Alice patch end 0037 -->' "$path19"

# 开关轨道使用固定 high 色；滑块和按压状态统一使用 onPrimary。
sed -i '/^    <style name="Widget\.BrowserUI\.Switch" parent="Widget\.Material3\.CompoundButton\.MaterialSwitch">$/,/^    <\/style>$/c\
    <!-- Alice patch start 0037 -->\
    <style name="Widget.BrowserUI.Switch" parent="Widget.Material3.CompoundButton.MaterialSwitch">\
        <item name="android:scaleX">@fraction/material_switch_scale_fraction</item>\
        <item name="android:scaleY">@fraction/material_switch_scale_fraction</item>\
        <item name="android:minHeight">@dimen/switch_pre_scale_min_height</item>\
        <item name="trackTint">@color/alice_fixed_browser_surface_high</item>\
        <item name="useMaterialThemeColors">false</item>\
        <item name="rippleColor">?attr/colorOnPrimary</item>\
    </style>\
    <!-- Alice patch end 0037 -->' "$path19"

# 20) 浅色搜索页反转页面与搜索框/建议项背景；深色保持现有 highest 搜索框。
sed -i '/^    public @ColorInt int getStandardSuggestionBackgroundColor() {$/,/^    }$/c\
    // Alice patch start 0037\
    public @ColorInt int getStandardSuggestionBackgroundColor() {\
        boolean aliceLightMode =\
                (mContext.getResources().getConfiguration().uiMode\
                                \& Configuration.UI_MODE_NIGHT_MASK)\
                        != Configuration.UI_MODE_NIGHT_YES;\
        return aliceLightMode\
                ? SemanticColorUtils.getColorSurfaceBright(mContext)\
                : SemanticColorUtils.getColorSurfaceContainerHighest(mContext);\
    }\
    // Alice patch end 0037' "$path20"

# 21) 普通设备继续使用系统光标；固定主文本色通过 colorControlActivated 生效。
sed -i '/^<org\.chromium\.chrome\.browser\.omnibox\.UrlBarApi26$/,/^    app:leading="@dimen\/text_size_large_leading"\/>$/c\
<!-- Alice patch start 0037 -->\
<org.chromium.chrome.browser.omnibox.UrlBarApi26\
    xmlns:android="http://schemas.android.com/apk/res/android"\
    xmlns:app="http://schemas.android.com/apk/res-auto"\
    android:id="@+id/url_bar"\
    android:layout_width="0dp"\
    android:layout_height="wrap_content"\
    android:background="@null"\
    android:minHeight="@dimen/location_bar_height"\
    android:gravity="center_vertical"\
    android:singleLine="true"\
    android:imeOptions="actionGo|flagNoExtractUi|flagNoFullscreen"\
    android:textAppearance="@style/TextAppearance.SearchBoxText"\
    android:hint="@string/omnibox_empty_hint"\
    android:textAlignment="viewStart"\
    android:textColorHighlight="@color/alice_fixed_browser_text_highlight"\
    android:autofilledHighlight="@color/alice_fixed_browser_text_highlight"\
    android:importantForAutofill="no"\
    android:textCursorDrawable="@drawable/text_cursor_lowend"\
    app:layout_constraintStart_toEndOf="@id/location_bar_status"\
    app:layout_constraintEnd_toStartOf="@id/action_buttons_segment"\
    app:layout_goneMarginEnd="@dimen/location_bar_end_padding"\
    app:layout_constraintTop_toBottomOf="@id/location_bar_attachments"\
    app:layout_constraintHorizontal_weight="1"\
    app:layout_constraintWidth_min="@dimen/location_bar_min_url_width"\
    app:leading="@dimen/text_size_large_leading"/>\
<!-- Alice patch end 0037 -->' "$path21"

# 22) 低内存设备专用光标保持系统原始尺寸，并使用固定主文本色。
sed -i '/^    <size android:width="2dp" \/>$/,/^    <solid android:color="?android:attr\/colorControlActivated" \/>$/c\
    <!-- Alice patch start 0037 -->\
    <size android:width="2dp" />\
    <solid android:color="@color/alice_fixed_browser_control" />\
    <!-- Alice patch end 0037 -->' "$path22"

# 23) 地址栏聚焦时直接显示光标，不额外依赖视图的 selected 状态。
sed -i '/^    private void updateCursorVisibility() {$/,/^    }$/c\
    private void updateCursorVisibility() {\
        // Alice patch start 0037\
        super.setCursorVisible(mDesiredCursorVisible \&\& hasWindowFocus() \&\& isFocused());\
        // Alice patch end 0037\
    }' "$path23"

# 24) MaterialSwitch 的样式状态色在部分运行路径仍由控件自身覆盖；
#     绑定后直接设置公开 tint API，确保轨道、圆钮和描边使用固定颜色。
sed -i '/^import android\.content\.Context;$/a\
// Alice patch start 0037\
import android.content.res.ColorStateList;\
// Alice patch end 0037' "$path24"

sed -i '/^import androidx\.preference\.SwitchPreferenceCompat;$/a\
\
// Alice patch start 0037\
import com.google.android.material.materialswitch.MaterialSwitch;\
// Alice patch end 0037' "$path24"

sed -i '/^import org\.chromium\.build\.annotations\.Nullable;$/a\
// Alice patch start 0037\
import org.chromium.components.browser_ui.styles.SemanticColorUtils;\
// Alice patch end 0037' "$path24"

sed -i '/^        super\.onBindViewHolder(holder);$/a\
\
        // Alice patch start 0037\
        MaterialSwitch aliceSwitch =\
                (MaterialSwitch)\
                        holder.itemView.findViewById(\
                                org.chromium.components.browser_ui.widget.R.id.switchWidget);\
        if (aliceSwitch != null) {\
            int aliceActiveColor =\
                    getContext().getColor(\
                            org.chromium.components.browser_ui.styles.R.color\
                                    .alice_fixed_browser_control);\
            int aliceSecondaryColor =\
                    getContext().getColor(\
                            org.chromium.components.browser_ui.styles.R.color\
                                    .alice_fixed_browser_text_secondary);\
            aliceSwitch.setTrackTintList(\
                    ColorStateList.valueOf(\
                            SemanticColorUtils.getColorSurfaceContainerHigh(getContext())));\
            aliceSwitch.setThumbTintList(\
                    new ColorStateList(\
                            new int[][] {\
                                {android.R.attr.state_checked},\
                                new int[] {}\
                            },\
                            new int[] {aliceActiveColor, aliceSecondaryColor}));\
            aliceSwitch.setTrackDecorationTintList(\
                    ColorStateList.valueOf(aliceSecondaryColor));\
        }\
        // Alice patch end 0037' "$path24"

# 25) 光标使用主文本色；文本选择手柄保留独立的默认主题强调色。
sed -i '/^import com\.google\.android\.material\.color\.MaterialColors;$/c\
// Alice patch start 0037\
import com.google.android.material.color.DynamicColors;\
import com.google.android.material.color.DynamicColorsOptions;\
import com.google.android.material.color.MaterialColors;\
// Alice patch end 0037' "$path25"

sed -i '/^    private static void updateCursorAndSelectHandleColor(UrlBar view, boolean useIncognitoColors) {$/,/^    }$/c\
    private static void updateCursorAndSelectHandleColor(UrlBar view, boolean useIncognitoColors) {\
        // Alice patch start 0037\
        final Drawable textCursor = assumeNonNull(view.getTextCursorDrawable());\
        final Drawable textSelectHandle = assumeNonNull(view.getTextSelectHandle());\
        final Drawable textSelectHandleLeft = assumeNonNull(view.getTextSelectHandleLeft());\
        final Drawable textSelectHandleRight = assumeNonNull(view.getTextSelectHandleRight());\
\
        final int dynamicThemeOverlay =\
                org.chromium.components.browser_ui.styles.R.style\
                        .ThemeOverlay_BrowserUI_DefaultThemeColor;\
        final android.content.Context dynamicContext =\
                DynamicColors.isDynamicColorAvailable()\
                        ? DynamicColors.wrapContextIfAvailable(\
                                view.getContext(),\
                                new DynamicColorsOptions.Builder()\
                                        .setThemeOverlay(dynamicThemeOverlay)\
                                        .build())\
                        : new android.view.ContextThemeWrapper(\
                                view.getContext(), dynamicThemeOverlay);\
        final @ColorInt int cursorColor = view.getCurrentTextColor();\
        final @ColorInt int handleColor =\
                useIncognitoColors\
                        ? view.getContext().getColor(R.color.default_control_color_active_dark)\
                        : MaterialColors.getColor(\
                                dynamicContext,\
                                R.attr.colorPrimary,\
                                view.getCurrentTextColor());\
        textCursor.mutate().setTint(cursorColor);\
        textSelectHandle.mutate().setTint(handleColor);\
        textSelectHandleLeft.mutate().setTint(handleColor);\
        textSelectHandleRight.mutate().setTint(handleColor);\
        // Alice patch end 0037\
    }' "$path25"

# 25) 搜索框被选择文本背景使用固定次文本颜色。
sed -i '/^    private static void updateHighlightColor(UrlBar view, boolean useIncognitoColors) {$/,/^    }$/c\
    private static void updateHighlightColor(UrlBar view, boolean useIncognitoColors) {\
        // Alice patch start 0037\
        int highlightColor =\
                useIncognitoColors\
                        ? view.getContext().getColor(R.color.text_highlight_color_incognito)\
                        : view.getContext()\
                                .getColor(\
                                        org.chromium.components.browser_ui.styles.R.color\
                                                .alice_fixed_browser_text_highlight);\
        view.setHighlightColor(highlightColor);\
        // Alice patch end 0037\
    }' "$path25"

# 26) 普通模式下激活和未激活标签卡的外层背景使用固定标签管理页颜色。
sed -i '/^    public static @ColorInt int getCardViewBackgroundColor($/,/^    }$/c\
    public static @ColorInt int getCardViewBackgroundColor(\
            Context context,\
            boolean isIncognito,\
            boolean isSelected,\
            @Nullable @TabGroupColorId Integer colorId) {\
        if (isSelected) {\
            // Incognito does not use dynamic colors, so it can use colors from resources.\
            // Alice patch start 0037\
            return isIncognito\
                    ? ContextCompat.getColor(context, R.color.incognito_tab_bg_selected_color)\
                    : context.getColor(\
                            org.chromium.components.browser_ui.styles.R.color\
                                    .alice_fixed_browser_surface_bright);\
            // Alice patch end 0037\
        } else {\
            if (colorId != null) {\
                return TabGroupColorPickerUtils.getTabGroupCardColor(context, colorId, isIncognito);\
            }\
            // Alice patch start 0037\
            return isIncognito\
                    ? ContextCompat.getColor(\
                            context, R.color.gm3_baseline_surface_container_highest_dark)\
                    : context.getColor(\
                            org.chromium.components.browser_ui.styles.R.color\
                                    .alice_fixed_browser_surface_bright);\
            // Alice patch end 0037\
        }\
    }' "$path26"

# 27) 当前 Hub 的“打开新的标签页”按钮由 HubColors 提供背景色。
sed -i '/^            case HubColorScheme\.DEFAULT -> SemanticColorUtils\.getFilledButtonBgColor(context);$/c\
            // Alice patch start 0037\
            case HubColorScheme.DEFAULT ->\
                    context.getColor(\
                            org.chromium.components.browser_ui.styles.R.color\
                                    .alice_tab_management_selected_surface);\
            // Alice patch end 0037' "$path27"

# 28) 下载页只在继续/暂停状态使用固定次要文本色，其他按钮状态保持原色。
sed -i '/^import android\.content\.Context;$/a\
// Alice patch start 0037\
import android.content.res.ColorStateList;\
// Alice patch end 0037' "$path28"

sed -i '/^    private static final int MAX_LEVEL = 10000;$/a\
    // Alice patch start 0037\
    private @Nullable ColorStateList mAliceDefaultImageTintList;\
    private @Nullable ColorStateList mAliceDefaultBackgroundTintList;\
    // Alice patch end 0037' "$path28"

sed -i '/^        super(context, attrs);$/a\
        // Alice patch start 0037\
        mAliceDefaultImageTintList = getImageTintList();\
        mAliceDefaultBackgroundTintList = getBackgroundTintList();\
        // Alice patch end 0037' "$path28"

sed -i '/^        if (types != null) types\.recycle();$/a\
        // Alice patch start 0037\
        int aliceProgressColor =\
                getContext()\
                        .getColor(\
                                org.chromium.components.browser_ui.styles.R.color\
                                        .alice_fixed_browser_text_secondary);\
        if (mIndeterminateProgress != null) {\
            mIndeterminateProgress.mutate().setTint(aliceProgressColor);\
        }\
        if (mDeterminateProgress != null) {\
            mDeterminateProgress.mutate().setTint(aliceProgressColor);\
        }\
        // Alice patch end 0037' "$path28"

sed -i '/^        setImageDrawable(imageDrawable);$/i\
        // Alice patch start 0037\
        boolean alicePlayPauseState =\
                state == UiState.RUNNING || state == UiState.PAUSED;\
        setImageTintList(\
                alicePlayPauseState\
                        ? ColorStateList.valueOf(\
                                getContext()\
                                        .getColor(\
                                                org.chromium.components.browser_ui.styles.R.color\
                                                        .alice_fixed_browser_text_secondary))\
                        : mAliceDefaultImageTintList);\
        setBackgroundTintList(\
                alicePlayPauseState\
                        ? ColorStateList.valueOf(\
                                getContext()\
                                        .getColor(\
                                                org.chromium.components.browser_ui.styles.R.color\
                                                        .alice_fixed_browser_surface_highest))\
                        : mAliceDefaultBackgroundTintList);\
        // Alice patch end 0037' "$path28"

# 29) 下载完成条目的文件图标占位背景使用固定 highest 表层色。
sed -i '/^            background\.setLevel(resources\.getInteger(R\.integer\.list_item_level_default));$/a\
            // Alice patch start 0037\
            background.mutate()\
                    .setTint(\
                            itemView.getContext()\
                                    .getColor(\
                                            org.chromium.components.browser_ui.styles.R.color\
                                                    .alice_fixed_browser_surface_highest));\
            // Alice patch end 0037' "$path29"

sed -i '/^    public @ColorInt int getSuggestionsDropdownBackgroundColor() {$/,/^    }$/c\
    // Alice patch start 0037\
    public @ColorInt int getSuggestionsDropdownBackgroundColor() {\
        if ((mContext.getResources().getConfiguration().uiMode\
                        \& Configuration.UI_MODE_NIGHT_MASK)\
                != Configuration.UI_MODE_NIGHT_YES) {\
            return SemanticColorUtils.getColorSurfaceContainerHighest(mContext);\
        }\
        return mCache.getColor(\
                isIncognito()\
                        ? R.color.omnibox_dropdown_bg_incognito\
                        : R.color.omnibox_suggestion_dropdown_bg);\
    }\
    // Alice patch end 0037' "$path20"
sed -i '/^    public @ColorInt int getScrolledOmniboxBackgroundColor() {$/,/^    }$/c\
    // Alice patch start 0037\
    public @ColorInt int getScrolledOmniboxBackgroundColor() {\
        if ((mContext.getResources().getConfiguration().uiMode\
                        \& Configuration.UI_MODE_NIGHT_MASK)\
                != Configuration.UI_MODE_NIGHT_YES) {\
            return SemanticColorUtils.getColorSurfaceContainerHighest(mContext);\
        }\
        return mCache.getColor(\
                isIncognito()\
                        ? R.color.omnibox_scrolled_bg_incognito\
                        : R.color.toolbar_text_box_bg_color);\
    }\
    // Alice patch end 0037' "$path20"

# 30) 普通网页下拉刷新图标使用固定次文本色，隐身模式保持原配色。
sed -i '/^        final @ColorInt int iconColor =$/,/^        mSwipeRefreshLayout\.setColorSchemeColors(iconColor);$/c\
        // Alice patch start 0037\
        final @ColorInt int iconColor =\
                incognitoBranded\
                        ? context.getColor(R.color.default_icon_color_blue_light)\
                        : context.getColor(\
                                org.chromium.components.browser_ui.styles.R.color\
                                        .alice_fixed_browser_text_secondary);\
        mSwipeRefreshLayout.setColorSchemeColors(iconColor);\
        // Alice patch end 0037' "$path30"

# 31) 翻译消息右侧加载圆圈的指定颜色使用固定 high 表层色。
sed -i '/^            <com\.google\.android\.material\.progressindicator\.CircularProgressIndicator$/,/^                app:trackThickness="@dimen\/message_progress_indicator_thickness" \/>$/c\
            <!-- Alice patch start 0037 -->\
            <com.google.android.material.progressindicator.CircularProgressIndicator\
                android:id="@+id/message_primary_progress_indicator"\
                android:layout_width="@dimen/message_progress_indicator_size"\
                android:layout_height="wrap_content"\
                android:layout_gravity="center"\
                android:indeterminate="true"\
                android:visibility="gone"\
                app:indicatorSize="@dimen/message_progress_indicator_size"\
                app:trackThickness="@dimen/message_progress_indicator_thickness"\
                app:indicatorColor="@color/alice_fixed_browser_surface_high" />\
            <!-- Alice patch end 0037 -->' "$path31"

# 32) 普通网页加载进度条统一使用固定背景与前景颜色。
sed -i '/^        mThemeColor = color;$/a\
        // Alice patch start 0037\
        if (!isIncognito) {\
            setForegroundColor(\
                    getContext()\
                            .getColor(\
                                    org.chromium.components.browser_ui.styles.R.color\
                                            .alice_fixed_browser_surface_bright));\
            setBackgroundColor(\
                    getContext()\
                            .getColor(\
                                    org.chromium.components.browser_ui.styles.R.color\
                                            .alice_fixed_browser_surface_high));\
            if (ChromeFeatureList.sAndroidProgressBarVisualUpdate.isEnabled()) {\
                setProgressGapBackgroundColor(color);\
            }\
            return;\
        }\
        // Alice patch end 0037' "$path32"

# 33) 浅色默认网格卡片使用 high；横向样式继续使用 bright。
sed -i '/^        final @ColorInt int backgroundColor =$/,/^                        cardView\.getContext(), isIncognito, isSelected, colorId);$/c\
        // Alice patch start 0037\
        @ColorInt int backgroundColor =\
                TabCardThemeUtil.getCardViewBackgroundColor(\
                        cardView.getContext(), isIncognito, isSelected, colorId);\
        if (!isIncognito\
                && !org.chromium.ui.util.ColorUtils.inNightMode(cardView.getContext())\
                && AliceTabStackHelper.getEffectiveStyle()\
                        != AliceTabStackHelper.STYLE_HORIZONTAL\
                && (isSelected || colorId == null)) {\
            backgroundColor =\
                    cardView.getContext()\
                            .getColor(\
                                    org.chromium.components.browser_ui.styles.R.color\
                                            .alice_fixed_browser_surface_high);\
        }\
        // Alice patch end 0037' "$path33"

# 34) 下载位置弹窗使用公共复选框图形，保留原有文字样式和间距。
sed -i '/^        <CheckBox$/,/^            style="@style\/DefaultCheckboxStyle"\/>$/c\
        <!-- Alice patch start 0037 -->\
        <com.google.android.material.checkbox.MaterialCheckBox\
            android:id="@+id/show_again_checkbox"\
            android:layout_width="match_parent"\
            android:layout_height="wrap_content"\
            android:layout_marginTop="@dimen/download_dialog_checkbox_margin_top"\
            android:layout_marginStart="@dimen/download_dialog_checkbox_margin_start"\
            android:text="@string/download_location_dialog_checkbox"\
            style="@style/DefaultCheckboxStyle"/>\
        <!-- Alice patch end 0037 -->' "$path34"

# 35) 关闭窗口弹窗显式使用公共样式，避免独立 Dialog 主题替换复选框图形。
sed -i '/^        <CheckBox$/,/^            android:textAppearance="@style\/TextAppearance\.TextLarge\.Secondary" \/>$/c\
        <!-- Alice patch start 0037 -->\
        <com.google.android.material.checkbox.MaterialCheckBox\
            android:id="@+id/no_more_check"\
            style="@style/Widget.BrowserUI.CheckBox"\
            android:layout_width="wrap_content"\
            android:layout_height="wrap_content"\
            android:layout_marginStart="@dimen/dialog_padding_sides"\
            android:layout_marginBottom="12dp"\
            android:contentDescription="@string/dont_ask_again"\
            android:text="@string/dont_ask_again"\
            android:textAppearance="@style/TextAppearance.TextLarge.Secondary" />\
        <!-- Alice patch end 0037 -->' "$path35"
