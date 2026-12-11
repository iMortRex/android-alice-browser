#!/bin/bash
# 防止 SmartSelection 扩展把可编辑区域的选区跳到无关位置。

set -e

path1="content/public/android/java/src/org/chromium/content/browser/selection/SelectionPopupControllerImpl.java"

# 检测是否已应用
if grep -q 'Alice patch start 0096' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# SmartSelection 对可编辑内容返回的非零扩展会调用原生
# adjustSelectionByCharacterOffset()，在 CodeMirror 中可能跳到无关行。
# 可编辑区域直接使用用户当前选中的词，不再应用分类器扩展。
sed -i '/^            \/\/ Update the selection range if needed.$/i\
            // Alice patch start 0096\
            // Do not apply classifier expansion in editable content. The adjusted\
            // offsets can jump to an unrelated CodeMirror line.\
            if (mEditable \&\& !(result.startAdjust == 0 \&\& result.endAdjust == 0)) {\
                mClassificationResult = null;\
                showSelectionMenuInternal();\
                return;\
            }\
            // Alice patch end 0096' "$path1"
