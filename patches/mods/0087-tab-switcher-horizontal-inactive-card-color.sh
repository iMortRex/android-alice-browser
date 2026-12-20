#!/bin/bash
# 标签管理页横向牌堆：保留进入页面时的激活卡片配色。
# 点击其他卡片只切换实际标签，不把激活色或缩略图 fetcher 更新到点击的卡片上。
# 依赖 0036-tab-switcher-horizontal.sh。

set -e

path1="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListMediator.java"

# 检测是否已应用
if grep -q 'Alice patch start 0087' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 记录进入横向牌堆时真正处于激活状态的标签。
sed -i '/^    private boolean mAliceStackStyle;$/a\
    // Alice patch start 0087\
    /** 横向牌堆本次显示期间固定的视觉激活标签。 */\
    private int mAliceVisualSelectedTabId = Tab.INVALID_TAB_ID;\
    // Alice patch end 0087
' "$path1"

# 每次重建标签列表时重新记录当前标签，使首次加载能够正常显示激活色。
sed -i '/^    public void resetWithListOfTabs($/,/^    }$/ s|^        TabModel tabModel = mCurrentTabModelSupplier.get();$|&\
        // Alice patch start 0087\
        if (mAliceStackStyle) {\
            @Nullable Tab currentTab =\
                    tabModel == null ? null : tabModel.getCurrentTabSupplier().get();\
            mAliceVisualSelectedTabId =\
                    currentTab == null ? Tab.INVALID_TAB_ID : currentTab.getId();\
        }\
        // Alice patch end 0087|' "$path1"

# 普通浏览状态下按进入页面时记录的标签决定激活色，而不是跟随点击后的真实当前标签。
sed -i 's|^        model.set(TabProperties.IS_SELECTED, isTabSelected(tab, model, tabActionState));$|        // Alice patch start 0087\
        boolean isSelected = isTabSelected(tab, model, tabActionState);\
        if (mAliceStackStyle \&\& tabActionState != TabActionState.SELECTABLE) {\
            isSelected =\
                    TabProperties.getTabId(model) == mAliceVisualSelectedTabId;\
        }\
        model.set(TabProperties.IS_SELECTED, isSelected);\
        // Alice patch end 0087|' "$path1"

# 横向牌堆的激活视觉固定且卡片即将退出，点击时无需更新选中态或重建缩略图 fetcher。
sed -i '/^    void selectTab(int oldIndex, int newIndex) {$/a\
        // Alice patch start 0087\
        // 只切换真实 TabModel；避免旧卡/目标卡在退出路径上重新解码和回填缩略图。\
        if (mAliceStackStyle) return;\
        // Alice patch end 0087
' "$path1"
