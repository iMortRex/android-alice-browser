#!/bin/bash
# 修复视频 PiP 放大后画面仍停留在旧尺寸、右下角露出大片空白。
# 让 PiP 合成视图改用 TextureView 随 Activity 窗口缩放，并按当前屏幕宽高过滤关闭阶段的整屏布局。

set -e

# 目标文件路径
path1="chrome/android/java/src/org/chromium/chrome/browser/media/PictureInPictureActivity.java"

# 检测是否已应用
if grep -q 'Alice patch start 0113' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 不再缓存固定的宽度阈值，改为在布局回调中读取当前屏幕尺寸。
sed -i '/^    \/\/ Maximum pip width, in pixels, to prevent resizes that are too big\.$/,/^    private int mMaxWidth;$/c\
    // Alice patch start 0113\
    // PiP resize filtering uses the current display dimensions in the layout listener.\
    // Alice patch end 0113
' "$path1"

# SurfaceView 的独立 Surface 在部分设备的 PiP 缩放过程中不会同步铺满窗口。
# supportsOpacity 会让 CompositorViewImpl 选择随 Activity 视图缩放的 TextureView。
sed -i '/^        \/\/ Compute a somewhat arbitrary cut-off of 90% of the window/,/^                        this, getWindowAndroid(), new ThinWebViewConstraints());$/c\
        // Alice patch start 0113\
        ThinWebViewConstraints constraints = new ThinWebViewConstraints();\
        // Keep PiP in the activity view hierarchy so resizing follows the PiP window.\
        constraints.supportsOpacity = true;\
        CompositorView compositorView =\
                CompositorViewFactory.create(this, getWindowAndroid(), constraints);\
        // Alice patch end 0113
' "$path1"

# 只有宽高同时接近整屏时才视为关闭 PiP 时的异常布局；放大后的 PiP 可能超过屏幕宽度的 95%。
sed -i '/^                            \/\/ On close, sometimes we get a size update that.s almost the entire$/,/^                            onViewSizeChanged(width, bottom - top);$/c\
                            // Alice patch start 0113\
                            // A valid PiP can exceed 95% of display width. Ignore only sizes that\
                            // nearly fill the display in both dimensions.\
                            final int width = right - left;\
                            final int height = bottom - top;\
                            final int displayWidth =\
                                    assumeNonNull(getWindowAndroid())\
                                            .getDisplay()\
                                            .getDisplayWidth();\
                            final int displayHeight =\
                                    assumeNonNull(getWindowAndroid())\
                                            .getDisplay()\
                                            .getDisplayHeight();\
                            if (width > displayWidth * 0.95\
                                    \&\& height > displayHeight * 0.95) {\
                                return;\
                            }\
\
                            onViewSizeChanged(width, height);\
                            // Alice patch end 0113
' "$path1"
