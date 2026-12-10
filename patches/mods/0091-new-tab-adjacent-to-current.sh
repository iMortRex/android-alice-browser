#!/bin/bash
# 未指定索引时，新建标签页和网页标签插到当前活动标签页之后。

set -e

# 目标文件路径
path1="chrome/browser/ui/android/browser_navigator_android.cc"
path2="chrome/browser/tabmodel/android/java/src/org/chromium/chrome/browser/tabmodel/TabModelOrderControllerImpl.java"

# 检测是否已应用
if grep -q 'Alice patch start 0091' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 前台网页未指定索引时，显式使用当前活动标签页的下一位。
# 这样扩展页触发的普通网页导航也不会因启动类型被映射为 FROM_CHROME_UI
# 而追加到标签列表末尾。
sed -i '\|^  TabModel::TabLaunchType launch_type = GetTabLaunchType(params);$|i\
  // Alice patch start 0091\
  if (params->tabstrip_index == -1 \&\&\
      params->disposition == WindowOpenDisposition::kNewForegroundTab) {\
    params->tabstrip_index = tab_model->GetActiveIndex() + 1;\
    params->tabstrip_add_types |= AddTabTypes::ADD_FORCE_INDEX;\
  }\
  // Alice patch end 0091\
\
' "$path1"

# 工具栏和标签页界面创建新标签页时通常不带显式索引。
# 仅对这种 FROM_CHROME_UI 调用启用相邻插入，保留显式位置和恢复流程。
sed -i '/^        } else if (TabLaunchTypeUtils\.shouldOpenAdjacent(type)$/,/^                        || newTab\.getParentId() != Tab\.INVALID_TAB_ID)) {$/c\
        // Alice patch start 0091\
        } else if ((TabLaunchTypeUtils.shouldOpenAdjacent(type)\
                        || (type == TabLaunchType.FROM_CHROME_UI\
                                \&\& position == TabList.INVALID_TAB_INDEX))\
                \&\& (position == TabList.INVALID_TAB_INDEX\
                        || newTab.getParentId() != Tab.INVALID_TAB_ID)) {\
        // Alice patch end 0091' "$path2"
