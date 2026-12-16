#!/bin/bash
# 地址栏右边界与标签管理图标之间保留与菜单按钮相同的尾部间距。

set -e

# 目标文件路径
path1="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/top/ToolbarPhone.java"

# 检测是否已应用
if grep -q 'Alice patch start 0105' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 菜单按钮通过 button_end_padding 向左让出内边距；地址栏右边界使用同一尺寸，
# 再增加 8dp 的视觉补偿，使背景隐藏时仍与右侧两个图标保持均衡的间隔。
sed -i '/^        return Math.max(mToolbarSidePaddingForNtp, toolbarButtonsContainerWidth);$/i\
        // Alice patch start 0105\
        toolbarButtonsContainerWidth +=\
                getResources().getDimensionPixelSize(R.dimen.button_end_padding)\
                        + Math.round(\
                                8 * getResources().getDisplayMetrics().density);\
        // Alice patch end 0105' "$path1"
