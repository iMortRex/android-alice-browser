#!/bin/bash
# 地址栏抢占焦点后，阻止 Android 输入框定位逻辑滚动背景网页。

set -e

path1="content/public/android/java/src/org/chromium/content/browser/input/ImeAdapterImpl.java"
path2="components/embedder_support/android/java/src/org/chromium/components/embedder_support/view/ContentView.java"
path3="content/public/android/java/src/org/chromium/content/browser/accessibility/WebContentsAccessibilityImpl.java"
path4="chrome/android/java/src/org/chromium/chrome/browser/toolbar/ToolbarManager.java"
path5="content/public/android/java/src/org/chromium/content_public/browser/ImeAdapter.java"
path6="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/LocationBarMediator.java"

# 检测是否已应用
if grep -q 'Alice patch start 0089' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# ContentView 未持有焦点或正处于搜索页退出阶段时，不请求系统定位编辑框。
sed -i 's|^\( *\)&& ContentFeatureList\.isAccessibilityMagnificationFollowsFocusEnabled()) {$|\1// Alice patch start 0089\n\1\&\& ViewUtils.hasFocus(containerView)\n\1\&\& !mFocusScrollSuppressed\n\1// Alice patch end 0089\n\1\&\& ContentFeatureList.isAccessibilityMagnificationFollowsFocusEnabled()) {|g' "$path1"

sed -i '/^    private boolean mKeyboardSuppressed;$/a\
    // Alice patch start 0089\
    private boolean mFocusScrollSuppressed;\
    private boolean mFocusOnNextTouch;\
    // Alice patch end 0089\
' "$path1"

sed -i '/^    public void setKeyboardSuppressed(boolean suppressed) {$/,/^    }$/ { /^    }$/a\
\
    // Alice patch start 0089\
    @Override\
    public void setFocusScrollSuppressed(boolean suppressed) {\
        mFocusScrollSuppressed = suppressed;\
    }\
    public boolean isFocusScrollSuppressed() {\
        return mFocusScrollSuppressed;\
    }\
    @Override\
    public void requestFocusOnNextTouch() {\
        mFocusOnNextTouch = true;\
    }\
    @Override\
    public boolean consumeFocusOnNextTouch() {\
        boolean pending = mFocusOnNextTouch;\
        mFocusOnNextTouch = false;\
        return pending;\
    }\
    // Alice patch end 0089
; }' "$path1"

# 搜索页退出期间阻止 IME 主动把编辑框滚入视野，避免与滚动锁来回竞争。
sed -i 's|^\( *\)mWebContents\.scrollFocusedEditableNodeIntoView();$|\1// Alice patch start 0089\n\1if (!mFocusScrollSuppressed) mWebContents.scrollFocusedEditableNodeIntoView();\n\1// Alice patch end 0089|' "$path1"

sed -i '/^    void setKeyboardSuppressed(boolean suppressed);$/a\
    // Alice patch start 0089\
    /** Controls automatic IME/focus scrolling while search UI is closing. */\
    void setFocusScrollSuppressed(boolean suppressed);\
    /** Defers page view focus restoration until the next user touch. */\
    void requestFocusOnNextTouch();\
    /** Consumes a pending page view focus request. */\
    boolean consumeFocusOnNextTouch();\
    // Alice patch end 0089\
' "$path5"

sed -i '/^import org\.chromium\.ui\.base\.WindowAndroid;$/i\
// Alice patch start 0089\
import org.chromium.ui.base.ViewUtils;\
// Alice patch end 0089\
' "$path2"

sed -i '/^    private boolean mIgnoreClearFocus;$/a\
    // Alice patch start 0089\
    private boolean mAliceScrollLocked;\
    private boolean mAliceOmniboxFocused;\
    // Alice patch end 0089\
' "$path2"

# Android View 系统通过这两个入口滚动网页；ContentView 未持焦时忽略。
sed -i '/^    public void scrollBy(int x, int y) {$/a\
        // Alice patch start 0089\
        if (mAliceOmniboxFocused\
                || mAliceScrollLocked\
                || !ViewUtils.hasFocus(this)) return;\
        // Alice patch end 0089\
' "$path2"

sed -i '/^    public void scrollTo(int x, int y) {$/a\
        // Alice patch start 0089\
        if (mAliceOmniboxFocused\
                || mAliceScrollLocked\
                || !ViewUtils.hasFocus(this)) return;\
        // Alice patch end 0089\
' "$path2"

sed -i '/^            TraceEvent\.begin("ContentView\.onFocusChanged");$/a\
            // Alice patch start 0089\
            if (!gainFocus) {\
                lockAliceScrollOnFocusLoss();\
            }\
            // Alice patch end 0089\
' "$path2"

sed -i '/^    public void onWindowFocusChanged(boolean hasWindowFocus) {$/a\
        // Alice patch start 0089\
        if (!hasWindowFocus) {\
            lockAliceScrollOnFocusLoss();\
        }\
        // Alice patch end 0089\
' "$path2"

sed -i '/^    public boolean onTouchEvent(MotionEvent event) {$/i\
    @Override\
    public boolean requestRectangleOnScreen(Rect rectangle) {\
        // Alice patch start 0089\
        if (mAliceScrollLocked) return false;\
        // Alice patch end 0089\
        return super.requestRectangleOnScreen(rectangle);\
    }\
\
    @Override\
    public boolean requestRectangleOnScreen(Rect rectangle, boolean immediate) {\
        // Alice patch start 0089\
        if (mAliceScrollLocked) return false;\
        // Alice patch end 0089\
        return super.requestRectangleOnScreen(rectangle, immediate);\
    }\
\
    @Override\
    public boolean requestRectangleOnScreen(\
            Rect rectangle, boolean immediate, int requestSource) {\
        // Alice patch start 0089\
        if (mAliceScrollLocked) return false;\
        // Alice patch end 0089\
        return super.requestRectangleOnScreen(rectangle, immediate, requestSource);\
    }\
\
    @Override\
    public boolean dispatchTouchEvent(MotionEvent event) {\
        // Alice patch start 0089\
        if (event.getActionMasked() == MotionEvent.ACTION_DOWN) {\
            if (consumeAliceFocusOnNextTouch()) {\
                requestFocus();\
            }\
            releaseAliceScrollLock();\
        }\
        // Alice patch end 0089\
        return super.dispatchTouchEvent(event);\
    }\
\
' "$path2"

sed -i '$i\
    // Alice patch start 0089\
    private void lockAliceScrollOnFocusLoss() {\
        setAliceFocusScrollSuppressed(true);\
        if (mAliceScrollLocked) return;\
        mAliceScrollLocked = true;\
    }\
\
    private void releaseAliceScrollLock() {\
        if (!mAliceScrollLocked) return;\
        mAliceScrollLocked = false;\
        setAliceFocusScrollSuppressed(false);\
    }\
\
    private void setAliceFocusScrollSuppressed(boolean suppressed) {\
        if (!hasValidWebContents()) return;\
        ImeAdapter adapter = ImeAdapter.fromWebContents(assertNonNull(mWebContents));\
        if (adapter != null) adapter.setFocusScrollSuppressed(suppressed);\
    }\
\
    private boolean consumeAliceFocusOnNextTouch() {\
        if (!hasValidWebContents()) return false;\
        ImeAdapter adapter = ImeAdapter.fromWebContents(assertNonNull(mWebContents));\
        return adapter != null \&\& adapter.consumeFocusOnNextTouch();\
    }\
\
    // Alice patch end 0089\
' "$path2"

sed -i '$i\
    // Alice patch start 0089\
    public void setAliceOmniboxFocused(boolean focused) {\
        mAliceOmniboxFocused = focused;\
        if (focused) {\
            lockAliceScrollOnFocusLoss();\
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
        WebContents aliceWebContents = mDelegate.getWebContents();\
        ImeAdapterImpl aliceImeAdapter =\
                aliceWebContents == null ? null : ImeAdapterImpl.fromWebContents(aliceWebContents);\
        if (aliceImeAdapter != null \&\& aliceImeAdapter.isFocusScrollSuppressed()) return false;\
        // Alice patch end 0089\
' "$path3"

sed -i '/^import org\.chromium\.components\.embedder_support\.contextmenu\.ContextMenuPopulatorFactory;$/i\
// Alice patch start 0089\
import org.chromium.components.embedder_support.view.ContentView;\
// Alice patch end 0089\
' "$path4"

sed -i '/^import org\.chromium\.content_public\.browser\.WebContents;$/i\
// Alice patch start 0089\
import org.chromium.content_public.browser.ImeAdapter;\
// Alice patch end 0089\
' "$path6"

sed -i '/^    private void focusCurrentTab() {$/,/^    }$/c\
    private void focusCurrentTab() {\
        // Alice patch start 0089\
        if (mLocationBarDataProvider.hasTab()) {\
            WebContents webContents = assumeNonNull(mLocationBarDataProvider.getTab()).getWebContents();\
            if (webContents != null) {\
                ImeAdapter adapter = ImeAdapter.fromWebContents(webContents);\
                if (adapter != null) adapter.requestFocusOnNextTouch();\
            }\
        }\
        // Alice patch end 0089\
    }\
' "$path6"

sed -i '/^    public void onUrlFocusChange(boolean hasFocus) {$/a\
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
' "$path4"
