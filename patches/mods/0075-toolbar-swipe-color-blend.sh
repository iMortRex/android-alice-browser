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

# 检测是否已应用
if grep -q 'Alice patch start 0075' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

sed -i '/^import org\.chromium\.base\.CallbackController;$/a\
// Alice patch start 0075\
import org.chromium.base.TraceEvent;\
// Alice patch end 0075' "$path10"

sed -i '/^    public void updateStatusBarColor() {$/a\
        // Alice patch start 0075\
        TraceEvent.begin("AliceSwipe.StatusBar.apply");\
        // Alice patch end 0075' "$path10"

sed -i '/^    public void updateStatusBarColor() {$/,/^    }$/ s|^    }$|        // Alice patch start 0075\
        TraceEvent.end("AliceSwipe.StatusBar.apply");\
        // Alice patch end 0075\
    }|' "$path10"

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

sed -i '/^        mToolbarBackground.setColor(color);$/i\
        // Alice patch start 0075\
        TraceEvent.begin("AliceSwipe.ToolbarPhone.background");\
        // Alice patch end 0075' "$path5"

sed -i '/^    private void updateToolbarBackground(@ColorInt int color) {$/,/^    }$/ s|^    }$|        // Alice patch start 0075\
        TraceEvent.end("AliceSwipe.ToolbarPhone.background");\
        // Alice patch end 0075\
    }|' "$path5"

sed -i '/^        if (mCurrentLocationBarColor == color) return;$/a\
        // Alice patch start 0075\
        TraceEvent.begin("AliceSwipe.ToolbarPhone.locationBar");\
        // Alice patch end 0075' "$path5"

sed -i '/^    private void updateModernLocationBarColor(@ColorInt int color) {$/,/^    }$/ s|^    }$|        // Alice patch start 0075\
        TraceEvent.end("AliceSwipe.ToolbarPhone.locationBar");\
        // Alice patch end 0075\
    }|' "$path5"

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

sed -i '/^    private void updateToolbarBackground(@ColorInt int color) {$/i\
    // Alice patch start 0075\
    @Override\
    public void setAliceSwipeColorLocked(boolean locked) {\
        mAliceSwipeColorLocked = locked;\
        if (!locked) {\
            setToolbarHairlineColor(mToolbarBackground.getColor());\
            invalidate();\
            notifyToolbarColorChanged(mToolbarBackground.getColor());\
        }\
    }\
\
    // Alice patch end 0075\
' "$path5"

# 容器背景也有独立的普通颜色更新路径，需要与 ToolbarPhone 同步锁住。
sed -i '/^    private boolean mIsCompositorInitialized;$/a\
    // Alice patch start 0075\
    private boolean mAliceSwipeColorLocked;\
    private int mAliceSwipeToolbarColor;\
    // Alice patch end 0075' "$path6"

sed -i '/^    private void updateBackgroundColor() {$/a\
        // Alice patch start 0075\
        if (mAliceSwipeColorLocked) return;\
        // Alice patch end 0075' "$path6"

sed -i '/^    public void getProgressBarDrawingInfo(DrawingInfo drawingInfoOut) {$/i\
    // Alice patch start 0075\
    @Override\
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
    // Alice patch end 0075\
' "$path6"

sed -i '/^    public void setToolbarColorsForSwipe($/,/^    }$/ s|^        setBackgroundColor(toolbarColor);$|        // Alice patch start 0075\
        mAliceSwipeToolbarColor = toolbarColor;\
        // Alice patch end 0075\
        setBackgroundColor(toolbarColor);|' "$path6"

sed -i 's|^        getToolbarResourceAdapter().invalidate(/\* dirtyRect= \*/ null);$|        // Alice patch start 0075\
        if (!mAliceSwipeColorLocked) {\
            getToolbarResourceAdapter().invalidate(/* dirtyRect= */ null);\
        }\
        // Alice patch end 0075|' "$path6"

sed -i '/^    public int getToolbarBackgroundColor() {$/a\
        // Alice patch start 0075\
        if (mAliceSwipeColorLocked) return mAliceSwipeToolbarColor;\
        // Alice patch end 0075' "$path6"

# TopToolbarCoordinator 是 ControlContainer 实际持有的 Toolbar，需要把锁转发到内部布局。
sed -i '/^    public void setToolbarColorsForSwipe($/,/^    }$/ { /^    }$/a\
    // Alice patch start 0075\
    void setAliceSwipeColorLocked(boolean locked) {\
        mToolbarLayout.setAliceSwipeColorLocked(locked);\
    }\
\
    // Alice patch end 0075\
}' "$path9"

# Toolbar 基类提供统一的锁定入口，ToolbarPhone 负责实际拦截颜色写回。
sed -i '/^    protected void setToolbarHairlineColor(@ColorInt int toolbarColor) {$/i\
    // Alice patch start 0075\
    public void setAliceSwipeColorLocked(boolean locked) {}\
    // Alice patch end 0075\
\
' "$path7"

sed -i '/^    void setToolbarColorsForSwipe($/i\
    // Alice patch start 0075\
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

sed -i '/^        aliceCover.setTranslationZ(-1f);$/i\
        // Alice patch start 0075\
        aliceCover.setTag("alice_startup_navigation_bar_cover");\
        // Alice patch end 0075' "$path4"

sed -i '/^                                || mLayerVisibility != LayerVisibility.HIDDEN$/i\
                                // Alice patch start 0075\
                                || aliceSwipeColorLocked\
                                // Alice patch end 0075' "$path4"

# 补充颜色混合和主题色计算 import。
sed -i '/^import org\.chromium\.base\.MathUtils;$/a\
// Alice patch start 0075\
import org.chromium.base.TraceEvent;\
// Alice patch end 0075' "$path1"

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
    private @Nullable View mAliceNavigationBarBackground;\
    private @Nullable View mAliceStartupNavigationBarCover;\
    private @Nullable Activity mAliceSwipeActivity;\
    private StatusBarColorController.@Nullable AliceStatusBarColorTransitionController\
            mAliceStatusBarController;\
    private int mAliceStatusBarOverrideToken;\
    private boolean mAliceSwipeColorInitialized;\
    private int mAliceLastSwipeToolbarColor;\
    private int mAliceLastSwipeLocationBarColor;\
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
        mAliceNavigationBarBackground = null;\
        mAliceStartupNavigationBarCover = null;\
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
            mAliceSwipeColorInitialized = false;\
            updateAliceToolbarThemeColor(0f);\
        }\
        // Alice patch end 0075' "$path1"

# 增加按滑动进度混合颜色的方法。
sed -i '/^    public void swipeUpdated(long time, float x, float y, float dx, float dy, float tx, float ty) {$/i\
    // Alice patch start 0075\
    private void updateAliceNavigationBarBackground(@ColorInt int color) {\
        if (mControlContainer == null) return;\
        View aliceNavigationBar = mAliceNavigationBarBackground;\
        if (aliceNavigationBar == null || !aliceNavigationBar.isAttachedToWindow()) {\
            aliceNavigationBar =\
                    mControlContainer\
                            .getView()\
                            .getRootView()\
                            .findViewWithTag("alice_navigation_bar_background");\
            mAliceNavigationBarBackground = aliceNavigationBar;\
        }\
        if (aliceNavigationBar != null\
                \&\& (!(aliceNavigationBar.getBackground() instanceof ColorDrawable)\
                || ((ColorDrawable) aliceNavigationBar.getBackground()).getColor() != color)) {\
            aliceNavigationBar.setBackgroundColor(color);\
        }\
        View aliceStartupCover = mAliceStartupNavigationBarCover;\
        if (aliceStartupCover == null\
                || !aliceStartupCover.isAttachedToWindow()\
                || aliceStartupCover.getVisibility() != View.VISIBLE) {\
            aliceStartupCover =\
                    mControlContainer\
                            .getView()\
                            .getRootView()\
                            .findViewWithTag("alice_startup_navigation_bar_cover");\
            mAliceStartupNavigationBarCover = aliceStartupCover;\
        }\
        if (aliceStartupCover != null\
                \&\& (!(aliceStartupCover.getBackground() instanceof ColorDrawable)\
                || ((ColorDrawable) aliceStartupCover.getBackground()).getColor() != color)) {\
            aliceStartupCover.setBackgroundColor(color);\
        }\
    }\
\
    private void clearAliceStatusBarOverride() {\
        if (mAliceStatusBarController != null \&\& mAliceStatusBarOverrideToken != 0) {\
            mAliceStatusBarController.clearOverride(mAliceStatusBarOverrideToken);\
            mAliceStatusBarOverrideToken = 0;\
        }\
    }\
\
    private void updateAliceToolbarThemeColor(float progress) {\
        if (!mAliceSwipeThemeEnabled || mControlContainer == null) return;\
        TraceEvent.begin("AliceSwipe.UpdateThemeColor");\
        TraceEvent.begin("AliceSwipe.BlendColors");\
        float clampedProgress = MathUtils.clamp(progress, 0f, 1f);\
        int toolbarColor =\
                mAliceSwipeStartToolbarColor == mAliceSwipeEndToolbarColor\
                        ? mAliceSwipeStartToolbarColor\
                        : ColorUtils.blendColorsOklab(\
                                mAliceSwipeStartToolbarColor,\
                                mAliceSwipeEndToolbarColor,\
                                clampedProgress);\
        int locationBarColor =\
                mAliceSwipeStartLocationBarColor == mAliceSwipeEndLocationBarColor\
                        ? mAliceSwipeStartLocationBarColor\
                        : ColorUtils.blendColorsOklab(\
                                mAliceSwipeStartLocationBarColor,\
                                mAliceSwipeEndLocationBarColor,\
                                clampedProgress);\
        TraceEvent.end("AliceSwipe.BlendColors");\
        boolean aliceToolbarColorChanged =\
                !mAliceSwipeColorInitialized\
                        || toolbarColor != mAliceLastSwipeToolbarColor\
                        || locationBarColor != mAliceLastSwipeLocationBarColor;\
        if (aliceToolbarColorChanged) {\
            mAliceSwipeColorInitialized = true;\
            mAliceLastSwipeToolbarColor = toolbarColor;\
            mAliceLastSwipeLocationBarColor = locationBarColor;\
            TraceEvent.begin("AliceSwipe.UpdateToolbar");\
            mControlContainer.setToolbarColorsForSwipe(toolbarColor, locationBarColor);\
            TraceEvent.end("AliceSwipe.UpdateToolbar");\
            TraceEvent.begin("AliceSwipe.UpdateStatusBar");\
            @Nullable Activity activity = mAliceSwipeActivity;\
            if (activity != null) {\
                if (mAliceStatusBarController == null) {\
                    mAliceStatusBarController =\
                            StatusBarColorController.AliceStatusBarColorTransitionController\
                                    .forActivity(activity);\
                }\
                mAliceStatusBarOverrideToken =\
                        mAliceStatusBarController.animateTo(toolbarColor, 0L);\
            }\
            TraceEvent.end("AliceSwipe.UpdateStatusBar");\
        }\
        TraceEvent.begin("AliceSwipe.UpdateNavigationBar");\
        updateAliceNavigationBarBackground(toolbarColor);\
        TraceEvent.end("AliceSwipe.UpdateNavigationBar");\
        TraceEvent.end("AliceSwipe.UpdateThemeColor");\
    }\
    // Alice patch end 0075\
\
' "$path1"

# 只在每帧布局更新时混合颜色，避免触摸回调和动画回调在同一帧重复刷新。
sed -i '/^        mOffset = smoothInput(mOffset, mOffsetTarget);$/a\
        // Alice patch start 0075\
        updateAliceToolbarThemeColor(Math.abs(mOffset) / getWidth());\
        // Alice patch end 0075' "$path1"

sed -i '/^    protected void updateLayout(long time, long dt) {$/a\
        // Alice patch start 0075\
        TraceEvent.begin("AliceSwipe.UpdateLayout");\
        // Alice patch end 0075' "$path1"

sed -i '/^        if (mFromTab == null) return;$/c\
        // Alice patch start 0075\
        if (mFromTab == null) {\
            TraceEvent.end("AliceSwipe.UpdateLayout");\
            return;\
        }\
        // Alice patch end 0075' "$path1"

sed -i '/^    protected void updateLayout(long time, long dt) {$/,/^    }$/ s|^    }$|        // Alice patch start 0075\
        TraceEvent.end("AliceSwipe.UpdateLayout");\
        // Alice patch end 0075\
    }|' "$path1"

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
