#!/bin/bash
# 设置-标签页和标签页分组：控制新标签页是否紧邻当前标签页打开，默认关。
# 需在 0091 之后应用，本补丁只把 0091 的相邻插入行为改成可配置。

set -e

# 目标文件路径
path1="chrome/browser/ui/android/browser_navigator_android.cc"
path2="chrome/android/java/src/org/chromium/chrome/browser/tabmodel/TabModelJniBridge.java"
path3="chrome/browser/tabmodel/android/java/src/org/chromium/chrome/browser/tabmodel/TabModelOrderControllerImpl.java"
path4="chrome/android/features/tab_ui/java/res/xml/tabs_settings.xml"
path5="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabsSettings.java"
path6="chrome/browser/ui/android/tab_model/tab_model_jni_bridge.h"
path7="chrome/browser/ui/android/tab_model/tab_model_jni_bridge.cc"

# 检测是否已应用
if grep -q 'Alice patch start 0099' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# C++ 创建标签页时读取同一个开关，避免把完整 JNI 头引入 browser_navigator。
sed -i '/^#include "chrome\/browser\/ui\/android\/tab_model\/tab_model\.h"$/a\
// Alice patch start 0099\
#include "chrome/browser/ui/android/tab_model/tab_model_jni_bridge.h"\
// Alice patch end 0099\
' "$path1"

sed -i '/^  \/\/ Alice patch start 0091$/,/^  \/\/ Alice patch end 0091$/c\
  // Alice patch start 0091\
  // Alice patch start 0099\
  if (TabModelJniBridge::IsAliceOpenNewTabAdjacentEnabled() \&\&\
      params->tabstrip_index == -1 \&\&\
      params->disposition == WindowOpenDisposition::kNewForegroundTab) {\
    params->tabstrip_index = tab_model->GetActiveIndex() + 1;\
    params->tabstrip_add_types |= AddTabTypes::ADD_FORCE_INDEX;\
  }\
  // Alice patch end 0099\
  // Alice patch end 0091\
' "$path1"

# 供 C++ 和 Java 标签页排序逻辑共用的偏好读取入口。
sed -i '/^import org\.chromium\.chrome\.browser\.profiles\.Profile;$/i\
// Alice patch start 0099\
import org.chromium.chrome.browser.preferences.ChromeSharedPreferences;\
// Alice patch end 0099\
' "$path2"

sed -i '/^    \/\*\* Returns whether the model is currently in the process of closing all of its tabs\. \*\/$/i\
    // Alice patch start 0099\
    @CalledByNative\
    static boolean isAliceOpenNewTabAdjacentEnabled() {\
        return ChromeSharedPreferences.getInstance()\
                .readBoolean("alice_open_new_tab_adjacent", false);\
    }\
    // Alice patch end 0099\
\
' "$path2"

# 在已有完整 JNI 依赖的桥接类中提供轻量调用入口。
sed -i '/^  int32_t GetNativeSessionId();$/i\
    // Alice patch start 0099\
    static bool IsAliceOpenNewTabAdjacentEnabled();\
    // Alice patch end 0099\
\
' "$path6"

sed -i '/^namespace {$/i\
// Alice patch start 0099\
bool TabModelJniBridge::IsAliceOpenNewTabAdjacentEnabled() {\
    return Java_TabModelJniBridge_isAliceOpenNewTabAdjacentEnabled(\
            base::android::AttachCurrentThread());\
}\
// Alice patch end 0099\
\
' "$path7"

# Java 侧也读取开关，覆盖不经过原生导航创建的新标签页。
sed -i '/^import org\.chromium\.build\.annotations\.NullMarked;$/i\
// Alice patch start 0099\
import org.chromium.base.ContextUtils;\
// Alice patch end 0099\
' "$path3"

sed -i '/^        \/\/ Alice patch start 0091$/,/^        \/\/ Alice patch end 0091$/c\
        // Alice patch start 0091\
        // Alice patch start 0099\
        } else if ((TabLaunchTypeUtils.shouldOpenAdjacent(type)\
                        || (ContextUtils.getAppSharedPreferences()\
                                        .getBoolean(\
                                                "alice_open_new_tab_adjacent",\
                                                false)\
                                \&\& (type == TabLaunchType.FROM_CHROME_UI\
                                        || type == TabLaunchType.FROM_TAB_SWITCHER_UI)\
                                \&\& position == TabList.INVALID_TAB_INDEX))\
                \&\& (position == TabList.INVALID_TAB_INDEX\
                        || newTab.getParentId() != Tab.INVALID_TAB_ID)) {\
        // Alice patch end 0099\
        // Alice patch end 0091\
' "$path3"

# 设置页显示英文标题和说明，简体中文由 Fragment 覆盖。
sed -i 's|^</PreferenceScreen>$|    <!-- Alice patch start 0099 -->\
    <org.chromium.components.browser_ui.settings.ChromeSwitchPreference\
        android:key="alice_open_new_tab_adjacent_switch"\
        android:order="5"\
        android:persistent="false"\
        android:title="Open new tabs after the current tab"\
        android:summary="New tabs open right after the current tab instead of at the end of the tab list." />\
    <!-- Alice patch end 0099 -->\
\
</PreferenceScreen>|' "$path4"

# 设置页偏好键，以及行为读取用的键。
sed -i '/^    public static final String ALICE_OPEN_NEW_TAB_ON_LAST_CLOSE =$/i\
    // Alice patch start 0099\
    public static final String PREF_ALICE_OPEN_NEW_TAB_ADJACENT_SWITCH =\
            "alice_open_new_tab_adjacent_switch";\
    public static final String ALICE_OPEN_NEW_TAB_ADJACENT =\
            "alice_open_new_tab_adjacent";\
    // Alice patch end 0099' "$path5"

# 初始化设置页开关。
sed -i '/^        configureAliceOpenNewTabOnLastCloseSwitch();$/a\
        // Alice patch start 0099\
        configureAliceOpenNewTabAdjacentSwitch();\
        // Alice patch end 0099' "$path5"

sed -i '/^    private static boolean isTabGroupSyncAutoOpenConfigurable(Profile profile) {$/i\
    // Alice patch start 0099\
    private void configureAliceOpenNewTabAdjacentSwitch() {\
        ChromeSwitchPreference switchPref =\
                (ChromeSwitchPreference)\
                        findPreference(\
                                PREF_ALICE_OPEN_NEW_TAB_ADJACENT_SWITCH);\
        if (switchPref == null) {\
            switchPref = new ChromeSwitchPreference(getContext());\
            switchPref.setKey(PREF_ALICE_OPEN_NEW_TAB_ADJACENT_SWITCH);\
            androidx.preference.PreferenceScreen aliceScreen =\
                    getPreferenceScreen();\
            if (aliceScreen == null) return;\
            aliceScreen.addPreference(switchPref);\
        }\
        switchPref.setPersistent(false);\
        switchPref.setOrder(5);\
        String aliceLanguage =\
                getResources().getConfiguration().getLocales().get(0).getLanguage();\
        if ("zh".equals(aliceLanguage)) {\
            switchPref.setTitle("在当前标签页后打开新标签页");\
            switchPref.setSummary(\
                    "新标签页会紧跟在当前标签页之后，而不是添加到标签列表末尾。");\
        }\
        switchPref.setChecked(\
                ChromeSharedPreferences.getInstance()\
                        .readBoolean(ALICE_OPEN_NEW_TAB_ADJACENT, false));\
        switchPref.setOnPreferenceChangeListener(\
                (preference, newValue) -> {\
                    ChromeSharedPreferences.getInstance()\
                            .writeBoolean(\
                                    ALICE_OPEN_NEW_TAB_ADJACENT,\
                                    (boolean) newValue);\
                    return true;\
                });\
    }\
    // Alice patch end 0099\
\
' "$path5"
