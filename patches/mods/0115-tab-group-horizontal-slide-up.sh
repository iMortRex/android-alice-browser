#!/bin/bash
# 横向牌堆：两个管理页互切时，旧卡片先向上退出，新卡片再从上方落下。
# 依赖 0036-tab-switcher-horizontal.sh。

set -e

path1="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/HubPaneHostMediator.java"
path2="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/swipe/HubPaneSwipeAnimator.java"

# 检测是否已应用
if grep -q 'Alice patch start 0115' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 在切换根视图前记录其所属页面，不占用普通 View tag。
sed -i '/^        int newPaneId = pane\.getPaneId();$/a\
        // Alice patch start 0115\
        view.setTag(R.id.pane_frame, newPaneId);\
        // Alice patch end 0115' "$path1"

# 直接在按钮动画入口选择位移轴，手势拖动和松手动画保持原样。
sed -i '/^import org\.chromium\.ui\.animation\.AnimationHandler;$/i\
// Alice patch start 0115\
import org.chromium.chrome.browser.hub.HubAnimationConstants;\
import org.chromium.chrome.browser.hub.PaneId;\
import org.chromium.chrome.browser.hub.R;\
// Alice patch end 0115
/^    public void animateSlideTransition($/,/^    }$/ {
/^        int containerWidth = container\.getWidth();$/,/^        animatorSet\.playTogether(slideOut, slideIn);$/c\
        // Alice patch start 0115\
        Object from = oldRootView.getTag(R.id.pane_frame);\
        Object to = newRootView.getTag(R.id.pane_frame);\
        boolean toGroups = Objects.equals(from, PaneId.TAB_SWITCHER)\
                && Objects.equals(to, PaneId.TAB_GROUPS);\
        boolean toTabs = Objects.equals(from, PaneId.TAB_GROUPS)\
                && Objects.equals(to, PaneId.TAB_SWITCHER);\
        boolean vertical = (toGroups || toTabs) && HubAnimationConstants.isAliceHorizontalStyle();\
        int distance = vertical ? container.getHeight() : container.getWidth();\
        if (distance <= 0) {\
            if (vertical) {\
                container.removeView(oldRootView);\
                tryAddViewToContainer(container, newRootView);\
            }\
            onAnimationEnd.run();\
            return;\
        }\
        AnimatorSet animatorSet = new AnimatorSet();\
        oldRootView.setTranslationX(0f);\
        if (vertical) {\
            newRootView.setTranslationX(0f);\
            oldRootView.setTranslationY(0f);\
            newRootView.setTranslationY(-distance);\
            ValueAnimator slideOut =\
                    ObjectAnimator.ofFloat(oldRootView, View.TRANSLATION_Y, 0f, -distance);\
            ValueAnimator slideIn =\
                    ObjectAnimator.ofFloat(newRootView, View.TRANSLATION_Y, -distance, 0f);\
            slideOut.setDuration(PANE_SLIDE_ANIMATION_DURATION_MS / 2);\
            slideIn.setDuration(PANE_SLIDE_ANIMATION_DURATION_MS / 2);\
            if (progressCallback != null) {\
                slideOut.addUpdateListener(a -> progressCallback.onProgress(\
                        a.getAnimatedFraction() * 0.5f, !isLeftToRight));\
                slideIn.addUpdateListener(a -> progressCallback.onProgress(\
                        0.5f + a.getAnimatedFraction() * 0.5f, !isLeftToRight));\
            }\
            animatorSet.playSequentially(slideOut, slideIn);\
        } else {\
            float end = isLeftToRight ? distance : -distance;\
            newRootView.setTranslationX(-end);\
            ValueAnimator slideOut = ObjectAnimator.ofFloat(oldRootView, View.TRANSLATION_X, 0f, end);\
            Animator slideIn = ObjectAnimator.ofFloat(newRootView, View.TRANSLATION_X, -end, 0f);\
            slideOut.setDuration(PANE_SLIDE_ANIMATION_DURATION_MS);\
            slideIn.setDuration(PANE_SLIDE_ANIMATION_DURATION_MS);\
            if (progressCallback != null) {\
                addProgressListener(slideOut, distance, !isLeftToRight, progressCallback);\
            }\
            animatorSet.playTogether(slideOut, slideIn);\
        }\
        tryAddViewToContainer(container, newRootView);\
        // Alice patch end 0115
/^                        newRootView\.setTranslationX(0);$/a\
                        // Alice patch start 0115\
                        if (vertical) {\
                            oldRootView.setTranslationY(0f);\
                            newRootView.setTranslationY(0f);\
                        }\
                        // Alice patch end 0115
}' "$path2"
