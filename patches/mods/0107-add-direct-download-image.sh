#!/bin/bash
# 图片菜单保留“图片另存为”，同时恢复直接保存到默认下载目录的“下载图片”。

set -e

path1="chrome/android/java/res/values/ids.xml"
path2="chrome/android/java/src/org/chromium/chrome/browser/contextmenu/ChromeContextMenuItem.java"
path3="chrome/android/java/src/org/chromium/chrome/browser/contextmenu/ChromeContextMenuPopulator.java"
path4="components/embedder_support/android/java/src/org/chromium/components/embedder_support/contextmenu/ContextMenuNativeDelegate.java"
path5="chrome/browser/contextmenu/java/src/org/chromium/chrome/browser/contextmenu/ContextMenuNativeDelegateImpl.java"
path6="chrome/browser/android/context_menu/context_menu_native_delegate_impl.h"
path7="chrome/browser/android/context_menu/context_menu_native_delegate_impl.cc"
path8="chrome/browser/download/android/download_controller_base.h"
path9="chrome/browser/download/android/download_controller.h"
path10="chrome/browser/download/android/download_controller.cc"
path11="components/download/content/public/context_menu_download.h"
path12="components/download/content/internal/context_menu_download.cc"
path13="chrome/browser/download/android/download_controller_base.cc"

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

# 点击“下载图片”时沿用图片上下文菜单下载，只关闭保存位置询问。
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
            if (mIsDownloadRestrictedByPolicy) {\
                showDownloadRestrictedToast();\
            } else if (mItemDelegate.startDownload(url, /* isLink= */ false)) {\
                mNativeDelegate.startDownloadToDefaultDirectory(\
                        url, /* isMedia= */ true);\
            }\
        // Alice patch end 0107' "$path3"

# 为上下文菜单下载增加“直接保存到默认目录”的独立入口。
sed -i '/^    void startDownload(GURL url, boolean isMedia);$/a\
\
    // Alice patch start 0107\
    default void startDownloadToDefaultDirectory(GURL url, boolean isMedia) {\
        startDownload(url, isMedia);\
    }\
    // Alice patch end 0107' "$path4"

sed -i '/^        ContextMenuNativeDelegateImplJni\.get()\.startDownload(mNativePtr, url, isMedia);$/,/^    }$/c\
        // Alice patch start 0107\
        ContextMenuNativeDelegateImplJni.get().startDownload(mNativePtr, url, isMedia);\
    }\
\
    @Override\
    public void startDownloadToDefaultDirectory(GURL url, boolean isMedia) {\
        if (mNativePtr == null) return;\
\
        ContextMenuNativeDelegateImplJni.get()\
                .startDownloadToDefaultDirectory(mNativePtr, url, isMedia);\
    }\
    // Alice patch end 0107' "$path5"

sed -i '/^        void startDownload($/,/^                boolean isMedia);$/c\
        // Alice patch start 0107\
        void startDownload(\
                JniPtr<NativeContextMenuNativeDelegateImpl> self,\
                @JniType("GURL") GURL url,\
                boolean isMedia);\
\
        void startDownloadToDefaultDirectory(\
                JniPtr<NativeContextMenuNativeDelegateImpl> self,\
                @JniType("GURL") GURL url,\
                boolean isMedia);\
        // Alice patch end 0107' "$path5"

sed -i 's|^  void StartDownload(JNIEnv\* env, const GURL& gurl, bool jis_media);$|  // Alice patch start 0107\
  void StartDownload(JNIEnv* env, const GURL\& gurl, bool jis_media);\
  void StartDownloadToDefaultDirectory(JNIEnv* env,\
                                       const GURL\& gurl,\
                                       bool jis_media);\
  // Alice patch end 0107|' "$path6"

sed -i '/^void ContextMenuNativeDelegateImpl::StartDownload(JNIEnv\* env,$/,/^}$/c\
// Alice patch start 0107\
void ContextMenuNativeDelegateImpl::StartDownload(JNIEnv* env,\
                                                  const GURL\& url,\
                                                  bool jis_media) {\
  DownloadControllerBase::Get()->StartContextMenuDownload(\
      url, *context_menu_params_, web_contents_, jis_media);\
}\
\
void ContextMenuNativeDelegateImpl::StartDownloadToDefaultDirectory(\
    JNIEnv* env,\
    const GURL\& url,\
    bool jis_media) {\
  DownloadControllerBase::Get()->StartContextMenuDownloadToDefaultDirectory(\
      url, *context_menu_params_, web_contents_, jis_media);\
}\
// Alice patch end 0107' "$path7"

sed -i '/^  virtual void StartContextMenuDownload($/,/^      bool is_media) = 0;$/c\
  // Alice patch start 0107\
  virtual void StartContextMenuDownload(\
      const GURL\& url,\
      const content::ContextMenuParams\& params,\
      content::WebContents* web_contents,\
      bool is_media) = 0;\
\
  virtual void StartContextMenuDownloadToDefaultDirectory(\
      const GURL\& url,\
      const content::ContextMenuParams\& params,\
      content::WebContents* web_contents,\
      bool is_media);\
  // Alice patch end 0107' "$path8"

sed -i '/^DownloadControllerBase\* DownloadControllerBase::download_controller_ = nullptr;$/a\
\
// Alice patch start 0107\
void DownloadControllerBase::StartContextMenuDownloadToDefaultDirectory(\
    const GURL\& url,\
    const content::ContextMenuParams\& params,\
    content::WebContents* web_contents,\
    bool is_media) {\
  StartContextMenuDownload(url, params, web_contents, is_media);\
}\
// Alice patch end 0107' "$path13"

sed -i '/^  void StartContextMenuDownload(const GURL& url,$/,/^                                bool is_media) override;$/c\
  // Alice patch start 0107\
  void StartContextMenuDownload(const GURL\& url,\
                                const content::ContextMenuParams\& params,\
                                content::WebContents* web_contents,\
                                bool is_media) override;\
  void StartContextMenuDownloadToDefaultDirectory(\
      const GURL\& url,\
      const content::ContextMenuParams\& params,\
      content::WebContents* web_contents,\
      bool is_media) override;\
  // Alice patch end 0107' "$path9"

sed -i '/^void DownloadController::StartContextMenuDownload($/,/^}$/c\
// Alice patch start 0107\
void DownloadController::StartContextMenuDownload(\
    const GURL\& url,\
    const ContextMenuParams\& params,\
    WebContents* web_contents,\
    bool is_media) {\
  if (!web_contents) {\
    return;\
  }\
\
  RecordDownloadSource(DOWNLOAD_INITIATED_BY_CONTEXT_MENU);\
  auto origin = offline_pages::android::OfflinePageBridge::GetEncodedOriginApp(\
      web_contents);\
  download::CreateContextMenuDownload(url, web_contents, params, origin,\
                                      is_media);\
}\
\
void DownloadController::StartContextMenuDownloadToDefaultDirectory(\
    const GURL\& url,\
    const ContextMenuParams\& params,\
    WebContents* web_contents,\
    bool is_media) {\
  if (!web_contents) {\
    return;\
  }\
\
  RecordDownloadSource(DOWNLOAD_INITIATED_BY_CONTEXT_MENU);\
  auto origin = offline_pages::android::OfflinePageBridge::GetEncodedOriginApp(\
      web_contents);\
  download::CreateContextMenuDownload(\
      url, web_contents, params, origin, is_media,\
      /*prompt_for_save_location=*/false);\
}\
// Alice patch end 0107' "$path10"

sed -i '/^void CreateContextMenuDownload(const GURL& url,$/,/^                               bool is_media);$/c\
// Alice patch start 0107\
void CreateContextMenuDownload(const GURL\& url,\
                               content::WebContents* web_contents,\
                               const content::ContextMenuParams\& params,\
                               const std::string\& origin,\
                               bool is_media);\
void CreateContextMenuDownload(const GURL\& url,\
                               content::WebContents* web_contents,\
                               const content::ContextMenuParams\& params,\
                               const std::string\& origin,\
                               bool is_media,\
                               bool prompt_for_save_location);\
// Alice patch end 0107' "$path11"

sed -i '/^void CreateContextMenuDownload(const GURL& url,$/,/^                               bool is_media) {$/c\
// Alice patch start 0107\
void CreateContextMenuDownload(const GURL\& url,\
                               content::WebContents* web_contents,\
                               const content::ContextMenuParams\& params,\
                               const std::string\& origin,\
                               bool is_media,\
                               bool prompt_for_save_location) {\
// Alice patch end 0107' "$path12"

sed -i '/^  dl_params->set_prompt($/,/^      base::android::device_info::is_desktop());$/c\
  // Alice patch start 0107\
  dl_params->set_prompt(prompt_for_save_location);\
  // Alice patch end 0107' "$path12"

sed -i '/^namespace download {$/a\
\
// Alice patch start 0107\
void CreateContextMenuDownload(const GURL\& url,\
                               content::WebContents* web_contents,\
                               const content::ContextMenuParams\& params,\
                               const std::string\& origin,\
                               bool is_media) {\
  CreateContextMenuDownload(\
      url, web_contents, params, origin, is_media,\
      base::FeatureList::IsEnabled(\
          download::features::kEnableDownloadSaveAsContextMenu) ||\
          base::android::device_info::is_desktop());\
}\
// Alice patch end 0107' "$path12"
