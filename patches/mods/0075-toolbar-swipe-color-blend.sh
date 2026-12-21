#!/bin/bash
# 工具栏横滑颜色混合：按滑动进度混合相邻标签页的主题色，避免逐帧重复刷新。

set -e

path1="chrome/android/java/src/org/chromium/chrome/browser/compositor/layouts/ToolbarSwipeLayout.java"
path2="chrome/android/java/src/org/chromium/chrome/browser/compositor/layouts/LayoutManagerImpl.java"
path3="chrome/browser/ui/android/theme/java/src/org/chromium/chrome/browser/theme/ToolbarThemeColorProvider.java"
path4="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/ToolbarPositionController.java"
path5="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/ToolbarPhone.java"
path6="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/ToolbarControlContainer.java"
path7="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/ToolbarLayout.java"
path8="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/ControlContainer.java"
path9="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/TopToolbarCoordinator.java"
path10="chrome/android/java/src/org/chromium/chrome/browser/ui/system/StatusBarColorController.java"
path11="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/ToggleTabStackButtonCoordinator.java"
path12="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/ToggleTabStackButton.java"
path13="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/menu_button/MenuButtonCoordinator.java"
path14="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/menu_button/MenuButton.java"

# 检测是否已应用
if grep -q 'Alice patch start 0075' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

sed -i 's|^            mAliceSearchStatusBarObserver;$|            // Alice patch start 0075\
            ignored -> onAliceThemeColorChanged();\
            // Alice patch end 0075|' "$path10"

sed -i '/^    private void startAliceHubStatusBarTransition(boolean showingHub) {$/i\
    // Alice patch start 0075\
    private void onAliceThemeColorChanged() {\
        if (mAliceThemeColorController.isTransientOverride()) {\
            cancelAliceHubStatusBarTransitionForSwipe();\
        }\
        updateStatusBarColor();\
    }\
\
    private void cancelAliceHubStatusBarTransitionForSwipe() {\
        if (!mAliceHubStatusBarTransitionActive \&\& !mAliceHubShowing) return;\
        int aliceToken = mAliceHubStatusBarToken;\
        mAliceHubStatusBarToken = 0;\
        mAliceHubStatusBarTransitionActive = false;\
        mAliceHubShowing = false;\
        mAliceHubAwaitingOverviewClear = false;\
        if (aliceToken != 0) {\
            mAliceHubColorController.clearOverride(aliceToken);\
        }\
    }\
    // Alice patch end 0075\
\
' "$path10"

sed -i '/^    public void updateStatusBarColor() {$/a\
        // Alice patch start 0075\
        if (mAliceThemeColorController.isTransientOverride()\
                \&\& !mIsOmniboxFocused) {\
            setStatusBarColor(\
                    mEdgeToEdgeSystemBarColorHelper,\
                    mActivity,\
                    mAliceThemeColorController.getCurrentColor(),\
                    /* forceLightIconColor= */ false,\
                    Color.TRANSPARENT);\
            return;\
        }\
        // Alice patch end 0075' "$path10"

# 手势期间显式锁定横滑颜色，避免普通主题色更新覆盖混合色。
sed -i '/^    protected ColorDrawable mToolbarBackground;$/a\
    // Alice patch start 0075\
    private boolean mAliceApplyingSwipeColor;\
    private boolean mAliceSwipeColorLocked;\
    // Alice patch end 0075' "$path5"

sed -i '/^    private void updateToolbarBackground(@ColorInt int color) {$/a\
        // Alice patch start 0075\
        if (mAliceSwipeColorLocked \&\& !mAliceApplyingSwipeColor) {\
            return;\
        }\
        // Alice patch end 0075' "$path5"

sed -i '/^    private void updateModernLocationBarColor(@ColorInt int color) {$/a\
        // Alice patch start 0075\
        if (mAliceSwipeColorLocked \&\& !mAliceApplyingSwipeColor) {\
            return;\
        }\
        // Alice patch end 0075' "$path5"

sed -i '/^        setToolbarHairlineColor(color);$/,/^        notifyToolbarColorChanged(color);$/c\
        // Alice patch start 0075\
        setToolbarHairlineColor(color);\
        invalidate();\
        if (!mAliceApplyingSwipeColor) {\
            notifyToolbarColorChanged(color);\
        }\
        // Alice patch end 0075' "$path5"

sed -i '/^        public Animator createAnimator($/,/^            List<Animator> animatorList = new ArrayList<>();$/ s|^            List<Animator> animatorList = new ArrayList<>();$|            // Alice patch start 0075\
            if (mAliceSwipeColorLocked) return null;\
            // Alice patch end 0075\
            List<Animator> animatorList = new ArrayList<>();|' "$path5"

sed -i '/^    public void setToolbarColorsForSwipe($/,/^    }$/ s|^        updateToolbarBackground(toolbarColor);$|        // Alice patch start 0075\
        mAliceApplyingSwipeColor = true;\
        updateToolbarBackground(toolbarColor);\
        mAliceApplyingSwipeColor = false;\
        // Alice patch end 0075|' "$path5"

sed -i '/^        updateModernLocationBarColor(locationBarColor);$/c\
        // Alice patch start 0075\
        mAliceApplyingSwipeColor = true;\
        updateModernLocationBarColor(locationBarColor);\
        mAliceApplyingSwipeColor = false;\
        // Alice patch end 0075' "$path5"

sed -i '/^    private void updateToolbarBackground(@ColorInt int color) {$/i\
    // Alice patch start 0075\
    @Override\
    public void setAliceSwipeColorLocked(boolean locked) {\
        mAliceSwipeColorLocked = locked;\
        var tabSwitcherButtonCoordinator = getTabSwitcherButtonCoordinator();\
        if (tabSwitcherButtonCoordinator != null) {\
            tabSwitcherButtonCoordinator.setAliceSwipeColorLocked(locked);\
        }\
        getMenuButtonCoordinator().setAliceSwipeColorLocked(locked);\
        if (!locked) {\
            setToolbarHairlineColor(mToolbarBackground.getColor());\
            invalidate();\
            notifyToolbarColorChanged(mToolbarBackground.getColor());\
        }\
    }\
\
    @Override\
    public void setToolbarButtonColorForSwipe(@ColorInt int buttonColor) {\
        ColorStateList tint = ColorStateList.valueOf(buttonColor);\
        var tabSwitcherButtonCoordinator = getTabSwitcherButtonCoordinator();\
        if (tabSwitcherButtonCoordinator != null) {\
            tabSwitcherButtonCoordinator.setAliceSwipeTint(tint);\
        }\
        getMenuButtonCoordinator().setAliceSwipeTint(tint);\
    }\
\
    // Alice patch end 0075\
' "$path5"

# 容器背景也有独立的普通颜色更新路径，需要与 ToolbarPhone 同步锁住。
sed -i '/^import android\.os\.Looper;$/a\
// Alice patch start 0075\
import android.text.SpannableString;\
import android.text.Spanned;\
import android.text.style.ForegroundColorSpan;\
// Alice patch end 0075' "$path6"

sed -i '/^import android\.util\.AttributeSet;$/a\
// Alice patch start 0075\
import android.util.TypedValue;\
// Alice patch end 0075' "$path6"

sed -i '/^import android\.widget\.FrameLayout;$/a\
// Alice patch start 0075\
import android.widget.TextView;\
// Alice patch end 0075' "$path6"

sed -i '/^import org\.chromium\.chrome\.browser\.layouts\.LayoutType;$/a\
// Alice patch start 0075\
import org.chromium.chrome.browser.omnibox.UrlBarData;\
import org.chromium.chrome.browser.omnibox.styles.OmniboxResourceProvider;\
import org.chromium.chrome.browser.search_engines.TemplateUrlServiceFactory;\
// Alice patch end 0075' "$path6"

sed -i '/^import org\.chromium\.components\.browser_ui\.widget\.gesture\.SwipeGestureListener\.SwipeHandler;$/a\
// Alice patch start 0075\
import org.chromium.components.url_formatter.UrlFormatter;\
// Alice patch end 0075' "$path6"

sed -i '/^    private boolean mIsCompositorInitialized;$/a\
    // Alice patch start 0075\
    private boolean mAliceSwipeColorLocked;\
    private int mAliceSwipeToolbarColor;\
    private boolean mAliceSwipeFadeRight;\
    private @Nullable TextView mAliceSwipeUrlBarView;\
    private @Nullable TextView mAliceSwipeTargetTextView;\
    private final int[] mAliceSwipeUrlBarLocation = new int[2];\
    private final int[] mAliceSwipeContainerLocation = new int[2];\
    private float mAliceSwipeContentProgress = -1f;\
    private final Runnable mAliceSwipeContentRestore = this::restoreAliceSwipeContent;\
    // Alice patch end 0075' "$path6"

sed -i '/^            View toolbar = toolbarStub.inflate();$/a\
            // Alice patch start 0075\
            prepareAliceSwipeContentOverlay();\
            // Alice patch end 0075' "$path6"

sed -i '/^        super.onLayout(changed, left, top, right, bottom);$/a\
        // Alice patch start 0075\
        layoutAliceSwipeContentOverlay();\
        // Alice patch end 0075' "$path6"

sed -i '/^    private void updateBackgroundColor() {$/a\
        // Alice patch start 0075\
        if (mAliceSwipeColorLocked) return;\
        // Alice patch end 0075' "$path6"

sed -i '/^    public void getProgressBarDrawingInfo(DrawingInfo drawingInfoOut) {$/i\
    // Alice patch start 0075\
    public void setToolbarSwipeColorLocked(boolean locked) {\
        mAliceSwipeColorLocked = locked;\
        if (!locked) {\
            getToolbarResourceAdapter().invalidate(/* dirtyRect= */ null);\
        }\
        if (locked \&\& mToolbar != null) {\
            mAliceSwipeToolbarColor = mToolbar.getPrimaryColor();\
        }\
        if (mToolbar instanceof TopToolbarCoordinator aliceToolbar) {\
            aliceToolbar.setAliceSwipeColorLocked(locked);\
        }\
    }\
\
    @Override\
    public boolean isToolbarSwipeColorLocked() {\
        return mAliceSwipeColorLocked;\
    }\
\
    @Override\
    public void setToolbarButtonColorForSwipe(@ColorInt int buttonColor) {\
        if (mToolbar instanceof TopToolbarCoordinator aliceToolbar) {\
            aliceToolbar.setToolbarButtonColorForSwipe(buttonColor);\
        }\
    }\
\
    // Alice patch end 0075\
\
    @Override\
' "$path6"

sed -i '/^    public void setToolbarColorsForSwipe($/,/^    }$/ s|^        setBackgroundColor(toolbarColor);$|        // Alice patch start 0075\
        mAliceSwipeToolbarColor = toolbarColor;\
        Drawable aliceToolbarBackground = getBackground();\
        if (aliceToolbarBackground instanceof ColorDrawable colorDrawable) {\
            colorDrawable.setColor(toolbarColor);\
        } else {\
            setBackgroundColor(toolbarColor);\
        }\
        // Alice patch end 0075|' "$path6"

sed -i 's|^        getToolbarResourceAdapter().invalidate(/\* dirtyRect= \*/ null);$|        // Alice patch start 0075\
        if (!mAliceSwipeColorLocked) {\
            getToolbarResourceAdapter().invalidate(/* dirtyRect= */ null);\
        }\
        // Alice patch end 0075|' "$path6"

sed -i '/^    public int getToolbarBackgroundColor() {$/a\
        // Alice patch start 0075\
        if (mAliceSwipeColorLocked) return mAliceSwipeToolbarColor;\
        // Alice patch end 0075' "$path6"

sed -i '/^    public int getToolbarBackgroundColor() {$/i\
    // Alice patch start 0075\
    public void setToolbarSwipeContentFade(boolean fadeRight) {\
        mAliceSwipeFadeRight = fadeRight;\
        if (!fadeRight) {\
            removeCallbacks(mAliceSwipeContentRestore);\
            restoreAliceSwipeContent();\
            return;\
        }\
        prepareAliceSwipeContentOverlay();\
        if (mAliceSwipeTargetTextView != null) {\
            mAliceSwipeTargetTextView.setHorizontalFadingEdgeEnabled(fadeRight);\
            mAliceSwipeTargetTextView.invalidate();\
        }\
    }\
\
    @Override\
    public void startToolbarSwipeContentCrossfade(\
            @Nullable Tab targetTab, @ColorInt int toolbarColor) {\
        removeCallbacks(mAliceSwipeContentRestore);\
        prepareAliceSwipeContentOverlay();\
        TextView urlBarView = mAliceSwipeUrlBarView;\
        TextView targetTextView = mAliceSwipeTargetTextView;\
        if (urlBarView == null\
                || targetTextView == null\
                || !urlBarView.isAttachedToWindow()\
                || urlBarView.getWidth() <= 0\
                || urlBarView.getHeight() <= 0) {\
            return;\
        }\
\
        CharSequence targetText = "";\
        int primaryTextColor = urlBarView.getCurrentTextColor();\
        if (targetTab != null\
                \&\& !targetTab.isNativePage()\
                \&\& UrlBarData.shouldShowUrl(targetTab.getUrl(), targetTab.isIncognito())) {\
            int brandedColorScheme =\
                    OmniboxResourceProvider.getBrandedColorScheme(\
                            getContext(), targetTab.isIncognito(), toolbarColor);\
            primaryTextColor =\
                    OmniboxResourceProvider.getUrlBarPrimaryTextColor(\
                            getContext(), brandedColorScheme);\
            int secondaryTextColor =\
                    OmniboxResourceProvider.getUrlBarSecondaryTextColor(\
                            getContext(), brandedColorScheme);\
            targetText = createAliceSwipeTargetText(targetTab, secondaryTextColor);\
        }\
\
        updateAliceSwipeContentTextViewStyle(targetTextView, urlBarView);\
        targetTextView.setTextColor(primaryTextColor);\
        targetTextView.setText(targetText);\
        targetTextView.scrollTo(0, 0);\
        layoutAliceSwipeContentOverlay();\
        targetTextView.scrollTo(0, 0);\
        targetTextView.setVisibility(View.VISIBLE);\
        mAliceSwipeContentProgress = -1f;\
        setToolbarSwipeContentProgress(0f);\
    }\
\
    private CharSequence createAliceSwipeTargetText(\
            Tab targetTab, @ColorInt int secondaryTextColor) {\
        var targetUrl = targetTab.getUrl();\
        String searchText =\
                UrlBarData.getAliceSearchDisplayText(\
                        TemplateUrlServiceFactory.getForProfile(targetTab.getProfile()),\
                        targetUrl);\
        if (searchText != null) return searchText;\
\
        String displayUrl =\
                UrlFormatter.formatUrlForDisplayOmitScheme(targetUrl.getSpec());\
        CharSequence displayText =\
                UrlBarData.forUrlAndText(targetUrl, displayUrl).displayText;\
        SpannableString styledText = new SpannableString(displayText);\
        String host = targetUrl.getHost();\
        int hostStart = host.isEmpty() ? -1 : displayText.toString().indexOf(host);\
        int pathStart = hostStart >= 0 ? hostStart + host.length() : -1;\
        if (hostStart >= 0 \&\& pathStart < displayText.length()) {\
            styledText.setSpan(\
                    new ForegroundColorSpan(secondaryTextColor),\
                    pathStart,\
                    displayText.length(),\
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);\
        }\
        return styledText;\
    }\
\
    private void prepareAliceSwipeContentOverlay() {\
        if (mAliceSwipeTargetTextView != null) return;\
        TextView urlBarView = mToolbarContainer.findViewById(R.id.url_bar);\
        if (urlBarView == null) return;\
        mAliceSwipeUrlBarView = urlBarView;\
        mAliceSwipeTargetTextView = createAliceSwipeContentTextView(urlBarView);\
    }\
\
    private TextView createAliceSwipeContentTextView(TextView urlBarView) {\
        TextView textView =\
                new TextView(getContext()) {\
                    @Override\
                    protected float getRightFadingEdgeStrength() {\
                        return mAliceSwipeFadeRight ? 1f : 0f;\
                    }\
                };\
        textView.setSingleLine(true);\
        textView.setMaxLines(1);\
        textView.setHorizontallyScrolling(true);\
        textView.setHorizontalFadingEdgeEnabled(true);\
        textView.setEllipsize(null);\
        textView.setFadingEdgeLength(\
                Math.round(24 * getResources().getDisplayMetrics().density));\
        updateAliceSwipeContentTextViewStyle(textView, urlBarView);\
        textView.setBackground(null);\
        textView.setClickable(false);\
        textView.setFocusable(false);\
        textView.setOnTouchListener((view, event) -> true);\
        textView.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);\
        textView.setVisibility(View.GONE);\
        addView(textView, new FrameLayout.LayoutParams(0, 0));\
        return textView;\
    }\
\
    private void updateAliceSwipeContentTextViewStyle(\
            TextView textView, TextView urlBarView) {\
        textView.setTextSize(TypedValue.COMPLEX_UNIT_PX, urlBarView.getTextSize());\
        textView.setTextColor(urlBarView.getCurrentTextColor());\
        textView.setTextAlignment(urlBarView.getTextAlignment());\
        textView.setTextDirection(urlBarView.getTextDirection());\
        textView.setTextLocale(urlBarView.getTextLocale());\
        textView.setTypeface(urlBarView.getTypeface());\
        textView.setElegantTextHeight(urlBarView.isElegantTextHeight());\
        textView.setFontFeatureSettings(urlBarView.getFontFeatureSettings());\
        textView.setGravity(urlBarView.getGravity());\
        textView.setIncludeFontPadding(urlBarView.getIncludeFontPadding());\
        textView.setLetterSpacing(urlBarView.getLetterSpacing());\
        textView.setLineSpacing(\
                urlBarView.getLineSpacingExtra(), urlBarView.getLineSpacingMultiplier());\
        textView.setTextScaleX(urlBarView.getTextScaleX());\
        textView.getPaint().set(urlBarView.getPaint());\
        updateAliceSwipeContentTextViewPadding(textView, urlBarView);\
    }\
\
    private void updateAliceSwipeContentTextViewPadding(\
            TextView textView, TextView urlBarView) {\
        textView.setPaddingRelative(\
                urlBarView.getPaddingStart(),\
                urlBarView.getPaddingTop(),\
                urlBarView.getPaddingEnd(),\
                urlBarView.getPaddingBottom());\
    }\
\
    private void layoutAliceSwipeContentOverlay() {\
        TextView targetTextView = mAliceSwipeTargetTextView;\
        TextView urlBarView = mAliceSwipeUrlBarView;\
        if (targetTextView == null || urlBarView == null) return;\
        updateAliceSwipeContentTextViewPadding(targetTextView, urlBarView);\
        urlBarView.getLocationInWindow(mAliceSwipeUrlBarLocation);\
        getLocationInWindow(mAliceSwipeContainerLocation);\
        int left = mAliceSwipeUrlBarLocation[0] - mAliceSwipeContainerLocation[0];\
        int top = mAliceSwipeUrlBarLocation[1] - mAliceSwipeContainerLocation[1];\
        int width = urlBarView.getWidth();\
        int height = urlBarView.getHeight();\
        targetTextView.measure(\
                View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),\
                View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY));\
        targetTextView.layout(\
                left,\
                top,\
                left + width,\
                top + height);\
    }\
\
    @Override\
    public void setToolbarSwipeContentProgress(float progress) {\
        TextView urlBarView = mAliceSwipeUrlBarView;\
        TextView targetTextView = mAliceSwipeTargetTextView;\
        if (urlBarView == null\
                || targetTextView == null\
                || targetTextView.getVisibility() != View.VISIBLE) {\
            return;\
        }\
        float clampedProgress = Math.max(0f, Math.min(1f, progress));\
        if (clampedProgress == mAliceSwipeContentProgress) return;\
        mAliceSwipeContentProgress = clampedProgress;\
        urlBarView.setAlpha(1f - clampedProgress);\
        targetTextView.setAlpha(clampedProgress);\
    }\
\
    @Override\
    public void finishToolbarSwipeContentCrossfade() {\
        removeCallbacks(mAliceSwipeContentRestore);\
        postOnAnimation(mAliceSwipeContentRestore);\
    }\
\
    private void restoreAliceSwipeContent() {\
        if (mAliceSwipeUrlBarView != null) {\
            mAliceSwipeUrlBarView.setAlpha(1f);\
            mAliceSwipeUrlBarView.setHorizontalFadingEdgeEnabled(true);\
            mAliceSwipeUrlBarView.requestLayout();\
            mAliceSwipeUrlBarView.invalidate();\
        }\
        if (mAliceSwipeTargetTextView != null) {\
            mAliceSwipeTargetTextView.setVisibility(View.GONE);\
        }\
        mAliceSwipeFadeRight = false;\
        mAliceSwipeContentProgress = -1f;\
    }\
\
    // Alice patch end 0075\
\
    @Override\
' "$path6"

# 清理横滑地址栏交叉淡化覆盖层。
sed -i '/^    public void destroy() {$/,/^    }$/ s|^        ((ToolbarViewResourceAdapter) getToolbarResourceAdapter()).destroy();$|        ((ToolbarViewResourceAdapter) getToolbarResourceAdapter()).destroy();\
        // Alice patch start 0075\
        removeCallbacks(mAliceSwipeContentRestore);\
        restoreAliceSwipeContent();\
        if (mAliceSwipeTargetTextView != null) {\
            removeView(mAliceSwipeTargetTextView);\
            mAliceSwipeTargetTextView = null;\
        }\
        mAliceSwipeUrlBarView = null;\
        // Alice patch end 0075|' "$path6"

# TopToolbarCoordinator 是 ControlContainer 实际持有的 Toolbar，需要把锁转发到内部布局。
sed -i '/^    \/\/ Alice patch end 0046$/a\
    // Alice patch start 0075\
    public void setAliceSwipeColorLocked(boolean locked) {\
        mToolbarLayout.setAliceSwipeColorLocked(locked);\
    }\
\
    void setToolbarButtonColorForSwipe(@ColorInt int buttonColor) {\
        mToolbarLayout.setToolbarButtonColorForSwipe(buttonColor);\
    }\
\
    // Alice patch end 0075\
' "$path9"

# 标签管理页按钮和菜单按钮随横滑颜色同步，并锁定普通主题更新。
sed -i '/^    private boolean mHasSpaceToShow;$/a\
    // Alice patch start 0075\
    private boolean mAliceSwipeColorLocked;\
    // Alice patch end 0075' "$path11"

sed -i '/^    public void onIncognitoStateChanged(boolean isIncognito) {$/a\
        // Alice patch start 0075\
        if (mAliceSwipeColorLocked) return;\
        // Alice patch end 0075' "$path11"

sed -i '/^    public void onTintChanged($/,/^    }$/ s|^        super\.onTintChanged(tint, activityFocusTint, brandedColorScheme);$|        // Alice patch start 0075\
        if (mAliceSwipeColorLocked) return;\
        // Alice patch end 0075\
        super.onTintChanged(tint, activityFocusTint, brandedColorScheme);|' "$path11"

sed -i '/^    private void updateButtonColor() {$/i\
    // Alice patch start 0075\
    void setAliceSwipeColorLocked(boolean locked) {\
        mAliceSwipeColorLocked = locked;\
        if (!locked) updateButtonColor();\
    }\
\
    void setAliceSwipeTint(ColorStateList tint) {\
        mToggleTabStackButton.setAliceSwipeTint(tint);\
    }\
\
    // Alice patch end 0075\
' "$path11"

sed -i '/^import android\.content\.Context;$/a\
// Alice patch start 0075\
import android.content.res.ColorStateList;\
// Alice patch end 0075' "$path12"

sed -i '/^    void setBrandedColorScheme(@BrandedColorScheme int brandedColorScheme) {$/,/^    }$/ s|^    }$|    }\
    // Alice patch start 0075\
    void setAliceSwipeTint(ColorStateList tint) {\
        mTabSwitcherButtonDrawable.setTint(tint);\
    }\
\
    // Alice patch end 0075|' "$path12"

sed -i '/^    private @Nullable MenuButton mMenuButton;$/a\
    // Alice patch start 0075\
    private boolean mAliceSwipeColorLocked;\
    // Alice patch end 0075' "$path13"

sed -i '/^    public void onTintChanged($/,/^    }$/ s|^        super\.onTintChanged(tint, activityFocusTint, brandedColorScheme);$|        // Alice patch start 0075\
        if (mAliceSwipeColorLocked) return;\
        // Alice patch end 0075\
        super.onTintChanged(tint, activityFocusTint, brandedColorScheme);|' "$path13"

sed -i '$i\
    // Alice patch start 0075\
    public void setAliceSwipeColorLocked(boolean locked) {\
        mAliceSwipeColorLocked = locked;\
        if (!locked \&\& mMediator != null) {\
            mMediator.onTintChanged(\
                    mTopUiThemeColorProvider.getTint(),\
                    mTopUiThemeColorProvider.getActivityFocusTint(),\
                    mTopUiThemeColorProvider.getBrandedColorScheme());\
        }\
    }\
\
    public void setAliceSwipeTint(ColorStateList tint) {\
        if (mMenuButton != null) {\
            mMenuButton.setAliceSwipeTint(tint);\
        }\
    }\
    // Alice patch end 0075\
' "$path13"

sed -i '/^    public void onTintChanged($/,/^    }$/ s|^    }$|    }\
    // Alice patch start 0075\
    void setAliceSwipeTint(ColorStateList tint) {\
        ImageViewCompat.setImageTintList(mMenuImageButton, tint);\
    }\
\
    // Alice patch end 0075|' "$path14"

# Toolbar 基类提供统一的锁定入口，ToolbarPhone 负责实际拦截颜色写回。
sed -i '/^    protected void setToolbarHairlineColor(@ColorInt int toolbarColor) {$/i\
    // Alice patch start 0075\
    public void setAliceSwipeColorLocked(boolean locked) {}\
    public void setToolbarButtonColorForSwipe(@ColorInt int buttonColor) {}\
    // Alice patch end 0075\
\
' "$path7"

sed -i '/^import org\.chromium\.chrome\.browser\.toolbar\.top\.tab_strip\.TabStripTransitionCoordinator\.TabStripTransitionDelegate;$/i\
// Alice patch start 0075\
import org.chromium.chrome.browser.tab.Tab;\
// Alice patch end 0075' "$path8"

sed -i '/^    void setToolbarColorsForSwipe($/i\
    // Alice patch start 0075\
    default void setToolbarSwipeContentFade(boolean fadeRight) {}\
\
    default void startToolbarSwipeContentCrossfade(\
            @Nullable Tab targetTab, @ColorInt int toolbarColor) {}\
\
    default void setToolbarSwipeContentProgress(float progress) {}\
\
    default void finishToolbarSwipeContentCrossfade() {}\
\
    default void setToolbarButtonColorForSwipe(@ColorInt int buttonColor) {}\
\
    default void setToolbarSwipeColorLocked(boolean locked) {}\
\
    default boolean isToolbarSwipeColorLocked() {\
        return false;\
    }\
    // Alice patch end 0075\
\
' "$path8"

# 页面加载状态会直接投递导航栏颜色，横滑期间也必须改为读取工具栏混合色。
sed -i '/^    public void setNavigationBarBackgroundColor(int color) {$/,/^    }$/c\
    public void setNavigationBarBackgroundColor(int color) {\
        // Alice patch start 0075\
        if (mControlContainer.isToolbarSwipeColorLocked()) {\
            mNavigationBarBackgroundColor = mControlContainer.getToolbarBackgroundColor();\
            if (mNavigationBarBackground != null) {\
                mNavigationBarBackground.setBackgroundColor(mNavigationBarBackgroundColor);\
            }\
            if (mAliceStartupNavigationBarCover != null\
                    \&\& mAliceStartupNavigationBarCover.getVisibility() == View.VISIBLE) {\
                mAliceStartupNavigationBarCover.setBackgroundColor(\
                        mNavigationBarBackgroundColor);\
            }\
            return;\
        }\
        // Alice patch end 0075\
        mNavigationBarBackgroundColor = color;\
        if (mNavigationBarBackground != null) {\
            mNavigationBarBackground.setBackgroundColor(color);\
        } else {\
            updateNavigationBarBackground();\
        }\
        if (mAliceStartupNavigationBarCover != null\
                \&\& mAliceStartupNavigationBarCover.getVisibility() == View.VISIBLE) {\
            mAliceStartupNavigationBarCover.setBackgroundColor(color);\
        }\
    }' "$path4"

# 页面加载期间导航栏异步刷新时，必须继续使用工具栏当前混合色。
sed -i '/^        int aliceConfiguredBackgroundColor =$/,/^        }$/c\
        // Alice patch start 0075\
        boolean aliceSwipeColorLocked = mControlContainer.isToolbarSwipeColorLocked();\
        int aliceConfiguredBackgroundColor =\
                aliceFullWindowPreview\
                                || aliceSwipeColorLocked\
                                || mNavigationBarBackgroundColor == Integer.MIN_VALUE\
                        ? mControlContainer.getToolbarBackgroundColor()\
                        : mNavigationBarBackgroundColor;\
        if (!aliceFullWindowPreview) {\
            mNavigationBarBackgroundColor = aliceConfiguredBackgroundColor;\
        }\
        // Alice patch end 0075' "$path4"

sed -i '/^        aliceCover.setTranslationZ(1f);$/i\
        // Alice patch start 0075\
        aliceCover.setTag("alice_startup_navigation_bar_cover");\
        // Alice patch end 0075' "$path4"

sed -i '/^                                || mLayerVisibility != LayerVisibility.HIDDEN$/i\
                                // Alice patch start 0075\
                                || aliceSwipeColorLocked\
                                // Alice patch end 0075' "$path4"

# 补充颜色混合和主题色计算 import。
sed -i '/^import android\.view\.ViewGroup;$/a\
// Alice patch start 0075\
import androidx.annotation.ColorInt;\
// Alice patch end 0075' "$path1"

sed -i '/^import android\.graphics\.RectF;$/a\
// Alice patch start 0075\
import android.graphics.drawable.ColorDrawable;\
// Alice patch end 0075' "$path1"

sed -i '/^import android\.content\.Context;$/i\
// Alice patch start 0075\
import android.app.Activity;\
// Alice patch end 0075' "$path1"

sed -i '/^import org\.chromium\.base\.CallbackUtils;$/a\
// Alice patch start 0075\
import org.chromium.base.ContextUtils;\
// Alice patch end 0075' "$path1"

sed -i '/^import org\.chromium\.ui\.resources\.ResourceManager;$/a\
// Alice patch start 0075\
import org.chromium.ui.util.ColorUtils;\
// Alice patch end 0075' "$path1"

sed -i '/^import org\.chromium\.chrome\.browser\.ui\.native_page\.NativePage;$/a\
// Alice patch start 0075\
import org.chromium.chrome.browser.ui.system.StatusBarColorController;\
// Alice patch end 0075' "$path1"

sed -i '/^import org\.chromium\.chrome\.browser\.layouts\.scene_layer\.SceneLayer;$/a\
// Alice patch start 0075\
import org.chromium.chrome.browser.omnibox.styles.OmniboxResourceProvider;\
// Alice patch end 0075' "$path1"

sed -i '/^import org\.chromium\.chrome\.browser\.theme\.ToolbarThemeColorProvider;$/i\
// Alice patch start 0075\
import org.chromium.chrome.browser.theme.ThemeUtils;\
// Alice patch end 0075' "$path1"

# 增加横滑颜色状态字段。
sed -i '/^    private final @Nullable View mControlView;$/a\
    // Alice patch start 0075\
    private final @Nullable ControlContainer mControlContainer;\
    private final ToolbarThemeColorProvider mToolbarThemeColorProvider;\
    private boolean mAliceSwipeThemeEnabled;\
    private int mAliceSwipeStartToolbarColor;\
    private int mAliceSwipeEndToolbarColor;\
    private int mAliceSwipeStartLocationBarColor;\
    private int mAliceSwipeEndLocationBarColor;\
    private int mAliceSwipeStartToolbarButtonColor;\
    private int mAliceSwipeEndToolbarButtonColor;\
    private @Nullable View mAliceNavigationBarBackground;\
    private @Nullable View mAliceStartupNavigationBarCover;\
    private boolean mAliceNavigationBarLookupDone;\
    private boolean mAliceStartupCoverLookupDone;\
    private @Nullable Activity mAliceSwipeActivity;\
    private StatusBarColorController.@Nullable AliceStatusBarColorTransitionController\
            mAliceStatusBarController;\
    private int mAliceStatusBarOverrideToken;\
    private boolean mAliceSwipeColorInitialized;\
    private int mAliceLastSwipeToolbarColor;\
    private int mAliceLastSwipeLocationBarColor;\
    private int mAliceLastSwipeToolbarButtonColor;\
    private int mAlicePendingStatusBarColor;\
    private boolean mAliceStatusBarUpdateScheduled;\
    private final Runnable mAliceStatusBarUpdateRunnable =\
            this::flushAliceSwipeStatusBarColor;\
    private long mAliceLastStatusBarUpdateMs;\
    private long mAliceLastThemeUiUpdateMs;\
    private ColorUtils.@Nullable OklabColor mAliceSwipeStartToolbarOklab;\
    private ColorUtils.@Nullable OklabColor mAliceSwipeEndToolbarOklab;\
    private ColorUtils.@Nullable OklabColor mAliceSwipeStartLocationBarOklab;\
    private ColorUtils.@Nullable OklabColor mAliceSwipeEndLocationBarOklab;\
    private ColorUtils.@Nullable OklabColor mAliceSwipeStartToolbarButtonOklab;\
    private ColorUtils.@Nullable OklabColor mAliceSwipeEndToolbarButtonOklab;\
    // Alice patch end 0075' "$path1"

# 保存横滑颜色更新所需的容器和主题色提供者。
sed -i '/^        mControlView = (controlContainer instanceof View view) ? view : null;$/i\
        // Alice patch start 0075\
        mControlContainer = controlContainer;\
        mToolbarThemeColorProvider = toolbarColorProvider;\
        mAliceSwipeActivity = ContextUtils.activityFromContext(context);\
        // Alice patch end 0075' "$path1"

# 记录当前横滑方向是否启用主题色混合。
sed -i '/^            @ScrollDirection int direction, int fromIndex, int toIndex) {$/a\
        // Alice patch start 0075\
        clearAliceStatusBarOverride();\
        mAliceNavigationBarLookupDone =\
                mAliceNavigationBarBackground != null\
                        \&\& mAliceNavigationBarBackground.isAttachedToWindow();\
        mAliceStartupCoverLookupDone =\
                mAliceStartupNavigationBarCover != null\
                        \&\& mAliceStartupNavigationBarCover.isAttachedToWindow();\
        mAliceSwipeColorInitialized = false;\
        mAliceSwipeThemeEnabled =\
                direction == ScrollDirection.LEFT || direction == ScrollDirection.RIGHT;\
        if (mAliceSwipeThemeEnabled \&\& mControlContainer != null) {\
            mControlContainer.setToolbarSwipeColorLocked(true);\
        }\
        // Alice patch end 0075\
' "$path1"

# 横滑开始前缓存起止标签页的主题色。
sed -i '/^        List<Integer> visibleTabs = new ArrayList<>();$/i\
        // Alice patch start 0075\
        if (mAliceSwipeThemeEnabled) {\
            @Nullable LayoutTab aliceTargetTab =\
                    mFromTab == mLeftTab ? mRightTab : mLeftTab;\
            @Nullable Tab aliceFromTab = mTabModelSelector.getTabById(fromTabId);\
            @Nullable Tab aliceToTab = mTabModelSelector.getTabById(toTabId);\
            if (mControlContainer != null) {\
                mControlContainer.setToolbarSwipeContentFade(aliceToTab != null);\
            }\
            if (aliceFromTab != null \&\& aliceToTab != null) {\
                mAliceSwipeStartToolbarColor =\
                        mToolbarThemeColorProvider.getToolbarBackgroundColorForTab(\
                                aliceFromTab);\
                mAliceSwipeEndToolbarColor =\
                        mToolbarThemeColorProvider.getToolbarBackgroundColorForTab(\
                                aliceToTab);\
                mAliceSwipeStartLocationBarColor =\
                        ThemeUtils.getTextBoxColorForToolbarBackground(\
                                getContext(),\
                                aliceFromTab,\
                                mAliceSwipeStartToolbarColor);\
                mAliceSwipeEndLocationBarColor =\
                        ThemeUtils.getTextBoxColorForToolbarBackground(\
                                getContext(), aliceToTab, mAliceSwipeEndToolbarColor);\
            } else {\
                mAliceSwipeStartToolbarColor =\
                        mFromTab != null ? mFromTab.getToolbarBackgroundColor() : 0;\
                mAliceSwipeEndToolbarColor =\
                        aliceTargetTab != null\
                                ? aliceTargetTab.getToolbarBackgroundColor()\
                                : mAliceSwipeStartToolbarColor;\
                mAliceSwipeStartLocationBarColor =\
                        mFromTab != null ? mFromTab.getTextBoxBackgroundColor() : 0;\
                mAliceSwipeEndLocationBarColor =\
                        aliceTargetTab != null\
                                ? aliceTargetTab.getTextBoxBackgroundColor()\
                                : mAliceSwipeStartLocationBarColor;\
            }\
            mAliceSwipeStartToolbarButtonColor =\
                    getAliceSwipeToolbarButtonColor(\
                            aliceFromTab, mAliceSwipeStartToolbarColor);\
            mAliceSwipeEndToolbarButtonColor =\
                    getAliceSwipeToolbarButtonColor(aliceToTab, mAliceSwipeEndToolbarColor);\
            mAliceSwipeStartToolbarOklab =\
                    createAliceOklabColor(mAliceSwipeStartToolbarColor);\
            mAliceSwipeEndToolbarOklab =\
                    createAliceOklabColor(mAliceSwipeEndToolbarColor);\
            mAliceSwipeStartLocationBarOklab =\
                    createAliceOklabColor(mAliceSwipeStartLocationBarColor);\
            mAliceSwipeEndLocationBarOklab =\
                    createAliceOklabColor(mAliceSwipeEndLocationBarColor);\
            mAliceSwipeStartToolbarButtonOklab =\
                    createAliceOklabColor(mAliceSwipeStartToolbarButtonColor);\
            mAliceSwipeEndToolbarButtonOklab =\
                    createAliceOklabColor(mAliceSwipeEndToolbarButtonColor);\
            mAliceSwipeColorInitialized = false;\
            if (mControlContainer != null\
                    \&\& aliceToTab != null\
                    \&\& aliceToTab != aliceFromTab) {\
                mControlContainer.startToolbarSwipeContentCrossfade(\
                        aliceToTab, mAliceSwipeEndToolbarColor);\
            }\
            updateAliceToolbarThemeColor(0f);\
        }\
        // Alice patch end 0075' "$path1"

# 增加按滑动进度混合颜色的方法。
sed -i '/^    public void swipeUpdated(long time, float x, float y, float dx, float dy, float tx, float ty) {$/i\
    // Alice patch start 0075\
    private void updateAliceNavigationBarBackground(@ColorInt int color) {\
        if (mControlContainer == null) return;\
        View aliceNavigationBar = mAliceNavigationBarBackground;\
        if (!mAliceNavigationBarLookupDone) {\
            aliceNavigationBar =\
                    mControlContainer\
                            .getView()\
                            .getRootView()\
                            .findViewWithTag("alice_navigation_bar_background");\
            mAliceNavigationBarBackground = aliceNavigationBar;\
            mAliceNavigationBarLookupDone = true;\
        }\
        if (aliceNavigationBar != null\
                \&\& (!(aliceNavigationBar.getBackground() instanceof ColorDrawable)\
                || ((ColorDrawable) aliceNavigationBar.getBackground()).getColor() != color)) {\
            aliceNavigationBar.setBackgroundColor(color);\
        }\
        if (aliceNavigationBar != null\
                \&\& (aliceNavigationBar.getAlpha() != 1f\
                        || aliceNavigationBar.getVisibility() != View.VISIBLE)) {\
            aliceNavigationBar.setAlpha(1f);\
            aliceNavigationBar.setVisibility(View.VISIBLE);\
        }\
        View aliceStartupCover = mAliceStartupNavigationBarCover;\
        if (!mAliceStartupCoverLookupDone) {\
            aliceStartupCover =\
                    mControlContainer\
                            .getView()\
                            .getRootView()\
                            .findViewWithTag("alice_startup_navigation_bar_cover");\
            mAliceStartupNavigationBarCover = aliceStartupCover;\
            mAliceStartupCoverLookupDone = true;\
        }\
        if (aliceStartupCover != null\
                \&\& aliceStartupCover.isAttachedToWindow()\
                \&\& aliceStartupCover.getVisibility() == View.VISIBLE\
                \&\& (!(aliceStartupCover.getBackground() instanceof ColorDrawable)\
                || ((ColorDrawable) aliceStartupCover.getBackground()).getColor() != color)) {\
            aliceStartupCover.setBackgroundColor(color);\
        }\
    }\
\
    private void clearAliceStatusBarOverride() {\
        cancelAliceSwipeStatusBarColorUpdate();\
        mAliceLastStatusBarUpdateMs = 0L;\
        mAliceLastThemeUiUpdateMs = 0L;\
        if (mAliceStatusBarController != null \&\& mAliceStatusBarOverrideToken != 0) {\
            mAliceStatusBarController.clearOverride(mAliceStatusBarOverrideToken);\
            mAliceStatusBarOverrideToken = 0;\
        }\
    }\
\
    private void cancelAliceSwipeStatusBarColorUpdate() {\
        if (!mAliceStatusBarUpdateScheduled || mControlContainer == null) return;\
        mControlContainer.getView().removeCallbacks(mAliceStatusBarUpdateRunnable);\
        mAliceStatusBarUpdateScheduled = false;\
    }\
\
    private void applyAliceSwipeStatusBarColor(@ColorInt int color) {\
        @Nullable Activity activity = mAliceSwipeActivity;\
        if (activity == null) return;\
        if (mAliceStatusBarController == null) {\
            mAliceStatusBarController =\
                    StatusBarColorController.AliceStatusBarColorTransitionController\
                            .forActivity(activity);\
        }\
        mAliceStatusBarOverrideToken = mAliceStatusBarController.animateTo(color, 0L);\
        mAliceLastStatusBarUpdateMs = android.os.SystemClock.uptimeMillis();\
    }\
\
    private void flushAliceSwipeStatusBarColor() {\
        mAliceStatusBarUpdateScheduled = false;\
        if (!mAliceSwipeThemeEnabled) return;\
        applyAliceSwipeStatusBarColor(mAlicePendingStatusBarColor);\
    }\
\
    private void updateAliceSwipeStatusBarColor(@ColorInt int color, boolean force) {\
        mAlicePendingStatusBarColor = color;\
        long now = android.os.SystemClock.uptimeMillis();\
        long elapsed = now - mAliceLastStatusBarUpdateMs;\
        if (force || mAliceLastStatusBarUpdateMs == 0L || elapsed >= 32L) {\
            cancelAliceSwipeStatusBarColorUpdate();\
            applyAliceSwipeStatusBarColor(color);\
            return;\
        }\
        if (!mAliceStatusBarUpdateScheduled \&\& mControlContainer != null) {\
            mAliceStatusBarUpdateScheduled = true;\
            mControlContainer\
                    .getView()\
                    .postOnAnimationDelayed(mAliceStatusBarUpdateRunnable, 16L);\
        }\
    }\
\
    private @ColorInt int getAliceSwipeToolbarButtonColor(\
            @Nullable Tab tab, @ColorInt int toolbarColor) {\
        boolean isIncognito =\
                tab != null\
                        ? tab.isIncognito()\
                        : mTabModelSelector != null \&\& mTabModelSelector.isIncognitoSelected();\
        int brandedColorScheme =\
                OmniboxResourceProvider.getBrandedColorScheme(\
                        getContext(), isIncognito, toolbarColor);\
        return ThemeUtils.getThemedToolbarIconTint(getContext(), brandedColorScheme)\
                .getDefaultColor();\
    }\
\
    private static ColorUtils.@Nullable OklabColor createAliceOklabColor(\
            @ColorInt int color) {\
        return android.graphics.Color.alpha(color) == 255\
                ? ColorUtils.createOklabColor(color)\
                : null;\
    }\
\
    private @ColorInt int blendAliceSwipeColor(\
            @ColorInt int startColor,\
            ColorUtils.@Nullable OklabColor startOklab,\
            @ColorInt int endColor,\
            ColorUtils.@Nullable OklabColor endOklab,\
            float progress) {\
        if (startColor == endColor) return startColor;\
        if (startOklab != null \&\& endOklab != null) {\
            return ColorUtils.blendOklabColors(startOklab, endOklab, progress);\
        }\
        return ColorUtils.blendColorsOklab(startColor, endColor, progress);\
    }\
\
    private void updateAliceToolbarThemeColor(float progress) {\
        if (!mAliceSwipeThemeEnabled || mControlContainer == null) return;\
        float clampedProgress = MathUtils.clamp(progress, 0f, 1f);\
        mControlContainer.setToolbarSwipeContentProgress(clampedProgress);\
        boolean aliceForceUiUpdate =\
                clampedProgress <= 0f || clampedProgress >= 1f;\
        long aliceNow = android.os.SystemClock.uptimeMillis();\
        if (!aliceForceUiUpdate\
                \&\& mAliceLastThemeUiUpdateMs != 0L\
                \&\& aliceNow - mAliceLastThemeUiUpdateMs < 32L) {\
            return;\
        }\
        mAliceLastThemeUiUpdateMs = aliceNow;\
        int toolbarColor =\
                blendAliceSwipeColor(\
                        mAliceSwipeStartToolbarColor,\
                        mAliceSwipeStartToolbarOklab,\
                        mAliceSwipeEndToolbarColor,\
                        mAliceSwipeEndToolbarOklab,\
                        clampedProgress);\
        int locationBarColor =\
                blendAliceSwipeColor(\
                        mAliceSwipeStartLocationBarColor,\
                        mAliceSwipeStartLocationBarOklab,\
                        mAliceSwipeEndLocationBarColor,\
                        mAliceSwipeEndLocationBarOklab,\
                        clampedProgress);\
        int toolbarButtonColor =\
                blendAliceSwipeColor(\
                        mAliceSwipeStartToolbarButtonColor,\
                        mAliceSwipeStartToolbarButtonOklab,\
                        mAliceSwipeEndToolbarButtonColor,\
                        mAliceSwipeEndToolbarButtonOklab,\
                        clampedProgress);\
        boolean aliceToolbarColorChanged =\
                !mAliceSwipeColorInitialized\
                        || toolbarColor != mAliceLastSwipeToolbarColor\
                        || locationBarColor != mAliceLastSwipeLocationBarColor;\
        boolean aliceToolbarButtonColorChanged =\
                !mAliceSwipeColorInitialized\
                        || toolbarButtonColor != mAliceLastSwipeToolbarButtonColor;\
        if (aliceToolbarColorChanged) {\
            mAliceSwipeColorInitialized = true;\
            mAliceLastSwipeToolbarColor = toolbarColor;\
            mAliceLastSwipeLocationBarColor = locationBarColor;\
            mAliceLastSwipeToolbarButtonColor = toolbarButtonColor;\
            mControlContainer.setToolbarColorsForSwipe(toolbarColor, locationBarColor);\
            updateAliceSwipeStatusBarColor(\
                    toolbarColor, clampedProgress <= 0f || clampedProgress >= 1f);\
        } else if (aliceToolbarButtonColorChanged) {\
            mAliceLastSwipeToolbarButtonColor = toolbarButtonColor;\
        }\
        if (aliceToolbarButtonColorChanged) {\
            mControlContainer.setToolbarButtonColorForSwipe(toolbarButtonColor);\
        }\
        if (aliceToolbarColorChanged) {\
            updateAliceNavigationBarBackground(toolbarColor);\
        }\
    }\
    // Alice patch end 0075\
\
' "$path1"

# 横滑状态栏只更新系统栏，跳过最近任务卡片元数据构造。
sed -i '/^        @ColorInt int opaqueColor = ColorUtils\.getOpaqueColor(color);$/i\
        // Alice patch start 0075\
        if (AliceStatusBarColorTransitionController.forActivity(activity)\
                .isTransientOverride()) {\
            return;\
        }\
        // Alice patch end 0075' "$path10"

# 只在每帧布局更新时混合颜色，避免触摸回调和动画回调在同一帧重复刷新。
sed -i '/^        mOffset = smoothInput(mOffset, mOffsetTarget);$/a\
        // Alice patch start 0075\
        updateAliceToolbarThemeColor(Math.abs(mOffset) / getWidth());\
        // Alice patch end 0075' "$path1"

# 开始回弹前重新应用当前拖动进度颜色，避免松手时短暂显示当前标签页原色。
sed -i '/^    private void doTabSwitchAnimation(float start, float end, long duration) {$/,/^        forceAnimationToFinish();$/ s|^        forceAnimationToFinish();$|        forceAnimationToFinish();\
        // Alice patch start 0075\
        updateAliceToolbarThemeColor(Math.abs(mOffsetTarget) / getWidth());\
        // Alice patch end 0075|' "$path1"

# 回弹动画时持续更新颜色，零时长时直接落到终点颜色。
sed -i 's|^        if (duration <= 0) return;$|        // Alice patch start 0075\
        if (duration <= 0) {\
            mOffset = end;\
            mOffsetTarget = end;\
            updateAliceToolbarThemeColor(Math.abs(end) / getWidth());\
            return;\
        }\
        // Alice patch end 0075|' "$path1"

# 横滑结束后释放一次状态栏颜色覆盖，避免每个颜色帧都投递延迟清理任务。
sed -i '/^    public void doneHiding() {$/,/^    }$/ s|^        super.doneHiding();$|        super.doneHiding();\
        // Alice patch start 0075\
        if (mControlContainer != null) {\
            mControlContainer.finishToolbarSwipeContentCrossfade();\
            mControlContainer.setToolbarSwipeColorLocked(false);\
        }\
        clearAliceStatusBarOverride();\
        // Alice patch end 0075|' "$path1"

# 布局销毁时也不能遗留状态栏颜色覆盖。
sed -i '/^    public void destroy() {$/,/^    }$/ s|^        super.destroy();$|        // Alice patch start 0075\
        if (mControlContainer != null) {\
            mControlContainer.setToolbarSwipeColorLocked(false);\
        }\
        clearAliceStatusBarOverride();\
        super.destroy();\
        // Alice patch end 0075|' "$path1"

# 为指定 Tab 计算工具栏颜色，支持底置工具栏模式。
sed -i '/^    public @ColorInt int getToolbarBackgroundColor(Tab tab) {$/i\
    // Alice patch start 0075\
    /** 返回指定 Tab 的工具栏颜色，不依赖当前顶部或底部颜色提供者。 */\
    public @ColorInt int getToolbarBackgroundColorForTab(Tab tab) {\
        return mTopUiThemeColorProvider.getToolbarBackgroundColor(tab);\
    }\
    // Alice patch end 0075\
\
' "$path3"

# 布局管理器使用指定 Tab 的真实工具栏颜色。
sed -i 's|^        @ColorInt int toolbarBackgroundColor = toolbarTheme\.getToolbarBackgroundColor(tab);$|        // Alice patch start 0075\
        @ColorInt int toolbarBackgroundColor =\
                toolbarTheme.getToolbarBackgroundColorForTab(tab);\
        // Alice patch end 0075|' "$path2"

# Hub 转场时用真实工具栏颜色刷新导航栏底色缓存，避免横滑渐变颜色残留。
sed -i '/^    public void setAliceTabSwitcherBackgroundAlpha(float alpha) {$/i\
    // Alice patch start 0075\
    private void syncAliceNavigationBarBackgroundColorFromToolbar() {\
        int toolbarColor = mControlContainer.getToolbarBackgroundColor();\
        if (toolbarColor != 0 \&\& toolbarColor != mNavigationBarBackgroundColor) {\
            mNavigationBarBackgroundColor = toolbarColor;\
            if (mNavigationBarBackground != null) {\
                mNavigationBarBackground.setBackgroundColor(toolbarColor);\
            }\
        }\
    }\
    // Alice patch end 0075\
\
' "$path4"

sed -i '/^    public void setAliceTabSwitcherBackgroundAlpha(float alpha) {$/a\
        // Alice patch start 0075\
        syncAliceNavigationBarBackgroundColorFromToolbar();\
        // Alice patch end 0075' "$path4"

sed -i '/^    void refreshAliceNavigationBarBackground() {$/a\
        // Alice patch start 0075\
        syncAliceNavigationBarBackgroundColorFromToolbar();\
        // Alice patch end 0075' "$path4"
