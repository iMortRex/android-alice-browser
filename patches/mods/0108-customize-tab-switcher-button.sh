#!/bin/bash
# 将工具栏标签管理按钮上的标签数量调整到 700 与 900 之间的视觉中间档。

set -e

# 目标文件路径
path1="chrome/browser/ui/android/bars_common/java/src/org/chromium/chrome/browser/ui/android/bars_common/TabSwitcherDrawable.java"

# 检测是否已应用
if grep -q 'Alice patch start 0108' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 字体只有 700/900 两档：以 700 为底，加很轻的半档补偿逼近中间观感。
sed -i '/^        mTextPaint\.setTypeface(Typeface\.create("google-sans-medium", Typeface\.BOLD));$/c\
        // Alice patch start 0108\
        // 系统字体只有 700 和 900 两档，以 700 为底做轻微半档补偿。\
        mTextPaint.setTypeface(Typeface.DEFAULT_BOLD);\
        mTextPaint.setStyle(Paint.Style.FILL_AND_STROKE);\
        mTextPaint.setStrokeJoin(Paint.Join.ROUND);\
        mTextPaint.setStrokeCap(Paint.Cap.ROUND);\
        // Alice patch end 0108' "$path1"

# 两位数用更宽的描边补偿字号缩小，一位数和表情保持原比例。
sed -i '/^        mTextPaint\.setTextSize(textSizePx);$/a\
        // Alice patch start 0108\
        float strokeRatio = mTabCount >= 10 && mTabCount <= 99 ? 0.045f : 0.035f;\
        mTextPaint.setStrokeWidth(textSizePx * strokeRatio);\
        // Alice patch end 0108' "$path1"
