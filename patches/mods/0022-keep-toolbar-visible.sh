#!/bin/bash
# 工具栏滑动时保持显示，并处理底置工具栏横滑时的接缝。

set -e

# 目标文件路径
path1="chrome/android/java/src/org/chromium/chrome/browser/compositor/layouts/ToolbarSwipeLayout.java"
path2="chrome/android/java/src/org/chromium/chrome/browser/compositor/scene_layer/ToolbarSwipeSceneLayer.java"
path3="chrome/browser/android/compositor/scene_layer/toolbar_swipe_scene_layer.cc"
path4="chrome/browser/android/compositor/scene_layer/toolbar_swipe_scene_layer.h"

# 检测是否已应用
if grep -q 'Alice patch start 0022' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# A0) 默认普通 NTP 滑动时，Android 工具栏保持唯一的可见工具栏。
sed -i '/^    private @Nullable LayoutTab mToTab; \/\/ Set to mLeftTab or mRightTab or null if undetermined.$/a\
    // Alice patch start 0022\
    private static final float ALICE_TOOLBAR_SWIPE_CURRENT_OFFSET_PX = 0.0f;\
    private static final float ALICE_TOOLBAR_SWIPE_TARGET_STRETCH_PX = 0.0f;\
    private boolean mAliceDisableCompositorToolbar;\
    private boolean mAliceHideControlView;\
    // Alice patch end 0022' "$path1"

sed -i '/^        NativePage nativePage = (currentTab != null) ? currentTab.getNativePage() : null;$/i\
        // Alice patch start 0022\
        Tab aliceSwipeSourceTab = model.getTabAtChecked(fromIndex);\
        mAliceDisableCompositorToolbar =\
                aliceSwipeSourceTab != null\
                        \&\& !aliceSwipeSourceTab.isIncognito()\
                        \&\& UrlUtilities.isNtpUrl(aliceSwipeSourceTab.getUrl());\
        if (mAliceDisableCompositorToolbar) {\
            if (mLeftToolbarOverlay != null) mLeftToolbarOverlay.setManualVisibility(false);\
            if (mRightToolbarOverlay != null) mRightToolbarOverlay.setManualVisibility(false);\
            if (mControlView != null \&\& mControlView.getVisibility() == View.VISIBLE) {\
                mAliceHideControlView = true;\
                mControlView.setVisibility(View.INVISIBLE);\
            }\
        }\
        // Alice patch end 0022' "$path1"

# 普通 NTP 已关闭合成器工具栏，无需再同步布局并捕获一条不会显示的工具栏。
sed -i '/^        if (nativePage != null [&][&] nativePage\.supportsEdgeToEdgeOnTop\(\)\) {$/,/^        }$/c\
        // Alice patch start 0022\
        if (nativePage != null\
                \&\& nativePage.supportsEdgeToEdgeOnTop()\
                \&\& !mAliceDisableCompositorToolbar) {\
            mForceLayoutUpdateAndCaptureRunnable.run();\
        }\
        // Alice patch end 0022' "$path1"

sed -i 's|^        layoutTab\.setShowToolbar(mMoveToolbar);$|        // Alice patch start 0022\n        layoutTab.setShowToolbar(mMoveToolbar \&\& !mAliceDisableCompositorToolbar);\n        // Alice patch end 0022|' "$path1"

sed -i '/^            if (mLeftToolbarOverlay != null) {$/,/^            }$/c\
            // Alice patch start 0022\
            if (mLeftToolbarOverlay != null) {\
                if (mAliceDisableCompositorToolbar) {\
                    mLeftToolbarOverlay.setManualVisibility(false);\
                } else {\
                    mLeftToolbarOverlay.setManualVisibility(true);\
                    mLeftToolbarOverlay.setAnonymize(mLeftTab != mFromTab);\
                    mLeftToolbarOverlay.setXOffset(leftX * dpToPx);\
                }\
            }\
            // Alice patch end 0022' "$path1"

sed -i '/^            if (mRightToolbarOverlay != null) {$/,/^            }$/c\
            // Alice patch start 0022\
            if (mRightToolbarOverlay != null) {\
                if (mAliceDisableCompositorToolbar) {\
                    mRightToolbarOverlay.setManualVisibility(false);\
                } else {\
                    mRightToolbarOverlay.setManualVisibility(true);\
                    mRightToolbarOverlay.setAnonymize(mRightTab != mFromTab);\
                    mRightToolbarOverlay.setXOffset(rightX * dpToPx);\
                }\
            }\
            // Alice patch end 0022' "$path1"

# A) 滑动期间不再申请 hiding token（也不动工具栏位置）
sed -i '/^    public boolean forceHideBrowserControlsAndroidView() {$/,/^    }$/c\
    public boolean forceHideBrowserControlsAndroidView() {\
        // Alice patch start 0022\
        // Alice: keep-toolbar-visible -- 滑动期间不强制隐藏 Android 工具栏，位置也不动。\
        return false;\
        // Alice patch end 0022\
    }\
\
    // Alice patch start 0022\
    private void restoreAliceControlView() {\
        if (!mAliceHideControlView) return;\
        if (mControlView != null) mControlView.setVisibility(View.VISIBLE);\
        mAliceHideControlView = false;\
    }\
    // Alice patch end 0022' "$path1"

sed -i '/^        super\.doneHiding();$/a\
        // Alice patch start 0022\
        restoreAliceControlView();\
        // Alice patch end 0022' "$path1"

sed -i '/^    private void init() {$/a\
        // Alice patch start 0022\
        restoreAliceControlView();\
        // Alice patch end 0022' "$path1"

sed -i '/^        super\.destroy();$/i\
        // Alice patch start 0022\
        restoreAliceControlView();\
        // Alice patch end 0022' "$path1"

# D) 底置工具栏横滑时不再额外偏移或拉伸，并把内容层裁剪到当前可见内容区，
#    避免目标页复用旧尺寸快照时纵向溢出。
sed -i '/^    public void update(@Nullable LayoutTab tab, boolean isLeftTab, int backgroundColor) {$/,/^    }$/c\
    // Alice patch start 0022\
    public void update(\
            @Nullable LayoutTab tab,\
            boolean isLeftTab,\
            int backgroundColor,\
            float stretchDownHeight,\
            float verticalOffsetPx,\
            float stretchPx,\
            int contentWidth,\
            int contentHeight) {\
        final float dpToPx = mContext.getResources().getDisplayMetrics().density;\
\
        ToolbarSwipeSceneLayerJni.get()\
                .updateLayer(\
                        mNativePtr,\
                        tab != null ? tab.get(LayoutTab.TAB_ID) : Tab.INVALID_TAB_ID,\
                        isLeftTab,\
                        tab != null ? tab.get(LayoutTab.CAN_USE_LIVE_TEXTURE) : false,\
                        backgroundColor,\
                        tab != null ? tab.get(LayoutTab.X) * dpToPx : 0,\
                        tab != null ? tab.get(LayoutTab.Y) * dpToPx : 0,\
                        stretchDownHeight,\
                        verticalOffsetPx,\
                        stretchPx,\
                        contentWidth,\
                        contentHeight);\
    }\
    // Alice patch end 0022' "$path2"

sed -i '/^        void updateLayer($/,/^                float y);$/c\
        // Alice patch start 0022\
        void updateLayer(\
                long nativeToolbarSwipeSceneLayer,\
                int id,\
                boolean leftTab,\
                boolean canUseLiveLayer,\
                int defaultBackgroundColor,\
                float x,\
                float y,\
                float stretchDownHeight,\
                float verticalOffsetPx,\
                float stretchPx,\
                int contentWidth,\
                int contentHeight);\
        // Alice patch end 0022' "$path2"

sed -i 's|^            mSceneLayer\.update(mLeftTab, true, backgroundColor);$|            // Alice patch start 0022\n            boolean verticalAdjustmentEnabled =\n                    mBrowserControlsVisibilityManager.getControlsPosition()\n                            == BrowserControlsStateProvider.ControlsPosition.BOTTOM;\n            float stretchDownHeight =\n                    verticalAdjustmentEnabled\n                            ? contentViewport.height()\n                                    * getContext().getResources().getDisplayMetrics().density\n                            : 0f;\n            // Alice patch end 0022\n            // Alice patch start 0022\n            boolean leftIsFromTab = mLeftTab == mFromTab;\n            mSceneLayer.update(\n                    mLeftTab,\n                    true,\n                    backgroundColor,\n                    stretchDownHeight,\n                    leftIsFromTab \&\& verticalAdjustmentEnabled\n                            ? ALICE_TOOLBAR_SWIPE_CURRENT_OFFSET_PX\n                            : 0f,\n                    !leftIsFromTab \&\& verticalAdjustmentEnabled\n                            ? ALICE_TOOLBAR_SWIPE_TARGET_STRETCH_PX\n                            : 0f,\n                    Math.max(0, Math.round(contentViewport.width())),\n                    Math.max(0, Math.round(contentViewport.height())));\n            // Alice patch end 0022|' "$path1"

sed -i 's|^            mSceneLayer\.update(mRightTab, false, backgroundColor);$|            // Alice patch start 0022\n            boolean rightIsFromTab = mRightTab == mFromTab;\n            mSceneLayer.update(\n                    mRightTab,\n                    false,\n                    backgroundColor,\n                    stretchDownHeight,\n                    rightIsFromTab \&\& verticalAdjustmentEnabled\n                            ? ALICE_TOOLBAR_SWIPE_CURRENT_OFFSET_PX\n                            : 0f,\n                    !rightIsFromTab \&\& verticalAdjustmentEnabled\n                            ? ALICE_TOOLBAR_SWIPE_TARGET_STRETCH_PX\n                            : 0f,\n                    Math.max(0, Math.round(contentViewport.width())),\n                    Math.max(0, Math.round(contentViewport.height())));\n            // Alice patch end 0022|' "$path1"

sed -i '/^#include "ui\/gfx\/geometry\/size.h"$/a\
// Alice patch start 0022\
#include "ui/gfx/geometry/transform.h"\
// Alice patch end 0022' "$path3"

sed -i 's|^                                         float y) {$|                                         float y,\n                                         // Alice patch start 0022\n                                         float stretch_down_height,\n                                         float vertical_offset_px,\n                                         float stretch_px,\n                                         int32_t content_width,\n                                         int32_t content_height) {\n  // Alice patch end 0022|' "$path3"

# 静态快照沿用捕获时的尺寸。将内容层裁剪到当前可见内容区，避免目标页
# 在使用旧尺寸快照的首帧纵向溢出。
sed -i '/^  content_layer->SetProperties(id, can_use_live_layer,$/,/^                               1.0f, false, gfx::Rect());$/c\
  // Alice patch start 0022\
  const bool should_clip = content_width > 0 \&\& content_height > 0;\
  const gfx::Rect content_clip =\
      should_clip ? gfx::Rect(0, 0, content_width, content_height)\
                  : gfx::Rect();\
  content_layer->SetProperties(id, can_use_live_layer,\
                               can_use_live_layer ? 0.0f : 1.0f, false, 1.0f,\
                               1.0f, should_clip, content_clip);\
  // Alice patch end 0022' "$path3"

sed -i '/^  content_layer->layer()->SetPosition(gfx::PointF(x, y));$/a\
  // Alice patch start 0022\
  if (stretch_down_height > 0 \&\& stretch_px > 0) {\
    content_layer->layer()->SetTransformOrigin(gfx::PointF());\
    content_layer->layer()->SetTransform(gfx::Transform::MakeScale(\
        1.0f, (stretch_down_height + stretch_px) / stretch_down_height));\
  } else if (vertical_offset_px > 0) {\
    content_layer->layer()->SetTransform(\
        gfx::Transform::MakeTranslation(0, vertical_offset_px));\
  } else {\
    content_layer->layer()->SetTransform(gfx::Transform());\
  }\
  // Alice patch end 0022' "$path3"

sed -i 's|^                   float y);$|                   float y,\n                   // Alice patch start 0022\n                   float stretch_down_height,\n                   float vertical_offset_px,\n                   float stretch_px,\n                   int32_t content_width,\n                   int32_t content_height);\n  // Alice patch end 0022|' "$path4"
