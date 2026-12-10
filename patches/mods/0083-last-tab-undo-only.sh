#!/bin/bash
# 标签页关闭撤销：批量关闭或连续关闭时只记录最后一个关闭的标签页。
# 与 0072 兼容：开关关闭时 0072 会在撤销气泡逻辑前返回，已提交的关闭保持不变。

set -e

path1="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/undo_tab_close_snackbar/TabUndoBarController.java"
path2="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/undo_tab_close_snackbar/UndoBarController.java"
path3="chrome/android/java/src/org/chromium/chrome/browser/tab/tab_restore/HistoricalTabModelObserver.java"

# 检测是否已应用
if grep -q 'Alice patch start 0083' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

sed -i '/^import org\.chromium\.chrome\.browser\.profiles\.Profile;$/i\
// Alice patch start 0083\
import org.chromium.chrome.browser.preferences.ChromeSharedPreferences;\
// Alice patch end 0083\
' "$path3"

sed -i '/^    private final TabModel mTabModel;$/i\
    // Alice patch start 0083\
    private static final String ALICE_SHOW_TAB_CLOSE_UNDO_BAR =\
            "alice_show_tab_close_undo_bar";\
    // Alice patch end 0083\
' "$path3"

# 新版最终关闭流程从 Recent Tabs entry 恢复整批记录；保存前只保留最后一个标签，
# 才能与旧补丁“仅撤销最后一个关闭标签页”的语义一致。
sed -i '/^        if (tabs.isEmpty() || !canRestore) return;$/a\
        // Alice patch start 0083\
        if (isUndoable\
                \&\& tabs.size() > 1\
                \&\& ChromeSharedPreferences.getInstance()\
                        .readBoolean(\
                                ALICE_SHOW_TAB_CLOSE_UNDO_BAR,\
                                true)) {\
            tabs = List.of(tabs.get(tabs.size() - 1));\
            isAllTabs = false;\
        }\
        // Alice patch end 0083' "$path3"

# 在父类中提供提交排队关闭项的方法。
sed -i '/^    protected void clearEventQueue() {$/i\
    // Alice patch start 0083\
    protected void commitAliceQueuedTabClosures() {\
        while (!mEventQueue.isEmpty()) {\
            UndoBarEntry entry = mEventQueue.remove(0);\
            for (UndoClosureSnapshot.ClosedTab tab : entry.mSnapshot.tabs) {\
                commitTabClosure(tab.id);\
            }\
        }\
    }\
    // Alice patch end 0083\
' "$path2"

# 在替换当前关闭事件之前，提交上一轮可见及排队中的关闭项。
sed -i '/^public class TabUndoBarController extends UndoBarController {$/a\
    // Alice patch start 0083\
    private void commitAlicePreviousClosures() {\
        mSnackbarManageable.getSnackbarManager().dismissSnackbars(this);\
        commitAliceQueuedTabClosures();\
    }\
\
    private void commitAliceTabClosure(@TabId int tabId) {\
        TabModel model = mTabModelSelector.getModelForTabId(tabId);\
        if (model != null) model.commitTabClosure(tabId);\
    }\
\
    private UndoClosureSnapshot compactAliceUndoSnapshot(\
            UndoClosureSnapshot snapshot) {\
        commitAlicePreviousClosures();\
        if (snapshot.tabs.size() <= 1) return snapshot;\
\
        for (int aliceIndex = 0;\
                aliceIndex < snapshot.tabs.size() - 1;\
                aliceIndex++) {\
            commitAliceTabClosure(snapshot.tabs.get(aliceIndex).id);\
        }\
\
        ClosedTab aliceLastTab = snapshot.tabs.get(snapshot.tabs.size() - 1);\
        java.util.Map<Token, GroupData> aliceGroups = new java.util.HashMap<>();\
        if (aliceLastTab.groupId != null) {\
            GroupData aliceGroup = snapshot.groups.get(aliceLastTab.groupId);\
            if (aliceGroup != null) aliceGroups.put(aliceLastTab.groupId, aliceGroup);\
        }\
        return UndoClosureSnapshot.forTabModel(\
                List.of(aliceLastTab),\
                aliceGroups,\
                snapshot.isTabGroupSyncEnabled,\
                /* isAllTabs= */ false,\
                snapshot.entryId,\
                snapshot.closingSource,\
                snapshot.undoRunnable);\
    }\
    // Alice patch end 0083\
' "$path1"

# 一次关闭多个标签页时，只把最后一个加入撤销队列，其余立即提交。
# 连续关闭时先清掉上一轮待撤销项，因此始终只保留最近一次关闭。
sed -i '0,/^                        queueUndoBar(snapshot);$/{
    /^                        queueUndoBar(snapshot);$/i\
                        // Alice patch start 0083\
                        snapshot = compactAliceUndoSnapshot(snapshot);\
                        mReselectableSnapshot =\
                                mTabModelSelector.isIncognitoSelected() ? null : snapshot;\
                        // Alice patch end 0083
}' "$path1"

# 新版最终关闭流程也使用同一个压缩逻辑；放在 0072 的开关判断之后。
sed -i '0,/^        mReselectableSnapshot = null;$/{
    /^        mReselectableSnapshot = null;$/i\
        // Alice patch start 0083\
        snapshot = compactAliceUndoSnapshot(snapshot);\
        // Alice patch end 0083
}' "$path1"
