#!/bin/bash
# 设置-标签页和标签页分组：控制标签管理页滑动关闭时的震动，默认开。
# 开启时横向样式上滑卡片使用和默认样式相同的震动；关闭时两种样式都不震动。

set -e

# 目标文件路径
path1="chrome/android/features/tab_ui/java/res/xml/tabs_settings.xml"
path2="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabsSettings.java"
path3="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabSwipeHandler.java"
path4="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabGridItemTouchHelperCallback.java"

# 检测是否已应用
if grep -q 'Alice patch start 0112' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 设置页显示英文标题和说明，简体中文由 Fragment 覆盖。
sed -i 's|^</PreferenceScreen>$|    <!-- Alice patch start 0112 -->\
    <org.chromium.components.browser_ui.settings.ChromeSwitchPreference\
        android:key="alice_tab_swipe_haptic_switch"\
        android:order="7"\
        android:persistent="false"\
        android:title="Swipe vibration in tab management"\
        android:summary="When on, swiping up in the horizontal style uses the same vibration as the default view. When off, swipe vibration is disabled in both styles." />\
    <!-- Alice patch end 0112 -->\
\
</PreferenceScreen>|' "$path1"

# 设置页偏好键，以及手势处理读取用的键。
sed -i '/^    static final String PREF_CCT_ALWAYS_OPEN_IN_BROWSER = "cct_always_open_in_browser";$/a\
    // Alice patch start 0112\
    public static final String PREF_ALICE_TAB_SWIPE_HAPTIC_SWITCH =\
            "alice_tab_swipe_haptic_switch";\
    public static final String ALICE_TAB_SWIPE_HAPTIC =\
            "alice_tab_swipe_haptic";\
    // Alice patch end 0112
' "$path2"

# 初始化设置页开关。
sed -i '/^        configureCctAlwaysOpenInBrowserSwitch();$/a\
        // Alice patch start 0112\
        configureAliceTabSwipeHapticSwitch();\
        // Alice patch end 0112
' "$path2"

sed -i '/^    private static boolean isTabGroupSyncAutoOpenConfigurable(Profile profile) {$/i\
    // Alice patch start 0112\
    private void configureAliceTabSwipeHapticSwitch() {\
        ChromeSwitchPreference switchPref =\
                (ChromeSwitchPreference)\
                        findPreference(\
                                PREF_ALICE_TAB_SWIPE_HAPTIC_SWITCH);\
        if (switchPref == null) {\
            switchPref = new ChromeSwitchPreference(getContext());\
            switchPref.setKey(PREF_ALICE_TAB_SWIPE_HAPTIC_SWITCH);\
            androidx.preference.PreferenceScreen aliceScreen =\
                    getPreferenceScreen();\
            if (aliceScreen == null) return;\
            aliceScreen.addPreference(switchPref);\
        }\
        switchPref.setPersistent(false);\
        switchPref.setOrder(7);\
        switchPref.setTitle("Swipe vibration in tab management");\
        switchPref.setSummary(\
                "When on, swiping up in the horizontal style uses the same vibration as the"\
                        + " default view. When off, swipe vibration is disabled in both styles.");\
        String aliceLanguage =\
                getResources().getConfiguration().getLocales().get(0).getLanguage();\
        if ("zh".equals(aliceLanguage)) {\
            switchPref.setTitle("标签管理页滑动震动");\
            switchPref.setSummary(\
                    "开启后，横向样式上滑卡片时使用与默认样式相同的震动；"\
                            + "关闭后会同时关闭横向和默认样式的滑动震动。");\
        }\
        switchPref.setChecked(\
                org.chromium.base.ContextUtils.getAppSharedPreferences()\
                        .getBoolean(ALICE_TAB_SWIPE_HAPTIC, true));\
        switchPref.setOnPreferenceChangeListener(\
                (preference, newValue) -> {\
                    org.chromium.base.ContextUtils.getAppSharedPreferences()\
                            .edit()\
                            .putBoolean(\
                                    ALICE_TAB_SWIPE_HAPTIC,\
                                    (boolean) newValue)\
                            .apply();\
                    return true;\
                });\
    }\
    // Alice patch end 0112\
\
' "$path2"

# 默认样式的滑动震动改由设置开关控制。
sed -i '/^    private static final String SWIPE_CLOSE_USER_ACTION_PREFIX = "MobileStackViewSwipeCloseTab\.";$/a\
    // Alice patch start 0112\
    private static final String ALICE_TAB_SWIPE_HAPTIC = "alice_tab_swipe_haptic";\
    // Alice patch end 0112
' "$path3"

sed -i '/^        boolean isOverSwipeThreshold = Math\.abs(dX) >= mSwipeToDismissThresholdPx;$/,/^    }$/c\
        // Alice patch start 0112\
        updateSwipeHapticFeedback(\
                viewHolder, Math.abs(dX) >= mSwipeToDismissThresholdPx);\
        // Alice patch end 0112\
    }\
\
    // Alice patch start 0112\
    public void onChildDrawUpSwipe(\
            RecyclerView.ViewHolder viewHolder, @Px float dY, @Px float thresholdPx) {\
        updateSwipeHapticFeedback(viewHolder, Math.abs(dY) >= thresholdPx);\
    }\
\
    private void updateSwipeHapticFeedback(\
            RecyclerView.ViewHolder viewHolder, boolean isOverSwipeThreshold) {\
        if (isOverSwipeThreshold\
                \&\& !mIsSwipingToDismiss\
                \&\& org.chromium.base.ContextUtils.getAppSharedPreferences()\
                        .getBoolean(ALICE_TAB_SWIPE_HAPTIC, true)) {\
            viewHolder.itemView.performHapticFeedback(\
                    HapticFeedbackConstants.LONG_PRESS);\
        }\
        mIsSwipingToDismiss = isOverSwipeThreshold;\
    }\
    // Alice patch end 0112
' "$path3"

# 横向样式按自身的上滑关闭阈值触发触觉反馈。
sed -i '/^        if (actionState == ItemTouchHelper\.ACTION_STATE_SWIPE) {$/,/^            return;$/c\
        if (actionState == ItemTouchHelper.ACTION_STATE_SWIPE) {\
            // Alice patch start 0112\
            if (AliceTabStackHelper.isStackLayout(recyclerView)) {\
                final float aliceSwipeThresholdPx =\
                        AliceTabStackHelper.shouldCommitFastUpSwipe(recyclerView)\
                                ? AliceTabStackHelper.getFastSwipeMinDistancePx(\
                                        recyclerView)\
                                : ALICE_STACK_SWIPE_THRESHOLD_DP\
                                        * recyclerView\
                                                .getResources()\
                                                .getDisplayMetrics()\
                                                .density;\
                mTabSwipeHandler.onChildDrawUpSwipe(\
                        viewHolder, dY, aliceSwipeThresholdPx);\
            } else {\
                mTabSwipeHandler.onChildDrawSwipe(viewHolder, dX);\
            }\
            // Alice patch end 0112\
            return;\
' "$path4"
