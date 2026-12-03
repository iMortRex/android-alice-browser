#!/bin/bash
# 地址栏抢占焦点后，阻止 Android 输入框定位逻辑滚动背景网页。

set -e

path1="content/public/android/java/src/org/chromium/content/browser/input/ImeAdapterImpl.java"
path2="components/embedder_support/android/java/src/org/chromium/components/embedder_support/view/ContentView.java"
path3="content/public/android/java/src/org/chromium/content/browser/accessibility/WebContentsAccessibilityImpl.java"
path4="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/LocationBarMediator.java"
path5="chrome/android/java/src/org/chromium/chrome/browser/toolbar/ToolbarManager.java"

# 检测是否已应用
if grep -q 'Alice patch start 0089' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# ContentView 未持有焦点时，不请求系统把网页编辑框滚入可视区。
sed -i 's|^\( *\)&& ContentFeatureList\.isAccessibilityMagnificationFollowsFocusEnabled()) {$|\1// Alice patch start 0089\n\1\&\& ViewUtils.hasFocus(containerView)\n\1// Alice patch end 0089\n\1\&\& ContentFeatureList.isAccessibilityMagnificationFollowsFocusEnabled()) {|g' "$path1"

sed -i '/^import org\.chromium\.ui\.base\.WindowAndroid;$/i\
// Alice patch start 0089\
import org.chromium.ui.base.ViewUtils;\
// Alice patch end 0089\
' "$path2"

sed -i '/^import android\.view\.ViewStructure;$/a\
// Alice patch start 0089\
import android.view.ViewTreeObserver;\
// Alice patch end 0089\
' "$path2"

sed -i '/^    private boolean mIgnoreClearFocus;$/a\
    // Alice patch start 0089\
    private boolean mAliceScrollLocked;\
    private boolean mAliceOmniboxFocused;\
    private int mAliceLockedScrollX;\
    private int mAliceLockedScrollY;\
    private final ViewTreeObserver.OnPreDrawListener mAliceScrollLockListener =\
            this::restoreAliceScrollOnFocusLoss;\
    // Alice patch end 0089\
' "$path2"

# Android View 系统通过这两个入口滚动网页；ContentView 未持焦时忽略。
sed -i '/^    public void scrollBy(int x, int y) {$/a\
        // Alice patch start 0089\
        if (mAliceOmniboxFocused || !ViewUtils.hasFocus(this)) return;\
        // Alice patch end 0089\
' "$path2"

sed -i '/^    public void scrollTo(int x, int y) {$/a\
        // Alice patch start 0089\
        if (mAliceOmniboxFocused || !ViewUtils.hasFocus(this)) return;\
        // Alice patch end 0089\
' "$path2"

sed -i '/^            TraceEvent\.begin("ContentView\.onFocusChanged");$/a\
            // Alice patch start 0089\
            if (gainFocus \&\& !mAliceOmniboxFocused) {\
                restoreAliceScrollOnFocusLoss();\
                releaseAliceScrollLock();\
            } else if (!gainFocus) {\
                lockAliceScrollOnFocusLoss();\
            }\
            // Alice patch end 0089\
' "$path2"

sed -i '$i\
    // Alice patch start 0089\
    private void lockAliceScrollOnFocusLoss() {\
        if (mAliceScrollLocked) return;\
        RenderCoordinates coordinates = getRenderCoordinates();\
        if (coordinates == null) return;\
        mAliceLockedScrollX = coordinates.getScrollXPixInt();\
        mAliceLockedScrollY = coordinates.getScrollYPixInt();\
        mAliceScrollLocked = true;\
        ViewTreeObserver observer = getViewTreeObserver();\
        if (observer.isAlive()) observer.addOnPreDrawListener(mAliceScrollLockListener);\
    }\
\
    private boolean restoreAliceScrollOnFocusLoss() {\
        if (!mAliceScrollLocked) return true;\
        RenderCoordinates coordinates = getRenderCoordinates();\
        EventForwarder forwarder = getEventForwarder();\
        if (coordinates != null\
                \&\& forwarder != null\
                \&\& (coordinates.getScrollXPixInt() != mAliceLockedScrollX\
                        || coordinates.getScrollYPixInt() != mAliceLockedScrollY)) {\
            forwarder.scrollTo(mAliceLockedScrollX, mAliceLockedScrollY);\
        }\
        return true;\
    }\
\
    private void releaseAliceScrollLock() {\
        if (!mAliceScrollLocked) return;\
        mAliceScrollLocked = false;\
        ViewTreeObserver observer = getViewTreeObserver();\
        if (observer.isAlive()) observer.removeOnPreDrawListener(mAliceScrollLockListener);\
    }\
    // Alice patch end 0089\
' "$path2"

sed -i '$i\
    // Alice patch start 0089\
    public void setAliceOmniboxFocused(boolean focused) {\
        mAliceOmniboxFocused = focused;\
        if (focused) {\
            lockAliceScrollOnFocusLoss();\
        } else {\
            restoreAliceScrollOnFocusLoss();\
            releaseAliceScrollLock();\
        }\
    }\
    // Alice patch end 0089\
' "$path2"

sed -i '/^import org\.chromium\.ui\.base\.WindowAndroid;$/i\
// Alice patch start 0089\
import org.chromium.ui.base.ViewUtils;\
// Alice patch end 0089\
' "$path3"

# 无障碍节点定位同样不得在 ContentView 未持焦时滚动背景网页。
sed -i '/^    private boolean scrollToMakeNodeVisible(int virtualViewId) {$/a\
        // Alice patch start 0089\
        if (mView != null \&\& !ViewUtils.hasFocus(mView)) return false;\
        // Alice patch end 0089\
' "$path3"

# 搜索框退出时不自动重新聚焦网页，避免再次触发编辑框定位。
sed -i '/^    private void focusCurrentTab() {$/a\
        // Alice patch start 0089\
        if (true) return;\
        // Alice patch end 0089\
' "$path4"

sed -i '/^import org\.chromium\.components\.embedder_support\.contextmenu\.ContextMenuPopulatorFactory;$/i\
// Alice patch start 0089\
import org.chromium.components.embedder_support.view.ContentView;\
// Alice patch end 0089\
' "$path5"

sed -i '/^        mIsUrlBarFocusedForSceneLayer = hasFocus;$/a\
        // Alice patch start 0089\
        Tab aliceFocusedTab = mActivityTabProvider.get();\
        WebContents aliceFocusedWebContents =\
                aliceFocusedTab != null ? aliceFocusedTab.getWebContents() : null;\
        if (aliceFocusedWebContents != null\
                \&\& aliceFocusedWebContents.getViewAndroidDelegate() != null) {\
            View aliceContentView =\
                    aliceFocusedWebContents\
                            .getViewAndroidDelegate()\
                            .getContainerView();\
            if (aliceContentView instanceof ContentView) {\
                ((ContentView) aliceContentView).setAliceOmniboxFocused(hasFocus);\
            }\
        }\
        // Alice patch end 0089\
' "$path5"
