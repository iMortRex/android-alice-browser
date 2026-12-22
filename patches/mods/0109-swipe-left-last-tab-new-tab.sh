#!/bin/bash
# 在最后一个标签页向左滑动工具栏时新建标签页，并在设置页提供默认关闭的开关。

set -e

# 目标文件路径
path1="chrome/android/java/src/org/chromium/chrome/browser/compositor/layouts/ToolbarSwipeLayout.java"
path2="chrome/android/features/tab_ui/java/res/xml/tabs_settings.xml"
path3="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabsSettings.java"

# 检测是否已应用
if grep -q 'Alice patch start 0109' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

sed -i '/^import org\.chromium\.chrome\.browser\.tabmodel\.TabModel;$/i\
// Alice patch start 0109\
import org.chromium.chrome.browser.tabmodel.TabCreatorUtil;\
// Alice patch end 0109\
' "$path1"

sed -i '/^    private int mNextTabId;$/a\
    // Alice patch start 0109\
    private boolean mAliceLastTabSwipeCreateNewTab;\
    // Alice patch end 0109\
' "$path1"

sed -i '/^    public void swipeStarted(long time, @ScrollDirection int direction, float x, float y) {$/a\
        // Alice patch start 0109\
        mAliceLastTabSwipeCreateNewTab = false;\
        // Alice patch end 0109\
' "$path1"

sed -i '/^        prepareSwipeTabAnimation(direction, fromIndex, toIndex);$/i\
        // Alice patch start 0109\
        // 当前已是最后一个标签页时，记录继续向列表末尾滑动的手势。\
        if (toIndex >= model.getCount()\
                \&\& org.chromium.base.ContextUtils.getAppSharedPreferences()\
                        .getBoolean("alice_swipe_last_tab_new_tab", false)) {\
            mAliceLastTabSwipeCreateNewTab = true;\
        }\
        // Alice patch end 0109\
' "$path1"

sed -i '/^        mToTab = mFromTab;$/a\
        // Alice patch start 0109\
        // 只有越过提交阈值，才在滑动布局隐藏完成后新建标签页。\
        mAliceLastTabSwipeCreateNewTab =\
                mAliceLastTabSwipeCreateNewTab\
                        \&\& (LocalizationUtils.isLayoutRtl()\
                                ? mOffsetTarget > commitDistance\
                                : mOffsetTarget < -commitDistance);\
        // Alice patch end 0109\
' "$path1"

sed -i '/^        swipeFinished(time);$/i\
        // Alice patch start 0109\
        mAliceLastTabSwipeCreateNewTab = false;\
        // Alice patch end 0109\
' "$path1"

sed -i '/^        if (currentTab != null && currentTab.isNativePage()) {$/c\
        // Alice patch start 0109\
        if (!mAliceLastTabSwipeCreateNewTab\
                \&\& currentTab != null\
                \&\& currentTab.isNativePage()) {\
        // Alice patch end 0109' "$path1"

sed -i '/^        TabModelUtils\.selectTabById(mTabModelSelector, mNextTabId, TabSelectionType\.FROM_USER);$/c\
        // Alice patch start 0109\
        boolean aliceCreateNewTab = mAliceLastTabSwipeCreateNewTab;\
        mAliceLastTabSwipeCreateNewTab = false;\
        if (!aliceCreateNewTab) {\
            TabModelUtils.selectTabById(\
                    mTabModelSelector, mNextTabId, TabSelectionType.FROM_USER);\
        }\
        // Alice patch end 0109' "$path1"

sed -i '/^        super\.doneHiding();$/a\
        // Alice patch start 0109\
        if (aliceCreateNewTab) {\
            // 静态布局已经接管，立即创建并选中新标签，不留下会干扰后续标签卡片动画的延迟回调。\
            org.chromium.chrome.browser.tabmodel.TabModelSelector aliceSelector =\
                    mTabModelSelector;\
            if (aliceSelector != null) {\
                TabModel aliceModel = aliceSelector.getCurrentModel();\
                TabCreatorUtil.launchNtp(\
                        aliceSelector\
                                .getTabCreatorManager()\
                                .getTabCreator(aliceModel.isIncognito()));\
            }\
        }\
        // Alice patch end 0109\
' "$path1"

sed -i '/^        mOffsetStart = 0;$/i\
        // Alice patch start 0109\
        mAliceLastTabSwipeCreateNewTab = false;\
        // Alice patch end 0109\
' "$path1"

# 设置页显示英文标题，简体中文由 Fragment 覆盖；仅标题，无描述。
sed -i 's|^</PreferenceScreen>$|    <!-- Alice patch start 0109 -->\
    <org.chromium.components.browser_ui.settings.ChromeSwitchPreference\
        android:key="alice_swipe_last_tab_new_tab_switch"\
        android:order="6"\
        android:persistent="false"\
        android:title="Swipe left on the last tab to open a new tab" />\
    <!-- Alice patch end 0109 -->\
\
</PreferenceScreen>|' "$path2"

# 设置页偏好键，以及行为读取用的键。
sed -i '/^    static final String PREF_CCT_ALWAYS_OPEN_IN_BROWSER = "cct_always_open_in_browser";$/a\
    // Alice patch start 0109\
    public static final String PREF_ALICE_SWIPE_LAST_TAB_NEW_TAB_SWITCH =\
            "alice_swipe_last_tab_new_tab_switch";\
    public static final String ALICE_SWIPE_LAST_TAB_NEW_TAB =\
            "alice_swipe_last_tab_new_tab";\
    // Alice patch end 0109\
' "$path3"

# 初始化设置页开关。
sed -i '/^        configureCctAlwaysOpenInBrowserSwitch();$/a\
        // Alice patch start 0109\
        configureAliceSwipeLastTabNewTabSwitch();\
        // Alice patch end 0109\
' "$path3"

sed -i '/^    private static boolean isTabGroupSyncAutoOpenConfigurable(Profile profile) {$/i\
    // Alice patch start 0109\
    private void configureAliceSwipeLastTabNewTabSwitch() {\
        ChromeSwitchPreference switchPref =\
                (ChromeSwitchPreference)\
                        findPreference(\
                                PREF_ALICE_SWIPE_LAST_TAB_NEW_TAB_SWITCH);\
        if (switchPref == null) {\
            switchPref = new ChromeSwitchPreference(getContext());\
            switchPref.setKey(PREF_ALICE_SWIPE_LAST_TAB_NEW_TAB_SWITCH);\
            androidx.preference.PreferenceScreen aliceScreen =\
                    getPreferenceScreen();\
            if (aliceScreen == null) return;\
            aliceScreen.addPreference(switchPref);\
        }\
        switchPref.setPersistent(false);\
        switchPref.setOrder(6);\
        switchPref.setTitle("Swipe left on the last tab to open a new tab");\
        String aliceLanguage =\
                getResources().getConfiguration().getLocales().get(0).getLanguage();\
        if ("zh".equals(aliceLanguage)) {\
            switchPref.setTitle("在最后一个标签页向左滑动时新建标签页");\
        }\
        switchPref.setChecked(\
                org.chromium.base.ContextUtils.getAppSharedPreferences()\
                        .getBoolean(ALICE_SWIPE_LAST_TAB_NEW_TAB, false));\
        switchPref.setOnPreferenceChangeListener(\
                (preference, newValue) -> {\
                    org.chromium.base.ContextUtils.getAppSharedPreferences()\
                            .edit()\
                            .putBoolean(\
                                    ALICE_SWIPE_LAST_TAB_NEW_TAB,\
                                    (boolean) newValue)\
                            .apply();\
                    return true;\
                });\
    }\
    // Alice patch end 0109\
' "$path3"
