#!/bin/bash
# 隐藏手机地址栏左侧的网页控件按钮，并将网页信息入口保留在应用菜单。

set -e

# 地址栏网页控件图标类型判定
path1="chrome/browser/ui/android/omnibox/java/src/org/chromium/chrome/browser/omnibox/status/StatusMediator.java"
# 网页信息入口位置判定
path2="chrome/browser/util/android/java/src/org/chromium/chrome/browser/util/BrowserUiUtils.java"

# 检测是否已应用
if grep -q 'Alice patch start 0095' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 安全页面的网页控件图标不再进入地址栏状态图标。
sed -i '/^        } else if (mSecurityIconRes != Resources.ID_NULL) {$/,/^        }$/c\
        } else if (mSecurityIconRes != Resources.ID_NULL) {\
            // Alice patch start 0095\
            if (mPageSecurityLevel == ConnectionSecurityLevel.SECURE) {\
                return StatusIconType.NONE;\
            }\
            // Alice patch end 0095\
            return StatusIconType.SECURITY;\
        }' "$path1"

# 手机端固定将网页信息移入应用菜单。
sed -i '/^    public static boolean isPageInfoMovedToAppMenu(Context context) {$/,/^    }$/c\
    public static boolean isPageInfoMovedToAppMenu(Context context) {\
        // Alice patch start 0095\
        return !DeviceFormFactor.isNonMultiDisplayContextOnTablet(context);\
        // Alice patch end 0095\
    }' "$path2"
