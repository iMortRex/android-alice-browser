#!/bin/bash
# 移除标签预览图的三处额外减半，避免预览图二次降采样。

set -e

path1="chrome/browser/android/compositor/tab_content_manager.cc"
path2="chrome/browser/thumbnail/cc/jpeg_thumbnail_helper.cc"
path3="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabContentManager.java"

# 检测是否已应用
if grep -q 'Alice patch start 0090' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 网页截图回传给 Java 时保留完整分辨率。
sed -i 's|^  SendThumbnailToJava(std::move(callback), /\*need_downsampling=\*/true,$|  // Alice patch start 0090\n  SendThumbnailToJava(std::move(callback), /*need_downsampling=*/false,\n  // Alice patch end 0090|' "$path1"

# 写入磁盘 JPEG 前不再把宽高各缩小一半。
sed -i 's|^  constexpr int kScale = 2;$|  // Alice patch start 0090\n  constexpr int kScale = 1;\n  // Alice patch end 0090|' "$path2"

# Chrome 原生页面缩略图直接复用回读位图，不再做一次无缩放整图拷贝。
sed -i '/^            final float downsamplingScale = 0\.5f;$/,/^                            bitmap, 0, 0, bitmap\.getWidth(), bitmap\.getHeight(), matrix, true);$/c\
            // Alice patch start 0090\
            Bitmap resized = bitmap;\
            // Alice patch end 0090' "$path3"
