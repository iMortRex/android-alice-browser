#!/bin/bash
# 标签切换器横向牌堆：普通和无痕单标签卡片跟随网页主题色，并同步无预览占位矩形的配色与圆角。
# 依赖 0036-tab-switcher-horizontal.sh。

set -e

path1="alice/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/tasks/tab_management/AliceTabStackHelper.java"
path2="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabGridViewBinder.java"
path3="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabThumbnailView.java"
path4="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabProperties.java"
path5="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListMediator.java"
path6="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListLayoutDelegate.java"

# 检测是否已应用
if grep -q 'Alice patch start 0111' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# ---------- 1) AliceTabStackHelper：解析网页主题色与占位图配色 ----------
sed -i '/^import android\.app\.Activity;$/a\
// Alice patch start 0111\
import android.content.res.ColorStateList;\
// Alice patch end 0111
' "$path1"

sed -i '/^import androidx\.core\.view\.ViewCompat;$/i\
// Alice patch start 0111\
import androidx.annotation.ColorInt;\
// Alice patch end 0111
' "$path1"

sed -i '/^import org\.chromium\.chrome\.tab_ui\.R;$/i\
// Alice patch start 0111\
import org.chromium.chrome.browser.tab.TabState;\
// Alice patch end 0111
' "$path1"

sed -i '/^import org\.chromium\.ui\.modelutil\.PropertyModel;$/i\
// Alice patch start 0111\
import org.chromium.content_public.browser.WebContents;\
// Alice patch end 0111
' "$path1"

sed -i '/^    private static final float COMPACT_CARD_HEIGHT_FRACTION = 0.80f;$/a\
\
    // Alice patch start 0111\
    /** 与 0092 的深色模式网页主题色亮度上限保持一致。 */\
    private static final float MAX_NIGHT_WEB_THEME_LIGHTNESS = 0.30f;\
\
    /** 深色主题的占位矩形向白色混合，形成低对比度的主题色变体。 */\
    private static final float PLACEHOLDER_DARK_THEME_BLEND_RATIO = 0.08f;\
\
    /** 浅色主题的占位矩形向黑色混合，避免接近纯白时矩形不可见。 */\
    private static final float PLACEHOLDER_LIGHT_THEME_BLEND_RATIO = 0.03f;\
    // Alice patch end 0111
' "$path1"

sed -i '/^    \/\*\* @return Hub 预览动画时长；默认样式保持上游时长。 \*\/$/i\
    // Alice patch start 0111\
    /**\
     * @return 横向单标签卡片背景色：网页主题色通过当前深浅色模式判断时优先使用，\
     *         否则沿用默认背景色。\
     */\
    public static @ColorInt int resolveHorizontalCardBackgroundColor(\
            android.content.Context context,\
            boolean isTabGroup,\
            @ColorInt int webThemeColor,\
            @ColorInt int defaultColor) {\
        if (!shouldUseHorizontalWebThemeColor(context, isTabGroup, webThemeColor)) {\
            return defaultColor;\
        }\
        return org.chromium.ui.util.ColorUtils.getOpaqueColor(webThemeColor);\
    }\
\
    /**\
     * @return 横向单标签卡片文字颜色：使用网页主题色时按背景明暗选择对比色。\
     */\
    public static @ColorInt int resolveHorizontalCardForegroundColor(\
            android.content.Context context,\
            boolean isTabGroup,\
            @ColorInt int webThemeColor,\
            @ColorInt int defaultColor) {\
        if (!shouldUseHorizontalWebThemeColor(context, isTabGroup, webThemeColor)) {\
            return defaultColor;\
        }\
        return getHorizontalThemeForegroundColor(webThemeColor);\
    }\
\
    /**\
     * @return 横向单标签卡片图标颜色：使用网页主题色时按背景明暗选择对比色。\
     */\
    public static ColorStateList resolveHorizontalCardForegroundTintList(\
            android.content.Context context,\
            boolean isTabGroup,\
            @ColorInt int webThemeColor,\
            ColorStateList defaultTintList) {\
        if (!shouldUseHorizontalWebThemeColor(context, isTabGroup, webThemeColor)) {\
            return defaultTintList;\
        }\
        return ColorStateList.valueOf(getHorizontalThemeForegroundColor(webThemeColor));\
    }\
\
    public static boolean shouldUseHorizontalWebThemeColor(\
            android.content.Context context,\
            boolean isTabGroup,\
            @ColorInt int webThemeColor) {\
        if (isTabGroup\
                || getEffectiveStyle() != STYLE_HORIZONTAL\
                || webThemeColor == android.graphics.Color.TRANSPARENT) {\
            return false;\
        }\
        if (org.chromium.ui.util.ColorUtils.inNightMode(context)) {\
            return org.chromium.ui.util.ColorUtils.getLightnessForColor(webThemeColor)\
                    <= MAX_NIGHT_WEB_THEME_LIGHTNESS;\
        }\
        return !org.chromium.ui.util.ColorUtils.isThemeColorTooBright(webThemeColor);\
    }\
\
    private static @ColorInt int getHorizontalThemeForegroundColor(@ColorInt int webThemeColor) {\
        return org.chromium.ui.util.ColorUtils.shouldUseLightForegroundOnBackground(webThemeColor)\
                ? android.graphics.Color.WHITE\
                : android.graphics.Color.BLACK;\
    }\
\
    /**\
     * @return 横向单标签缩略图占位矩形颜色：保留网页主题色倾向，仅做低对比度微调。\
     */\
    public static @ColorInt int resolveHorizontalPlaceholderForegroundColor(\
            android.content.Context context,\
            boolean isTabGroup,\
            @ColorInt int webThemeColor,\
            @ColorInt int defaultColor) {\
        if (!shouldUseHorizontalWebThemeColor(context, isTabGroup, webThemeColor)) {\
            return defaultColor;\
        }\
        final boolean useLightForeground =\
                org.chromium.ui.util.ColorUtils.shouldUseLightForegroundOnBackground(\
                        webThemeColor);\
        return androidx.core.graphics.ColorUtils.blendARGB(\
                org.chromium.ui.util.ColorUtils.getOpaqueColor(webThemeColor),\
                getHorizontalThemeForegroundColor(webThemeColor),\
                useLightForeground\
                        ? PLACEHOLDER_DARK_THEME_BLEND_RATIO\
                        : PLACEHOLDER_LIGHT_THEME_BLEND_RATIO);\
    }\
\
    /** @return 网页主题色；后台标签优先直接读取 WebContents，避免 Tab 缓存尚未同步。 */\
    public static @ColorInt int getTabThemeColor(@Nullable Tab tab) {\
        if (tab == null || !tab.isThemingAllowed() || tab.isNativePage()) {\
            return TabState.UNSPECIFIED_THEME_COLOR;\
        }\
        @Nullable WebContents webContents = tab.getWebContents();\
        final @ColorInt int webThemeColor =\
                webContents != null\
                        ? webContents.getThemeColor()\
                        : TabState.UNSPECIFIED_THEME_COLOR;\
        final @ColorInt int themeColor =\
                webThemeColor != TabState.UNSPECIFIED_THEME_COLOR\
                        ? webThemeColor\
                        : tab.getThemeColor();\
        return themeColor == TabState.UNSPECIFIED_THEME_COLOR\
                ? TabState.UNSPECIFIED_THEME_COLOR\
                : themeColor;\
    }\
    // Alice patch end 0111\
\
' "$path1"

# ---------- 2) TabGridViewBinder：卡片背景、前景和占位矩形随网页主题色更新 ----------
# 横向无痕卡片不使用激活色；多选标记和缩略图加载仍使用真实选中状态。
sed -i '/^                    model\.get(TabProperties\.IS_SELECTED),$/c\
                    // Alice patch start 0111\
                    useSelectedCardColors(model),\
                    // Alice patch end 0111
' "$path2"

sed -i '/^            boolean isSelected = model\.get(TabProperties\.IS_SELECTED);$/c\
            // Alice patch start 0111\
            boolean isSelected = useSelectedCardColors(model);\
            // Alice patch end 0111
' "$path2"

sed -i '/^        thumbnail\.updateThumbnailPlaceholder($/,/^                model\.get(TabProperties\.TAB_GROUP_CARD_COLOR));$/ s#^                isSelected,$#                // Alice patch start 0111\
                useSelectedCardColors(model),\
                // Alice patch end 0111#' "$path2"

sed -i '/^    private static void updateColor($/,/^            @Nullable @TabGroupColorId Integer colorId) {$/c\
    // Alice patch start 0111\
    private static void updateColor(\
            ViewLookupCachingFrameLayout rootView,\
            boolean isIncognito,\
            boolean isSelected,\
            @Nullable @TabGroupColorId Integer colorId,\
            @ColorInt int themeColor) {\
    // Alice patch end 0111
' "$path2"

sed -i '/^                    model\.get(TabProperties\.TAB_GROUP_CARD_COLOR));$/c\
                    // Alice patch start 0111\
                    model.get(TabProperties.TAB_GROUP_CARD_COLOR),\
                    model.get(TabProperties.THEME_COLOR)\
                    // Alice patch end 0111\
            );
' "$path2"

sed -i 's#^        } else if (TabProperties\.IS_SELECTED == propertyKey) {$#        } else if (TabProperties.IS_SELECTED == propertyKey\
                // Alice patch start 0111\
                || TabProperties.THEME_COLOR == propertyKey\
                // Alice patch end 0111\
        ) {#' "$path2"

sed -i '/^                        cardView\.getContext(), isIncognito, backgroundColor));$/c\
                        cardView.getContext(),\
                        isIncognito,\
                        // Alice patch start 0111\
                        AliceTabStackHelper.resolveHorizontalCardBackgroundColor(\
                                cardView.getContext(),\
                                colorId != null, themeColor, backgroundColor)\
                        // Alice patch end 0111\
                ));
' "$path2"

sed -i '/^        titleView\.setTextColor($/,/^                        titleView\.getContext(), isIncognito, isSelected, colorId));$/c\
        // Alice patch start 0111\
        @ColorInt int aliceTitleColor =\
                AliceTabStackHelper.resolveHorizontalCardForegroundColor(\
                        titleView.getContext(),\
                        colorId != null,\
                        themeColor,\
                        TabCardThemeUtil.getTitleTextColor(\
                                titleView.getContext(), isIncognito, isSelected, colorId));\
        titleView.setTextColor(aliceTitleColor);\
        // Alice patch end 0111
' "$path2"

sed -i '/^        alertIndicator\.setImageTintList($/,/^                        alertIndicator\.getContext(), isIncognito, isSelected));$/c\
        // Alice patch start 0111\
        alertIndicator.setImageTintList(\
                AliceTabStackHelper.resolveHorizontalCardForegroundTintList(\
                        alertIndicator.getContext(),\
                        colorId != null,\
                        themeColor,\
                        TabCardThemeUtil.getAlertIndicatorColorStateList(\
                                alertIndicator.getContext(), isIncognito, isSelected)));\
        // Alice patch end 0111
' "$path2"

sed -i '/^    private static void updateThumbnail($/i\
    // Alice patch start 0111\
    private static boolean useSelectedCardColors(PropertyModel model) {\
        if (model.get(TabProperties.IS_INCOGNITO)\
                \&\& model.get(TabProperties.TAB_ACTION_STATE) == TabActionState.CLOSABLE\
                \&\& AliceTabStackHelper.getEffectiveStyle() == AliceTabStackHelper.STYLE_HORIZONTAL) {\
            return false;\
        }\
        return model.get(TabProperties.IS_SELECTED);\
    }\
\
    /**\
     * 横向单标签同步缩略图占位背景、随网页主题色变化的矩形配色和圆角样式；\
     * 没有可用网页主题色时清理覆盖值。\
     */\
    private static void updateAliceThemePlaceholder(\
            TabThumbnailView thumbnail,\
            boolean isTabGroup,\
            @ColorInt int themeColor) {\
        final Context context = thumbnail.getContext();\
        final boolean useThemedPlaceholder =\
                AliceTabStackHelper.getEffectiveStyle()\
                        == AliceTabStackHelper.STYLE_HORIZONTAL;\
        if (!AliceTabStackHelper.shouldUseHorizontalWebThemeColor(\
                context, isTabGroup, themeColor)) {\
            thumbnail.setAliceThemePlaceholderColors(\
                    null, null, useThemedPlaceholder);\
            return;\
        }\
        thumbnail.setAliceThemePlaceholderColors(\
                AliceTabStackHelper.resolveHorizontalCardBackgroundColor(\
                        context,\
                        isTabGroup,\
                        themeColor,\
                        android.graphics.Color.TRANSPARENT),\
                AliceTabStackHelper.resolveHorizontalPlaceholderForegroundColor(\
                        context,\
                        isTabGroup,\
                        themeColor,\
                        android.graphics.Color.TRANSPARENT),\
                useThemedPlaceholder);\
    }\
    // Alice patch end 0111\
\
' "$path2"

sed -i '/^        thumbnail\.updateThumbnailPlaceholder($/i\
        // Alice patch start 0111\
        updateAliceThemePlaceholder(\
                thumbnail,\
                model.get(TabProperties.TAB_GROUP_CARD_COLOR) != null,\
                model.get(TabProperties.THEME_COLOR));\
        // Alice patch end 0111\
' "$path2"

sed -i '/^        thumbnail\.updateThumbnailPlaceholder(isIncognito, isSelected, colorId);$/c\
        // Alice patch start 0111\
        updateAliceThemePlaceholder(thumbnail, colorId != null, themeColor);\
        thumbnail.updateThumbnailPlaceholder(isIncognito, isSelected, colorId);\
        // Alice patch end 0111
' "$path2"

sed -i 's#^                || TabProperties\.TAB_GROUP_CARD_COLOR == propertyKey) {$#                || TabProperties.TAB_GROUP_CARD_COLOR == propertyKey\
                // Alice patch start 0111\
                || TabProperties.THEME_COLOR == propertyKey\
                // Alice patch end 0111\
        ) {#' "$path2"

sed -i '/^                    \.setTabActionButtonTint($/,/^                                    model\.get(TabProperties\.TAB_GROUP_CARD_COLOR)));$/c\
            // Alice patch start 0111\
                    .setTabActionButtonTint(\
                            AliceTabStackHelper.resolveHorizontalCardForegroundTintList(\
                                    view.getContext(),\
                                    model.get(TabProperties.TAB_GROUP_CARD_COLOR) != null,\
                                    model.get(TabProperties.THEME_COLOR),\
                                    TabCardThemeUtil.getActionButtonTintList(\
                                            view.getContext(),\
                                            isIncognito,\
                                            isSelected,\
                                            model.get(TabProperties.TAB_GROUP_CARD_COLOR))));\
            // Alice patch end 0111
' "$path2"

# ---------- 3) TabThumbnailView：占位背景、主题色矩形和圆角样式 ----------
sed -i '/^    private static final float HEIGHT_PERCENTAGE = 0.45f;$/a\
    // Alice patch start 0111\
    private static final float ALICE_PLACEHOLDER_CORNER_RADIUS_DP = 8f;\
    // Alice patch end 0111
' "$path3"

sed -i '/^    private final Paint mPaint;$/a\
    // Alice patch start 0111\
    private @Nullable Integer mAliceThemePlaceholderBackgroundColor;\
    private @Nullable Integer mAliceThemePlaceholderForegroundColor;\
    private boolean mAliceUseThemedPlaceholder;\
    private final Paint mAlicePlaceholderPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
    // Alice patch end 0111
' "$path3"

sed -i '/^    public void updateThumbnailPlaceholder($/i\
    // Alice patch start 0111\
    public void setAliceThemePlaceholderColors(\
            @Nullable Integer backgroundColor,\
            @Nullable Integer foregroundColor,\
            boolean useThemedPlaceholder) {\
        mAliceThemePlaceholderBackgroundColor = backgroundColor;\
        mAliceThemePlaceholderForegroundColor = foregroundColor;\
        mAliceUseThemedPlaceholder = useThemedPlaceholder;\
        invalidate();\
    }\
    // Alice patch end 0111\
\
' "$path3"

sed -i '/^        canvas\.save();$/,/^        canvas\.restore();$/c\
        // Alice patch start 0111\
        canvas.save();\
        canvas.clipPath(mPath);\
        if (mAliceUseThemedPlaceholder\
                \&\& mIconDrawable != null\
                \&\& getDrawable() == mIconDrawable) {\
            drawAliceThemePlaceholder(canvas);\
        } else {\
            super.onDraw(canvas);\
        }\
        canvas.restore();\
        // Alice patch end 0111
' "$path3"

sed -i '/^        mBackgroundDrawable\.setColor($/,/^                        getContext(), isIncognito, isSelected \&\& !isThumbnailLoading(), colorId));$/c\
        // Alice patch start 0111\
        int placeholderColor =\
                TabCardThemeUtil.getMiniThumbnailPlaceholderColor(\
                        getContext(), isIncognito, isSelected \&\& !isThumbnailLoading(), colorId);\
        mBackgroundDrawable.setColor(\
                mAliceThemePlaceholderBackgroundColor != null\
                        ? mAliceThemePlaceholderBackgroundColor\
                        : placeholderColor);\
        // Alice patch end 0111
' "$path3"

sed -i 's|^        mIconColor = newColor;$|        // Alice patch start 0111\n        mIconColor =\n                mAliceThemePlaceholderForegroundColor != null\n                        ? mAliceThemePlaceholderForegroundColor\n                        : newColor;\n        // Alice patch end 0111|' "$path3"

sed -i '/^    private boolean isThumbnailLoading() {$/i\
    // Alice patch start 0111\
    private void drawAliceThemePlaceholder(Canvas canvas) {\
        final float width = mRectF.width();\
        final float height = mRectF.height();\
        final float contentWidth = WIDTH_PERCENTAGE * width;\
        final float contentHeight = HEIGHT_PERCENTAGE * height;\
        final float left = (width - contentWidth) / 2f;\
        assumeNonNull(sVerticalOffsetPx);\
        final float top = (height - contentHeight) / 2f - sVerticalOffsetPx;\
        final float barHeight = contentHeight * 0.25f;\
        final float gap = contentHeight * 0.125f;\
        final float cornerRadius =\
                Math.min(\
                        ALICE_PLACEHOLDER_CORNER_RADIUS_DP\
                                * getResources().getDisplayMetrics().density,\
                        barHeight / 2f);\
        mAlicePlaceholderPaint.setColor(mIconColor);\
        canvas.drawRoundRect(\
                left,\
                top,\
                left + contentWidth,\
                top + barHeight,\
                cornerRadius,\
                cornerRadius,\
                mAlicePlaceholderPaint);\
        final float secondTop = top + barHeight + gap;\
        canvas.drawRoundRect(\
                left,\
                secondTop,\
                left + contentWidth,\
                secondTop + barHeight,\
                cornerRadius,\
                cornerRadius,\
                mAlicePlaceholderPaint);\
        final float thirdTop = secondTop + barHeight + gap;\
        final float shortBarWidth = contentWidth * 78f / 126f;\
        final float shortBarLeft =\
                ViewCompat.getLayoutDirection(this) == ViewCompat.LAYOUT_DIRECTION_RTL\
                        ? left + contentWidth - shortBarWidth\
                        : left;\
        canvas.drawRoundRect(\
                shortBarLeft,\
                thirdTop,\
                shortBarLeft + shortBarWidth,\
                thirdTop + barHeight,\
                cornerRadius,\
                cornerRadius,\
                mAlicePlaceholderPaint);\
    }\
    // Alice patch end 0111
' "$path3"

# ---------- 4) TabProperties：保存标签页网页主题色 ----------
sed -i '/^    public static final WritableObjectPropertyKey<String> TITLE = new WritableObjectPropertyKey<>();$/a\
    // Alice patch start 0111\
    /** Web page theme color; transparent when the page has no theme color. */\
    public static final WritableIntPropertyKey THEME_COLOR = new WritableIntPropertyKey();\
    // Alice patch end 0111\
' "$path4"

sed -i '/^    private static final PropertyKey\[\] COMMON_KEYS_TAB_AND_GROUP_GRID =$/,/^            };$/ s#^                TITLE,$#                TITLE,\
                // Alice patch start 0111\
                THEME_COLOR,\
                // Alice patch end 0111#' "$path4"

# ---------- 5) TabListMediator：创建和刷新卡片时同步网页主题色 ----------
sed -i '/^        mObserverManager\.addTabObserver(tab);$/a\
        // Alice patch start 0111\
        if (!mInBatchReset) {\
            @Nullable PropertyModel model = getModelFromTabId(tab.getId());\
            if (model != null) {\
                model.set(\
                        TabProperties.THEME_COLOR,\
                        AliceTabStackHelper.getTabThemeColor(tab));\
            }\
        }\
        // Alice patch end 0111\
' "$path5"

sed -i '/^                        \.with(TabProperties\.IS_INCOGNITO, tab\.isIncognito())$/a\
                        // Alice patch start 0111\
                        .with(\
                                TabProperties.THEME_COLOR,\
                                AliceTabStackHelper.getTabThemeColor(tab))\
                        // Alice patch end 0111\
' "$path5"

sed -i '/^        model\.set(TabProperties\.IS_PINNED, tab\.getIsPinned());$/a\
        // Alice patch start 0111\
        model.set(\
                TabProperties.THEME_COLOR,\
                AliceTabStackHelper.getTabThemeColor(tab));\
        // Alice patch end 0111\
' "$path5"

# ---------- 6) TabListLayoutDelegate：网页主题色变化时通知卡片模型 ----------
sed -i '/^    public void onDidStartNavigationInPrimaryMainFrame(/,/^    }$/ s|^    }$|    }\
\
    // Alice patch start 0111\
    @Override\
    public void onDidChangeThemeColor(Tab tab, int color) {\
        if (!mMediator.isTrackingTabs()) return;\
        @Nullable PropertyModel model = getModelFromTabId(tab.getId());\
        if (model == null) return;\
        model.set(\
                TabProperties.THEME_COLOR,\
                AliceTabStackHelper.getTabThemeColor(tab));\
    }\
    // Alice patch end 0111|' "$path6"
