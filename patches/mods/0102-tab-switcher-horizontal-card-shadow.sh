#!/bin/bash
# 标签管理页横向牌堆：为每张卡片添加柔和的圆角阴影。
# 依赖 0036-tab-switcher-horizontal.sh。
# 列表外和卡片内阴影共用一次离屏合成：各区域互斥，并统一取阴影最大透明度，
# 让右侧所有卡片都能压住左侧，同时任何位置都不会叠加多层阴影。
# 预览层只补画紧邻右卡的一张圆角阴影，不再额外创建离屏层。
# 所有层级、背景、触摸与绘制调整仅在横向样式启用；网格样式保持上游原始行为。

set -e

path1="alice/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/tasks/tab_management/AliceTabStackHelper.java"
path2="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListRecyclerView.java"
path3="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/HubCoordinator.java"
path4="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/HubPaneHostView.java"
path5="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/HubAnimationConstants.java"
path6="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandImageView.java"
path7="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListContainerViewBinder.java"
path8="chrome/android/java/src/org/chromium/chrome/browser/hub/HubLayout.java"

# 检测是否已应用
if grep -q 'Alice patch start 0102' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 阴影位图与参数只有一套，由当前最上层画布决定绘制位置。
sed -i '/^import android\.graphics\.Rect;$/i\
// Alice patch start 0102\
import android.graphics.Bitmap;\
import android.graphics.Canvas;\
import android.graphics.ColorMatrix;\
import android.graphics.ColorMatrixColorFilter;\
import android.graphics.Matrix;\
import android.graphics.Paint;\
import android.graphics.Path;\
import android.graphics.PorterDuff;\
import android.graphics.PorterDuffXfermode;\
import android.graphics.drawable.Drawable;\
// Alice patch end 0102
' "$path1"

sed -i '/^import android\.content\.Context;$/a\
// Alice patch start 0102\
import android.graphics.Canvas;\
import android.graphics.Path;\
// Alice patch end 0102
' "$path2"

sed -i '/^    private boolean mBlockTouchInput;$/a\
    // Alice patch start 0102\
    private boolean mAliceFastShadow;\
    private Path mAliceCardShadowPreviousCardPath = new Path();\
    private Path mAliceCardShadowCurrentCardPath = new Path();\
    private final ArrayList<View> mAliceCardShadowOrderedCards = new ArrayList<>();\
    private final ArrayList<View> mAliceCardShadowRightCards = new ArrayList<>();\
    // Alice patch end 0102
' "$path2"

sed -i '/^        mRunOnNextLayoutDelegate = new RunOnNextLayoutDelegate(this);$/a\
        // Alice patch start 0102\
        addOnScrollListener(\
                new OnScrollListener() {\
                    @Override\
                    public void onScrollStateChanged(\
                            RecyclerView recyclerView, int newState) {\
                        if (newState == RecyclerView.SCROLL_STATE_IDLE) {\
                            postInvalidateOnAnimation();\
                        }\
                    }\
                });\
        // Alice patch end 0102
' "$path2"

sed -i '/^public class HubAnimationConstants {$/a\
    // Alice patch start 0102\
    public interface AliceCardShadowPreviewDrawer {\
        void draw(\
                android.graphics.Canvas canvas,\
                android.view.View preview,\
                android.view.View rightCardView);\
    }\
\
    private static volatile @Nullable AliceCardShadowPreviewDrawer\
            sAliceCardShadowPreviewDrawer;\
\
    public static void setAliceCardShadowPreviewDrawer(\
            AliceCardShadowPreviewDrawer drawer) {\
        sAliceCardShadowPreviewDrawer = drawer;\
    }\
\
    public static void drawAliceCardShadowPreview(\
            android.graphics.Canvas canvas,\
            android.view.View preview,\
            android.view.View rightCardView) {\
        final @Nullable AliceCardShadowPreviewDrawer drawer =\
                sAliceCardShadowPreviewDrawer;\
        if (drawer != null) drawer.draw(canvas, preview, rightCardView);\
    }\
\
    public interface AliceCardShadowLayerController {\
        void setEnabled(boolean enabled);\
    }\
\
    private static volatile @Nullable AliceCardShadowLayerController\
            sAliceCardShadowLayerController;\
\
    public static void setAliceCardShadowLayerController(\
            AliceCardShadowLayerController controller) {\
        sAliceCardShadowLayerController = controller;\
    }\
\
    public static void setAliceCardShadowLayerEnabled(boolean enabled) {\
        final @Nullable AliceCardShadowLayerController controller =\
                sAliceCardShadowLayerController;\
        if (controller != null) controller.setEnabled(enabled);\
    }\
\
    private static volatile boolean sAliceHubAnimating;\
\
    public static void setAliceHubAnimating(boolean animating) {\
        sAliceHubAnimating = animating;\
    }\
\
    public static boolean isAliceHubAnimating() {\
        return sAliceHubAnimating;\
    }\
    // Alice patch end 0102
' "$path5"

# 横向样式按需重排卡片祖容器；网格样式保持上游原始层级。
sed -i '/^import android\.os\.Handler;$/i\
// Alice patch start 0102\
import android.graphics.drawable.Drawable;\
// Alice patch end 0102
' "$path3"

sed -i '/^    private final FrameLayout mContainerView;$/a\
    // Alice patch start 0102\
    private @Nullable AliceCardShadowLayerState mAliceCardShadowLayerState;\
    // Alice patch end 0102
' "$path3"

sed -i '/^        mHubSearchBoxBackgroundCoordinator = new HubSearchBoxBackgroundCoordinator(mContainerView);$/a\
        // Alice patch start 0102\
        setAliceCardShadowLayerEnabled(true);\
        // Alice patch end 0102
' "$path3"

sed -i '/^        HubToolbarView hubToolbarView = mContainerView.findViewById(R.id.hub_toolbar);$/a\
        // Alice patch start 0102\
        final java.lang.ref.WeakReference<HubCoordinator> aliceCoordinatorRef =\
                new java.lang.ref.WeakReference<>(this);\
        HubAnimationConstants.setAliceCardShadowLayerController(\
                enabled -> {\
                    final @Nullable HubCoordinator coordinator =\
                            aliceCoordinatorRef.get();\
                    if (coordinator != null) {\
                        coordinator.setAliceCardShadowLayerEnabled(enabled);\
                    }\
                });\
        // Alice patch end 0102
' "$path3"

sed -i '/^    \/\*\* Removes the hub from the layout tree and cleans up resources\. \*\/$/i\
    // Alice patch start 0102\
    private void setAliceCardShadowLayerEnabled(boolean enabled) {\
        if (!enabled) {\
            final @Nullable AliceCardShadowLayerState state =\
                    mAliceCardShadowLayerState;\
            if (state == null) return;\
            mAliceCardShadowLayerState = null;\
            final @Nullable Drawable latestBackground =\
                    state.cardLayer.getBackground();\
            state.cardLayer.setBackground(null);\
            if (state.paneFrame != null) {\
                state.paneFrame.setBackground(state.paneFrameBackground);\
            }\
            state.paneHostContainer.setBackground(state.paneHostBackground);\
            if (latestBackground != null) {\
                if (state.backgroundFromPaneFrame && state.paneFrame != null) {\
                    state.paneFrame.setBackground(null);\
                    state.paneFrame.setBackground(latestBackground);\
                } else {\
                    state.paneHostContainer.setBackground(null);\
                    state.paneHostContainer.setBackground(latestBackground);\
                }\
            }\
            final @Nullable AliceBottomToolbarState bottomToolbarState =\
                    state.bottomToolbarState;\
            if (state.paneHostLayoutParams\
                    instanceof ViewGroup.MarginLayoutParams paneHostMarginParams) {\
                paneHostMarginParams.bottomMargin = state.paneHostBottomMargin;\
            }\
            if (bottomToolbarState != null) {\
                state.cardLayer.removeView(bottomToolbarState.toolbar);\
                bottomToolbarState.parent.addView(\
                        bottomToolbarState.toolbar,\
                        Math.min(\
                                bottomToolbarState.index,\
                                bottomToolbarState.parent.getChildCount()),\
                        bottomToolbarState.layoutParams);\
                bottomToolbarState.toolbar.setTag(bottomToolbarState.tag);\
            }\
            state.cardLayer.removeView(state.paneHostContainer);\
            state.cardLayer.removeView(state.toolbarParent);\
            if (state.cardLayer.getParent() instanceof ViewGroup cardLayerParent) {\
                cardLayerParent.removeView(state.cardLayer);\
            }\
            if (state.paneHostParent == state.toolbarParentParent\
                    && state.toolbarParentIndex < state.paneHostIndex) {\
                state.toolbarParentParent.addView(\
                        state.toolbarParent,\
                        Math.max(0, state.toolbarParentIndex),\
                        state.toolbarParentLayoutParams);\
                state.paneHostParent.addView(\
                        state.paneHostContainer,\
                        Math.max(0, state.paneHostIndex),\
                        state.paneHostLayoutParams);\
            } else {\
                state.paneHostParent.addView(\
                        state.paneHostContainer,\
                        Math.max(0, state.paneHostIndex),\
                        state.paneHostLayoutParams);\
                state.toolbarParentParent.addView(\
                        state.toolbarParent,\
                        Math.max(0, state.toolbarParentIndex),\
                        state.toolbarParentLayoutParams);\
            }\
            state.paneHostContainer.setId(state.paneHostId);\
            state.paneHostContainer.setClickable(state.paneHostClickable);\
            state.paneHostContainer.setFocusable(state.paneHostFocusable);\
            state.paneHostContainer.setClipChildren(state.paneHostClipChildren);\
            state.paneHostContainer.setClipToPadding(\
                    state.paneHostClipToPadding);\
            state.toolbarParent.setBackground(state.toolbarParentBackground);\
            state.toolbarParent.setClickable(state.toolbarParentClickable);\
            state.toolbarParent.setFocusable(state.toolbarParentFocusable);\
            state.toolbarParent.setClipChildren(state.toolbarParentClipChildren);\
            state.toolbarParent.setClipToPadding(\
                    state.toolbarParentClipToPadding);\
            state.toolbarParent.setTranslationZ(state.toolbarParentTranslationZ);\
            state.hubToolbar.setTag(state.hubToolbarTag);\
            return;\
        }\
        if (!HubAnimationConstants.isAliceHorizontalStyle()\
                || DeviceInfo.isXr()\
                || mAliceCardShadowLayerState != null) {\
            return;\
        }\
        @Nullable View paneHostView =\
                mContainerView.findViewById(R.id.hub_pane_host_container);\
        @Nullable View hubToolbar = mContainerView.findViewById(R.id.hub_toolbar);\
        @Nullable View hubBottomToolbar =\
                mContainerView.findViewById(R.id.hub_bottom_toolbar);\
        if (!(paneHostView instanceof ViewGroup paneHostContainer)\
                || hubToolbar == null\
                || !(paneHostContainer.getParent() instanceof FrameLayout hubMain)\
                || !(hubToolbar.getParent() instanceof ViewGroup toolbarParent)\
                || !(toolbarParent.getParent() instanceof ViewGroup toolbarParentParent)) {\
            return;\
        }\
        final @Nullable View paneFrame = mContainerView.findViewById(R.id.pane_frame);\
        final int paneHostIndex = hubMain.indexOfChild(paneHostContainer);\
        final int toolbarParentIndex =\
                toolbarParentParent.indexOfChild(toolbarParent);\
        final ViewGroup.@Nullable LayoutParams paneHostLayoutParams =\
                paneHostContainer.getLayoutParams();\
        final ViewGroup.@Nullable LayoutParams toolbarParentLayoutParams =\
                toolbarParent.getLayoutParams();\
        if (paneHostIndex < 0\
                || toolbarParentIndex < 0\
                || paneHostLayoutParams == null\
                || toolbarParentLayoutParams == null) {\
            return;\
        }\
        final int paneHostBottomMargin =\
                paneHostLayoutParams instanceof ViewGroup.MarginLayoutParams paneHostMargins\
                        ? paneHostMargins.bottomMargin\
                        : 0;\
        final @Nullable AliceBottomToolbarState bottomToolbarState;\
        if (hubBottomToolbar != null\
                && hubBottomToolbar.getParent() == paneHostContainer) {\
            final int bottomToolbarIndex =\
                    paneHostContainer.indexOfChild(hubBottomToolbar);\
            final ViewGroup.@Nullable LayoutParams bottomToolbarLayoutParams =\
                    hubBottomToolbar.getLayoutParams();\
            bottomToolbarState =\
                    bottomToolbarIndex >= 0 && bottomToolbarLayoutParams != null\
                            ? new AliceBottomToolbarState(\
                                    hubBottomToolbar,\
                                    paneHostContainer,\
                                    bottomToolbarIndex,\
                                    bottomToolbarLayoutParams,\
                                    hubBottomToolbar.getTag())\
                            : null;\
        } else {\
            bottomToolbarState = null;\
        }\
        final @Nullable Drawable paneFrameBackground =\
                paneFrame == null ? null : paneFrame.getBackground();\
        final @Nullable Drawable paneHostBackground =\
                paneHostContainer.getBackground();\
        final boolean backgroundFromPaneFrame =\
                paneFrame != null && paneFrameBackground != null;\
        final FrameLayout cardLayer =\
                new FrameLayout(mContainerView.getContext());\
        if (paneFrame != null && paneFrameBackground != null) {\
            paneFrame.setBackground(null);\
            cardLayer.setBackground(paneFrameBackground);\
        } else if (paneHostBackground != null) {\
            cardLayer.setBackground(paneHostBackground);\
        }\
        paneHostContainer.setBackground(null);\
        if (paneHostLayoutParams\
                instanceof ViewGroup.MarginLayoutParams paneHostMarginParams) {\
            paneHostMarginParams.bottomMargin = 0;\
        }\
        final AliceCardShadowLayerState state =\
                new AliceCardShadowLayerState(\
                        cardLayer,\
                        paneHostContainer,\
                        hubMain,\
                        paneHostIndex,\
                        paneHostLayoutParams,\
                        paneHostContainer.getId(),\
                        paneHostBackground,\
                        paneHostContainer.isClickable(),\
                        paneHostContainer.isFocusable(),\
                        paneHostContainer.getClipChildren(),\
                        paneHostContainer.getClipToPadding(),\
                        paneHostBottomMargin,\
                        paneFrameBackground,\
                        backgroundFromPaneFrame,\
                        toolbarParent,\
                        toolbarParentParent,\
                        toolbarParentIndex,\
                        toolbarParentLayoutParams,\
                        toolbarParent.getBackground(),\
                        toolbarParent.isClickable(),\
                        toolbarParent.isFocusable(),\
                        toolbarParent.getClipChildren(),\
                        toolbarParent.getClipToPadding(),\
                        toolbarParent.getTranslationZ(),\
                        hubToolbar,\
                        hubToolbar.getTag(),\
                        paneFrame,\
                        bottomToolbarState);\
        paneHostContainer.setId(View.NO_ID);\
        cardLayer.setId(R.id.hub_pane_host_container);\
        cardLayer.setTag("alice_hub_background_host");\
        cardLayer.setClickable(false);\
        cardLayer.setFocusable(false);\
        cardLayer.setClipChildren(false);\
        cardLayer.setClipToPadding(false);\
        cardLayer.setTranslationZ(0f);\
        hubToolbar.setTag("alice_hub_toolbar");\
        toolbarParent.setBackground(null);\
        toolbarParent.setClickable(false);\
        toolbarParent.setFocusable(false);\
        toolbarParent.setClipChildren(false);\
        toolbarParent.setClipToPadding(false);\
        toolbarParent.setTranslationZ(0f);\
        if (bottomToolbarState != null) {\
            bottomToolbarState.parent.removeView(bottomToolbarState.toolbar);\
        }\
        hubMain.removeView(paneHostContainer);\
        toolbarParentParent.removeView(toolbarParent);\
        final FrameLayout.LayoutParams rootParams =\
                new FrameLayout.LayoutParams(\
                        FrameLayout.LayoutParams.MATCH_PARENT,\
                        FrameLayout.LayoutParams.MATCH_PARENT);\
        hubMain.addView(cardLayer, paneHostIndex, rootParams);\
        final FrameLayout.LayoutParams toolbarParams =\
                new FrameLayout.LayoutParams(\
                        FrameLayout.LayoutParams.MATCH_PARENT,\
                        FrameLayout.LayoutParams.WRAP_CONTENT);\
        toolbarParams.gravity = android.view.Gravity.BOTTOM;\
        cardLayer.addView(toolbarParent, 0, toolbarParams);\
        int cardChildIndex = 1;\
        if (bottomToolbarState != null) {\
            final View bottomToolbar = bottomToolbarState.toolbar;\
            final FrameLayout.LayoutParams bottomToolbarParams =\
                    new FrameLayout.LayoutParams(\
                            bottomToolbarState.layoutParams.width,\
                            bottomToolbarState.layoutParams.height);\
            bottomToolbarParams.gravity = android.view.Gravity.BOTTOM;\
            bottomToolbarParams.bottomMargin = paneHostBottomMargin;\
            bottomToolbar.setTag("alice_hub_bottom_toolbar");\
            cardLayer.addView(bottomToolbar, cardChildIndex++, bottomToolbarParams);\
        }\
        cardLayer.addView(paneHostContainer, cardChildIndex, paneHostLayoutParams);\
        int initialBottomPadding = paneHostBottomMargin;\
        if (bottomToolbarState != null) {\
            initialBottomPadding +=\
                    Math.max(\
                            bottomToolbarState.toolbar.getHeight(),\
                            bottomToolbarState.toolbar.getMeasuredHeight());\
        }\
        setAliceStackRecyclerBottomPadding(mContainerView, initialBottomPadding);\
        mAliceCardShadowLayerState = state;\
    }\
\
    private static void setAliceStackRecyclerBottomPadding(\
            View view, int bottomPadding) {\
        if ("alice_stack_recycler_view".equals(view.getTag())) {\
            if (view.getPaddingBottom() != bottomPadding) {\
                view.setPadding(\
                        view.getPaddingLeft(),\
                        view.getPaddingTop(),\
                        view.getPaddingRight(),\
                        bottomPadding);\
            }\
            if (view instanceof ViewGroup clipGroup\
                    && clipGroup.getClipToPadding()) {\
                clipGroup.setClipToPadding(false);\
            }\
            return;\
        }\
        if (!(view instanceof ViewGroup group)) return;\
        for (int i = 0; i < group.getChildCount(); i++) {\
            View child = group.getChildAt(i);\
            if (child != null) {\
                setAliceStackRecyclerBottomPadding(child, bottomPadding);\
            }\
        }\
    }\
\
    private static final class AliceCardShadowLayerState {\
        final FrameLayout cardLayer;\
        final ViewGroup paneHostContainer;\
        final FrameLayout paneHostParent;\
        final int paneHostIndex;\
        final ViewGroup.LayoutParams paneHostLayoutParams;\
        final int paneHostId;\
        final @Nullable Drawable paneHostBackground;\
        final boolean paneHostClickable;\
        final boolean paneHostFocusable;\
        final boolean paneHostClipChildren;\
        final boolean paneHostClipToPadding;\
        final int paneHostBottomMargin;\
        final @Nullable Drawable paneFrameBackground;\
        final boolean backgroundFromPaneFrame;\
        final ViewGroup toolbarParent;\
        final ViewGroup toolbarParentParent;\
        final int toolbarParentIndex;\
        final ViewGroup.LayoutParams toolbarParentLayoutParams;\
        final @Nullable Drawable toolbarParentBackground;\
        final boolean toolbarParentClickable;\
        final boolean toolbarParentFocusable;\
        final boolean toolbarParentClipChildren;\
        final boolean toolbarParentClipToPadding;\
        final float toolbarParentTranslationZ;\
        final View hubToolbar;\
        final @Nullable Object hubToolbarTag;\
        final @Nullable View paneFrame;\
        final @Nullable AliceBottomToolbarState bottomToolbarState;\
\
        AliceCardShadowLayerState(\
                FrameLayout cardLayer,\
                ViewGroup paneHostContainer,\
                FrameLayout paneHostParent,\
                int paneHostIndex,\
                ViewGroup.LayoutParams paneHostLayoutParams,\
                int paneHostId,\
                @Nullable Drawable paneHostBackground,\
                boolean paneHostClickable,\
                boolean paneHostFocusable,\
                boolean paneHostClipChildren,\
                boolean paneHostClipToPadding,\
                int paneHostBottomMargin,\
                @Nullable Drawable paneFrameBackground,\
                boolean backgroundFromPaneFrame,\
                ViewGroup toolbarParent,\
                ViewGroup toolbarParentParent,\
                int toolbarParentIndex,\
                ViewGroup.LayoutParams toolbarParentLayoutParams,\
                @Nullable Drawable toolbarParentBackground,\
                boolean toolbarParentClickable,\
                boolean toolbarParentFocusable,\
                boolean toolbarParentClipChildren,\
                boolean toolbarParentClipToPadding,\
                float toolbarParentTranslationZ,\
                View hubToolbar,\
                @Nullable Object hubToolbarTag,\
                @Nullable View paneFrame,\
                @Nullable AliceBottomToolbarState bottomToolbarState) {\
            this.cardLayer = cardLayer;\
            this.paneHostContainer = paneHostContainer;\
            this.paneHostParent = paneHostParent;\
            this.paneHostIndex = paneHostIndex;\
            this.paneHostLayoutParams = paneHostLayoutParams;\
            this.paneHostId = paneHostId;\
            this.paneHostBackground = paneHostBackground;\
            this.paneHostClickable = paneHostClickable;\
            this.paneHostFocusable = paneHostFocusable;\
            this.paneHostClipChildren = paneHostClipChildren;\
            this.paneHostClipToPadding = paneHostClipToPadding;\
            this.paneHostBottomMargin = paneHostBottomMargin;\
            this.paneFrameBackground = paneFrameBackground;\
            this.backgroundFromPaneFrame = backgroundFromPaneFrame;\
            this.toolbarParent = toolbarParent;\
            this.toolbarParentParent = toolbarParentParent;\
            this.toolbarParentIndex = toolbarParentIndex;\
            this.toolbarParentLayoutParams = toolbarParentLayoutParams;\
            this.toolbarParentBackground = toolbarParentBackground;\
            this.toolbarParentClickable = toolbarParentClickable;\
            this.toolbarParentFocusable = toolbarParentFocusable;\
            this.toolbarParentClipChildren = toolbarParentClipChildren;\
            this.toolbarParentClipToPadding = toolbarParentClipToPadding;\
            this.toolbarParentTranslationZ = toolbarParentTranslationZ;\
            this.hubToolbar = hubToolbar;\
            this.hubToolbarTag = hubToolbarTag;\
            this.paneFrame = paneFrame;\
            this.bottomToolbarState = bottomToolbarState;\
        }\
    }\
\
    private static final class AliceBottomToolbarState {\
        final View toolbar;\
        final ViewGroup parent;\
        final int index;\
        final ViewGroup.LayoutParams layoutParams;\
        final @Nullable Object tag;\
\
        AliceBottomToolbarState(\
                View toolbar,\
                ViewGroup parent,\
                int index,\
                ViewGroup.LayoutParams layoutParams,\
                @Nullable Object tag) {\
            this.toolbar = toolbar;\
            this.parent = parent;\
            this.index = index;\
            this.layoutParams = layoutParams;\
            this.tag = tag;\
        }\
    }\
    // Alice patch end 0102\
\
' "$path3"

# 背景颜色跟随 Pane 配色，但绘制在所塞入的底部按钮和卡片之下。
sed -i 's|^                        mPaneFrame::setBackgroundColor));$|                        // Alice patch start 0102\
                        aliceColor -> {\
                            @Nullable View aliceBackgroundHost =\
                                    getRootView()\
                                            .findViewWithTag(\
                                                    "alice_hub_background_host");\
                            if (aliceBackgroundHost != null) {\
                                mPaneFrame.setBackgroundColor(\
                                        android.graphics.Color.TRANSPARENT);\
                                aliceBackgroundHost.setBackgroundColor(aliceColor);\
                            } else {\
                                mPaneFrame.setBackgroundColor(aliceColor);\
                            }\
                        }));\
                        // Alice patch end 0102|' "$path4"

sed -i '/^    public boolean onInterceptTouchEvent(MotionEvent motionEvent) {$/i\
    // Alice patch start 0102\
    public boolean dispatchTouchEvent(MotionEvent event) {\
        if (event.getActionMasked() == MotionEvent.ACTION_DOWN) {\
            final @Nullable View aliceBackgroundHost =\
                    getRootView().findViewWithTag("alice_hub_background_host");\
            if (aliceBackgroundHost != null\
                    && (isAliceTouchInsideToolbar(\
                                    aliceBackgroundHost,\
                                    event,\
                                    "alice_hub_toolbar")\
                            || isAliceTouchInsideToolbar(\
                                    aliceBackgroundHost,\
                                    event,\
                                    "alice_hub_bottom_toolbar"))) {\
                return false;\
            }\
        }\
        return super.dispatchTouchEvent(event);\
    }\
\
    private static boolean isAliceTouchInsideToolbar(\
            View backgroundHost, MotionEvent event, String tag) {\
        final @Nullable View toolbar =\
                backgroundHost.findViewWithTag(tag);\
        if (toolbar == null || !toolbar.isShown()) return false;\
        final int[] location = new int[2];\
        toolbar.getLocationOnScreen(location);\
        final float rawX = event.getRawX();\
        final float rawY = event.getRawY();\
        return rawX >= location[0]\
                && rawX < location[0] + toolbar.getWidth()\
                && rawY >= location[1]\
                && rawY < location[1] + toolbar.getHeight();\
    }\
    @Override\
    // Alice patch end 0102\
' "$path4"

# 横向 RecyclerView 的实际边界延伸到按钮区，由阴影层维护底部 padding 与裁剪状态。
sed -i 's|^            recyclerView\.setPadding(left, top, right, bottom);$|            // Alice patch start 0102\
            if (!"alice_stack_recycler_view".equals(\
                    recyclerView.getTag())) {\
                recyclerView.setPadding(left, top, right, bottom);\
            }\
            // Alice patch end 0102|' "$path7"

sed -i 's|^            recyclerView\.setClipToPadding(model\.get(IS_CLIP_TO_PADDING));$|            // Alice patch start 0102\
            if ("alice_stack_recycler_view".equals(\
                    recyclerView.getTag())) {\
                recyclerView.setClipToPadding(false);\
            } else {\
                recyclerView.setClipToPadding(model.get(IS_CLIP_TO_PADDING));\
            }\
            // Alice patch end 0102|' "$path7"

sed -i '/^import android\.graphics\.Matrix;$/a\
// Alice patch start 0102\
import android.graphics.Path;\
import android.graphics.drawable.GradientDrawable;\
// Alice patch end 0102
' "$path6"

sed -i '/^    private @Nullable Supplier<@Nullable List<View>> mAliceRightCardViewsSupplier;$/a\
    // Alice patch start 0102\
    private static final Matrix sAliceCardShadowPreviewToGlobal = new Matrix();\
    private static final Matrix sAliceCardShadowGlobalToPreview = new Matrix();\
    private static final Matrix sAliceCardShadowCardToPreview = new Matrix();\
    private static final Path sAliceCardShadowClipPath = new Path();\
    private static final Path sAliceCardShadowRightCardsClipPath = new Path();\
    private static final Path sAliceCardShadowPreviewPath = new Path();\
    private static final RectF sAliceCardShadowCardBounds = new RectF();\
    private static final RectF sAliceCardShadowPreviewBounds = new RectF();\
    private static final float[] sAliceCardShadowPreviewRadii = new float[8];\
    private static @Nullable Class<?> sAliceCardShadowRadiusClass;\
    private static int sAliceCardShadowRadiusWidth;\
    private static int sAliceCardShadowRadiusHeight;\
    private static float sAliceCardShadowRadiusValue;\
    private float mAliceCardShadowTopStartX;\
    private float mAliceCardShadowTopStartY;\
    private float mAliceCardShadowTopEndX;\
    private float mAliceCardShadowTopEndY;\
    private float mAliceCardShadowBottomStartX;\
    private float mAliceCardShadowBottomStartY;\
    private float mAliceCardShadowBottomEndX;\
    private float mAliceCardShadowBottomEndY;\
\
    @Override\
    public void setRoundedCorners(\
            int topStart, int topEnd, int bottomStart, int bottomEnd) {\
        super.setRoundedCorners(topStart, topEnd, bottomStart, bottomEnd);\
        mAliceCardShadowTopStartX = topStart;\
        mAliceCardShadowTopStartY = topStart;\
        mAliceCardShadowTopEndX = topEnd;\
        mAliceCardShadowTopEndY = topEnd;\
        mAliceCardShadowBottomStartX = bottomStart;\
        mAliceCardShadowBottomStartY = bottomStart;\
        mAliceCardShadowBottomEndX = bottomEnd;\
        mAliceCardShadowBottomEndY = bottomEnd;\
    }\
\
    @Override\
    public void setRoundedCornerRadii(\
            float topStartX,\
            float topStartY,\
            float topEndX,\
            float topEndY,\
            float bottomStartX,\
            float bottomStartY,\
            float bottomEndX,\
            float bottomEndY) {\
        super.setRoundedCornerRadii(\
                topStartX,\
                topStartY,\
                topEndX,\
                topEndY,\
                bottomStartX,\
                bottomStartY,\
                bottomEndX,\
                bottomEndY);\
        mAliceCardShadowTopStartX = topStartX;\
        mAliceCardShadowTopStartY = topStartY;\
        mAliceCardShadowTopEndX = topEndX;\
        mAliceCardShadowTopEndY = topEndY;\
        mAliceCardShadowBottomStartX = bottomStartX;\
        mAliceCardShadowBottomStartY = bottomStartY;\
        mAliceCardShadowBottomEndX = bottomEndX;\
        mAliceCardShadowBottomEndY = bottomEndY;\
    }\
\
    private static float getAliceCardCornerRadius(View card) {\
        if (sAliceCardShadowRadiusValue > 0f\
                && sAliceCardShadowRadiusClass == card.getClass()\
                && sAliceCardShadowRadiusWidth == card.getWidth()\
                && sAliceCardShadowRadiusHeight == card.getHeight()) {\
            return sAliceCardShadowRadiusValue;\
        }\
        float radius = 24f * card.getResources().getDisplayMetrics().density;\
        boolean foundRadius = false;\
        final @Nullable Drawable background =\
                card.getBackground();\
        if (background instanceof GradientDrawable gradientDrawable) {\
            final float @Nullable [] radii = gradientDrawable.getCornerRadii();\
            if (radii != null && radii.length > 0 && radii[0] > 0f) {\
                radius = radii[0];\
                foundRadius = true;\
            } else {\
                final float cornerRadius = gradientDrawable.getCornerRadius();\
                if (cornerRadius > 0f) {\
                    radius = cornerRadius;\
                    foundRadius = true;\
                }\
            }\
        }\
        if (!foundRadius) {\
            final android.graphics.Outline outline = new android.graphics.Outline();\
            card.getOutlineProvider().getOutline(card, outline);\
            if (outline.getRadius() > 0f) radius = outline.getRadius();\
        }\
        sAliceCardShadowRadiusClass = card.getClass();\
        sAliceCardShadowRadiusWidth = card.getWidth();\
        sAliceCardShadowRadiusHeight = card.getHeight();\
        sAliceCardShadowRadiusValue = radius;\
        return radius;\
    }\
    // Alice patch end 0102
' "$path6"

sed -i '/^    protected void onDraw(Canvas canvas) {$/,/^    }$/c\
    // Alice patch start 0102\
    protected void onDraw(Canvas canvas) {\
        if (!HubAnimationConstants.isAliceHorizontalStyle()) {\
            super.onDraw(canvas);\
            return;\
        }\
        @Nullable Supplier<@Nullable List<View>> supplier = mAliceRightCardViewsSupplier;\
        @Nullable List<View> cards = supplier == null ? null : supplier.get();\
        if (cards == null || cards.isEmpty()) {\
            super.onDraw(canvas);\
            return;\
        }\
\
        sAliceCardShadowPreviewToGlobal.reset();\
        transformMatrixToGlobal(sAliceCardShadowPreviewToGlobal);\
        sAliceCardShadowGlobalToPreview.reset();\
        if (!sAliceCardShadowPreviewToGlobal.invert(sAliceCardShadowGlobalToPreview)) {\
            super.onDraw(canvas);\
            return;\
        }\
\
        final int saveCount = canvas.save();\
        sAliceCardShadowRightCardsClipPath.reset();\
        @Nullable View shadowCard = null;\
        for (int i = 0, size = cards.size(); i < size; i++) {\
            final View card = cards.get(i);\
            if (card.getWidth() <= 0 || card.getHeight() <= 0) continue;\
            if (shadowCard == null) shadowCard = card;\
            sAliceCardShadowCardToPreview.reset();\
            card.transformMatrixToGlobal(sAliceCardShadowCardToPreview);\
            sAliceCardShadowCardToPreview.postConcat(sAliceCardShadowGlobalToPreview);\
            sAliceCardShadowCardBounds.set(\
                    0f, 0f, card.getWidth(), card.getHeight());\
            sAliceCardShadowCardToPreview.mapRect(sAliceCardShadowCardBounds);\
            if (!sAliceCardShadowCardBounds.intersect(\
                    0f, 0f, getWidth(), getHeight())) {\
                continue;\
            }\
            final float aliceCornerRadius = getAliceCardCornerRadius(card);\
            sAliceCardShadowClipPath.reset();\
            sAliceCardShadowCardBounds.set(\
                    0f, 0f, card.getWidth(), card.getHeight());\
            sAliceCardShadowClipPath.addRoundRect(\
                    sAliceCardShadowCardBounds,\
                    aliceCornerRadius,\
                    aliceCornerRadius,\
                    Path.Direction.CW);\
            sAliceCardShadowClipPath.transform(sAliceCardShadowCardToPreview);\
            sAliceCardShadowRightCardsClipPath.addPath(sAliceCardShadowClipPath);\
        }\
        if (!sAliceCardShadowRightCardsClipPath.isEmpty()) {\
            canvas.clipOutPath(sAliceCardShadowRightCardsClipPath);\
        }\
        super.onDraw(canvas);\
        if (shadowCard != null) {\
            sAliceCardShadowPreviewBounds.set(\
                    getPaddingLeft(),\
                    getPaddingTop(),\
                    getWidth() - getPaddingRight(),\
                    getHeight() - getPaddingBottom());\
            if (sAliceCardShadowPreviewBounds.width() > 0f\
                    && sAliceCardShadowPreviewBounds.height() > 0f) {\
                if (getLayoutDirection() == View.LAYOUT_DIRECTION_RTL) {\
                    sAliceCardShadowPreviewRadii[0] = mAliceCardShadowTopEndX;\
                    sAliceCardShadowPreviewRadii[1] = mAliceCardShadowTopEndY;\
                    sAliceCardShadowPreviewRadii[2] = mAliceCardShadowTopStartX;\
                    sAliceCardShadowPreviewRadii[3] = mAliceCardShadowTopStartY;\
                    sAliceCardShadowPreviewRadii[4] = mAliceCardShadowBottomStartX;\
                    sAliceCardShadowPreviewRadii[5] = mAliceCardShadowBottomStartY;\
                    sAliceCardShadowPreviewRadii[6] = mAliceCardShadowBottomEndX;\
                    sAliceCardShadowPreviewRadii[7] = mAliceCardShadowBottomEndY;\
                } else {\
                    sAliceCardShadowPreviewRadii[0] = mAliceCardShadowTopStartX;\
                    sAliceCardShadowPreviewRadii[1] = mAliceCardShadowTopStartY;\
                    sAliceCardShadowPreviewRadii[2] = mAliceCardShadowTopEndX;\
                    sAliceCardShadowPreviewRadii[3] = mAliceCardShadowTopEndY;\
                    sAliceCardShadowPreviewRadii[4] = mAliceCardShadowBottomEndX;\
                    sAliceCardShadowPreviewRadii[5] = mAliceCardShadowBottomEndY;\
                    sAliceCardShadowPreviewRadii[6] = mAliceCardShadowBottomStartX;\
                    sAliceCardShadowPreviewRadii[7] = mAliceCardShadowBottomStartY;\
                }\
                sAliceCardShadowPreviewPath.reset();\
                sAliceCardShadowPreviewPath.addRoundRect(\
                        sAliceCardShadowPreviewBounds,\
                        sAliceCardShadowPreviewRadii,\
                        Path.Direction.CW);\
                canvas.clipPath(sAliceCardShadowPreviewPath);\
                HubAnimationConstants.drawAliceCardShadowPreview(\
                        canvas, this, shadowCard);\
            }\
        }\
        canvas.restoreToCount(saveCount);\
    }\
    // Alice patch end 0102
' "$path6"

sed -i '/^    protected void onLayout(boolean changed, int l, int t, int r, int b) {$/i\
    // Alice patch start 0102\
    public void dispatchDraw(Canvas canvas) {\
        if (!AliceTabStackHelper.isStackLayout(this)) {\
            super.dispatchDraw(canvas);\
            return;\
        }\
        final boolean aliceFastShadow = isAliceFastShadow();\
        if (aliceFastShadow) {\
            mAliceCardShadowPreviousCardPath.reset();\
            mAliceCardShadowCurrentCardPath.reset();\
            AliceTabStackHelper.drawCardShadowBaseFast(canvas, this);\
        }\
        mAliceCardShadowOrderedCards.clear();\
        try {\
            super.dispatchDraw(canvas);\
            if (!aliceFastShadow) {\
                AliceTabStackHelper.drawCardShadows(\
                        canvas, this, mAliceCardShadowOrderedCards);\
            }\
        } finally {\
            mAliceCardShadowOrderedCards.clear();\
        }\
    }\
\
    @Override\
    public boolean drawChild(Canvas canvas, View child, long drawingTime) {\
        if (isAliceFastShadow()) {\
            mAliceCardShadowCurrentCardPath.reset();\
            final boolean hasCurrent =\
                    AliceTabStackHelper.isStackLayout(this)\
                            \&\& child.getVisibility() == View.VISIBLE\
                            \&\& AliceTabStackHelper.shouldDrawCardShadow(child)\
                            \&\& AliceTabStackHelper.appendCardShadowClipPath(\
                                    this,\
                                    child,\
                                    mAliceCardShadowCurrentCardPath);\
            if (hasCurrent \&\& !mAliceCardShadowPreviousCardPath.isEmpty()) {\
                AliceTabStackHelper.drawCardShadowFast(\
                        canvas,\
                        this,\
                        child,\
                        mAliceCardShadowPreviousCardPath);\
            }\
            final boolean drawn = super.drawChild(canvas, child, drawingTime);\
            if (hasCurrent) {\
                final Path previousPath = mAliceCardShadowPreviousCardPath;\
                mAliceCardShadowPreviousCardPath = mAliceCardShadowCurrentCardPath;\
                mAliceCardShadowCurrentCardPath = previousPath;\
            } else {\
                mAliceCardShadowCurrentCardPath.reset();\
            }\
            return drawn;\
        }\
        if (AliceTabStackHelper.isStackLayout(this)\
                \&\& child.getVisibility() == View.VISIBLE\
                \&\& AliceTabStackHelper.shouldDrawCardShadow(child)) {\
            mAliceCardShadowOrderedCards.add(child);\
        }\
        return super.drawChild(canvas, child, drawingTime);\
    }\
\
    public void setAliceFastShadow(boolean fast) {\
        if (mAliceFastShadow == fast) return;\
        mAliceFastShadow = fast;\
        invalidate();\
    }\
\
    private boolean isAliceFastShadow() {\
        return mAliceFastShadow\
                || getScrollState() != RecyclerView.SCROLL_STATE_IDLE\
                || org.chromium.chrome.browser.hub.HubAnimationConstants\
                        .isAliceHubAnimating();\
    }\
    // Alice patch end 0102\
\
    @Override\
' "$path2"

sed -i '/^        ArrayList<View> cards = new ArrayList<>();$/,/^        return cards;$/c\
        // Alice patch start 0102\
        final int aliceChildCount = getChildCount();\
        final ArrayList<View> cards = mAliceCardShadowRightCards;\
        cards.clear();\
        for (int i = 0; i < aliceChildCount; i++) {\
            final @Nullable View child = getChildAt(i);\
            if (child == null\
                    || child.getVisibility() != View.VISIBLE\
                    || getChildAdapterPosition(child) <= anchorPosition) {\
                continue;\
            }\
            final @Nullable View card =\
                    child instanceof ViewLookupCachingFrameLayout root\
                            ? root.fastFindViewById(R.id.card_view)\
                            : child.findViewById(R.id.card_view);\
            cards.add(card != null ? card : child);\
        }\
        return cards;\
        // Alice patch end 0102
' "$path2"

sed -i '/^import android\.graphics\.Rect;$/a\
// Alice patch start 0102\
import android.graphics.RectF;\
// Alice patch end 0102
' "$path1"

sed -i '/^import org\.chromium\.chrome\.browser\.browser_controls\.BrowserControlsStateProvider;$/a\
// Alice patch start 0102\
import org.chromium.chrome.browser.hub.HubAnimationConstants;\
import org.chromium.chrome.browser.hub.HubContainerView;\
// Alice patch end 0102
' "$path1"

sed -i '/^import android\.view\.View;$/a\
// Alice patch start 0102\
import android.view.ViewGroup;\
// Alice patch end 0102
' "$path1"

# 只生成一套低分辨率圆角阴影位图，复用给列表、逐卡层和预览层。
sed -i '/^    private static final WeakHashMap<View, Boolean> sStackCards = new WeakHashMap<>();$/a\
    // Alice patch start 0102\
    private static final float ALICE_CARD_SHADOW_RADIUS_DP = 54f;\
    private static final float ALICE_CARD_SHADOW_BITMAP_MARGIN_DP = 128f;\
    private static final float ALICE_CARD_SHADOW_ENTER_CLEARANCE_DP = 16f;\
    private static final float ALICE_CARD_SHADOW_BITMAP_SCALE = 0.25f;\
    private static final float ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE =\
            1f / ALICE_CARD_SHADOW_BITMAP_SCALE;\
    private static final int ALICE_CARD_SHADOW_ALPHA_PERCENT_LIGHT = 14;\
    private static final int ALICE_CARD_SHADOW_ALPHA_PERCENT_DARK = 26;\
    private static final int[] ALICE_CARD_SHADOW_DITHER = {\
            0, 8, 2, 10,\
            12, 4, 14, 6,\
            3, 11, 1, 9,\
            15, 7, 13, 5\
    };\
    private static final Paint sAliceCardShadowBitmapPaint =\
            new Paint(Paint.FILTER_BITMAP_FLAG);\
    private static final Paint sAliceCardShadowCoveragePaint =\
            createCardShadowCoveragePaint();\
    private static final Paint sAliceCardShadowUnionPaint =\
            createCardShadowUnionPaint();\
    private static final Paint sAliceCardShadowCompositePaint =\
            createCardShadowCompositePaint();\
    private static final Path sAliceCardShadowSuffixPath = new Path();\
    private static final Path sAliceCardShadowLocalPath = new Path();\
    private static final Matrix sAliceCardShadowCardMatrix = new Matrix();\
    private static final Matrix sAliceCardShadowPreviewToGlobal = new Matrix();\
    private static final Matrix sAliceCardShadowGlobalToPreview = new Matrix();\
    private static final Matrix sAliceCardShadowCardToPreview = new Matrix();\
    private static final RectF sAliceCardShadowScratchRect = new RectF();\
    private static final RectF sAliceCardShadowLayerBounds = new RectF();\
    private static final Rect sAliceCardShadowScratchClip = new Rect();\
    private static @Nullable Class<?> sAliceCardShadowLayoutClass;\
    private static @Nullable Bitmap sAliceCardShadowBitmap;\
    private static @Nullable Bitmap sAliceCardShadowCoverageBitmap;\
    private static int sAliceCardShadowRootWidth;\
    private static int sAliceCardShadowRootHeight;\
    private static int sAliceCardShadowCardLeft;\
    private static int sAliceCardShadowCardTop;\
    private static int sAliceCardShadowCardRight;\
    private static int sAliceCardShadowCardBottom;\
    private static int sAliceCardShadowMarginPx;\
    private static float sAliceCardShadowAlphaLeft;\
    private static float sAliceCardShadowAlphaTop;\
    private static float sAliceCardShadowAlphaRight;\
    private static float sAliceCardShadowAlphaBottom;\
    private static float sAliceCardShadowDensity;\
    private static float sAliceCardShadowCornerRadiusPx;\
    private static boolean sAliceCardShadowNightMode;\
    private static boolean sAliceCardShadowCacheValidated;\
    private static boolean sAliceCardShadowLocalPathValid;\
    private static final WeakHashMap<ViewGroup, AliceCardShadowViewState>\
            sAliceCardShadowAncestorStates = new WeakHashMap<>();\
    private static final WeakHashMap<RecyclerView, AliceCardShadowRecyclerViewState>\
            sAliceCardShadowRecyclerViewStates = new WeakHashMap<>();\
\
    private static final class AliceCardShadowViewState {\
        final @Nullable Drawable background;\
        final boolean restoreBackground;\
        final boolean clickable;\
        final boolean focusable;\
        final boolean restoreClickable;\
        final boolean clipChildren;\
        final boolean clipToPadding;\
\
        AliceCardShadowViewState(\
                ViewGroup group, boolean restoreBackground, boolean restoreClickable) {\
            this.background = group.getBackground();\
            this.restoreBackground = restoreBackground;\
            this.clickable = group.isClickable();\
            this.focusable = group.isFocusable();\
            this.restoreClickable = restoreClickable;\
            this.clipChildren = group.getClipChildren();\
            this.clipToPadding = group.getClipToPadding();\
        }\
    }\
\
    private static final class AliceCardShadowRecyclerViewState {\
        final @Nullable Object tag;\
        final int paddingBottom;\
        final boolean clipToPadding;\
\
        AliceCardShadowRecyclerViewState(RecyclerView recyclerView) {\
            this.tag = recyclerView.getTag();\
            this.paddingBottom = recyclerView.getPaddingBottom();\
            this.clipToPadding = recyclerView.getClipToPadding();\
        }\
    }\
\
    static {\
        HubAnimationConstants.setAliceCardShadowPreviewDrawer(\
                AliceTabStackHelper::drawPreviewCardShadows);\
    }\
\
    private static Paint createCardShadowCoveragePaint() {\
        final Paint paint =\
                new Paint(Paint.FILTER_BITMAP_FLAG);\
        paint.setXfermode(\
                new PorterDuffXfermode(PorterDuff.Mode.LIGHTEN));\
        return paint;\
    }\
\
    private static Paint createCardShadowUnionPaint() {\
        final Paint paint = createCardShadowCoveragePaint();\
        paint.setColorFilter(\
                new ColorMatrixColorFilter(\
                        new ColorMatrix(\
                                new float[] {\
                                    0f, 0f, 0f, 1f, 0f,\
                                    0f, 0f, 0f, 1f, 0f,\
                                    0f, 0f, 0f, 1f, 0f,\
                                    0f, 0f, 0f, 0f, 255f\
                                })));\
        return paint;\
    }\
\
    private static Paint createCardShadowCompositePaint() {\
        final Paint paint =\
                new Paint(Paint.FILTER_BITMAP_FLAG | Paint.DITHER_FLAG);\
        paint.setColorFilter(\
                new ColorMatrixColorFilter(\
                        new ColorMatrix(\
                                new float[] {\
                                    0f, 0f, 0f, 0f, 0f,\
                                    0f, 0f, 0f, 0f, 0f,\
                                    0f, 0f, 0f, 0f, 0f,\
                                    1f, 0f, 0f, 0f, 0f\
                                })));\
        return paint;\
    }\
    // Alice patch end 0102
' "$path1"

# 阴影要越过 pane 底部边界绘制，并盖在底部按钮行上方。
sed -i '/^        recyclerView\.setChildDrawingOrderCallback(layoutManager::getChildDrawingOrder);$/a\
        // Alice patch start 0102\
        prepareCardShadowLayer(recyclerView);\
        // Alice patch end 0102
' "$path1"

# 只有横向牌堆中的卡片参与阴影绘制；阴影顺序由 RecyclerView 的卡片绘制顺序决定。
sed -i '/^    \/\*\* @return 列表可视区高度（去掉 padding）。 \*\/$/i\
    // Alice patch start 0102\
    /** @return 当前卡片是否属于横向牌堆，并应随自身绘制阴影。 */\
    public static boolean shouldDrawCardShadow(View cardRoot) {\
        if (!(cardRoot.getParent() instanceof RecyclerView recyclerView)) return false;\
        return recyclerView.getLayoutManager() instanceof AliceStackLayoutManager;\
    }\
    // Alice patch end 0102\
\
' "$path1"

# 进入 Hub 时，右侧卡片只保留少量阴影余量，避免起始位移过大。
sed -i '/^                child\.setTranslationX(squeezeTranslation \* reverseProgress);$/c\
                // Alice patch start 0102\
                final float aliceShadowClearance =\
                        position > mEnterFocusPosition\
                                ? ALICE_CARD_SHADOW_ENTER_CLEARANCE_DP\
                                        * mDensity\
                                        * targetScale\
                                : 0f;\
                child.setTranslationX(\
                        (squeezeTranslation + aliceShadowClearance) * reverseProgress);\
                // Alice patch end 0102
' "$path1"

# 预览层在缩略图上方补画右侧卡片阴影；RecyclerView 仍负责卡片轮廓内的层叠阴影。
sed -i '/^    \/\*\* @return 列表可视区高度（去掉 padding）。 \*\/$/i\
    // Alice patch start 0102\
    private static @Nullable View findCardRoot(@Nullable View cardView) {\
        @Nullable View child = cardView;\
        while (child != null) {\
            final ViewParent parent = child.getParent();\
            if (parent instanceof RecyclerView) return child;\
            child = parent instanceof View ? (View) parent : null;\
        }\
        return null;\
    }\
\
    private static void prepareCardShadowLayer(RecyclerView recyclerView) {\
        saveCardShadowRecyclerViewState(recyclerView);\
        prepareCardShadowLayerNow(recyclerView);\
        recyclerView.post(() -> prepareCardShadowLayerNow(recyclerView));\
    }\
\
    private static void saveCardShadowRecyclerViewState(\
            RecyclerView recyclerView) {\
        if (!sAliceCardShadowRecyclerViewStates.containsKey(recyclerView)) {\
            sAliceCardShadowRecyclerViewStates.put(\
                    recyclerView,\
                    new AliceCardShadowRecyclerViewState(recyclerView));\
        }\
        recyclerView.setTag("alice_stack_recycler_view");\
    }\
\
    private static boolean isCardShadowLayoutInProgress(View view) {\
        @Nullable View current = view;\
        while (current != null) {\
            if (current.isInLayout()) return true;\
            if (current instanceof HubContainerView) break;\
            final ViewParent parent = current.getParent();\
            current = parent instanceof View next ? next : null;\
        }\
        return false;\
    }\
\
    private static void saveCardShadowAncestorStates(RecyclerView recyclerView) {\
        @Nullable View current = recyclerView;\
        while (current != null) {\
            if (current instanceof ViewGroup group\
                    && !"alice_hub_background_host".equals(current.getTag())\
                    && !sAliceCardShadowAncestorStates.containsKey(group)) {\
                final boolean hubContainer =\
                        current instanceof HubContainerView;\
                sAliceCardShadowAncestorStates.put(\
                        group,\
                        new AliceCardShadowViewState(\
                                group,\
                                !hubContainer,\
                                current != recyclerView && !hubContainer));\
            }\
            if (current instanceof HubContainerView) break;\
            final ViewParent parent = current.getParent();\
            current = parent instanceof View next ? next : null;\
        }\
    }\
\
    private static void restoreCardShadowAncestorStates() {\
        for (final ViewGroup group : sAliceCardShadowAncestorStates.keySet()) {\
            final @Nullable AliceCardShadowViewState state =\
                    sAliceCardShadowAncestorStates.get(group);\
            if (state == null) continue;\
            if (state.restoreBackground) {\
                group.setBackground(state.background);\
            }\
            if (state.restoreClickable) {\
                group.setClickable(state.clickable);\
                group.setFocusable(state.focusable);\
            }\
            group.setClipChildren(state.clipChildren);\
            group.setClipToPadding(state.clipToPadding);\
        }\
        sAliceCardShadowAncestorStates.clear();\
    }\
\
    private static void restoreCardShadowRecyclerViewStates() {\
        for (final RecyclerView recyclerView :\
                sAliceCardShadowRecyclerViewStates.keySet()) {\
            final @Nullable AliceCardShadowRecyclerViewState state =\
                    sAliceCardShadowRecyclerViewStates.get(recyclerView);\
            if (state == null) continue;\
            recyclerView.setPadding(\
                    recyclerView.getPaddingLeft(),\
                    recyclerView.getPaddingTop(),\
                    recyclerView.getPaddingRight(),\
                    state.paddingBottom);\
            recyclerView.setClipToPadding(state.clipToPadding);\
            recyclerView.setTag(state.tag);\
        }\
        sAliceCardShadowRecyclerViewStates.clear();\
    }\
\
    private static void prepareCardShadowLayerNow(RecyclerView recyclerView) {\
        if (!isStackLayout(recyclerView)) return;\
        if (isCardShadowLayoutInProgress(recyclerView)) {\
            recyclerView.post(() -> prepareCardShadowLayerNow(recyclerView));\
            return;\
        }\
        saveCardShadowAncestorStates(recyclerView);\
        HubAnimationConstants.setAliceCardShadowLayerEnabled(true);\
        @Nullable View current = recyclerView;\
        while (current != null) {\
            if (current instanceof ViewGroup group) {\
                final boolean hubContainer =\
                        current instanceof HubContainerView;\
                final boolean backgroundHost =\
                        "alice_hub_background_host".equals(current.getTag());\
                if (!hubContainer && !backgroundHost) {\
                    group.setBackgroundColor(\
                            android.graphics.Color.TRANSPARENT);\
                }\
                if (current != recyclerView && !hubContainer) {\
                    group.setClickable(false);\
                    group.setFocusable(false);\
                }\
                group.setClipChildren(false);\
                group.setClipToPadding(false);\
            }\
            if (current instanceof HubContainerView) break;\
            final ViewParent parent = current.getParent();\
            current = parent instanceof View view ? view : null;\
        }\
    }\
\
    private static void restoreCardShadowLayer() {\
        restoreCardShadowAncestorStates();\
        restoreCardShadowRecyclerViewStates();\
        HubAnimationConstants.setAliceCardShadowLayerEnabled(false);\
    }\
\
    private static void ditherCardShadowBitmap(Bitmap bitmap, int maxAlpha) {\
        final int width = bitmap.getWidth();\
        final int height = bitmap.getHeight();\
        final int[] pixels = new int[width * height];\
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height);\
        for (int y = 0; y < height; y++) {\
            final int rowOffset = y * width;\
            final int ditherRow = (y & 3) << 2;\
            for (int x = 0; x < width; x++) {\
                final int sourceAlpha = pixels[rowOffset + x] >>> 24;\
                final float scaledAlpha =\
                        sourceAlpha * maxAlpha / 255f;\
                final int dither =\
                        ALICE_CARD_SHADOW_DITHER[ditherRow + (x & 3)];\
                final int alpha =\
                        Math.max(\
                                0,\
                                Math.min(\
                                        maxAlpha,\
                                        Math.round(\
                                                scaledAlpha\
                                                        + dither / 16f\
                                                        - 0.46875f)));\
                pixels[rowOffset + x] = alpha << 24;\
            }\
        }\
        bitmap.setPixels(pixels, 0, width, 0, 0, width, height);\
    }\
\
    private static @Nullable Bitmap createCardShadowCoverageBitmap(\
            Bitmap shadowBitmap, int marginPx) {\
        try {\
            final int width = shadowBitmap.getWidth();\
            final int height = shadowBitmap.getHeight();\
            final int[] pixels = new int[width * height];\
            shadowBitmap.getPixels(pixels, 0, width, 0, 0, width, height);\
            int minX = width;\
            int minY = height;\
            int maxX = -1;\
            int maxY = -1;\
            for (int i = 0; i < pixels.length; i++) {\
                final int alpha = pixels[i] >>> 24;\
                if (alpha != 0) {\
                    final int x = i % width;\
                    final int y = i / width;\
                    if (x < minX) minX = x;\
                    if (y < minY) minY = y;\
                    if (x > maxX) maxX = x;\
                    if (y > maxY) maxY = y;\
                }\
                pixels[i] =\
                        0xff000000 | alpha | (alpha << 8) | (alpha << 16);\
            }\
            if (maxX >= minX \&\& maxY >= minY) {\
                sAliceCardShadowAlphaLeft =\
                        Math.max(0, minX - 1)\
                                        * ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE\
                                - marginPx;\
                sAliceCardShadowAlphaTop =\
                        Math.max(0, minY - 1)\
                                        * ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE\
                                - marginPx;\
                sAliceCardShadowAlphaRight =\
                        Math.min(width, maxX + 2)\
                                        * ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE\
                                - marginPx;\
                sAliceCardShadowAlphaBottom =\
                        Math.min(height, maxY + 2)\
                                        * ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE\
                                - marginPx;\
            } else {\
                sAliceCardShadowAlphaLeft = 0f;\
                sAliceCardShadowAlphaTop = 0f;\
                sAliceCardShadowAlphaRight = 0f;\
                sAliceCardShadowAlphaBottom = 0f;\
            }\
            final Bitmap coverageBitmap =\
                    Bitmap.createBitmap(\
                            width, height, Bitmap.Config.ARGB_8888);\
            coverageBitmap.setPixels(\
                    pixels, 0, width, 0, 0, width, height);\
            return coverageBitmap;\
        } catch (OutOfMemoryError ex) {\
            return null;\
        }\
    }\
\
    private static @Nullable Bitmap getCardShadowBitmap(\
            View resourceHost, View cardRoot) {\
        final int cardRootWidth = cardRoot.getWidth();\
        final int cardRootHeight = cardRoot.getHeight();\
        if (cardRootWidth <= 0 || cardRootHeight <= 0) return null;\
        if (sAliceCardShadowCacheValidated\
                && sAliceCardShadowBitmap != null\
                && sAliceCardShadowLayoutClass == cardRoot.getClass()\
                && sAliceCardShadowRootWidth == cardRootWidth\
                && sAliceCardShadowRootHeight == cardRootHeight) {\
            return sAliceCardShadowBitmap;\
        }\
        final float density = resourceHost.getResources().getDisplayMetrics().density;\
        final boolean nightMode =\
                (resourceHost.getResources().getConfiguration().uiMode\
                                & android.content.res.Configuration.UI_MODE_NIGHT_MASK)\
                        == android.content.res.Configuration.UI_MODE_NIGHT_YES;\
        final @Nullable Bitmap cachedBitmap = sAliceCardShadowBitmap;\
        if (cachedBitmap != null\
                && sAliceCardShadowLayoutClass == cardRoot.getClass()\
                && sAliceCardShadowRootWidth == cardRootWidth\
                && sAliceCardShadowRootHeight == cardRootHeight\
                && sAliceCardShadowDensity == density\
                && sAliceCardShadowNightMode == nightMode) {\
            sAliceCardShadowCacheValidated = true;\
            return cachedBitmap;\
        }\
        final int radiusPx = Math.round(ALICE_CARD_SHADOW_RADIUS_DP * density);\
        final int marginPx =\
                Math.round(ALICE_CARD_SHADOW_BITMAP_MARGIN_DP * density);\
        final int alphaPercent =\
                nightMode\
                        ? ALICE_CARD_SHADOW_ALPHA_PERCENT_DARK\
                        : ALICE_CARD_SHADOW_ALPHA_PERCENT_LIGHT;\
        final int maxAlpha = Math.round(255f * alphaPercent / 100f);\
        final float cornerRadiusPx =\
                resourceHost.getResources().getDimension(R.dimen.tab_grid_card_bg_radius);\
        final int logicalWidth = cardRootWidth + 2 * marginPx;\
        final int logicalHeight = cardRootHeight + 2 * marginPx;\
        final int bitmapWidth =\
                Math.max(\
                        1,\
                        Math.round(\
                                logicalWidth * ALICE_CARD_SHADOW_BITMAP_SCALE));\
        final int bitmapHeight =\
                Math.max(\
                        1,\
                        Math.round(\
                                logicalHeight * ALICE_CARD_SHADOW_BITMAP_SCALE));\
        @Nullable View contentView = cardRoot.findViewById(R.id.content_view);\
        @Nullable View cardView = cardRoot.findViewById(R.id.card_view);\
        if (contentView == null || cardView == null) return null;\
        final int localLeft = contentView.getLeft() + cardView.getLeft();\
        final int localTop = contentView.getTop() + cardView.getTop();\
        final int localRight = contentView.getLeft() + cardView.getRight();\
        final int localBottom = contentView.getTop() + cardView.getBottom();\
        final Bitmap bitmap =\
                Bitmap.createBitmap(\
                        bitmapWidth, bitmapHeight, Bitmap.Config.ARGB_8888);\
        final Canvas shadowCanvas = new Canvas(bitmap);\
        final Paint shadowPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
        shadowPaint.setStyle(Paint.Style.FILL);\
        shadowPaint.setColor(0xff000000);\
        shadowPaint.setDither(true);\
        shadowPaint.setShadowLayer(\
                radiusPx * ALICE_CARD_SHADOW_BITMAP_SCALE,\
                0f,\
                0f,\
                0xff000000);\
        final float cornerRadiusInBitmap =\
                cornerRadiusPx * ALICE_CARD_SHADOW_BITMAP_SCALE;\
        final RectF shadowBounds =\
                new RectF(\
                        (marginPx + localLeft) * ALICE_CARD_SHADOW_BITMAP_SCALE,\
                        (marginPx + localTop) * ALICE_CARD_SHADOW_BITMAP_SCALE,\
                        (marginPx + localRight) * ALICE_CARD_SHADOW_BITMAP_SCALE,\
                        (marginPx + localBottom) * ALICE_CARD_SHADOW_BITMAP_SCALE);\
        shadowCanvas.drawRoundRect(\
                shadowBounds,\
                cornerRadiusInBitmap,\
                cornerRadiusInBitmap,\
                shadowPaint);\
        final Paint clearPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
        clearPaint.setXfermode(\
                new PorterDuffXfermode(PorterDuff.Mode.CLEAR));\
        shadowCanvas.drawRoundRect(\
                shadowBounds,\
                cornerRadiusInBitmap,\
                cornerRadiusInBitmap,\
                clearPaint);\
        ditherCardShadowBitmap(bitmap, maxAlpha);\
        sAliceCardShadowCoverageBitmap =\
                createCardShadowCoverageBitmap(bitmap, marginPx);\
        sAliceCardShadowBitmap = bitmap;\
        sAliceCardShadowLayoutClass = cardRoot.getClass();\
        sAliceCardShadowRootWidth = cardRootWidth;\
        sAliceCardShadowRootHeight = cardRootHeight;\
        sAliceCardShadowCardLeft = localLeft;\
        sAliceCardShadowCardTop = localTop;\
        sAliceCardShadowCardRight = localRight;\
        sAliceCardShadowCardBottom = localBottom;\
        sAliceCardShadowMarginPx = marginPx;\
        sAliceCardShadowDensity = density;\
        sAliceCardShadowCornerRadiusPx = cornerRadiusPx;\
        sAliceCardShadowNightMode = nightMode;\
        sAliceCardShadowCacheValidated = true;\
        sAliceCardShadowLocalPathValid = false;\
        return bitmap;\
    }\
\
    private static void drawPreviewCardShadows(\
            Canvas canvas, View preview, View cardView) {\
        sAliceCardShadowCacheValidated = false;\
        final @Nullable View cardRoot = findCardRoot(cardView);\
        if (cardRoot == null\
                || cardRoot.getWidth() <= 0\
                || cardRoot.getHeight() <= 0) {\
            return;\
        }\
        final @Nullable Bitmap bitmap =\
                getCardShadowBitmap(preview, cardRoot);\
        if (bitmap == null) return;\
        sAliceCardShadowPreviewToGlobal.reset();\
        preview.transformMatrixToGlobal(sAliceCardShadowPreviewToGlobal);\
        sAliceCardShadowGlobalToPreview.reset();\
        if (!sAliceCardShadowPreviewToGlobal.invert(\
                sAliceCardShadowGlobalToPreview)) {\
            return;\
        }\
        sAliceCardShadowCardToPreview.reset();\
        cardRoot.transformMatrixToGlobal(sAliceCardShadowCardToPreview);\
        sAliceCardShadowCardToPreview.postConcat(sAliceCardShadowGlobalToPreview);\
        sAliceCardShadowScratchRect.set(\
                sAliceCardShadowAlphaLeft,\
                sAliceCardShadowAlphaTop,\
                sAliceCardShadowAlphaRight,\
                sAliceCardShadowAlphaBottom);\
        sAliceCardShadowCardToPreview.mapRect(sAliceCardShadowScratchRect);\
        if (!sAliceCardShadowScratchRect.intersect(\
                0f, 0f, preview.getWidth(), preview.getHeight())) {\
            return;\
        }\
        final int marginPx = sAliceCardShadowMarginPx;\
        final int saveCount = canvas.save();\
        canvas.concat(sAliceCardShadowCardToPreview);\
        canvas.translate(-marginPx, -marginPx);\
        canvas.scale(\
                ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE,\
                ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE);\
        canvas.drawBitmap(\
                bitmap,\
                0f,\
                0f,\
                sAliceCardShadowBitmapPaint);\
        canvas.restoreToCount(saveCount);\
    }\
\
    private static void setCardToParentMatrix(View cardRoot, Matrix out) {\
        final float scaleX = cardRoot.getScaleX();\
        final float scaleY = cardRoot.getScaleY();\
        final float pivotX = cardRoot.getPivotX();\
        final float pivotY = cardRoot.getPivotY();\
        out.setScale(scaleX, scaleY);\
        out.postTranslate(\
                cardRoot.getLeft()\
                        + cardRoot.getTranslationX()\
                        + pivotX * (1f - scaleX),\
                cardRoot.getTop()\
                        + cardRoot.getTranslationY()\
                        + pivotY * (1f - scaleY));\
    }\
\
    private static float fillCardShadowOutlineRect(\
            View resourceHost, View cardRoot) {\
        final int cardRootWidth = cardRoot.getWidth();\
        final int cardRootHeight = cardRoot.getHeight();\
        if (cardRootWidth <= 0 || cardRootHeight <= 0) return -1f;\
        if (sAliceCardShadowBitmap != null\
                && sAliceCardShadowLayoutClass == cardRoot.getClass()\
                && sAliceCardShadowRootWidth == cardRootWidth\
                && sAliceCardShadowRootHeight == cardRootHeight) {\
            sAliceCardShadowScratchRect.set(\
                    sAliceCardShadowCardLeft,\
                    sAliceCardShadowCardTop,\
                    sAliceCardShadowCardRight,\
                    sAliceCardShadowCardBottom);\
            return sAliceCardShadowCornerRadiusPx;\
        }\
        @Nullable View contentView = cardRoot.findViewById(R.id.content_view);\
        @Nullable View cardView = cardRoot.findViewById(R.id.card_view);\
        if (contentView == null\
                || cardView == null\
                || cardView.getWidth() <= 0\
                || cardView.getHeight() <= 0) {\
            return -1f;\
        }\
        sAliceCardShadowLocalPathValid = false;\
        sAliceCardShadowScratchRect.set(\
                contentView.getLeft() + cardView.getLeft(),\
                contentView.getTop() + cardView.getTop(),\
                contentView.getLeft() + cardView.getRight(),\
                contentView.getTop() + cardView.getBottom());\
        return resourceHost\
                .getResources()\
                .getDimension(R.dimen.tab_grid_card_bg_radius);\
    }\
\
    private static boolean appendCardShadowOutline(\
            Path out,\
            View resourceHost,\
            View cardRoot,\
            Matrix cardToHost) {\
        final float cornerRadiusPx =\
                fillCardShadowOutlineRect(resourceHost, cardRoot);\
        if (cornerRadiusPx < 0f) return false;\
        if (!sAliceCardShadowLocalPathValid) {\
            sAliceCardShadowLocalPath.reset();\
            sAliceCardShadowLocalPath.addRoundRect(\
                    sAliceCardShadowScratchRect,\
                    cornerRadiusPx,\
                    cornerRadiusPx,\
                    Path.Direction.CW);\
            sAliceCardShadowLocalPathValid = true;\
        }\
        out.addPath(sAliceCardShadowLocalPath, cardToHost);\
        return true;\
    }\
\
    public static boolean appendCardShadowClipPath(\
            RecyclerView parent, @Nullable View child, Path out) {\
        if (child == null || !shouldDrawCardShadow(child)) return false;\
        setCardToParentMatrix(child, sAliceCardShadowCardMatrix);\
        return appendCardShadowOutline(\
                out, parent, child, sAliceCardShadowCardMatrix);\
    }\
\
    private static boolean mapCardShadowAlphaBoundsToParent(View child) {\
        setCardToParentMatrix(child, sAliceCardShadowCardMatrix);\
        sAliceCardShadowScratchRect.set(\
                sAliceCardShadowAlphaLeft,\
                sAliceCardShadowAlphaTop,\
                sAliceCardShadowAlphaRight,\
                sAliceCardShadowAlphaBottom);\
        sAliceCardShadowCardMatrix.mapRect(sAliceCardShadowScratchRect);\
        return sAliceCardShadowScratchRect.intersect(\
                sAliceCardShadowScratchClip.left,\
                sAliceCardShadowScratchClip.top,\
                sAliceCardShadowScratchClip.right,\
                sAliceCardShadowScratchClip.bottom);\
    }\
\
    private static boolean buildCardShadowLayerBounds(\
            Canvas canvas,\
            ArrayList<View> cards) {\
        if (!canvas.getClipBounds(sAliceCardShadowScratchClip)\
                || sAliceCardShadowScratchClip.isEmpty()) {\
            return false;\
        }\
        boolean hasBounds = false;\
        sAliceCardShadowLayerBounds.setEmpty();\
        for (int i = 0; i < cards.size(); i++) {\
            final View child = cards.get(i);\
            if (child.getWidth() <= 0 || child.getHeight() <= 0) continue;\
            if (!mapCardShadowAlphaBoundsToParent(child)) continue;\
            if (!hasBounds) {\
                sAliceCardShadowLayerBounds.set(sAliceCardShadowScratchRect);\
                hasBounds = true;\
            } else {\
                sAliceCardShadowLayerBounds.union(sAliceCardShadowScratchRect);\
            }\
        }\
        return hasBounds;\
    }\
\
    private static void drawCardShadowBitmap(\
            Canvas canvas,\
            Bitmap bitmap,\
            int marginPx,\
            Paint paint) {\
        final int saveCount = canvas.save();\
        try {\
            canvas.concat(sAliceCardShadowCardMatrix);\
            canvas.translate(-marginPx, -marginPx);\
            canvas.scale(\
                    ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE,\
                    ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE);\
            canvas.drawBitmap(bitmap, 0f, 0f, paint);\
        } finally {\
            canvas.restoreToCount(saveCount);\
        }\
    }\
\
    public static void drawCardShadowFast(\
            Canvas canvas,\
            RecyclerView parent,\
            View shadowCard,\
            Path targetPath) {\
        if (!shouldDrawCardShadow(shadowCard) || targetPath.isEmpty()) return;\
        final @Nullable Bitmap bitmap = getCardShadowBitmap(parent, shadowCard);\
        if (bitmap == null) return;\
        final int marginPx = sAliceCardShadowMarginPx;\
        if (!mapCardShadowAlphaBoundsToParent(shadowCard)) return;\
        final int saveCount = canvas.save();\
        try {\
            canvas.clipPath(targetPath);\
            drawCardShadowBitmap(\
                    canvas,\
                    bitmap,\
                    marginPx,\
                    sAliceCardShadowBitmapPaint);\
        } finally {\
            canvas.restoreToCount(saveCount);\
        }\
    }\
\
    public static void drawCardShadows(\
            Canvas canvas,\
            RecyclerView parent,\
            ArrayList<View> cards) {\
        if (!isStackLayout(parent) || cards.isEmpty()) return;\
        sAliceCardShadowCacheValidated = false;\
        @Nullable View firstCard = null;\
        for (int i = 0; i < cards.size(); i++) {\
            final View card = cards.get(i);\
            if (card.getWidth() > 0 && card.getHeight() > 0) {\
                firstCard = card;\
                break;\
            }\
        }\
        if (firstCard == null) return;\
        final @Nullable Bitmap firstBitmap =\
                getCardShadowBitmap(parent, firstCard);\
        if (firstBitmap == null) return;\
        final @Nullable Bitmap coverageBitmap = sAliceCardShadowCoverageBitmap;\
        final Bitmap unionBitmap =\
                coverageBitmap != null ? coverageBitmap : firstBitmap;\
        final Paint unionPaint =\
                coverageBitmap != null\
                        ? sAliceCardShadowCoveragePaint\
                        : sAliceCardShadowUnionPaint;\
        final int marginPx =\
                Math.round(\
                        ALICE_CARD_SHADOW_BITMAP_MARGIN_DP\
                                * parent.getResources().getDisplayMetrics().density);\
        if (!buildCardShadowLayerBounds(canvas, cards)) return;\
        final int layerSaveCount =\
                canvas.saveLayer(\
                        sAliceCardShadowLayerBounds,\
                        sAliceCardShadowCompositePaint);\
        try {\
            sAliceCardShadowSuffixPath.reset();\
            for (int i = cards.size() - 1; i >= 0; i--) {\
                final View shadowCard = cards.get(i);\
                if (shadowCard.getWidth() <= 0\
                        || shadowCard.getHeight() <= 0) {\
                    continue;\
                }\
                if (!appendCardShadowClipPath(\
                        parent, shadowCard, sAliceCardShadowSuffixPath)) {\
                    continue;\
                }\
                if (!mapCardShadowAlphaBoundsToParent(shadowCard)) {\
                    continue;\
                }\
                final int clipSaveCount = canvas.save();\
                try {\
                    canvas.clipOutPath(sAliceCardShadowSuffixPath);\
                    drawCardShadowBitmap(\
                            canvas,\
                            unionBitmap,\
                            marginPx,\
                            unionPaint);\
                } finally {\
                    canvas.restoreToCount(clipSaveCount);\
                }\
            }\
        } finally {\
            canvas.restoreToCount(layerSaveCount);\
        }\
    }\
\
    public static void drawCardShadowBaseFast(\
            Canvas canvas, RecyclerView parent) {\
        if (!isStackLayout(parent) || parent.getChildCount() == 0) return;\
        sAliceCardShadowCacheValidated = false;\
        if (!canvas.getClipBounds(sAliceCardShadowScratchClip)\
                || sAliceCardShadowScratchClip.isEmpty()) {\
            return;\
        }\
        final int marginPx =\
                Math.round(\
                        ALICE_CARD_SHADOW_BITMAP_MARGIN_DP\
                                * parent.getResources().getDisplayMetrics().density);\
        boolean hasBounds = false;\
        int visibleCount = 0;\
        @Nullable View firstVisibleView = null;\
        @Nullable Bitmap firstBitmap = null;\
        sAliceCardShadowLayerBounds.setEmpty();\
        sAliceCardShadowSuffixPath.reset();\
        for (int i = 0; i < parent.getChildCount(); i++) {\
            final @Nullable View child = parent.getChildAt(i);\
            if (child == null\
                    || !shouldDrawCardShadow(child)\
                    || child.getWidth() <= 0\
                    || child.getHeight() <= 0) {\
                continue;\
            }\
            if (firstBitmap == null) {\
                firstBitmap = getCardShadowBitmap(parent, child);\
                if (firstBitmap == null) return;\
            }\
            if (!mapCardShadowAlphaBoundsToParent(child)) continue;\
            final float shadowLeft = sAliceCardShadowScratchRect.left;\
            final float shadowTop = sAliceCardShadowScratchRect.top;\
            final float shadowRight = sAliceCardShadowScratchRect.right;\
            final float shadowBottom = sAliceCardShadowScratchRect.bottom;\
            if (!appendCardShadowOutline(\
                    sAliceCardShadowSuffixPath,\
                    parent,\
                    child,\
                    sAliceCardShadowCardMatrix)) {\
                continue;\
            }\
            visibleCount++;\
            if (firstVisibleView == null) firstVisibleView = child;\
            if (!hasBounds) {\
                sAliceCardShadowLayerBounds.set(\
                        shadowLeft, shadowTop, shadowRight, shadowBottom);\
                hasBounds = true;\
            } else {\
                sAliceCardShadowLayerBounds.union(\
                        shadowLeft, shadowTop, shadowRight, shadowBottom);\
            }\
        }\
        if (!hasBounds || firstVisibleView == null) return;\
        final @Nullable Bitmap coverageBitmap = sAliceCardShadowCoverageBitmap;\
        final Bitmap unionBitmap =\
                coverageBitmap != null ? coverageBitmap : firstBitmap;\
        final Paint unionPaint =\
                coverageBitmap != null\
                        ? sAliceCardShadowCoveragePaint\
                        : sAliceCardShadowUnionPaint;\
        if (visibleCount == 1) {\
            final int outsideSaveCount = canvas.save();\
            try {\
                if (!sAliceCardShadowSuffixPath.isEmpty()) {\
                    canvas.clipOutPath(sAliceCardShadowSuffixPath);\
                }\
                setCardToParentMatrix(\
                        firstVisibleView, sAliceCardShadowCardMatrix);\
                drawCardShadowBitmap(\
                        canvas,\
                        firstBitmap,\
                        marginPx,\
                        sAliceCardShadowBitmapPaint);\
            } finally {\
                canvas.restoreToCount(outsideSaveCount);\
            }\
            return;\
        }\
        final int outsideSaveCount = canvas.save();\
        try {\
            if (!sAliceCardShadowSuffixPath.isEmpty()) {\
                canvas.clipOutPath(sAliceCardShadowSuffixPath);\
            }\
            final int layerSaveCount =\
                    canvas.saveLayer(\
                            sAliceCardShadowLayerBounds,\
                            sAliceCardShadowCompositePaint);\
            try {\
                for (int i = 0; i < parent.getChildCount(); i++) {\
                    final @Nullable View child = parent.getChildAt(i);\
                    if (child == null\
                            || !shouldDrawCardShadow(child)\
                            || child.getWidth() <= 0\
                            || child.getHeight() <= 0) {\
                        continue;\
                    }\
                    if (!mapCardShadowAlphaBoundsToParent(child)) continue;\
                    if (fillCardShadowOutlineRect(parent, child) < 0f) continue;\
                    drawCardShadowBitmap(\
                            canvas,\
                            unionBitmap,\
                            marginPx,\
                            unionPaint);\
                }\
            } finally {\
                canvas.restoreToCount(layerSaveCount);\
            }\
        } finally {\
            canvas.restoreToCount(outsideSaveCount);\
        }\
    }\
\
    public static void clearCardShadowCache() {\
        sAliceCardShadowBitmap = null;\
        sAliceCardShadowCoverageBitmap = null;\
        sAliceCardShadowLayoutClass = null;\
        sAliceCardShadowRootWidth = 0;\
        sAliceCardShadowRootHeight = 0;\
        sAliceCardShadowCardLeft = 0;\
        sAliceCardShadowCardTop = 0;\
        sAliceCardShadowCardRight = 0;\
        sAliceCardShadowCardBottom = 0;\
        sAliceCardShadowMarginPx = 0;\
        sAliceCardShadowAlphaLeft = 0f;\
        sAliceCardShadowAlphaTop = 0f;\
        sAliceCardShadowAlphaRight = 0f;\
        sAliceCardShadowAlphaBottom = 0f;\
        sAliceCardShadowDensity = 0f;\
        sAliceCardShadowCornerRadiusPx = 0f;\
        sAliceCardShadowNightMode = false;\
        sAliceCardShadowCacheValidated = false;\
        sAliceCardShadowLocalPathValid = false;\
        sAliceCardShadowSuffixPath.reset();\
    }\
    // Alice patch end 0102\
\
' "$path1"

# 进入 Hub 前确保横向阴影层已经建立；预热阶段控制器可能尚未注册。
sed -i '/^        public void onStart() {$/,/^        }$/ s|^            mIsAnimatingSupplier\.set(true);$|            // Alice patch start 0102\
            mIsAnimatingSupplier.set(true);\
            HubAnimationConstants.setAliceHubAnimating(true);\
            // Alice patch end 0102|' "$path8"

sed -i '/^        public void onEnd(boolean wasForcedToFinish) {$/,/^        }$/ s|^            mIsAnimatingSupplier\.set(false);$|            // Alice patch start 0102\
            mIsAnimatingSupplier.set(false);\
            HubAnimationConstants.setAliceHubAnimating(false);\
            // Alice patch end 0102|' "$path8"

sed -i '/^    public void destroy() {$/a\
        // Alice patch start 0102\
        HubAnimationConstants.setAliceHubAnimating(false);\
        // Alice patch end 0102
' "$path8"

sed -i '/^            mHubController\.onHubLayoutShow();$/a\
            // Alice patch start 0102\
            HubAnimationConstants.setAliceCardShadowLayerEnabled(true);\
            // Alice patch end 0102
' "$path8"

# 退出横向布局时释放缓存位图。
sed -i '/^        int\[\] previousHorizontalPadding = sPreviousHorizontalPaddings\.remove(recyclerView);$/a\
        // Alice patch start 0102\
        if (getEffectiveStyle() != STYLE_HORIZONTAL) {\
            restoreCardShadowLayer();\
            clearCardShadowCache();\
        }\
        // Alice patch end 0102
' "$path1"
