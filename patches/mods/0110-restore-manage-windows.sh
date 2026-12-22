#!/bin/bash
# 非车机设备有其他活动或可恢复窗口时显示“管理窗口”。

set -e

path1="chrome/android/java/src/org/chromium/chrome/browser/multiwindow/MultiWindowUtils.java"
path2="chrome/android/java/src/org/chromium/chrome/browser/tabbed_mode/TabbedAppMenuPropertiesDelegate.java"
path3="chrome/android/java/src/org/chromium/chrome/browser/multiwindow/MultiInstanceManagerImpl.java"

# 检测是否已应用
if grep -q 'Alice patch start 0110' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 网页的两套菜单和 buildManageWindowsItem 的断言共用这个判断。
# 新版统计活动和可恢复的闲置窗口；旧版没有实例计数，检查运行中和最近任务中的双窗口。
sed -i '/^    public static boolean shouldShowManageWindowsMenu() {$/,/^    }$/c\
    public static boolean shouldShowManageWindowsMenu() {\
        // Alice patch start 0110\
        if (DeviceInfo.isAutomotive()) return false;\
        if (isMultiInstanceApi31Enabled()) {\
            return getInstanceCount(PersistedInstanceType.ANY) > 1;\
        }\
        return getInstance().areMultipleChromeInstancesRunning(ContextUtils.getApplicationContext());\
        // Alice patch end 0110\
    }' "$path1"

# 这两种菜单不经过网页菜单的构造流程，在设置项之前补上同一个原生入口。
sed -i '/^    private void populate\(Overview\|TabletEmpty\)ModeMenu(MVCListAdapter\.ModelList modelList) {$/,/^    }$/ {
    /^        modelList\.add(buildSettingsItem());$/i\
        // Alice patch start 0110\
        if (MultiWindowUtils.shouldShowManageWindowsMenu()) {\
            modelList.add(buildManageWindowsItem());\
        }\
        // Alice patch end 0110
}' "$path2"

# MultiInstanceManagerApi31 已优先处理这个菜单 ID。旧版只有两个独立的标签页任务，
# 仅匹配另一个标签页 Activity，不显示网页标题，也不把自定义标签页列为窗口。
sed -i '/^import androidx\.annotation\.VisibleForTesting;$/a\
// Alice patch start 0110\
import androidx.appcompat.app.AlertDialog;\
// Alice patch end 0110
/^    private boolean mDestroyed;$/a\
    // Alice patch start 0110\
    private @Nullable AlertDialog mWindowDialog;\
    // Alice patch end 0110
/^    public void onDestroy() {$/a\
        // Alice patch start 0110\
        if (mWindowDialog != null) mWindowDialog.dismiss();\
        mWindowDialog = null;\
        // Alice patch end 0110
/^    public boolean handleMenuOrKeyboardAction(int id, boolean fromMenu) {$/a\
        // Alice patch start 0110\
        if (id == R.id.manage_all_windows_menu_id) {\
            showLegacyWindowDialog();\
            return true;\
        }\
        // Alice patch end 0110
/^    private @Nullable ChromeTabbedActivity getOtherResumedCTA() {$/i\
    // Alice patch start 0110\
    private void showLegacyWindowDialog() {\
        if (mDestroyed || mActivity.isFinishing() || mWindowDialog != null) return;\
        Class<? extends Activity> other =\
                mMultiWindowModeStateDispatcher.getOpenInOtherWindowActivity();\
        if (other == null) return;\
        var builder = new AlertDialog.Builder(mActivity, R.style.ThemeOverlay_BrowserUI_AlertDialog)\
                .setTitle(R.string.menu_manage_all_windows)\
                .setOnDismissListener(dialog -> {\
                    if (mWindowDialog == dialog) mWindowDialog = null;\
                })\
                .setNegativeButton(android.R.string.cancel, null);\
        String current = mActivity.getString(R.string.instance_last_accessed_current);\
        ActivityManager manager =\
                (ActivityManager) mActivity.getSystemService(Context.ACTIVITY_SERVICE);\
        boolean found = false;\
        for (ActivityManager.AppTask task : manager.getAppTasks()) {\
            var info = AndroidTaskUtils.getTaskInfoFromTask(task);\
            if (!other.getName().equals(MultiWindowUtils.getActivityNameFromTask(info))) continue;\
            found = true;\
            String label = mActivity.getString(R.string.app_name)\
                    + (other == ChromeTabbedActivity.class ? " 1" : " 2");\
            builder.setSingleChoiceItems(new String[] {current, label}, 0, (dialog, index) -> {\
                dialog.dismiss();\
                if (index == 0 || mDestroyed) return;\
                try {\
                    task.moveToFront();\
                } catch (IllegalArgumentException | SecurityException e) {\
                    // Android may have dropped the task while the dialog was open.\
                    mWindowDialog = null;\
                    showLegacyWindowDialog();\
                }\
            });\
            break;\
        }\
        if (!found) {\
            builder.setMessage(current);\
            if (mMultiWindowModeStateDispatcher.isInMultiWindowMode()\
                    || mMultiWindowModeStateDispatcher.isInMultiDisplayMode()) {\
                builder.setPositiveButton(R.string.menu_new_window, (dialog, which) ->\
                        handleMenuOrKeyboardAction(R.id.new_window_menu_id, true));\
            }\
        }\
        mWindowDialog = builder.show();\
    }\
    // Alice patch end 0110\
' "$path3"
