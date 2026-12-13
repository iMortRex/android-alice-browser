#!/bin/bash
# 横滑动画期间抑制工具栏子控件点击，同时允许新手势继续横滑接管动画。

set -e

path1="chrome/android/java/src/org/chromium/chrome/browser/compositor/layouts/LayoutManagerImpl.java"
path2="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/ToolbarControlContainer.java"
path3="chrome/android/java/src/org/chromium/chrome/browser/compositor/layouts/ToolbarSwipeLayout.java"

# 检测是否已应用
if grep -q 'Alice patch start 0098' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

sed -i '/^    private boolean mIsNewEventFilter;$/a\
    // Alice patch start 0098\
    private boolean mAliceToolbarSwipeGestureInProgress;\
    // Alice patch end 0098' "$path1"

sed -i '/^    private boolean mIsCompositorInitialized;$/a\
    // Alice patch start 0098\
    private boolean mAliceToolbarSwipeUpForwarded;\
    private boolean mAliceToolbarSwipeDownForwarded;\
    // Alice patch end 0098' "$path2"

sed -i 's|^            if (mToolbar != null \&\& mToolbar.shouldIgnoreSwipeGesture()) return false;$|            // Alice patch start 0098\
            if (!mAliceSwipeColorLocked\
                    \&\& mToolbar != null\
                    \&\& mToolbar.shouldIgnoreSwipeGesture()) return false;\
            // Alice patch end 0098|' "$path2"

sed -i '/^    private final Runnable mAliceSwipeFramePump = this::runAliceSwipeFramePump;$/a\
    // Alice patch start 0098\
    private @Nullable CompositorAnimator mAliceSwipeBounceAnimation;\
    private float mAliceSwipeReleaseVelocity;\
    private static final float ALICE_SWIPE_SETTLE_MIN_MS = 96f;\
    private static final float ALICE_SWIPE_SETTLE_MAX_MS = ANIMATION_SPEED_SCREEN_MS * 0.64f;\
    private static final float ALICE_SWIPE_MIN_SETTLE_VELOCITY_SCREENS_PER_SECOND = 1.25f;\
    // Alice patch end 0098' "$path3"

sed -i '/^    public void swipeStarted(long time, @ScrollDirection int direction, float x, float y) {$/,/^        boolean dragFromLeftEdge = direction == ScrollDirection.RIGHT;$/c\
    public void swipeStarted(long time, @ScrollDirection int direction, float x, float y) {\
        if (mTabModelSelector == null || direction == ScrollDirection.DOWN) return;\
        // Alice patch start 0098\
        mContentContainer.removeCallbacks(mAliceDeferredDoneHiding);\
        mAliceDoneHidingDeferred = false;\
        mAliceDoneHidingReady = false;\
        mAliceSwipeReleaseVelocity = 0f;\
        if (mToTab != null) {\
            CompositorAnimator alicePreviousAnimation = mAliceSwipeBounceAnimation;\
            mAliceSwipeBounceAnimation = null;\
            if (alicePreviousAnimation != null) alicePreviousAnimation.cancel();\
            int alicePreviousTargetTabId = mNextTabId;\
            mToTab = null;\
            if (alicePreviousTargetTabId != Tab.INVALID_TAB_ID) {\
                TabModelUtils.selectTabById(\
                        mTabModelSelector, alicePreviousTargetTabId, TabSelectionType.FROM_USER);\
            }\
        }\
        // Alice patch end 0098\
\
        boolean dragFromLeftEdge = direction == ScrollDirection.RIGHT;' "$path3"

sed -i '/^        mNextTabId = mToTab.getId();$/ { n; s|^        startHiding();$|        // Alice patch start 0098\
        // 回弹结束后再开始隐藏，允许新手势中断当前动画。\
        // Alice patch end 0098|; }' "$path3"

sed -i '/^    private void doTabSwitchAnimation(float start, float end, long duration) {$/i\
    // Alice patch start 0098\
    private long calculateAliceSwipeSettleDuration(float start, float end) {\
        float aliceDistance = Math.abs(end - start);\
        if (aliceDistance < 0.5f) return 0;\
        float aliceMinVelocity =\
                getWidth() * ALICE_SWIPE_MIN_SETTLE_VELOCITY_SCREENS_PER_SECOND;\
        float aliceVelocity =\
                Math.max(Math.abs(mAliceSwipeReleaseVelocity), aliceMinVelocity);\
        // DecelerateInterpolator starts at twice the average speed.\
        float aliceDurationMs = 2f * aliceDistance * 1000f / aliceVelocity;\
        return (long)\
                MathUtils.clamp(\
                        aliceDurationMs,\
                        ALICE_SWIPE_SETTLE_MIN_MS,\
                        ALICE_SWIPE_SETTLE_MAX_MS);\
    }\
    // Alice patch end 0098' "$path3"

sed -i '/^    private void doTabSwitchAnimation(float start, float end, long duration) {$/a\
        // Alice patch start 0098\
        CompositorAnimator alicePreviousAnimation = mAliceSwipeBounceAnimation;\
        mAliceSwipeBounceAnimation = null;\
        if (alicePreviousAnimation != null) alicePreviousAnimation.cancel();\
        // Alice patch end 0098' "$path3"

sed -i 's|^        float start = mOffsetTarget;$|        // Alice patch start 0098\
        float start = mOffset;\
        // Alice patch end 0098|; s|^        long duration = (long) (ANIMATION_SPEED_SCREEN_MS \* Math.abs(start - end) / getWidth());$|        // Alice patch start 0098\
        long duration = calculateAliceSwipeSettleDuration(start, end);\
        // Alice patch end 0098|' "$path3"

sed -i '/^        \/\/ Use the velocity to add on final step which simulate a fling.$/i\
        // Alice patch start 0098\
        mAliceSwipeReleaseVelocity = vx;\
        // Alice patch end 0098' "$path3"

sed -i 's|^        updateAliceToolbarThemeColor(Math.abs(mOffsetTarget) / getWidth());$|        // Alice patch start 0098\
        updateAliceToolbarThemeColor(Math.abs(mOffset) / getWidth());\
        // Alice patch end 0098|' "$path3"

sed -i '/^        CompositorAnimator offsetAnimation =$/i\
        // Alice patch start 0098' "$path3"

sed -i '/^        offsetAnimation.addUpdateListener($/i\
        offsetAnimation.setInterpolator(Interpolators.DECELERATE_INTERPOLATOR);\
        // Alice patch end 0098' "$path3"

sed -i '/^            updateAliceToolbarThemeColor(Math.abs(end) \/ getWidth());$/a\
            // Alice patch start 0098\
            if (!isStartingToHide()) startHiding();\
            requestUpdate();\
            // Alice patch end 0098' "$path3"

sed -i '/^        offsetAnimation.addListener($/,/^        });$/ s|^                    public void onAnimationEnd(Animator animation) {$|                    public void onAnimationEnd(Animator animation) {\
                        // Alice patch start 0098\
                        if (mAliceSwipeBounceAnimation != animation) return;\
                        mAliceSwipeBounceAnimation = null;\
                        // Alice patch end 0098|' "$path3"

sed -i '/^    private void doTabSwitchAnimation/,/^    }$/ s|^        startAliceSwipeFramePump();$|        // Alice patch start 0098\
        mAliceSwipeBounceAnimation = offsetAnimation;\
        // Alice patch end 0098\
        startAliceSwipeFramePump();|' "$path3"

sed -i '/^                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM$/i\
                        // Alice patch start 0098\
                        if (!isStartingToHide()) startHiding();\
                        requestUpdate();\
                        // Alice patch end 0098' "$path3"

sed -i '/^        int toTabId = !dragFromLeftEdge ? rightTabId : leftTabId;$/a\
        // Alice patch start 0098\
        mFromTab = dragFromLeftEdge ? mRightTab : mLeftTab;\
        // Alice patch end 0098' "$path3"

sed -i '/^    public boolean onTouchEvent(MotionEvent event) {$/a\
        int action = event.getActionMasked();\
        // Alice patch start 0098\
        if (mAliceToolbarSwipeUpForwarded) {\
            if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {\
                mAliceToolbarSwipeUpForwarded = false;\
            }\
            return true;\
        }\
        if (mAliceSwipeColorLocked) {\
            if (action == MotionEvent.ACTION_DOWN\
                    \&\& !mAliceToolbarSwipeDownForwarded\
                    \&\& mSwipeGestureListener != null) {\
                mSwipeGestureListener.onTouchEvent(event);\
            } else if (action != MotionEvent.ACTION_DOWN\
                    \&\& mSwipeGestureListener != null) {\
                mSwipeGestureListener.onTouchEvent(event);\
            }\
            mAliceToolbarSwipeDownForwarded = false;\
            return true;\
        }\
        // Alice patch end 0098' "$path2"

sed -i '/^    public boolean onInterceptTouchEvent(MotionEvent event) {$/a\
        int aliceAction = event.getActionMasked();\
        // Alice patch start 0098\
        if (aliceAction == MotionEvent.ACTION_DOWN) {\
            mAliceToolbarSwipeUpForwarded = false;\
            mAliceToolbarSwipeDownForwarded = false;\
            if (mAliceSwipeColorLocked) {\
                if (mSwipeGestureListener != null) {\
                    mSwipeGestureListener.onTouchEvent(event);\
                    mAliceToolbarSwipeDownForwarded = true;\
                }\
                return true;\
            }\
        } else if (mAliceSwipeColorLocked) {\
            if (aliceAction == MotionEvent.ACTION_UP\
                    || aliceAction == MotionEvent.ACTION_CANCEL) {\
                if (mSwipeGestureListener != null) {\
                    mSwipeGestureListener.onTouchEvent(event);\
                }\
                mAliceToolbarSwipeUpForwarded = true;\
                return true;\
            }\
        }\
        // Alice patch end 0098' "$path2"

sed -i '/^    public boolean onTouchEvent(MotionEvent e) {$/,/^    }$/c\
    public boolean onTouchEvent(MotionEvent e) {\
        int action = e.getActionMasked();\
        // Alice patch start 0098\
        if (mAliceToolbarSwipeGestureInProgress\
                \&\& getActiveLayoutType() != LayoutType.TOOLBAR_SWIPE) {\
            if (action == MotionEvent.ACTION_DOWN) {\
                mAliceToolbarSwipeGestureInProgress = false;\
            } else {\
                if (action == MotionEvent.ACTION_UP\
                        || action == MotionEvent.ACTION_CANCEL) {\
                    mAliceToolbarSwipeGestureInProgress = false;\
                }\
                mIsNewEventFilter = false;\
                return true;\
            }\
        }\
        // Alice patch end 0098\
        if (mActiveEventFilter == null) return false;\
\
        // Make sure the first event through the filter is an ACTION_DOWN.\
        if (mIsNewEventFilter \&\& action != MotionEvent.ACTION_DOWN) {\
            MotionEvent downEvent = MotionEvent.obtain(e);\
            downEvent.setAction(MotionEvent.ACTION_DOWN);\
            if (!onTouchEventInternal(downEvent)) return false;\
        }\
        mIsNewEventFilter = false;\
\
        boolean consumed = onTouchEventInternal(e);\
        // Alice patch start 0098\
        if (getActiveLayoutType() == LayoutType.TOOLBAR_SWIPE) {\
            mAliceToolbarSwipeGestureInProgress = true;\
        }\
        if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {\
            mAliceToolbarSwipeGestureInProgress = false;\
        }\
        // Alice patch end 0098\
        return consumed;\
    }' "$path1"
