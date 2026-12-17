#!/bin/bash
# 图片菜单保留“图片另存为”，同时恢复直接保存到默认下载目录的“下载图片”。

set -e

path1="chrome/android/java/res/values/ids.xml"
path2="chrome/android/java/src/org/chromium/chrome/browser/contextmenu/ChromeContextMenuItem.java"
path3="chrome/android/java/src/org/chromium/chrome/browser/contextmenu/ChromeContextMenuPopulator.java"

# 检测是否已应用
if grep -q 'Alice patch start 0107' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 为直接下载图片增加独立的菜单项 ID。
sed -i '/^    <item type="id" name="contextmenu_direct_share_image" \/>$/a\
    <!-- Alice patch start 0107 -->\
    <item type="id" name="contextmenu_download_image" />\
    <!-- Alice patch end 0107 -->' "$path1"

# 让图片菜单直接复用现有的“是否启用另存为”判断。
sed -i 's|^    private static boolean isSaveAsEnabled() {$|    // Alice patch start 0107\
    static boolean isSaveAsEnabled() {\
    // Alice patch end 0107|' "$path2"

# 复用现有的默认下载入口，不扩展原生下载链路。
sed -i '/^import org\.chromium\.chrome\.browser\.download\.DownloadUtils;$/i\
// Alice patch start 0107\
import org.chromium.chrome.browser.download.DownloadController;\
// Alice patch end 0107' "$path3"

# 在“图片另存为”正上方增加“下载图片”菜单项。
sed -i '/^            if (shouldShowSaveImage(isSrcDownloadableScheme)) {$/a\
                // Alice patch start 0107\
                if (ChromeContextMenuItem.isSaveAsEnabled()) {\
                    imageGroup.add(\
                            new ListItem(\
                                    ListItemType.MENU_ITEM,\
                                    buildListItemModel(\
                                            mContext.getString(R.string.contextmenu_save_image),\
                                            R.id.contextmenu_download_image,\
                                            !mIsDownloadRestrictedByPolicy)));\
                }\
                // Alice patch end 0107' "$path3"

# 点击“下载图片”时直接调用现有的默认目录下载接口。
sed -i '/^        } else if (itemId == R\.id\.contextmenu_save_image) {$/i\
        // Alice patch start 0107\
        } else if (itemId == R.id.contextmenu_download_image) {\
            recordContextMenuSelection(ContextMenuUma.Action.SAVE_IMAGE);\
            GURL url =\
                    (mMode == ContextMenuMode.THIN_WEB_VIEW\
                                    && mParams.getLinkUrl() != null\
                                    && mParams.getLinkUrl().isValid()\
                                    && !mParams.getLinkUrl().isEmpty())\
                            ? mParams.getLinkUrl()\
                            : mParams.getSrcUrl();\
            Tab tab = getTab();\
            if (mIsDownloadRestrictedByPolicy) {\
                showDownloadRestrictedToast();\
            } else if (tab != null\
                    && mItemDelegate.startDownload(url, /* isLink= */ false)) {\
                DownloadController.downloadUrl(url.getSpec(), tab);\
            }\
        // Alice patch end 0107' "$path3"
