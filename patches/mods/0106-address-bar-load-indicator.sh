#!/bin/bash
# 彻底隐藏网页加载进度条，并在地址栏右侧显示可停止加载的状态指示器。

set -e

path1="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/ToolbarProgressBar.java"
path2="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/LocationBarLayout.java"
path3="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/ToolbarPhone.java"

# 检测是否已应用
if grep -q 'Alice patch start 0106' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 旧进度条始终保持透明，Android 视图和合成层都不再显示。
sed -i '/^        ViewCompat\.setAccessibilityLiveRegion(this, ViewCompat\.ACCESSIBILITY_LIVE_REGION_POLITE);$/,/^        setProgressBarColors();$/c\
        ViewCompat.setAccessibilityLiveRegion(this, ViewCompat.ACCESSIBILITY_LIVE_REGION_POLITE);\
        setProgressBarColors();\
        // Alice patch start 0106\
        setVisibility(View.INVISIBLE);\
        // Alice patch end 0106' "$path1"

sed -i '/^        mAnimatingView = animatingView;$/a\
        // Alice patch start 0106\
        mAnimatingView.setVisibility(INVISIBLE);\
        mAnimatingView.setAlpha(0.0f);\
        // Alice patch end 0106' "$path1"

sed -i '/^        super\.setAlpha(alpha);$/c\
        // Alice patch start 0106\
        super.setAlpha(0.0f);\
        // Alice patch end 0106' "$path1"

sed -i '/^        if (mAnimatingView != null) mAnimatingView\.setAlpha(alpha);$/c\
        // Alice patch start 0106\
        if (mAnimatingView != null) mAnimatingView.setAlpha(0.0f);\
        // Alice patch end 0106' "$path1"

sed -i '/^    public void setVisibility(int visibility) {$/,/^    }$/c\
    // Alice patch start 0106\
    public void setVisibility(int visibility) {\
        int aliceVisibility = visibility == VISIBLE ? INVISIBLE : visibility;\
        super.setVisibility(aliceVisibility);\
        if (mAnimatingView != null) {\
            mAnimatingView.setVisibility(aliceVisibility);\
        }\
    }\
\
    @Override\
    public void getDrawingInfo(ClipDrawableProgressBar.DrawingInfo drawingInfoOut) {\
        super.getDrawingInfo(drawingInfoOut);\
        drawingInfoOut.visible = false;\
        drawingInfoOut.progressBarColor = 0;\
        drawingInfoOut.progressBarBackgroundColor = 0;\
        drawingInfoOut.progressBarStaticBackgroundColor = 0;\
    }\
    // Alice patch end 0106' "$path1"

# 地址栏指示器所需的动画、绘制和标签页状态类型。
sed -i '/^import android\.content\.Context;$/i\
// Alice patch start 0106\
import android.animation.Animator;\
import android.animation.AnimatorListenerAdapter;\
import android.animation.ValueAnimator;\
// Alice patch end 0106' "$path2"

sed -i '/^import android\.graphics\.drawable\.Drawable;$/i\
// Alice patch start 0106\
import android.graphics.Canvas;\
import android.graphics.Paint;\
import android.graphics.Path;\
import android.graphics.RectF;\
// Alice patch end 0106' "$path2"

sed -i '/^import android\.util\.AttributeSet;$/i\
// Alice patch start 0106\
import android.os.SystemClock;\
// Alice patch end 0106' "$path2"

sed -i '/^import android\.widget\.ImageButton;$/i\
// Alice patch start 0106\
import android.view.animation.AccelerateInterpolator;\
import android.view.animation.DecelerateInterpolator;\
// Alice patch end 0106' "$path2"

sed -i '/^import org\.chromium\.chrome\.browser\.util\.BrowserUiUtils;$/i\
// Alice patch start 0106\
import org.chromium.chrome.browser.tab.Tab;\
import org.chromium.chrome.browser.tab.TabObserver;\
import org.chromium.chrome.browser.ui.native_page.NativePage;\
// Alice patch end 0106' "$path2"

sed -i '/^import org\.chromium\.ui\.base\.WindowAndroid;$/a\
// Alice patch start 0106\
import org.chromium.url.GURL;\
// Alice patch end 0106\
\
// Alice patch start 0106\
import java.util.function.IntSupplier;\
// Alice patch end 0106' "$path2"

# 指示器的布局参数、标签页观察器和可打断的界面状态。
sed -i '/^    private Runnable mOnSizeChangedRunnable = CallbackUtils\.emptyRunnable();$/a\
    // Alice patch start 0106\
    private static final float ALICE_LOAD_INDICATOR_SLOT_DP = 30f;\
    private static final long ALICE_LOAD_INDICATOR_ENTER_DURATION_MS = 260;\
    private static final long ALICE_LOAD_INDICATOR_EXIT_DURATION_MS = 230;\
    private static final long ALICE_LOAD_INDICATOR_COMPLETE_DURATION_MS = 280;\
    private static final long ALICE_LOAD_INDICATOR_EXIT_DELAY_MS = 1000;\
    private final int mAliceLoadIndicatorSlotPx;\
    private int mAliceLoadIndicatorExtraEndPaddingPx;\
    private boolean mAliceLoadIndicatorHiddenForSearchPage;\
    private int mAliceLoadIndicatorTextColorOverride;\
    private boolean mAliceLoadIndicatorUseTextColorOverride;\
    private @Nullable AlicePageLoadIndicatorView mAliceLoadIndicatorView;\
    private @Nullable Tab mAliceObservedTab;\
    private boolean mAliceLoadObserverRegistered;\
    private final LocationBarDataProvider.Observer mAliceLocationBarObserver =\
            new LocationBarDataProvider.Observer() {\
                @Override\
                public void onTabChanged(@Nullable Tab previousTab) {\
                    reconcileAliceLoadingState();\
                }\
\
                @Override\
                public void onUrlChanged(boolean isTabChanging) {\
                    reconcileAliceLoadingState();\
                }\
\
                @Override\
                public void onPageLoadStopped() {\
                    if (mLocationBarDataProvider != null\
                            && !mLocationBarDataProvider.isLoading()\
                            && mAliceLoadIndicatorView != null) {\
                        mAliceLoadIndicatorView.completeLoading();\
                    }\
                }\
\
                @Override\
                public void onTabCrashed() {\
                    if (mAliceLoadIndicatorView != null) {\
                        mAliceLoadIndicatorView.completeLoading();\
                    }\
                }\
            };\
    private final TabObserver mAliceTabObserver =\
            new TabObserver() {\
                @Override\
                public void onLoadStarted(Tab tab, boolean toDifferentDocument) {\
                    if (!toDifferentDocument || !shouldTrackAlicePageLoad(tab)) return;\
                    if (mAliceLoadIndicatorView != null) {\
                        mAliceLoadIndicatorView.showLoading();\
                    }\
                }\
\
                @Override\
                public void onLoadProgressChanged(Tab tab, float progress) {\
                    if (progress < 1f\
                            && tab.isLoading()\
                            && shouldTrackAlicePageLoad(tab)\
                            && mAliceLoadIndicatorView != null) {\
                        mAliceLoadIndicatorView.showLoading();\
                    }\
                }\
\
                @Override\
                public void onLoadStopped(Tab tab, boolean toDifferentDocument) {\
                    if (toDifferentDocument\
                            && !tab.isLoading()\
                            && mAliceLoadIndicatorView != null) {\
                        mAliceLoadIndicatorView.completeLoading();\
                    }\
                }\
\
                @Override\
                public void onPageLoadFailed(Tab tab, int errorCode) {\
                    reconcileAliceLoadingState();\
                }\
\
                @Override\
                public void onCrash(Tab tab) {\
                    if (mAliceLoadIndicatorView != null) {\
                        mAliceLoadIndicatorView.completeLoading();\
                    }\
                }\
            };\
    // Alice patch end 0106
' "$path2"

# 创建独立指示器视图，并放在地址栏右侧、操作按钮左侧。
sed -i '/^        mMinWidthForExpandedActivationChip =$/i\
        // Alice patch start 0106\
        mAliceLoadIndicatorSlotPx =\
                Math.round(\
                        ALICE_LOAD_INDICATOR_SLOT_DP\
                                * res.getDisplayMetrics().density);\
        AlicePageLoadIndicatorView aliceLoadIndicatorView =\
                new AlicePageLoadIndicatorView(\
                        context,\
                        mAliceLoadIndicatorSlotPx,\
                        this::getAliceLoadIndicatorColor);\
        mAliceLoadIndicatorView = aliceLoadIndicatorView;\
        aliceLoadIndicatorView.setAlicePresenceListener(\
                this::updateAliceLoadIndicatorPresence);\
        aliceLoadIndicatorView.setOnClickListener(view -> stopAlicePageLoading());\
        ConstraintLayout.LayoutParams aliceLoadIndicatorParams =\
                new ConstraintLayout.LayoutParams(\
                        mAliceLoadIndicatorSlotPx,\
                        ConstraintLayout.LayoutParams.MATCH_PARENT);\
        aliceLoadIndicatorParams.endToStart = R.id.action_buttons_segment;\
        aliceLoadIndicatorParams.topToTop = ConstraintLayout.LayoutParams.PARENT_ID;\
        aliceLoadIndicatorParams.bottomToBottom = ConstraintLayout.LayoutParams.PARENT_ID;\
        aliceLoadIndicatorParams.setMarginEnd(\
                Math.round(2 * res.getDisplayMetrics().density));\
        addView(aliceLoadIndicatorView, aliceLoadIndicatorParams);\
        // Alice patch end 0106
' "$path2"

# 销毁时停止观察当前标签页，并取消指示器动画。
sed -i '/^    void destroy() {$/a\
        // Alice patch start 0106\
        unregisterAliceLoadObserver();\
        // Alice patch end 0106
' "$path2"

# 位置栏初始化完成后开始观察当前标签页的加载状态。
sed -i '/^        mResourceProvider = resourceProvider;$/a\
        // Alice patch start 0106\
        registerAliceLoadObserver();\
        // Alice patch end 0106
' "$path2"

# 横滑期间把工具栏图标的逐帧混合色同步给地址栏加载指示器。
sed -i '/^import org\.chromium\.chrome\.browser\.omnibox\.LocationBar;$/a\
// Alice patch start 0106\
import org.chromium.chrome.browser.omnibox.LocationBarLayout;\
// Alice patch end 0106' "$path3"

sed -i '/^    public void setAliceSwipeColorLocked(boolean locked) {$/a\
        // Alice patch start 0106\
        if (!locked) {\
            clearAliceLoadIndicatorColor();\
        }\
        // Alice patch end 0106
' "$path3"

sed -i '/^    public void setToolbarButtonColorForSwipe(@ColorInt int buttonColor) {$/a\
        // Alice patch start 0106\
        updateAliceLoadIndicatorColor(buttonColor);\
        // Alice patch end 0106
' "$path3"

sed -i '/^    private void updateToolbarBackground(@ColorInt int color) {$/i\
    // Alice patch start 0106\
    private void updateAliceLoadIndicatorColor(@ColorInt int color) {\
        LocationBarLayout locationBar = getAliceLoadIndicatorLocationBar();\
        if (locationBar != null) {\
            locationBar.setAliceLoadIndicatorTextColor(color);\
        }\
    }\
\
    private void clearAliceLoadIndicatorColor() {\
        LocationBarLayout locationBar = getAliceLoadIndicatorLocationBar();\
        if (locationBar != null) {\
            locationBar.clearAliceLoadIndicatorTextColorOverride();\
        }\
    }\
\
    private @Nullable LocationBarLayout getAliceLoadIndicatorLocationBar() {\
        if (mLocationBar == null) return null;\
        View container = mLocationBar.getContainerView();\
        return container instanceof LocationBarLayout locationBar ? locationBar : null;\
    }\
\
    // Alice patch end 0106
' "$path3"

# 搜索页聚焦或输入时隐藏加载指示器，并归还挤压空间。
sed -i '/^        boolean aliceIsSearchPage =$/,/^                                && mUrlCoordinator\.isInInputSession());$/c\
        boolean aliceIsSearchPage =\
                mUrlBar.hasFocus()\
                        || (mUrlCoordinator != null\
                                && mUrlCoordinator.isInInputSession());\
        // Alice patch start 0106\
        updateAliceLoadIndicatorSearchPageVisibility(aliceIsSearchPage);\
        // Alice patch end 0106
' "$path2"

# 指示器占用右侧空间时，同步增加 UrlBar 右侧内边距，使文本和渐隐边界左移。
sed -i '/^        int aliceEndPadding =$/,/^                        : mAliceOriginalUrlBarEndPaddingPx;$/c\
        int aliceEndPadding =\
                aliceIsAddressBar\
                        ? mAliceAddressBarEndPaddingPx\
                        : mAliceOriginalUrlBarEndPaddingPx;\
        // Alice patch start 0106\
        aliceEndPadding += mAliceLoadIndicatorExtraEndPaddingPx;\
        // Alice patch end 0106
' "$path2"

# 当前标签页加载状态与指示器状态同步，并让点击 ✕ 停止网页加载。
sed -i '/^}$/i\
    // Alice patch start 0106\
    private void registerAliceLoadObserver() {\
        if (mAliceLoadObserverRegistered || mLocationBarDataProvider == null) return;\
        mLocationBarDataProvider.addObserver(mAliceLocationBarObserver);\
        mAliceLoadObserverRegistered = true;\
        reconcileAliceLoadingState();\
    }\
\
    private void unregisterAliceLoadObserver() {\
        if (mAliceObservedTab != null) {\
            mAliceObservedTab.removeObserver(mAliceTabObserver);\
            mAliceObservedTab = null;\
        }\
        if (mAliceLoadObserverRegistered && mLocationBarDataProvider != null) {\
            mLocationBarDataProvider.removeObserver(mAliceLocationBarObserver);\
        }\
        mAliceLoadObserverRegistered = false;\
        if (mAliceLoadIndicatorView != null) {\
            mAliceLoadIndicatorView.destroy();\
        }\
    }\
\
    private void reconcileAliceLoadingState() {\
        @Nullable Tab currentTab =\
                mLocationBarDataProvider == null ? null : mLocationBarDataProvider.getTab();\
        if (mAliceObservedTab != currentTab) {\
            if (mAliceObservedTab != null) {\
                mAliceObservedTab.removeObserver(mAliceTabObserver);\
            }\
            mAliceObservedTab = currentTab;\
            if (currentTab != null) {\
                currentTab.addObserver(mAliceTabObserver);\
            }\
        }\
        AlicePageLoadIndicatorView loadIndicatorView = mAliceLoadIndicatorView;\
        if (loadIndicatorView == null) return;\
        if (currentTab != null\
                && currentTab.isLoading()\
                && shouldTrackAlicePageLoad(currentTab)) {\
            loadIndicatorView.showLoading();\
        } else {\
            loadIndicatorView.completeLoading();\
        }\
    }\
\
    private static boolean shouldTrackAlicePageLoad(Tab tab) {\
        GURL url = tab.getUrl();\
        @Nullable NativePage nativePage = tab.isNativePage() ? tab.getNativePage() : null;\
        return !OmniboxUrlUtils.isNtpUrl(url)\
                && !NativePage.isNativePageUrl(\
                        url,\
                        tab.isIncognito(),\
                        nativePage != null && nativePage.isPdf());\
    }\
\
    private void stopAlicePageLoading() {\
        AlicePageLoadIndicatorView loadIndicatorView = mAliceLoadIndicatorView;\
        if (loadIndicatorView == null || !loadIndicatorView.isLoading()) return;\
        loadIndicatorView.completeLoading();\
        if (mAliceObservedTab != null) {\
            mAliceObservedTab.stopLoading();\
        }\
    }\
\
    public void setAliceLoadIndicatorTextColor(@ColorInt int color) {\
        if (mAliceLoadIndicatorUseTextColorOverride\
                && mAliceLoadIndicatorTextColorOverride == color) {\
            return;\
        }\
        mAliceLoadIndicatorTextColorOverride = color;\
        mAliceLoadIndicatorUseTextColorOverride = true;\
        if (mAliceLoadIndicatorView != null) {\
            mAliceLoadIndicatorView.invalidate();\
        }\
    }\
\
    public void clearAliceLoadIndicatorTextColorOverride() {\
        if (!mAliceLoadIndicatorUseTextColorOverride) return;\
        mAliceLoadIndicatorUseTextColorOverride = false;\
        if (mAliceLoadIndicatorView != null) {\
            mAliceLoadIndicatorView.invalidate();\
        }\
    }\
\
    private int getAliceLoadIndicatorColor() {\
        return mAliceLoadIndicatorUseTextColorOverride\
                ? mAliceLoadIndicatorTextColorOverride\
                : mUrlBar.getCurrentTextColor();\
    }\
\
    private void updateAliceLoadIndicatorSearchPageVisibility(boolean searchPage) {\
        if (mAliceLoadIndicatorHiddenForSearchPage == searchPage) return;\
        mAliceLoadIndicatorHiddenForSearchPage = searchPage;\
        if (mAliceLoadIndicatorView != null) {\
            mAliceLoadIndicatorView.setHiddenBySearchPage(searchPage);\
        }\
        if (!searchPage) {\
            reconcileAliceLoadingState();\
        }\
    }\
\
    private void updateAliceLoadIndicatorPresence(float presence) {\
        int extraPaddingPx =\
                Math.round(\
                        Math.max(0f, Math.min(1f, presence))\
                                * mAliceLoadIndicatorSlotPx);\
        if (extraPaddingPx == mAliceLoadIndicatorExtraEndPaddingPx) return;\
        mAliceLoadIndicatorExtraEndPaddingPx = extraPaddingPx;\
        updateStartPadding();\
    }\
    // Alice patch end 0106
' "$path2"

# 自绘加载圆圈与 ✕/✓ 变形；所有动画均可从当前进度取消并反向或继续。
sed -i '/^}$/i\
    // Alice patch start 0106\
    private static final class AlicePageLoadIndicatorView extends View {\
        interface AlicePresenceListener {\
            void onPresenceChanged(float presence);\
        }\
\
        private static final int STATE_HIDDEN = 0;\
        private static final int STATE_LOADING = 1;\
        private static final int STATE_COMPLETING = 2;\
        private static final int STATE_EXITING = 3;\
        private static final float RING_GAP_DEGREES = 84f;\
        private static final float ROTATION_DEGREES_PER_MS = 0.42f;\
        private static final long SHORT_TRANSITION_DURATION_MS = 150;\
        private static final long PRESENCE_SETTLE_DURATION_MS = 140;\
\
        private final float mSlotWidthPx;\
        private final IntSupplier mTextColorSupplier;\
        private final float mBackgroundVerticalInsetPx;\
        private final float mBackgroundCornerRadiusPx;\
        private final Paint mRingPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
        private final Paint mGlyphPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
        private final RectF mRingBounds = new RectF();\
        private final Path mClipPath = new Path();\
        private @Nullable ValueAnimator mPresenceAnimator;\
        private @Nullable ValueAnimator mCompletionAnimator;\
        private @Nullable AlicePresenceListener mPresenceListener;\
        private int mState = STATE_HIDDEN;\
        private float mPresence;\
        private float mCompletion;\
        private float mRotation;\
        private long mLastSpinTimeMs;\
        private boolean mExitScheduled;\
        private boolean mHiddenBySearchPage;\
\
        private final Runnable mSpinRunnable =\
                new Runnable() {\
                    @Override\
                    public void run() {\
                        if (mState != STATE_LOADING || !isAttachedToWindow()) return;\
                        long now = SystemClock.uptimeMillis();\
                        if (mLastSpinTimeMs == 0) mLastSpinTimeMs = now;\
                        long elapsed = Math.max(0, Math.min(64, now - mLastSpinTimeMs));\
                        mLastSpinTimeMs = now;\
                        mRotation =\
                                (mRotation + elapsed * ROTATION_DEGREES_PER_MS) % 360f;\
                        invalidate();\
                        postOnAnimation(this);\
                    }\
                };\
\
        private final Runnable mExitRunnable =\
                new Runnable() {\
                    @Override\
                    public void run() {\
                        mExitScheduled = false;\
                        if (mState != STATE_COMPLETING) return;\
                        mState = STATE_EXITING;\
                        updateInteractionState();\
                        animatePresenceTo(0f, ALICE_LOAD_INDICATOR_EXIT_DURATION_MS);\
                    }\
                };\
\
        AlicePageLoadIndicatorView(\
                Context context, float slotWidthPx, IntSupplier textColorSupplier) {\
            super(context);\
            mSlotWidthPx = slotWidthPx;\
            mTextColorSupplier = textColorSupplier;\
            Resources resources = context.getResources();\
            mBackgroundVerticalInsetPx =\
                    resources.getDimension(R.dimen.location_bar_vertical_margin);\
            mBackgroundCornerRadiusPx =\
                    resources.getDimension(\
                            R.dimen.modern_toolbar_background_corner_radius);\
            setClickable(true);\
            setFocusable(true);\
            setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_YES);\
            setVisibility(GONE);\
\
            float density = context.getResources().getDisplayMetrics().density;\
            mRingPaint.setStyle(Paint.Style.STROKE);\
            mRingPaint.setStrokeCap(Paint.Cap.ROUND);\
            mRingPaint.setStrokeWidth(1.8f * density);\
            mGlyphPaint.setStyle(Paint.Style.STROKE);\
            mGlyphPaint.setStrokeCap(Paint.Cap.ROUND);\
            mGlyphPaint.setStrokeJoin(Paint.Join.ROUND);\
            mGlyphPaint.setStrokeWidth(2.0f * density);\
            updatePaintColors();\
        }\
\
        void setAlicePresenceListener(@Nullable AlicePresenceListener listener) {\
            mPresenceListener = listener;\
        }\
\
        boolean isLoading() {\
            return mState == STATE_LOADING;\
        }\
\
        void setHiddenBySearchPage(boolean hidden) {\
            mHiddenBySearchPage = hidden;\
            if (hidden) {\
                hideImmediately();\
            }\
        }\
\
        void showLoading() {\
            if (mHiddenBySearchPage) {\
                return;\
            }\
            if (mState == STATE_LOADING) {\
                if (getVisibility() != VISIBLE) {\
                    setVisibility(VISIBLE);\
                    animatePresenceTo(\
                            1f, ALICE_LOAD_INDICATOR_ENTER_DURATION_MS);\
                }\
                scheduleSpin();\
                return;\
            }\
\
            removeCallbacks(mExitRunnable);\
            mExitScheduled = false;\
            boolean wasHidden = mState == STATE_HIDDEN;\
            mState = STATE_LOADING;\
            updateInteractionState();\
            if (wasHidden) {\
                mCompletion = 0f;\
                mRotation = 0f;\
                mLastSpinTimeMs = 0;\
                setPresenceInternal(0f);\
            }\
            if (getVisibility() != VISIBLE) {\
                setVisibility(VISIBLE);\
            }\
            animatePresenceTo(1f, ALICE_LOAD_INDICATOR_ENTER_DURATION_MS);\
            if (mCompletion > 0f) {\
                animateCompletionTo(0f, SHORT_TRANSITION_DURATION_MS, null);\
            }\
            scheduleSpin();\
        }\
\
        void completeLoading() {\
            if (mHiddenBySearchPage) {\
                return;\
            }\
            if (mState != STATE_LOADING) return;\
            mState = STATE_COMPLETING;\
            updateInteractionState();\
            removeCallbacks(mExitRunnable);\
            mExitScheduled = false;\
            removeCallbacks(mSpinRunnable);\
            mLastSpinTimeMs = 0;\
            animatePresenceTo(1f, PRESENCE_SETTLE_DURATION_MS);\
            animateCompletionTo(\
                    1f,\
                    ALICE_LOAD_INDICATOR_COMPLETE_DURATION_MS,\
                    () -> {\
                        if (mState != STATE_COMPLETING || mExitScheduled) return;\
                        mExitScheduled = true;\
                        postDelayed(\
                                mExitRunnable,\
                                ALICE_LOAD_INDICATOR_EXIT_DELAY_MS);\
                    });\
        }\
\
        void destroy() {\
            hideImmediately();\
        }\
\
        private void hideImmediately() {\
            removeCallbacks(mExitRunnable);\
            mExitScheduled = false;\
            removeCallbacks(mSpinRunnable);\
            mLastSpinTimeMs = 0;\
            cancelPresenceAnimator();\
            cancelCompletionAnimator();\
            mState = STATE_HIDDEN;\
            mCompletion = 0f;\
            mRotation = 0f;\
            updateInteractionState();\
            setPresenceInternal(0f);\
            setVisibility(GONE);\
            invalidate();\
        }\
\
        @Override\
        protected void onAttachedToWindow() {\
            super.onAttachedToWindow();\
            if (mState == STATE_LOADING) {\
                scheduleSpin();\
            }\
        }\
\
        @Override\
        protected void onDetachedFromWindow() {\
            removeCallbacks(mSpinRunnable);\
            mLastSpinTimeMs = 0;\
            super.onDetachedFromWindow();\
        }\
\
        private void scheduleSpin() {\
            removeCallbacks(mSpinRunnable);\
            mLastSpinTimeMs = 0;\
            if (isAttachedToWindow()) {\
                postOnAnimation(mSpinRunnable);\
            }\
        }\
\
        private void updatePaintColors() {\
            int color = mTextColorSupplier.getAsInt();\
            mRingPaint.setColor(color);\
            mGlyphPaint.setColor(color);\
        }\
\
        private void updateInteractionState() {\
            boolean canStop = mState == STATE_LOADING;\
            setEnabled(canStop);\
            if (canStop) {\
                setContentDescription(getResources().getString(android.R.string.cancel));\
            }\
        }\
\
        private void animatePresenceTo(float rawTarget, long fullDurationMs) {\
            cancelPresenceAnimator();\
            float target = clamp01(rawTarget);\
            float distance = Math.abs(target - mPresence);\
            if (distance < 0.001f) {\
                setPresenceInternal(target);\
                if (target == 0f && mState == STATE_EXITING) {\
                    finishExit();\
                }\
                return;\
            }\
            long duration =\
                    Math.max(90L, Math.round(fullDurationMs * distance));\
            ValueAnimator animator = ValueAnimator.ofFloat(mPresence, target);\
            animator.setDuration(duration);\
            animator.setInterpolator(\
                    target > mPresence\
                            ? new DecelerateInterpolator(1.6f)\
                            : new AccelerateInterpolator(1.6f));\
            animator.addUpdateListener(\
                    animation ->\
                            setPresenceInternal(\
                                    (float) animation.getAnimatedValue()));\
            animator.addListener(\
                    new AnimatorListenerAdapter() {\
                        @Override\
                        public void onAnimationEnd(Animator animation) {\
                            if (mPresenceAnimator != animation) return;\
                            mPresenceAnimator = null;\
                            if (target == 0f && mState == STATE_EXITING) {\
                                finishExit();\
                            }\
                        }\
                    });\
            mPresenceAnimator = animator;\
            animator.start();\
        }\
\
        private void animateCompletionTo(\
                float rawTarget, long durationMs, @Nullable Runnable onAnimationEnd) {\
            cancelCompletionAnimator();\
            float target = clamp01(rawTarget);\
            if (Math.abs(target - mCompletion) < 0.001f) {\
                mCompletion = target;\
                invalidate();\
                if (target > 0f\
                        && mState == STATE_COMPLETING\
                        && onAnimationEnd != null) {\
                    onAnimationEnd.run();\
                }\
                return;\
            }\
            ValueAnimator animator = ValueAnimator.ofFloat(mCompletion, target);\
            animator.setDuration(durationMs);\
            animator.setInterpolator(\
                    target > mCompletion\
                            ? new DecelerateInterpolator(1.5f)\
                            : new AccelerateInterpolator(1.5f));\
            animator.addUpdateListener(\
                    animation -> {\
                        mCompletion =\
                                clamp01((float) animation.getAnimatedValue());\
                        invalidate();\
                    });\
            animator.addListener(\
                    new AnimatorListenerAdapter() {\
                        @Override\
                        public void onAnimationEnd(Animator animation) {\
                            if (mCompletionAnimator != animation) return;\
                            mCompletionAnimator = null;\
                            if (target > 0f\
                                    && mState == STATE_COMPLETING\
                                    && onAnimationEnd != null) {\
                                onAnimationEnd.run();\
                            }\
                        }\
                    });\
            mCompletionAnimator = animator;\
            animator.start();\
        }\
\
        private void cancelPresenceAnimator() {\
            if (mPresenceAnimator == null) return;\
            mPresenceAnimator.removeAllUpdateListeners();\
            mPresenceAnimator.removeAllListeners();\
            mPresenceAnimator.cancel();\
            mPresenceAnimator = null;\
        }\
\
        private void cancelCompletionAnimator() {\
            if (mCompletionAnimator == null) return;\
            mCompletionAnimator.removeAllUpdateListeners();\
            mCompletionAnimator.removeAllListeners();\
            mCompletionAnimator.cancel();\
            mCompletionAnimator = null;\
        }\
\
        private void finishExit() {\
            if (mState != STATE_EXITING) return;\
            mState = STATE_HIDDEN;\
            mCompletion = 0f;\
            mRotation = 0f;\
            updateInteractionState();\
            setPresenceInternal(0f);\
            setVisibility(GONE);\
            invalidate();\
        }\
\
        private void setPresenceInternal(float presence) {\
            mPresence = clamp01(presence);\
            setAlpha(mPresence);\
            invalidate();\
            if (mPresenceListener != null) {\
                mPresenceListener.onPresenceChanged(mPresence);\
            }\
        }\
\
        private boolean clipToAddressBarBackground(Canvas canvas) {\
            if (!(getParent() instanceof View parent)) {\
                canvas.clipRect(0f, 0f, getWidth(), getHeight());\
                return getWidth() > 0 && getHeight() > 0;\
            }\
            float left = -getLeft();\
            float top = mBackgroundVerticalInsetPx - getTop();\
            float right = parent.getWidth() - getLeft();\
            float bottom =\
                    parent.getHeight() - mBackgroundVerticalInsetPx - getTop();\
            if (right <= left || bottom <= top) return false;\
            float radius =\
                    Math.min(\
                            mBackgroundCornerRadiusPx,\
                            Math.min(right - left, bottom - top) * 0.5f);\
            mClipPath.reset();\
            mClipPath.addRoundRect(\
                    left,\
                    top,\
                    right,\
                    bottom,\
                    radius,\
                    radius,\
                    Path.Direction.CW);\
            canvas.clipPath(mClipPath);\
            return true;\
        }\
\
        @Override\
        protected void onDraw(Canvas canvas) {\
            super.onDraw(canvas);\
            int saveCount = canvas.save();\
            if (!clipToAddressBarBackground(canvas)) {\
                canvas.restoreToCount(saveCount);\
                return;\
            }\
            int direction =\
                    getLayoutDirection() == LAYOUT_DIRECTION_RTL ? -1 : 1;\
            canvas.translate(\
                    direction * (1f - mPresence) * mSlotWidthPx,\
                    0f);\
            updatePaintColors();\
            float cx = getWidth() * 0.5f;\
            float cy = getHeight() * 0.5f;\
            float radius = Math.min(getWidth(), getHeight()) * 0.31f;\
            if (radius <= 0f) {\
                canvas.restoreToCount(saveCount);\
                return;\
            }\
\
            mRingBounds.set(cx - radius, cy - radius, cx + radius, cy + radius);\
            float gap = RING_GAP_DEGREES * (1f - mCompletion);\
            if (gap <= 0.1f) {\
                canvas.drawOval(mRingBounds, mRingPaint);\
            } else {\
                canvas.drawArc(\
                        mRingBounds,\
                        mRotation + gap * 0.5f,\
                        360f - gap,\
                        false,\
                        mRingPaint);\
            }\
\
            float progress = mCompletion * mCompletion * (3f - 2f * mCompletion);\
            drawMorphedGlyph(canvas, cx, cy, radius, progress);\
            canvas.restoreToCount(saveCount);\
        }\
\
        private void drawMorphedGlyph(\
                Canvas canvas, float cx, float cy, float radius, float progress) {\
            float glyphRadius = radius * 0.82f;\
            float firstStartX = lerp(-0.50f, -0.54f, progress) * glyphRadius;\
            float firstStartY = lerp(-0.50f, 0.02f, progress) * glyphRadius;\
            float firstEndX = lerp(0.50f, -0.16f, progress) * glyphRadius;\
            float firstEndY = lerp(0.50f, 0.42f, progress) * glyphRadius;\
            float secondStartX = lerp(0.50f, -0.16f, progress) * glyphRadius;\
            float secondStartY = lerp(-0.50f, 0.42f, progress) * glyphRadius;\
            float secondEndX = lerp(-0.50f, 0.58f, progress) * glyphRadius;\
            float secondEndY = lerp(0.50f, -0.40f, progress) * glyphRadius;\
            canvas.drawLine(\
                    cx + firstStartX,\
                    cy + firstStartY,\
                    cx + firstEndX,\
                    cy + firstEndY,\
                    mGlyphPaint);\
            canvas.drawLine(\
                    cx + secondStartX,\
                    cy + secondStartY,\
                    cx + secondEndX,\
                    cy + secondEndY,\
                    mGlyphPaint);\
        }\
\
        private static float lerp(float start, float end, float fraction) {\
            return start + (end - start) * fraction;\
        }\
\
        private static float clamp01(float value) {\
            return Math.max(0f, Math.min(1f, value));\
        }\
    }\
    // Alice patch end 0106
' "$path2"
