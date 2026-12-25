#!/bin/bash
# 设置-标签页和标签页分组：控制标签管理页滑动关闭时的震动，默认开。
# 开启时横向样式松手确认滑出卡片立即触发与默认样式相同的震动；关闭时两种样式都不震动。
# 需在 0036 和 0109 之后应用。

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
        android:summary="When on, confirming that a horizontal-style card will be dismissed triggers the same vibration as the default view. When off, swipe vibration is disabled in both styles." />\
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
                "When on, confirming that a horizontal-style card will be dismissed triggers"\
                        + " the same vibration as the"\
                        + " default view. When off, swipe vibration is disabled in both styles.");\
        String aliceLanguage =\
                getResources().getConfiguration().getLocales().get(0).getLanguage();\
        if ("zh".equals(aliceLanguage)) {\
            switchPref.setTitle("标签管理页滑动震动");\
            switchPref.setSummary(\
                    "开启后，松手确认会滑掉横向样式卡片时立即触发与默认样式相同的震动；"\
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
    private void updateSwipeHapticFeedback(\
            RecyclerView.ViewHolder viewHolder, boolean isOverSwipeThreshold) {\
        if (isOverSwipeThreshold \&\& !mIsSwipingToDismiss) {\
            performSwipeHapticFeedback(viewHolder.itemView);\
        }\
        mIsSwipingToDismiss = isOverSwipeThreshold;\
    }\
\
    void performSwipeHapticFeedback(View view) {\
        if (org.chromium.base.ContextUtils.getAppSharedPreferences()\
                .getBoolean(ALICE_TAB_SWIPE_HAPTIC, true)) {\
            view.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS);\
        }\
    }\
    // Alice patch end 0112
' "$path3"

# 记录横向当前手势对应的卡片，避免恢复动画被重选后重复震动。
sed -i '/^    private boolean mAliceSwipeRecoveryStarted;$/a\
    // Alice patch start 0112\
    private @Nullable View mAliceSwipeHapticView;\
    private boolean mAliceSwipeHapticPlayed;\
    // Alice patch end 0112
' "$path4"

sed -i '/^            mAliceSwipePosition = viewHolder\.getBindingAdapterPosition();$/a\
            // Alice patch start 0112\
            if (mAliceSwipeHapticView != viewHolder.itemView) {\
                mAliceSwipeHapticView = viewHolder.itemView;\
                mAliceSwipeHapticPlayed = false;\
            }\
            // Alice patch end 0112
' "$path4"

# 松手时已经确认会滑出，在退场动画启动前触发；同一卡片只触发一次。
sed -i '/^            mAliceSwipeRecoveryStarted = true;$/a\
            // Alice patch start 0112\
            if (animationType == ItemTouchHelper.ANIMATION_TYPE_SWIPE_SUCCESS\
                    \&\& !mAliceSwipeHapticPlayed) {\
                @Nullable View aliceHapticView = mAliceSwipeHapticView;\
                mTabSwipeHandler.performSwipeHapticFeedback(\
                        aliceHapticView != null\
                                ? aliceHapticView\
                                : recyclerView);\
                mAliceSwipeHapticPlayed = true;\
            }\
            // Alice patch end 0112
' "$path4"

sed -i '/^        mAliceSwipePosition = RecyclerView\.NO_POSITION;$/a\
        // Alice patch start 0112\
        if (mAliceSwipeHapticView == viewHolder.itemView) {\
            mAliceSwipeHapticView = null;\
            mAliceSwipeHapticPlayed = false;\
        }\
        // Alice patch end 0112
' "$path4"

sed -i '/^        AliceTabStackHelper\.onSwipeCleared(recyclerView);$/a\
        // Alice patch start 0112\
        if (mAliceSwipeHapticView == viewHolder.itemView\
                \&\& mAliceRecoverAnimationType\
                        == ItemTouchHelper.ANIMATION_TYPE_SWIPE_CANCEL) {\
            mAliceSwipeHapticView = null;\
            mAliceSwipeHapticPlayed = false;\
        }\
        // Alice patch end 0112
' "$path4"

# 横向样式只保留松手确认时的震动，不再沿用默认样式的阈值震动。
sed -i '/^            mTabSwipeHandler\.onChildDrawSwipe(viewHolder, dX);$/c\
            // Alice patch start 0112\
            mTabSwipeHandler.onChildDrawSwipe(\
                    viewHolder,\
                    AliceTabStackHelper.isStackLayout(recyclerView)\
                            ? 0f\
                            : dX);\
            // Alice patch end 0112
' "$path4"
