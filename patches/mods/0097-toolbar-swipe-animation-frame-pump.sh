#!/bin/bash
# 工具栏横滑帧调度：回弹期间持续请求下一帧，并把 WebView 移除推迟到触摸
# 回调之后，避免首帧焦点/输入法重连阻塞。

set -e

path1="chrome/android/java/src/org/chromium/chrome/browser/compositor/layouts/ToolbarSwipeLayout.java"
path2="chrome/android/java/src/org/chromium/chrome/browser/compositor/CompositorViewHolder.java"

# 检测是否已应用
if grep -q 'Alice patch start 0097' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

sed -i '/^    private boolean mContentOverlayVisiblity = true;$/a\
    // Alice patch start 0097\
    private boolean mAliceToolbarSwipeContentDetachPosted;\
    // Alice patch end 0097' "$path2"

sed -i '/^    public void setContentOverlayVisibility(boolean show, boolean canBeFocusable) {$/,/^    }$/c\
    public void setContentOverlayVisibility(boolean show, boolean canBeFocusable) {\
        if (show != mContentOverlayVisiblity || canBeFocusable != mCanBeFocusable) {\
            mContentOverlayVisiblity = show;\
            mCanBeFocusable = canBeFocusable;\
            // Alice patch start 0097\
            if (!show\
                    \&\& !mAliceToolbarSwipeContentDetachPosted\
                    \&\& mLayoutManager != null\
                    \&\& mLayoutManager.getActiveLayoutType()\
                            == org.chromium.chrome.browser.layouts.LayoutType.TOOLBAR_SWIPE) {\
                mAliceToolbarSwipeContentDetachPosted = true;\
                post(\
                        () -> {\
                            mAliceToolbarSwipeContentDetachPosted = false;\
                            if (!mContentOverlayVisiblity) {\
                                updateContentOverlayVisibility(false);\
                            }\
                        });\
                return;\
            }\
            // Alice patch end 0097\
            updateContentOverlayVisibility(mContentOverlayVisiblity);\
        }\
    }' "$path2"

sed -i '/^    private final Runnable mForceLayoutUpdateAndCaptureRunnable;$/a\
    // Alice patch start 0097\
    private final LayoutManager mLayoutManager;\
    private static final long ALICE_SWIPE_DONE_HIDING_DELAY_MS = 32;\
    private static final int ALICE_SWIPE_FRAME_PUMP_SETTLE_FRAMES = 6;\
    private boolean mAliceDoneHidingDeferred;\
    private boolean mAliceDoneHidingReady;\
    private boolean mAliceSwipeFramePumpRunning;\
    private int mAliceSwipeFramePumpSettleFrames;\
    private final Runnable mAliceDeferredDoneHiding = this::runAliceDeferredDoneHiding;\
    private final Runnable mAliceSwipeFramePump = this::runAliceSwipeFramePump;\
    // Alice patch end 0097' "$path1"

sed -i '/^        mContentContainer = contentContainer;$/a\
        // Alice patch start 0097\
        mLayoutManager = layoutManager;\
        // Alice patch end 0097' "$path1"

sed -i '/^    private void prepareLayoutTabForSwipe(LayoutTab layoutTab, boolean anonymizeToolbar) {$/i\
    // Alice patch start 0097\
    private void runAliceSwipeFramePump() {\
        if (!mAliceSwipeFramePumpRunning) return;\
        if (mLayoutManager.getActiveLayoutType() != LayoutType.TOOLBAR_SWIPE) {\
            stopAliceSwipeFramePump();\
            return;\
        }\
        if (mAliceSwipeFramePumpSettleFrames > 0\
                || mAliceSwipeBounceAnimation != null\
                || Math.abs(mOffset - mOffsetTarget) >= 0.1f) {\
            requestUpdate();\
        }\
        if (mAliceSwipeFramePumpSettleFrames > 0\
                \&\& --mAliceSwipeFramePumpSettleFrames == 0) {\
            mAliceSwipeFramePumpRunning = false;\
            return;\
        }\
        mContentContainer.postOnAnimation(mAliceSwipeFramePump);\
    }\
\
    private void startAliceSwipeFramePump() {\
        if (mAliceSwipeFramePumpRunning) return;\
        mAliceSwipeFramePumpSettleFrames = 0;\
        mAliceSwipeFramePumpRunning = true;\
        mContentContainer.postOnAnimation(mAliceSwipeFramePump);\
    }\
\
    private void settleAliceSwipeFramePump() {\
        if (!mAliceSwipeFramePumpRunning) return;\
        mAliceSwipeFramePumpSettleFrames = ALICE_SWIPE_FRAME_PUMP_SETTLE_FRAMES;\
    }\
\
    private void runAliceDeferredDoneHiding() {\
        if (!mAliceDoneHidingDeferred) return;\
        mAliceDoneHidingReady = true;\
        doneHiding();\
    }\
\
    private void stopAliceSwipeFramePump() {\
        mAliceSwipeFramePumpSettleFrames = 0;\
        mAliceDoneHidingDeferred = false;\
        mAliceDoneHidingReady = false;\
        mContentContainer.removeCallbacks(mAliceDeferredDoneHiding);\
        if (!mAliceSwipeFramePumpRunning) return;\
        mAliceSwipeFramePumpRunning = false;\
        mContentContainer.removeCallbacks(mAliceSwipeFramePump);\
    }\
    // Alice patch end 0097\
\
' "$path1"

sed -i '/^        offsetAnimation.start();$/i\
        // Alice patch start 0097\
        startAliceSwipeFramePump();\
        // Alice patch end 0097' "$path1"

sed -i '/^    private void prepareSwipeTabAnimation($/,/^    }$/ s|^        requestUpdate();$|        // Alice patch start 0097\
        // 手势开始时先让帧泵跑起来，按住期间也不要丢掉 Choreographer 的 VSync 相位。\
        startAliceSwipeFramePump();\
        // Alice patch end 0097\
\
        requestUpdate();|' "$path1"

sed -i '/^    public void doneHiding() {$/a\
        // Alice patch start 0097\
        if (!mAliceDoneHidingDeferred) {\
            mAliceDoneHidingDeferred = true;\
            settleAliceSwipeFramePump();\
            mContentContainer.removeCallbacks(mAliceDeferredDoneHiding);\
            mContentContainer.postOnAnimationDelayed(\
                    mAliceDeferredDoneHiding, ALICE_SWIPE_DONE_HIDING_DELAY_MS);\
            return;\
        }\
        if (!mAliceDoneHidingReady) return;\
        // Alice patch end 0097\
        // Alice patch start 0097\
        mAliceDoneHidingDeferred = false;\
        mAliceDoneHidingReady = false;\
        // Alice patch end 0097' "$path1"

sed -i '/^    private void init() {$/a\
        // Alice patch start 0097\
        stopAliceSwipeFramePump();\
        // Alice patch end 0097' "$path1"

sed -i '/^    public void destroy() {$/a\
        // Alice patch start 0097\
        stopAliceSwipeFramePump();\
        // Alice patch end 0097' "$path1"
