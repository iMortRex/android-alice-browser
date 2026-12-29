#!/bin/bash
# 地址栏优先显示搜索内容：默认开启，仅适配默认搜索引擎和指定搜索网站。
# 设置 - 地址栏可关闭总开关；独立列表页可管理默认引擎适配和自定义 %s 模板。

set -e

path1="alice/chromium_src/chrome/android/chrome_java_ext_sources.gni"
path2="alice/chromium_src/chrome/android/chrome_app_java_resources_ext_sources.gni"
path3="chrome/browser/ui/android/toolbar/java/res/xml/address_bar_settings.xml"
path4="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/settings/AddressBarSettingsFragment.java"
path5="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/UrlBarData.java"
path6="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/LocationBarMediator.java"
path7="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/LocationBarPhone.java"

# 检测是否已应用
if grep -q 'Alice patch start 0093' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# ---------- 新增资源 ----------
mkdir -p "alice/chromium_src/chrome/android/java/res/xml"
cat > "alice/chromium_src/chrome/android/java/res/xml/alice_search_display_preferences.xml" << 'ALICE_EOF'
<?xml version="1.0" encoding="utf-8"?>
<!-- Alice: 地址栏搜索内容适配列表 -->
<PreferenceScreen xmlns:android="http://schemas.android.com/apk/res/android">

    <org.chromium.components.browser_ui.settings.ChromeSwitchPreference
        android:key="alice_search_display_adapt_default"
        android:order="0"
        android:title="@string/alice_search_display_adapt_default_title"
        android:summary="@string/alice_search_display_adapt_default_summary" />

    <org.chromium.components.browser_ui.settings.TextMessagePreference
        android:key="alice_search_display_scope_hint"
        android:order="1"
        android:summary="@string/alice_search_display_scope_hint" />

    <org.chromium.components.browser_ui.settings.ChromeBasePreference
        android:key="alice_search_display_add"
        android:order="2"
        android:persistent="false"
        android:title="@string/alice_search_display_add_title"
        android:summary="@string/alice_search_display_add_summary" />

    <org.chromium.components.browser_ui.settings.ChromeBasePreferenceCategory
        android:key="alice_search_display_list"
        android:order="3"
        android:title="@string/alice_search_display_list_title" />

</PreferenceScreen>
ALICE_EOF

mkdir -p "alice/chromium_src/chrome/android/java/res/layout"
cat > "alice/chromium_src/chrome/android/java/res/layout/alice_search_display_dialog.xml" << 'ALICE_EOF'
<?xml version="1.0" encoding="utf-8"?>
<!-- Alice: 添加或编辑地址栏搜索内容适配模板 -->
<LinearLayout
    xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:app="http://schemas.android.com/apk/res-auto"
    android:layout_width="match_parent"
    android:layout_height="wrap_content"
    android:orientation="vertical"
    android:paddingStart="24dp"
    android:paddingEnd="24dp"
    android:paddingTop="20dp"
    android:paddingBottom="8dp">

    <com.google.android.material.textfield.TextInputLayout
        android:id="@+id/alice_search_display_url_layout"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        app:errorEnabled="true">

        <com.google.android.material.textfield.TextInputEditText
            android:id="@+id/alice_search_display_url"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:hint="@string/alice_search_display_url_hint"
            android:inputType="textUri"
            android:singleLine="true" />

    </com.google.android.material.textfield.TextInputLayout>

</LinearLayout>
ALICE_EOF

mkdir -p "alice/chromium_src/chrome/android/java/res/values"
cat > "alice/chromium_src/chrome/android/java/res/values/alice_search_display_strings.xml" << 'ALICE_EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="alice_search_display_settings_title">Search text in address bar</string>
    <string name="alice_search_display_adapt_default_title">Adapt default search engine</string>
    <string name="alice_search_display_adapt_default_summary">On: search pages from the current default engine show only the search text.</string>
    <string name="alice_search_display_scope_hint">Only the default search engine and the search sites listed below are adapted. Tap any site to edit or delete it.</string>
    <string name="alice_search_display_add_title">Add custom search site</string>
    <string name="alice_search_display_add_summary">Enter a search URL and use %s in place of the search text.</string>
    <string name="alice_search_display_list_title">Adapted search sites</string>
    <string name="alice_search_display_dialog_add">Add search site</string>
    <string name="alice_search_display_dialog_edit">Edit search site</string>
    <string name="alice_search_display_url_hint">Search URL containing %s</string>
    <string name="alice_search_display_url_invalid">Enter an http(s) search URL containing %s.</string>
    <string name="alice_search_display_delete">Delete</string>
    <string name="alice_search_display_custom_summary">Custom: %s</string>
</resources>
ALICE_EOF

mkdir -p "alice/chromium_src/chrome/android/java/res/values-zh"
cat > "alice/chromium_src/chrome/android/java/res/values-zh/alice_search_display_strings.xml" << 'ALICE_EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="alice_search_display_settings_title">地址栏显示搜索内容</string>
    <string name="alice_search_display_adapt_default_title">适配默认搜索引擎</string>
    <string name="alice_search_display_adapt_default_summary">开启时，当前默认搜索引擎的搜索结果页只显示搜索内容。</string>
    <string name="alice_search_display_scope_hint">仅对默认搜索引擎和下方列表中的搜索网站生效。点击任意网站可以编辑或删除。</string>
    <string name="alice_search_display_add_title">添加自定义适配</string>
    <string name="alice_search_display_add_summary">输入搜索网址，用 %s 表示搜索内容。</string>
    <string name="alice_search_display_list_title">适配的搜索网站</string>
    <string name="alice_search_display_dialog_add">添加搜索网站</string>
    <string name="alice_search_display_dialog_edit">编辑搜索网站</string>
    <string name="alice_search_display_url_hint">包含 %s 的搜索网址</string>
    <string name="alice_search_display_url_invalid">请输入包含 %s 的有效 http(s) 搜索网址。</string>
    <string name="alice_search_display_delete">删除</string>
    <string name="alice_search_display_custom_summary">自定义：%s</string>
</resources>
ALICE_EOF

# ---------- 新增设置页 ----------
mkdir -p "alice/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/toolbar/settings"
cat > "alice/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/toolbar/settings/AliceSearchDisplaySettingsFragment.java" << 'ALICE_EOF'
// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package org.chromium.chrome.browser.toolbar.settings;

import android.os.Bundle;
import android.view.LayoutInflater;
import android.view.View;
import android.widget.Button;

import androidx.appcompat.app.AlertDialog;
import androidx.preference.Preference;
import androidx.preference.PreferenceCategory;

import com.google.android.material.textfield.TextInputEditText;
import com.google.android.material.textfield.TextInputLayout;

import org.chromium.base.supplier.MonotonicObservableSupplier;
import org.chromium.base.supplier.ObservableSuppliers;
import org.chromium.base.supplier.SettableMonotonicObservableSupplier;
import org.chromium.build.annotations.NullMarked;
import org.chromium.build.annotations.Nullable;
import org.chromium.chrome.R;
import org.chromium.chrome.browser.omnibox.UrlBarData;
import org.chromium.chrome.browser.settings.ChromeBaseSettingsFragment;
import org.chromium.components.browser_ui.settings.ChromeBasePreference;
import org.chromium.components.browser_ui.settings.ChromeSwitchPreference;
import org.chromium.components.browser_ui.settings.SettingsUtils;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Set;

/** Alice: manages search-page URL matching for address bar query display. */
@NullMarked
public class AliceSearchDisplaySettingsFragment extends ChromeBaseSettingsFragment {
    private static final String PREF_ADAPT_DEFAULT_SEARCH_ENGINE =
            "alice_search_display_adapt_default";
    private static final String PREF_ADD_SEARCH_SITE = "alice_search_display_add";
    private static final String PREF_SEARCH_SITE_LIST = "alice_search_display_list";
    private static final String ALICE_LIST_ITEM_KEY_PREFIX = "alice_search_display_item_";

    private final SettableMonotonicObservableSupplier<String> mPageTitle =
            ObservableSuppliers.createMonotonic();
    private @Nullable PreferenceCategory mSearchSiteList;

    @Override
    public void onCreatePreferences(@Nullable Bundle savedInstanceState, @Nullable String rootKey) {
        mPageTitle.set(getString(R.string.alice_search_display_settings_title));
        SettingsUtils.addPreferencesFromResource(this, R.xml.alice_search_display_preferences);

        ChromeSwitchPreference adaptDefault =
                findPreference(PREF_ADAPT_DEFAULT_SEARCH_ENGINE);
        adaptDefault.setChecked(UrlBarData.isAliceAdaptDefaultSearchEngine());
        adaptDefault.setOnPreferenceChangeListener(
                (preference, newValue) -> {
                    UrlBarData.setAliceAdaptDefaultSearchEngine((boolean) newValue);
                    return true;
                });

        Preference addSearchSite = findPreference(PREF_ADD_SEARCH_SITE);
        addSearchSite.setOnPreferenceClickListener(
                preference -> {
                    showSearchSiteDialog(
                            /* existingTemplate= */ null, /* isDefault= */ false);
                    return true;
                });

        mSearchSiteList = findPreference(PREF_SEARCH_SITE_LIST);
        refreshSearchSiteList();
    }

    @Override
    public MonotonicObservableSupplier<String> getPageTitle() {
        return mPageTitle;
    }

    @Override
    public @AnimationType int getAnimationType() {
        return AnimationType.PROPERTY;
    }

    @Override
    public @Nullable String getMainMenuKey() {
        return "address_bar";
    }

    private void refreshSearchSiteList() {
        PreferenceCategory searchSiteList = mSearchSiteList;
        if (searchSiteList == null) return;

        for (int index = searchSiteList.getPreferenceCount() - 1; index >= 0; index--) {
            Preference preference = searchSiteList.getPreference(index);
            String key = preference.getKey();
            if (key != null && key.startsWith(ALICE_LIST_ITEM_KEY_PREFIX)) {
                searchSiteList.removePreference(preference);
            }
        }

        int order = 0;
        for (String template : UrlBarData.getAliceVisibleDefaultSearchDisplayTemplates()) {
            addSearchSitePreference(template, order++, /* isDefault= */ true);
        }

        List<String> customTemplates =
                new ArrayList<>(UrlBarData.getAliceCustomSearchDisplayTemplates());
        customTemplates.sort(
                Comparator.comparing(
                        UrlBarData::getAliceSearchDisplayTemplateTitle,
                        String.CASE_INSENSITIVE_ORDER));
        for (String template : customTemplates) {
            addSearchSitePreference(template, order++, /* isDefault= */ false);
        }
        notifyPreferencesUpdated();
    }

    private void addSearchSitePreference(String template, int order, boolean isDefault) {
        PreferenceCategory searchSiteList = mSearchSiteList;
        if (searchSiteList == null) return;

        ChromeBasePreference preference = new ChromeBasePreference(requireContext());
        preference.setKey(
                ALICE_LIST_ITEM_KEY_PREFIX
                        + Integer.toHexString(template.hashCode())
                        + "_"
                        + order);
        preference.setOrder(order);
        preference.setPersistent(false);
        preference.setTitle(UrlBarData.getAliceSearchDisplayTemplateTitle(template));
        preference.setSummary(
                isDefault
                        ? template
                        : getString(R.string.alice_search_display_custom_summary, template));
        preference.setSelectable(true);
        preference.setOnPreferenceClickListener(
                clicked -> {
                    showSearchSiteDialog(template, isDefault);
                    return true;
                });
        searchSiteList.addPreference(preference);
    }

    private void showSearchSiteDialog(@Nullable String existingTemplate, boolean isDefault) {
        View customView =
                LayoutInflater.from(requireContext())
                        .inflate(R.layout.alice_search_display_dialog, /* root= */ null);
        TextInputLayout inputLayout =
                customView.findViewById(R.id.alice_search_display_url_layout);
        TextInputEditText input = customView.findViewById(R.id.alice_search_display_url);
        if (existingTemplate != null) {
            input.setText(existingTemplate);
        }

        AlertDialog.Builder builder =
                new AlertDialog.Builder(
                                requireContext(), R.style.ThemeOverlay_BrowserUI_AlertDialog)
                        .setTitle(
                                existingTemplate == null
                                        ? R.string.alice_search_display_dialog_add
                                        : R.string.alice_search_display_dialog_edit)
                        .setView(customView)
                        .setPositiveButton(
                                existingTemplate == null ? R.string.add : R.string.save,
                                /* listener= */ null)
                        .setNegativeButton(android.R.string.cancel, /* listener= */ null);
        if (existingTemplate != null) {
            builder.setNeutralButton(
                    R.string.alice_search_display_delete,
                    (dialog, which) -> {
                        if (isDefault) {
                            UrlBarData.hideAliceDefaultSearchDisplayTemplate(existingTemplate);
                        } else {
                            UrlBarData.removeAliceCustomSearchDisplayTemplate(existingTemplate);
                        }
                        refreshSearchSiteList();
                    });
        }

        AlertDialog dialog = builder.create();
        dialog.setOnShowListener(
                ignored -> {
                    Button positive = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
                    positive.setOnClickListener(
                            clicked -> {
                                String template =
                                        input.getText() == null
                                                ? ""
                                                : input.getText().toString().trim();
                                if (!UrlBarData.isAliceSearchDisplayTemplateValid(template)) {
                                    inputLayout.setError(
                                            getString(
                                                    R.string.alice_search_display_url_invalid));
                                    return;
                                }

                                inputLayout.setError(null);
                                if (existingTemplate != null) {
                                    if (isDefault) {
                                        UrlBarData.hideAliceDefaultSearchDisplayTemplate(
                                                existingTemplate);
                                    } else {
                                        UrlBarData.removeAliceCustomSearchDisplayTemplate(
                                                existingTemplate);
                                    }
                                }
                                UrlBarData.addAliceCustomSearchDisplayTemplate(
                                        UrlBarData.normalizeAliceSearchDisplayTemplate(template));
                                refreshSearchSiteList();
                                dialog.dismiss();
                            });
                });
        dialog.show();
    }
}
ALICE_EOF

# ---------- 注册新增源码和资源 ----------
sed -i '/^chrome_java_ext_sources = \[$/a\
  # Alice patch start 0093\
  "//alice/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/toolbar/settings/AliceSearchDisplaySettingsFragment.java",\
  # Alice patch end 0093\
' "$path1"

sed -i '/^chrome_app_java_resources_ext_sources = \[$/a\
  # Alice patch start 0093\
  "//alice/chromium_src/chrome/android/java/res/xml/alice_search_display_preferences.xml",\
  "//alice/chromium_src/chrome/android/java/res/layout/alice_search_display_dialog.xml",\
  "//alice/chromium_src/chrome/android/java/res/values/alice_search_display_strings.xml",\
  "//alice/chromium_src/chrome/android/java/res/values-zh/alice_search_display_strings.xml",\
  # Alice patch end 0093\
' "$path2"

# ---------- 设置 - 地址栏：总开关和适配列表入口 ----------
sed -i 's|^</PreferenceScreen>$|    <!-- Alice patch start 0093 -->\
    <org.chromium.components.browser_ui.settings.ChromeSwitchPreference\
        android:key="alice_search_display_enabled"\
        android:order="3"\
        android:title="Show search text in the address bar"\
        android:summary="Use the search text instead of the full URL for the default and listed search engines." />\
\
    <org.chromium.components.browser_ui.settings.ChromeBasePreference\
        android:fragment="org.chromium.chrome.browser.toolbar.settings.AliceSearchDisplaySettingsFragment"\
        android:key="alice_search_display_settings"\
        android:order="4"\
        android:persistent="false"\
        android:title="Search sites shown as search text"\
        android:summary="Manage default-engine adaptation and custom search URL templates." />\
    <!-- Alice patch end 0093 -->\
</PreferenceScreen>|' "$path3"

sed -i '/^import androidx\.annotation\.IntDef;$/i\
// Alice patch start 0093\
import androidx.preference.Preference;\
// Alice patch end 0093\
' "$path4"

sed -i '/^import org\.chromium\.chrome\.browser\.settings\.ChromeBaseSettingsFragment;$/i\
// Alice patch start 0093\
import org.chromium.chrome.browser.omnibox.UrlBarData;\
// Alice patch end 0093\
' "$path4"

sed -i '/^import org\.chromium\.components\.browser_ui\.settings\.SettingsUtils;$/i\
// Alice patch start 0093\
import org.chromium.components.browser_ui.settings.ChromeSwitchPreference;\
// Alice patch end 0093\
' "$path4"

sed -i '/^        overrideDescriptionIfFoldable();$/a\
\
        // Alice patch start 0093\
        initAliceSearchDisplayPreferences();\
        // Alice patch end 0093\
' "$path4"

sed -i '/^    private void overrideDescriptionIfFoldable() {$/i\
    // Alice patch start 0093\
    /** Initializes the master switch and the adapter-list entry. */\
    private void initAliceSearchDisplayPreferences() {\
        ChromeSwitchPreference switchPref =\
                (ChromeSwitchPreference) findPreference("alice_search_display_enabled");\
        Preference settingsPref = findPreference("alice_search_display_settings");\
        String language =\
                getResources().getConfiguration().getLocales().get(0).getLanguage();\
        if ("zh".equals(language)) {\
            switchPref.setTitle("地址栏显示搜索内容");\
            switchPref.setSummary(\
                    "打开的搜索页优先显示搜索内容，而不是完整地址；仅适配默认搜索引擎和指定搜索引擎。");\
            settingsPref.setTitle("适配的搜索引擎");\
            settingsPref.setSummary("管理默认搜索引擎适配和自定义搜索网址模板。");\
        }\
        switchPref.setChecked(UrlBarData.isAliceSearchDisplayEnabled());\
        switchPref.setOnPreferenceChangeListener(\
                (preference, newValue) -> {\
                    org.chromium.chrome.browser.preferences.ChromeSharedPreferences.getInstance()\
                            .writeBoolean(\
                                    UrlBarData.ALICE_SEARCH_DISPLAY_ENABLED_PREF,\
                                    (boolean) newValue);\
                    return true;\
                });\
    }\
    // Alice patch end 0093\
' "$path4"

# ---------- 地址栏展示与 URL 模板匹配 ----------
sed -i '/^import org\.chromium\.components\.omnibox\.OmniboxCapabilities;$/a\
// Alice patch start 0093\
import org.chromium.chrome.browser.preferences.ChromeSharedPreferences;\
import org.chromium.components.search_engines.TemplateUrlService;\
// Alice patch end 0093\
' "$path5"

sed -i 's|^import java\.util\.Set;$|// Alice patch start 0093\nimport java.util.ArrayList;\nimport java.util.LinkedHashSet;\nimport java.util.List;\nimport java.util.Locale;\n// Alice patch end 0093\nimport java.util.Set;|' "$path5"

sed -i '/^    \/\*\* Represents an empty URL bar\. \*\/$/i\
    // Alice patch start 0093\
    public static final String ALICE_SEARCH_DISPLAY_ENABLED_PREF =\
            "alice_search_display_enabled";\
    public static final String ALICE_SEARCH_DISPLAY_ADAPT_DEFAULT_PREF =\
            "alice_search_display_adapt_default";\
    public static final String ALICE_SEARCH_DISPLAY_CUSTOM_TEMPLATES_PREF =\
            "alice_search_display_custom_templates";\
    public static final String ALICE_SEARCH_DISPLAY_HIDDEN_DEFAULTS_PREF =\
            "alice_search_display_hidden_defaults";\
    private static final String ALICE_SEARCH_TERMS_MARKER =\
            "alice_search_terms_marker";\
    private static final List<String> ALICE_DEFAULT_SEARCH_DISPLAY_TEMPLATES =\
            List.of(\
                    "https://www.google.com/search?q=%s",\
                    "https://www.bing.com/search?q=%s",\
                    "https://cn.bing.com/search?q=%s",\
                    "https://www.baidu.com/s?wd=%s",\
                    "https://duckduckgo.com/?q=%s");\
    // Alice patch end 0093\
' "$path5"

sed -i '/^    public static void setShouldShowUrlForTesting(boolean shouldShow) {$/i\
    // Alice patch start 0093\
    static final class AliceSearchData extends UrlBarData {\
        AliceSearchData(GURL url, String query) {\
            // No host range: show the query from the beginning, including any slashes.\
            super(url, query, 0, 0, url.getSpec());\
        }\
    }\
\
    public static boolean isAliceSearchDisplayEnabled() {\
        return ChromeSharedPreferences.getInstance()\
                .readBoolean(ALICE_SEARCH_DISPLAY_ENABLED_PREF, true);\
    }\
\
    public static boolean isAliceAdaptDefaultSearchEngine() {\
        return ChromeSharedPreferences.getInstance()\
                .readBoolean(ALICE_SEARCH_DISPLAY_ADAPT_DEFAULT_PREF, true);\
    }\
\
    public static void setAliceAdaptDefaultSearchEngine(boolean enabled) {\
        ChromeSharedPreferences.getInstance()\
                .writeBoolean(ALICE_SEARCH_DISPLAY_ADAPT_DEFAULT_PREF, enabled);\
    }\
\
    public static List<String> getAliceVisibleDefaultSearchDisplayTemplates() {\
        Set<String> hiddenDefaults =\
                ChromeSharedPreferences.getInstance()\
                        .readStringSet(ALICE_SEARCH_DISPLAY_HIDDEN_DEFAULTS_PREF);\
        List<String> visibleDefaults = new ArrayList<>();\
        for (String template : ALICE_DEFAULT_SEARCH_DISPLAY_TEMPLATES) {\
            if (!hiddenDefaults.contains(template)) visibleDefaults.add(template);\
        }\
        return visibleDefaults;\
    }\
\
    public static void hideAliceDefaultSearchDisplayTemplate(String template) {\
        Set<String> hiddenDefaults =\
                new LinkedHashSet<>(\
                        ChromeSharedPreferences.getInstance()\
                                .readStringSet(ALICE_SEARCH_DISPLAY_HIDDEN_DEFAULTS_PREF));\
        hiddenDefaults.add(template);\
        ChromeSharedPreferences.getInstance()\
                .writeStringSet(ALICE_SEARCH_DISPLAY_HIDDEN_DEFAULTS_PREF, hiddenDefaults);\
    }\
\
    public static Set<String> getAliceCustomSearchDisplayTemplates() {\
        return new LinkedHashSet<>(\
                ChromeSharedPreferences.getInstance()\
                        .readStringSet(ALICE_SEARCH_DISPLAY_CUSTOM_TEMPLATES_PREF));\
    }\
\
    public static void addAliceCustomSearchDisplayTemplate(String template) {\
        Set<String> templates = getAliceCustomSearchDisplayTemplates();\
        templates.add(normalizeAliceSearchDisplayTemplate(template));\
        ChromeSharedPreferences.getInstance()\
                .writeStringSet(ALICE_SEARCH_DISPLAY_CUSTOM_TEMPLATES_PREF, templates);\
    }\
\
    public static void removeAliceCustomSearchDisplayTemplate(String template) {\
        Set<String> templates = getAliceCustomSearchDisplayTemplates();\
        templates.remove(template);\
        templates.remove(normalizeAliceSearchDisplayTemplate(template));\
        ChromeSharedPreferences.getInstance()\
                .writeStringSet(ALICE_SEARCH_DISPLAY_CUSTOM_TEMPLATES_PREF, templates);\
    }\
\
    public static String normalizeAliceSearchDisplayTemplate(String template) {\
        String normalized = template.trim();\
        return normalized.contains("://") ? normalized : "https://" + normalized;\
    }\
\
    public static boolean isAliceSearchDisplayTemplateValid(String template) {\
        String normalized = normalizeAliceSearchDisplayTemplate(template);\
        int markerIndex = normalized.indexOf("%s");\
        if (markerIndex < 0 || markerIndex != normalized.lastIndexOf("%s")) {\
            return false;\
        }\
        Uri expanded = Uri.parse(normalized.replace("%s", ALICE_SEARCH_TERMS_MARKER));\
        String scheme = expanded.getScheme();\
        String host = expanded.getHost();\
        if (scheme == null\
                || (!scheme.equals("http") && !scheme.equals("https"))\
                || TextUtils.isEmpty(host)\
                || host.contains(ALICE_SEARCH_TERMS_MARKER)) {\
            return false;\
        }\
        String path = expanded.getPath();\
        if (path != null && path.contains(ALICE_SEARCH_TERMS_MARKER)) return true;\
        for (String queryName : expanded.getQueryParameterNames()) {\
            for (String queryValue : expanded.getQueryParameters(queryName)) {\
                if (queryValue.contains(ALICE_SEARCH_TERMS_MARKER)) return true;\
            }\
        }\
        return false;\
    }\
\
    public static String getAliceSearchDisplayTemplateTitle(String template) {\
        Uri uri = Uri.parse(normalizeAliceSearchDisplayTemplate(template));\
        String host = uri.getHost();\
        if (TextUtils.isEmpty(host)) return template;\
        String normalizedHost = host.toLowerCase(Locale.ROOT);\
        return normalizedHost.startsWith("www.")\
                ? normalizedHost.substring("www.".length())\
                : normalizedHost;\
    }\
\
    /** Returns the query text to display, or null when the URL is not adapted. */\
    public static @Nullable String getAliceSearchDisplayText(\
            @Nullable TemplateUrlService templateUrlService, GURL url) {\
        if (!isAliceSearchDisplayEnabled() || GURL.isEmptyOrInvalid(url)) return null;\
\
        String query = null;\
        String spec = url.getSpec();\
        Uri uri = Uri.parse(spec);\
        for (String template : getAliceVisibleDefaultSearchDisplayTemplates()) {\
            query = extractAliceSearchQuery(uri, template);\
            if (!TextUtils.isEmpty(query)) break;\
        }\
        if (TextUtils.isEmpty(query)) {\
            for (String template : getAliceCustomSearchDisplayTemplates()) {\
                query = extractAliceSearchQuery(uri, template);\
                if (!TextUtils.isEmpty(query)) break;\
            }\
        }\
        TemplateUrlService service = templateUrlService;\
        if (service != null) {\
            boolean isDefaultSearchPage =\
                    service.isLoaded()\
                            \&\& service.isSearchResultsPageFromDefaultSearchProvider(url);\
            if (isDefaultSearchPage\
                    \&\& (!TextUtils.isEmpty(query)\
                            || isAliceAdaptDefaultSearchEngine())) {\
                String defaultSearchQuery = service.getSearchQueryForUrl(url);\
                if (!TextUtils.isEmpty(defaultSearchQuery)) query = defaultSearchQuery;\
            }\
        }\
        if (query == null) return null;\
        query = query.trim();\
        return query.isEmpty() ? null : query;\
    }\
\
    private static @Nullable String extractAliceSearchQuery(Uri actualUri, String template) {\
        if (!isAliceSearchDisplayTemplateValid(template)) return null;\
        String normalized = normalizeAliceSearchDisplayTemplate(template);\
        Uri templateUri =\
                Uri.parse(normalized.replace("%s", ALICE_SEARCH_TERMS_MARKER));\
        String actualHost = actualUri.getHost();\
        String templateHost = templateUri.getHost();\
        if (!aliceHostMatches(actualHost, templateHost)) return null;\
\
        ArrayList<String> queryNames = new ArrayList<>(templateUri.getQueryParameterNames());\
        for (String queryName : queryNames) {\
            List<String> templateValues = templateUri.getQueryParameters(queryName);\
            List<String> actualValues = getAliceDecodedQueryValues(actualUri, queryName);\
            for (String templateValue : templateValues) {\
                for (String actualValue : actualValues) {\
                    String query =\
                            extractAliceTemplateValue(\
                                    actualValue,\
                                    templateValue,\
                                    templateValue.indexOf(ALICE_SEARCH_TERMS_MARKER));\
                    if (!TextUtils.isEmpty(query)) return query;\
                }\
            }\
        }\
\
        String templatePath = templateUri.getPath();\
        String actualPath = actualUri.getPath();\
        if (templatePath != null \&\& actualPath != null) {\
            return extractAliceTemplateValue(\
                    actualPath,\
                    templatePath,\
                    templatePath.indexOf(ALICE_SEARCH_TERMS_MARKER));\
        }\
        return null;\
    }\
\
    private static List<String> getAliceDecodedQueryValues(Uri actualUri, String queryName) {\
        List<String> values = new ArrayList<>();\
        String encodedQuery = actualUri.getEncodedQuery();\
        if (TextUtils.isEmpty(encodedQuery)) return values;\
        for (String pair : encodedQuery.split("&")) {\
            int separatorIndex = pair.indexOf("=");\
            String encodedName =\
                    separatorIndex < 0 ? pair : pair.substring(0, separatorIndex);\
            String encodedValue =\
                    separatorIndex < 0 ? "" : pair.substring(separatorIndex + 1);\
            if (queryName.equals(decodeAliceQueryText(encodedName))) {\
                values.add(decodeAliceQueryText(encodedValue));\
            }\
        }\
        return values;\
    }\
\
    /** Decodes form-style query text, preserving an encoded literal plus (%2B). */\
    private static String decodeAliceQueryText(String encodedValue) {\
        return Uri.decode(encodedValue.replace("+", "%20"));\
    }\
\
    private static @Nullable String extractAliceTemplateValue(\
            String actualValue, String templateValue, int markerIndex) {\
        if (markerIndex < 0) return null;\
        String prefix = templateValue.substring(0, markerIndex);\
        String suffix =\
                templateValue.substring(markerIndex + ALICE_SEARCH_TERMS_MARKER.length());\
        if (!actualValue.startsWith(prefix)\
                || !actualValue.endsWith(suffix)\
                || actualValue.length() < prefix.length() + suffix.length()) {\
            return null;\
        }\
        return actualValue.substring(\
                prefix.length(), actualValue.length() - suffix.length());\
    }\
\
    private static boolean aliceHostMatches(\
            @Nullable String actualHost, @Nullable String templateHost) {\
        if (TextUtils.isEmpty(actualHost) || TextUtils.isEmpty(templateHost)) return false;\
        String normalizedActual = actualHost.toLowerCase(Locale.ROOT);\
        String normalizedTemplate = templateHost.toLowerCase(Locale.ROOT);\
        if (normalizedTemplate.startsWith("www.")) {\
            normalizedTemplate = normalizedTemplate.substring("www.".length());\
        }\
        return normalizedActual.equals(normalizedTemplate)\
                || normalizedActual.endsWith("." + normalizedTemplate);\
    }\
    // Alice patch end 0093\
' "$path5"

# ---------- 设置变化时立即刷新当前地址栏 ----------
sed -i '/^import android\.content\.Context;$/a\
// Alice patch start 0093\
import android.content.SharedPreferences;\
// Alice patch end 0093\
' "$path6"

sed -i '/^import org\.chromium\.base\.CommandLine;$/a\
// Alice patch start 0093\
import org.chromium.base.ContextUtils;\
// Alice patch end 0093\
' "$path6"

sed -i '/^    private @Nullable PrefChangeRegistrar mPrefChangeRegistrar;$/a\
    // Alice patch start 0093\
    private final SharedPreferences.OnSharedPreferenceChangeListener\
            mAliceSearchDisplayPreferenceListener =\
                    (preferences, key) -> {\
                        if (!TextUtils.equals(\
                                        key,\
                                        UrlBarData.ALICE_SEARCH_DISPLAY_ENABLED_PREF)\
                                \&\& !TextUtils.equals(\
                                        key,\
                                        UrlBarData.ALICE_SEARCH_DISPLAY_ADAPT_DEFAULT_PREF)\
                                \&\& !TextUtils.equals(\
                                        key,\
                                        UrlBarData.ALICE_SEARCH_DISPLAY_CUSTOM_TEMPLATES_PREF)\
                                \&\& !TextUtils.equals(\
                                        key,\
                                        UrlBarData.ALICE_SEARCH_DISPLAY_HIDDEN_DEFAULTS_PREF)) {\
                            return;\
                        }\
                        PostTask.postTask(\
                                TaskTraits.UI_DEFAULT,\
                                () -> {\
                                    if (mNativeInitialized) updateUrl();\
                                });\
                    };\
    // Alice patch end 0093\
' "$path6"

sed -i '/^        mLocationBarDataProvider\.addObserver(this);$/a\
        // Alice patch start 0093\
        ContextUtils.getAppSharedPreferences()\
                .registerOnSharedPreferenceChangeListener(\
                        mAliceSearchDisplayPreferenceListener);\
        // Alice patch end 0093\
' "$path6"

sed -i '/^        mLocationBarDataProvider\.removeObserver(this);$/a\
        // Alice patch start 0093\
        ContextUtils.getAppSharedPreferences()\
                .unregisterOnSharedPreferenceChangeListener(\
                        mAliceSearchDisplayPreferenceListener);\
        // Alice patch end 0093\
' "$path6"

sed -i '/^    \/\* package \*\/ void setUrl(GURL currentUrl, UrlBarData urlBarData) {$/,/^    }$/ {
    /^        if (mCurrentInput != null) {$/,/^        }$/ {
        /^        }$/a\
        // Alice patch start 0093\
        String query =\
                UrlBarData.getAliceSearchDisplayText(\
                        mTemplateUrlServiceSupplier.get(), currentUrl);\
        if (query != null) urlBarData = new UrlBarData.AliceSearchData(currentUrl, query);\
        // Alice patch end 0093
    }
}' "$path6"

# ---------- 手机地址栏：搜索词放不下时，图标和文字一起靠左 ----------
# 等到算出可用宽度再决定是否启用居中约束，避免每次测量来回切换布局。
sed -i '/^            boolean shouldCenter = shouldCenterUrlAndStatus();$/,/^                updateUrlBarWidth(widthMeasureSpec, heightMeasureSpec);$/c\
            // Alice patch start 0093\
            if (isToolbarUiRefactorEnabled() || wasCentering) {\
                updateUrlBarWidth(widthMeasureSpec, heightMeasureSpec, shouldCenterUrlAndStatus());\
            // Alice patch end 0093
' "$path7"

sed -i '/^    private void updateUrlBarWidth(int widthMeasureSpec, int heightMeasureSpec) {$/,/^    }$/ {
    /^    private void updateUrlBarWidth(int widthMeasureSpec, int heightMeasureSpec) {$/c\
    // Alice patch start 0093\
    private void updateUrlBarWidth(\
            int widthMeasureSpec, int heightMeasureSpec, boolean shouldCenter) {\
    // Alice patch end 0093
    /^        if (mIsCenteringApplied) {$/c\
        // Alice patch start 0093\
        int finalUrlWidth = 0;\
        boolean fitsInCenteringSpace = false;\
        if (shouldCenter) {\
        // Alice patch end 0093
    /^            boolean fitsInCenteringSpace = desiredUrlWidth <= maxUrlWidth;$/,/^        }$/c\
            // Alice patch start 0093\
            fitsInCenteringSpace = desiredUrlWidth <= maxUrlWidth;\
            if (!fitsInCenteringSpace\
                    && mUrlCoordinator != null\
                    && mUrlCoordinator.getUrlBarData() instanceof UrlBarData.AliceSearchData) {\
                shouldCenter = false;\
            }\
            finalUrlWidth = Math.min(desiredUrlWidth, maxUrlWidth);\
        }\
        if (shouldCenter != mIsCenteringApplied) {\
            mIsCenteringApplied = shouldCenter;\
            setCenteringUrlAndStatusConstraints(shouldCenter);\
        }\
        updateUrlBarCenteringProperties(\
                shouldCenter, fitsInCenteringSpace, finalUrlWidth, urlBarLayoutParams);\
        // Alice patch end 0093
}' "$path7"
