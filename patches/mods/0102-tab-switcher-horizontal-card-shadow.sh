#!/bin/bash
# 标签管理页横向牌堆：为每张卡片添加柔和的圆角阴影。
# 依赖 0036-tab-switcher-horizontal.sh。
# 列表外阴影在 Android 13+ 用 GPU shader 取最大透明度并裁到卡片之外，旧系统回退到离屏层；
# 右卡阴影只画到紧邻左卡的露出区域。
# 预览层只补画紧邻右卡的一张圆角阴影，不再额外创建离屏层。

set -e

path1="alice/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/tasks/tab_management/AliceTabStackHelper.java"
path2="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListRecyclerView.java"
path3="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/HubCoordinator.java"
path4="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/HubPaneHostView.java"
path5="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/HubAnimationConstants.java"
path6="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandImageView.java"

# 检测是否已应用
if grep -q 'Alice patch start 0102' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 阴影位图与参数只有一套，由当前最上层画布决定绘制位置。
sed -i '/^import android\.graphics\.Rect;$/i\
// Alice patch start 0102\
import android.graphics.Bitmap;\
import android.graphics.BitmapShader;\
import android.graphics.Canvas;\
import android.graphics.ColorMatrix;\
import android.graphics.ColorMatrixColorFilter;\
import android.graphics.ComposeShader;\
import android.graphics.Matrix;\
import android.graphics.Paint;\
import android.graphics.Path;\
import android.graphics.PorterDuff;\
import android.graphics.PorterDuffXfermode;\
import android.graphics.Shader;\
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
    private Path mAliceCardShadowPreviousCardPath = new Path();\
    private Path mAliceCardShadowCurrentCardPath = new Path();\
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
    // Alice patch end 0102
' "$path5"

# 在卡片祖容器内按“背景 -> 底部按钮 -> 卡片”组织层级。
sed -i '/^        HubToolbarView hubToolbarView = mContainerView.findViewById(R.id.hub_toolbar);$/a\
        // Alice patch start 0102\
        @Nullable ViewGroup alicePaneHostContainer =\
                mContainerView.findViewById(R.id.hub_pane_host_container);\
        if (alicePaneHostContainer != null\
                && !DeviceInfo.isXr()\
                && alicePaneHostContainer.getParent() instanceof FrameLayout aliceHubMain\
                && hubToolbarView.getParent() instanceof ViewGroup aliceToolbarParent) {\
            final int alicePaneIndex = aliceHubMain.indexOfChild(alicePaneHostContainer);\
            final FrameLayout.LayoutParams alicePaneLayoutParams =\
                    (FrameLayout.LayoutParams) alicePaneHostContainer.getLayoutParams();\
            @Nullable View alicePaneFrame =\
                    mContainerView.findViewById(R.id.pane_frame);\
            final FrameLayout aliceCardLayer = new FrameLayout(context);\
            if (alicePaneFrame != null && alicePaneFrame.getBackground() != null) {\
                aliceCardLayer.setBackground(alicePaneFrame.getBackground());\
                alicePaneFrame.setBackground(null);\
            } else if (alicePaneHostContainer.getBackground() != null) {\
                aliceCardLayer.setBackground(alicePaneHostContainer.getBackground());\
            }\
            alicePaneHostContainer.setBackground(null);\
            alicePaneHostContainer.setId(View.NO_ID);\
            aliceCardLayer.setId(R.id.hub_pane_host_container);\
            aliceCardLayer.setTag("alice_hub_background_host");\
            aliceCardLayer.setClickable(false);\
            aliceCardLayer.setFocusable(false);\
            aliceCardLayer.setClipChildren(false);\
            aliceCardLayer.setClipToPadding(false);\
            aliceCardLayer.setTranslationZ(0f);\
            hubToolbarView.setTag("alice_hub_toolbar");\
            aliceToolbarParent.setBackground(null);\
            aliceToolbarParent.setClickable(false);\
            aliceToolbarParent.setFocusable(false);\
            aliceToolbarParent.setClipChildren(false);\
            aliceToolbarParent.setClipToPadding(false);\
            aliceToolbarParent.setTranslationZ(0f);\
            aliceHubMain.removeView(alicePaneHostContainer);\
            if (aliceToolbarParent.getParent() == aliceHubMain) {\
                aliceHubMain.removeView(aliceToolbarParent);\
            } else if (aliceToolbarParent.getParent() instanceof ViewGroup aliceOldParent) {\
                aliceOldParent.removeView(aliceToolbarParent);\
            }\
            final FrameLayout.LayoutParams aliceRootParams =\
                    new FrameLayout.LayoutParams(\
                            FrameLayout.LayoutParams.MATCH_PARENT,\
                            FrameLayout.LayoutParams.MATCH_PARENT);\
            aliceHubMain.addView(\
                    aliceCardLayer,\
                    Math.max(0, alicePaneIndex),\
                    aliceRootParams);\
            final FrameLayout.LayoutParams aliceToolbarParams =\
                    new FrameLayout.LayoutParams(\
                            FrameLayout.LayoutParams.MATCH_PARENT,\
                            FrameLayout.LayoutParams.WRAP_CONTENT);\
            aliceToolbarParams.gravity = android.view.Gravity.BOTTOM;\
            aliceCardLayer.addView(\
                    aliceToolbarParent, 0, aliceToolbarParams);\
            aliceCardLayer.addView(\
                    alicePaneHostContainer, 1, alicePaneLayoutParams);\
            android.util.Log.i(\
                    "AliceShadow",\
                    "cardLayer="\
                            + aliceCardLayer\
                            + " background="\
                            + aliceCardLayer.getBackground()\
                            + " children="\
                            + aliceCardLayer.getChildCount()\
                            + " toolbarIndex="\
                            + aliceCardLayer.indexOfChild(aliceToolbarParent)\
                            + " paneIndex="\
                            + aliceCardLayer.indexOfChild(alicePaneHostContainer)\
                            + " paneMarginBottom="\
                            + alicePaneLayoutParams.bottomMargin\
                            + " paneBackground="\
                            + alicePaneHostContainer.getBackground()\
                            + " toolbarBackground="\
                            + hubToolbarView.getBackground()\
                            + " toolbarParentBackground="\
                            + aliceToolbarParent.getBackground()\
                            + " toolbarParentBounds="\
                            + aliceToolbarParent.getLeft()\
                            + ","\
                            + aliceToolbarParent.getTop()\
                            + "-"\
                            + aliceToolbarParent.getRight()\
                            + ","\
                            + aliceToolbarParent.getBottom()\
                            + " toolbarParentClickable="\
                            + aliceToolbarParent.isClickable()\
                            + " toolbarParentFocusable="\
                            + aliceToolbarParent.isFocusable()\
                            + " toolbarParentZ="\
                            + aliceToolbarParent.getZ()\
                            + " toolbarParentTranslationZ="\
                            + aliceToolbarParent.getTranslationZ());\
        }\
        // Alice patch end 0102
' "$path3"

# 背景颜色跟随 Pane 配色，但绘制在所塞入的底部按钮和卡片之下。
sed -i 's|^                        mPaneFrame::setBackgroundColor));$|                        // Alice patch start 0102\
                        aliceColor -> {\
                            mPaneFrame.setBackgroundColor(\
                                    android.graphics.Color.TRANSPARENT);\
                            @Nullable View aliceBackgroundHost =\
                                    getRootView()\
                                            .findViewById(\
                                                    R.id.hub_pane_host_container);\
                            if (aliceBackgroundHost != null) {\
                                aliceBackgroundHost.setBackgroundColor(aliceColor);\
                            }\
                        }));\
                        // Alice patch end 0102|' "$path4"

sed -i '/^    public boolean onInterceptTouchEvent(MotionEvent motionEvent) {$/i\
    // Alice patch start 0102\
    public boolean dispatchTouchEvent(MotionEvent event) {\
        if (event.getActionMasked() == MotionEvent.ACTION_DOWN) {\
            @Nullable View aliceToolbar =\
                    getRootView().findViewWithTag("alice_hub_toolbar");\
            if (aliceToolbar != null && aliceToolbar.isShown()) {\
                final int[] aliceLocation = new int[2];\
                aliceToolbar.getLocationOnScreen(aliceLocation);\
                final float aliceRawX = event.getRawX();\
                final float aliceRawY = event.getRawY();\
                final boolean insideToolbar =\
                        aliceRawX >= aliceLocation[0]\
                                && aliceRawX < aliceLocation[0] + aliceToolbar.getWidth()\
                                && aliceRawY >= aliceLocation[1]\
                                && aliceRawY < aliceLocation[1] + aliceToolbar.getHeight();\
                android.util.Log.i(\
                        "AliceShadow",\
                        "paneTouchDown raw="\
                                + aliceRawX\
                                + ","\
                                + aliceRawY\
                                + " toolbarBounds="\
                                + aliceLocation[0]\
                                + ","\
                                + aliceLocation[1]\
                                + "-"\
                                + (aliceLocation[0] + aliceToolbar.getWidth())\
                                + ","\
                                + (aliceLocation[1] + aliceToolbar.getHeight())\
                                + " paneYield="\
                                + insideToolbar);\
                if (insideToolbar) return false;\
            }\
        }\
        return super.dispatchTouchEvent(event);\
    }\
    @Override\
    // Alice patch end 0102\
' "$path4"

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
            canvas.clipOutPath(sAliceCardShadowClipPath);\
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
        mAliceCardShadowPreviousCardPath.reset();\
        mAliceCardShadowCurrentCardPath.reset();\
        AliceTabStackHelper.drawCardShadowBase(canvas, this);\
        try {\
            super.dispatchDraw(canvas);\
        } finally {\
            mAliceCardShadowPreviousCardPath.reset();\
            mAliceCardShadowCurrentCardPath.reset();\
        }\
    }\
\
    @Override\
    public boolean drawChild(Canvas canvas, View child, long drawingTime) {\
        mAliceCardShadowCurrentCardPath.reset();\
        final boolean hasCurrent = AliceTabStackHelper.appendCardShadowClipPath(\
                this, child, mAliceCardShadowCurrentCardPath);\
        if (hasCurrent) {\
            AliceTabStackHelper.drawCardShadow(\
                    canvas,\
                    this,\
                    child,\
                    mAliceCardShadowPreviousCardPath,\
                    mAliceCardShadowCurrentCardPath);\
        }\
        final boolean drawn = super.drawChild(canvas, child, drawingTime);\
        if (hasCurrent) {\
            final Path previous = mAliceCardShadowPreviousCardPath;\
            mAliceCardShadowPreviousCardPath = mAliceCardShadowCurrentCardPath;\
            mAliceCardShadowCurrentCardPath = previous;\
        }\
        mAliceCardShadowCurrentCardPath.reset();\
        return drawn;\
    }\
    // Alice patch end 0102\
\
    @Override\
' "$path2"

sed -i '/^        ArrayList<View> cards = new ArrayList<>();$/,/^        return cards;$/c\
        // Alice patch start 0102\
        final int aliceChildCount = getChildCount();\
        final ArrayList<View> cards = new ArrayList<>(aliceChildCount);\
        for (int i = 0; i < aliceChildCount; i++) {\
            final @Nullable View child = getChildAt(i);\
            if (child == null\
                    || child.getVisibility() != View.VISIBLE\
                    || getChildAdapterPosition(child) <= anchorPosition) {\
                continue;\
            }\
            final @Nullable View card = child.findViewById(R.id.card_view);\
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
    private static final float ALICE_CARD_SHADOW_BITMAP_SCALE = 0.25f;\
    private static final float ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE =\
            1f / ALICE_CARD_SHADOW_BITMAP_SCALE;\
    private static final int ALICE_CARD_SHADOW_ALPHA_PERCENT_LIGHT = 14;\
    private static final int ALICE_CARD_SHADOW_ALPHA_PERCENT_DARK = 26;\
    private static final int ALICE_CARD_SHADOW_SHADER_CAPACITY = 12;\
    private static final int[] ALICE_CARD_SHADOW_DITHER = {\
            0, 8, 2, 10,\
            12, 4, 14, 6,\
            3, 11, 1, 9,\
            15, 7, 13, 5\
    };\
    private static final Paint sAliceCardShadowBitmapPaint =\
            new Paint(Paint.FILTER_BITMAP_FLAG);\
    private static final Paint sAliceCardShadowUnionPaint =\
            createCardShadowUnionPaint();\
    private static final Paint sAliceCardShadowCompositePaint =\
            createCardShadowCompositePaint();\
    private static final Path sAliceCardShadowAllCardsPath = new Path();\
    private static final Path sAliceCardShadowLocalPath = new Path();\
    private static final Matrix sAliceCardShadowCardMatrix = new Matrix();\
    private static final Matrix sAliceCardShadowShaderMatrix = new Matrix();\
    private static final Matrix sAliceCardShadowPreviewToGlobal = new Matrix();\
    private static final Matrix sAliceCardShadowGlobalToPreview = new Matrix();\
    private static final Matrix sAliceCardShadowCardToPreview = new Matrix();\
    private static final RectF sAliceCardShadowScratchRect = new RectF();\
    private static final RectF sAliceCardShadowBitmapBounds = new RectF();\
    private static final RectF sAliceCardShadowShaderBounds = new RectF();\
    private static final RectF sAliceCardShadowLayerBounds = new RectF();\
    private static final Rect sAliceCardShadowScratchClip = new Rect();\
    private static BitmapShader @Nullable [] sAliceCardShadowBitmapShaders;\
    private static Shader @Nullable [] sAliceCardShadowComposeShaders;\
    private static @Nullable Class<?> sAliceCardShadowLayoutClass;\
    private static @Nullable View sAliceCardShadowFirstVisibleView;\
    private static int sAliceCardShadowBaseVisibleCount;\
    private static @Nullable Bitmap sAliceCardShadowBitmap;\
    private static @Nullable Bitmap sAliceCardShadowCoverageBitmap;\
    private static @Nullable Bitmap sAliceCardShadowShaderCoverageBitmap;\
    private static int sAliceCardShadowRootWidth;\
    private static int sAliceCardShadowRootHeight;\
    private static int sAliceCardShadowCardLeft;\
    private static int sAliceCardShadowCardTop;\
    private static int sAliceCardShadowCardRight;\
    private static int sAliceCardShadowCardBottom;\
    private static int sAliceCardShadowMarginPx;\
    private static float sAliceCardShadowDensity;\
    private static float sAliceCardShadowCornerRadiusPx;\
    private static boolean sAliceCardShadowNightMode;\
    private static boolean sAliceCardShadowCacheValidated;\
\
    static {\
        HubAnimationConstants.setAliceCardShadowPreviewDrawer(\
                AliceTabStackHelper::drawPreviewCardShadows);\
    }\
\
    private static Paint createCardShadowUnionPaint() {\
        final Paint paint =\
                new Paint(Paint.FILTER_BITMAP_FLAG);\
        paint.setColorFilter(\
                new ColorMatrixColorFilter(\
                        new ColorMatrix(\
                                new float[] {\
                                    0f, 0f, 0f, 1f, 0f,\
                                    0f, 0f, 0f, 1f, 0f,\
                                    0f, 0f, 0f, 1f, 0f,\
                                    0f, 0f, 0f, 0f, 255f\
                                })));\
        paint.setXfermode(\
                new PorterDuffXfermode(PorterDuff.Mode.LIGHTEN));\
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

# 进入 Hub 时，右侧卡片连同阴影一起从屏幕外移入，避免阴影首帧突然出现。
sed -i '/^                child\.setTranslationX(exitTranslation \* reverseProgress);$/c\
                // Alice patch start 0102\
                final float aliceShadowClearance =\
                        position > mEnterFocusPosition\
                                ? ALICE_CARD_SHADOW_BITMAP_MARGIN_DP\
                                        * mDensity\
                                        * targetScale\
                                : 0f;\
                child.setTranslationX(\
                        (exitTranslation + aliceShadowClearance) * reverseProgress);\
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
        prepareCardShadowLayerNow(recyclerView);\
        recyclerView.post(() -> prepareCardShadowLayerNow(recyclerView));\
    }\
\
    private static void prepareCardShadowLayerNow(RecyclerView recyclerView) {\
        @Nullable View current = recyclerView;\
        while (current != null) {\
            if (current instanceof ViewGroup group) {\
                final boolean hubContainer =\
                        current instanceof HubContainerView;\
                final boolean backgroundHost =\
                        "alice_hub_background_host".equals(current.getTag());\
                android.util.Log.i(\
                        "AliceShadow",\
                        "ancestorBefore="\
                                + current\
                                + " background="\
                                + group.getBackground()\
                                + " bounds="\
                                + group.getLeft()\
                                + ","\
                                + group.getTop()\
                                + "-"\
                                + group.getRight()\
                                + ","\
                                + group.getBottom()\
                                + " clickable="\
                                + group.isClickable()\
                                + " focusable="\
                                + group.isFocusable()\
                                + " clipChildren="\
                                + group.getClipChildren()\
                                + " backgroundHost="\
                                + backgroundHost\
                                + " z="\
                                + group.getZ());\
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
                android.util.Log.i(\
                        "AliceShadow",\
                        "ancestorFinal="\
                                + current\
                                + " background="\
                                + group.getBackground()\
                                + " bounds="\
                                + group.getLeft()\
                                + ","\
                                + group.getTop()\
                                + "-"\
                                + group.getRight()\
                                + ","\
                                + group.getBottom()\
                                + " clickable="\
                                + group.isClickable()\
                                + " focusable="\
                                + group.isFocusable()\
                                + " clipChildren="\
                                + group.getClipChildren()\
                                + " z="\
                                + group.getZ());\
            }\
            if (current instanceof HubContainerView) break;\
            final ViewParent parent = current.getParent();\
            current = parent instanceof View view ? view : null;\
        }\
    }\
\
    private static Bitmap ditherCardShadowBitmap(Bitmap bitmap, int maxAlpha) {\
        final int width = bitmap.getWidth();\
        final int height = bitmap.getHeight();\
        final int[] pixels = new int[width * height];\
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height);\
        final Bitmap coverageBitmap =\
                Bitmap.createBitmap(\
                        width, height, Bitmap.Config.ARGB_8888);\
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
                pixels[rowOffset + x] =\
                        0xff000000\
                                | alpha\
                                | (alpha << 8)\
                                | (alpha << 16);\
            }\
        }\
        coverageBitmap.setPixels(\
                pixels, 0, width, 0, 0, width, height);\
        for (int i = 0; i < pixels.length; i++) {\
            pixels[i] = (pixels[i] & 0xff) << 24;\
        }\
        bitmap.setPixels(pixels, 0, width, 0, 0, width, height);\
        return coverageBitmap;\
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
        final Bitmap coverageBitmap = ditherCardShadowBitmap(bitmap, maxAlpha);\
        sAliceCardShadowCompositePaint.setShader(null);\
        sAliceCardShadowBitmap = bitmap;\
        sAliceCardShadowCoverageBitmap = coverageBitmap;\
        sAliceCardShadowShaderCoverageBitmap = null;\
        sAliceCardShadowBitmapShaders = null;\
        sAliceCardShadowComposeShaders = null;\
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
        return bitmap;\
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
    private static boolean ensureCardShadowComposeShaders(int count) {\
        if (count <= 0 || sAliceCardShadowCoverageBitmap == null) return false;\
        final Bitmap coverageBitmap = sAliceCardShadowCoverageBitmap;\
        final BitmapShader @Nullable [] cachedBitmapShaders =\
                sAliceCardShadowBitmapShaders;\
        final Shader @Nullable [] cachedComposeShaders =\
                sAliceCardShadowComposeShaders;\
        if (cachedBitmapShaders != null\
                && cachedComposeShaders != null\
                && sAliceCardShadowShaderCoverageBitmap == coverageBitmap\
                && cachedBitmapShaders.length >= count\
                && cachedComposeShaders.length >= count) {\
            return true;\
        }\
        final int capacity =\
                Math.max(ALICE_CARD_SHADOW_SHADER_CAPACITY, count);\
        final BitmapShader[] bitmapShaders = new BitmapShader[capacity];\
        final Shader[] composeShaders = new Shader[capacity];\
        for (int i = 0; i < capacity; i++) {\
            final BitmapShader bitmapShader =\
                    new BitmapShader(\
                            coverageBitmap,\
                            Shader.TileMode.CLAMP,\
                            Shader.TileMode.CLAMP);\
            if (android.os.Build.VERSION.SDK_INT\
                    >= android.os.Build.VERSION_CODES.S) {\
                bitmapShader.setFilterMode(BitmapShader.FILTER_MODE_LINEAR);\
            }\
            bitmapShaders[i] = bitmapShader;\
            composeShaders[i] =\
                    i == 0\
                            ? bitmapShader\
                            : new ComposeShader(\
                                    composeShaders[i - 1],\
                                    bitmapShader,\
                                    PorterDuff.Mode.LIGHTEN);\
        }\
        sAliceCardShadowBitmapShaders = bitmapShaders;\
        sAliceCardShadowComposeShaders = composeShaders;\
        sAliceCardShadowShaderCoverageBitmap = coverageBitmap;\
        return true;\
    }\
\
    private static boolean setCardShadowShaderMatrix(\
            View cardRoot, BitmapShader shader) {\
        final @Nullable Bitmap coverageBitmap = sAliceCardShadowCoverageBitmap;\
        if (coverageBitmap == null) return false;\
        final float scaleX = cardRoot.getScaleX();\
        final float scaleY = cardRoot.getScaleY();\
        final float pivotX = cardRoot.getPivotX();\
        final float pivotY = cardRoot.getPivotY();\
        final int marginPx = sAliceCardShadowMarginPx;\
        final int localLeft = sAliceCardShadowCardLeft;\
        final int localTop = sAliceCardShadowCardTop;\
        final float screenLeft =\
                cardRoot.getLeft()\
                        + cardRoot.getTranslationX()\
                        + pivotX\
                        + (localLeft - pivotX) * scaleX;\
        final float screenTop =\
                cardRoot.getTop()\
                        + cardRoot.getTranslationY()\
                        + pivotY\
                        + (localTop - pivotY) * scaleY;\
        final float bitmapLeft =\
                screenLeft - (marginPx + localLeft) * scaleX;\
        final float bitmapTop =\
                screenTop - (marginPx + localTop) * scaleY;\
        final float drawScaleX =\
                scaleX * ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE;\
        final float drawScaleY =\
                scaleY * ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE;\
        sAliceCardShadowBitmapBounds.set(\
                0f,\
                0f,\
                coverageBitmap.getWidth(),\
                coverageBitmap.getHeight());\
        sAliceCardShadowShaderBounds.set(\
                bitmapLeft,\
                bitmapTop,\
                bitmapLeft + coverageBitmap.getWidth() * drawScaleX,\
                bitmapTop + coverageBitmap.getHeight() * drawScaleY);\
        sAliceCardShadowShaderMatrix.setRectToRect(\
                sAliceCardShadowBitmapBounds,\
                sAliceCardShadowShaderBounds,\
                Matrix.ScaleToFit.FILL);\
        shader.setLocalMatrix(sAliceCardShadowShaderMatrix);\
        return true;\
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
        sAliceCardShadowLocalPath.reset();\
        sAliceCardShadowLocalPath.addRoundRect(\
                sAliceCardShadowScratchRect,\
                cornerRadiusPx,\
                cornerRadiusPx,\
                Path.Direction.CW);\
        sAliceCardShadowLocalPath.transform(cardToHost);\
        out.addPath(sAliceCardShadowLocalPath);\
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
    private static void buildAllCardShadowOutlinePath(RecyclerView parent) {\
        sAliceCardShadowAllCardsPath.reset();\
        for (int i = 0; i < parent.getChildCount(); i++) {\
            final @Nullable View child = parent.getChildAt(i);\
            if (child == null\
                    || !shouldDrawCardShadow(child)\
                    || child.getWidth() <= 0\
                    || child.getHeight() <= 0) {\
                continue;\
            }\
            setCardToParentMatrix(child, sAliceCardShadowCardMatrix);\
            final float cornerRadiusPx =\
                    fillCardShadowOutlineRect(parent, child);\
            if (cornerRadiusPx < 0f) continue;\
            sAliceCardShadowLocalPath.reset();\
            sAliceCardShadowLocalPath.addRoundRect(\
                    sAliceCardShadowScratchRect,\
                    cornerRadiusPx,\
                    cornerRadiusPx,\
                    Path.Direction.CW);\
            sAliceCardShadowLocalPath.transform(sAliceCardShadowCardMatrix);\
            sAliceCardShadowLocalPath.computeBounds(\
                    sAliceCardShadowScratchRect, true);\
            if (!sAliceCardShadowScratchRect.intersect(\
                    sAliceCardShadowScratchClip.left,\
                    sAliceCardShadowScratchClip.top,\
                    sAliceCardShadowScratchClip.right,\
                    sAliceCardShadowScratchClip.bottom)) {\
                continue;\
            }\
            sAliceCardShadowAllCardsPath.addPath(sAliceCardShadowLocalPath);\
        }\
    }\
\
    private static boolean mapCardShadowBoundsToParent(\
            View child, int marginPx) {\
        setCardToParentMatrix(child, sAliceCardShadowCardMatrix);\
        sAliceCardShadowScratchRect.set(\
                -marginPx,\
                -marginPx,\
                child.getWidth() + marginPx,\
                child.getHeight() + marginPx);\
        sAliceCardShadowCardMatrix.mapRect(sAliceCardShadowScratchRect);\
        return sAliceCardShadowScratchRect.intersect(\
                sAliceCardShadowScratchClip.left,\
                sAliceCardShadowScratchClip.top,\
                sAliceCardShadowScratchClip.right,\
                sAliceCardShadowScratchClip.bottom);\
    }\
\
    private static boolean buildBaseCardShadowLayerBounds(\
            Canvas canvas,\
            RecyclerView parent) {\
        if (!canvas.getClipBounds(sAliceCardShadowScratchClip)\
                || sAliceCardShadowScratchClip.isEmpty()) {\
            return false;\
        }\
        final int marginPx =\
                Math.round(\
                        ALICE_CARD_SHADOW_BITMAP_MARGIN_DP\
                                * parent.getResources().getDisplayMetrics().density);\
        boolean hasBounds = false;\
        sAliceCardShadowBaseVisibleCount = 0;\
        sAliceCardShadowFirstVisibleView = null;\
        sAliceCardShadowLayerBounds.setEmpty();\
        for (int i = 0; i < parent.getChildCount(); i++) {\
            final @Nullable View child = parent.getChildAt(i);\
            if (child == null\
                    || !shouldDrawCardShadow(child)\
                    || child.getWidth() <= 0\
                    || child.getHeight() <= 0) {\
                continue;\
            }\
            if (!mapCardShadowBoundsToParent(child, marginPx)) continue;\
            sAliceCardShadowBaseVisibleCount++;\
            if (sAliceCardShadowFirstVisibleView == null) {\
                sAliceCardShadowFirstVisibleView = child;\
            }\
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
    private static void drawCardShadowBaseLayer(\
            Canvas canvas, RecyclerView parent, int marginPx) {\
        final int outsideSaveCount = canvas.save();\
        try {\
            if (!sAliceCardShadowAllCardsPath.isEmpty()) {\
                canvas.clipOutPath(sAliceCardShadowAllCardsPath);\
            }\
            final int saveCount =\
                    canvas.saveLayer(\
                            sAliceCardShadowLayerBounds,\
                            sAliceCardShadowCompositePaint);\
            try {\
                canvas.drawColor(0xff000000, PorterDuff.Mode.SRC);\
                for (int i = 0; i < parent.getChildCount(); i++) {\
                    final @Nullable View child = parent.getChildAt(i);\
                    if (child == null\
                            || !shouldDrawCardShadow(child)\
                            || child.getWidth() <= 0\
                            || child.getHeight() <= 0) {\
                        continue;\
                    }\
                    if (!mapCardShadowBoundsToParent(child, marginPx)) {\
                        continue;\
                    }\
                    final @Nullable Bitmap bitmap =\
                            getCardShadowBitmap(parent, child);\
                    if (bitmap == null) continue;\
                    final int cardSaveCount = canvas.save();\
                    canvas.concat(sAliceCardShadowCardMatrix);\
                    canvas.translate(-marginPx, -marginPx);\
                    canvas.scale(\
                            ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE,\
                            ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE);\
                    canvas.drawBitmap(\
                            bitmap,\
                            0f,\
                            0f,\
                            sAliceCardShadowUnionPaint);\
                    canvas.restoreToCount(cardSaveCount);\
                }\
            } finally {\
                canvas.restoreToCount(saveCount);\
            }\
        } finally {\
            canvas.restoreToCount(outsideSaveCount);\
        }\
    }\
\
    public static void drawCardShadowBase(\
            Canvas canvas, RecyclerView parent) {\
        if (!isStackLayout(parent) || parent.getChildCount() == 0) return;\
        sAliceCardShadowCacheValidated = false;\
        if (!buildBaseCardShadowLayerBounds(canvas, parent)) return;\
        final int marginPx =\
                Math.round(\
                        ALICE_CARD_SHADOW_BITMAP_MARGIN_DP\
                                * parent.getResources().getDisplayMetrics().density);\
        final @Nullable View firstVisibleView = sAliceCardShadowFirstVisibleView;\
        sAliceCardShadowFirstVisibleView = null;\
        if (firstVisibleView == null) return;\
        final @Nullable Bitmap firstBitmap =\
                getCardShadowBitmap(parent, firstVisibleView);\
        if (firstBitmap == null) return;\
        if (sAliceCardShadowBaseVisibleCount == 1) {\
            setCardToParentMatrix(\
                    firstVisibleView, sAliceCardShadowCardMatrix);\
            final int saveCount = canvas.save();\
            canvas.concat(sAliceCardShadowCardMatrix);\
            canvas.translate(-marginPx, -marginPx);\
            canvas.scale(\
                    ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE,\
                    ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE);\
            canvas.drawBitmap(\
                    firstBitmap,\
                    0f,\
                    0f,\
                    sAliceCardShadowBitmapPaint);\
            canvas.restoreToCount(saveCount);\
            return;\
        }\
        buildAllCardShadowOutlinePath(parent);\
        if (android.os.Build.VERSION.SDK_INT\
                < android.os.Build.VERSION_CODES.TIRAMISU\
                || !ensureCardShadowComposeShaders(\
                sAliceCardShadowBaseVisibleCount)) {\
            drawCardShadowBaseLayer(canvas, parent, marginPx);\
            return;\
        }\
        final BitmapShader @Nullable [] bitmapShaders =\
                sAliceCardShadowBitmapShaders;\
        final Shader @Nullable [] composeShaders =\
                sAliceCardShadowComposeShaders;\
        if (bitmapShaders == null || composeShaders == null) {\
            drawCardShadowBaseLayer(canvas, parent, marginPx);\
            return;\
        }\
        int shaderIndex = 0;\
        for (int i = 0; i < parent.getChildCount(); i++) {\
            final @Nullable View child = parent.getChildAt(i);\
            if (child == null\
                    || !shouldDrawCardShadow(child)\
                    || child.getWidth() <= 0\
                    || child.getHeight() <= 0) {\
                continue;\
            }\
            if (!mapCardShadowBoundsToParent(child, marginPx)) continue;\
            if (shaderIndex >= bitmapShaders.length) break;\
            if (!setCardShadowShaderMatrix(\
                    child, bitmapShaders[shaderIndex])) {\
                drawCardShadowBaseLayer(canvas, parent, marginPx);\
                return;\
            }\
            shaderIndex++;\
        }\
        if (shaderIndex == 0) {\
            drawCardShadowBaseLayer(canvas, parent, marginPx);\
            return;\
        }\
        final Shader composedShader = composeShaders[shaderIndex - 1];\
        final int outsideSaveCount = canvas.save();\
        try {\
            if (!sAliceCardShadowAllCardsPath.isEmpty()) {\
                canvas.clipOutPath(sAliceCardShadowAllCardsPath);\
            }\
            sAliceCardShadowCompositePaint.setShader(composedShader);\
            try {\
                canvas.drawRect(\
                        sAliceCardShadowLayerBounds,\
                        sAliceCardShadowCompositePaint);\
            } finally {\
                sAliceCardShadowCompositePaint.setShader(null);\
            }\
        } finally {\
            canvas.restoreToCount(outsideSaveCount);\
        }\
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
        final int marginPx = sAliceCardShadowMarginPx;\
        sAliceCardShadowScratchRect.set(\
                -marginPx,\
                -marginPx,\
                cardRoot.getWidth() + marginPx,\
                cardRoot.getHeight() + marginPx);\
        sAliceCardShadowCardToPreview.mapRect(sAliceCardShadowScratchRect);\
        if (!sAliceCardShadowScratchRect.intersect(\
                0f, 0f, preview.getWidth(), preview.getHeight())) {\
            return;\
        }\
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
    public static void drawCardShadow(\
            Canvas canvas,\
            RecyclerView parent,\
            View cardRoot,\
            Path leftCardPath,\
            Path currentCardPath) {\
        if (!shouldDrawCardShadow(cardRoot) || leftCardPath.isEmpty()) return;\
        final @Nullable Bitmap bitmap = getCardShadowBitmap(parent, cardRoot);\
        if (bitmap == null) return;\
        final float scaleX = cardRoot.getScaleX();\
        final float scaleY = cardRoot.getScaleY();\
        final float pivotX = cardRoot.getPivotX();\
        final float pivotY = cardRoot.getPivotY();\
        final int marginPx = sAliceCardShadowMarginPx;\
        final int localLeft = sAliceCardShadowCardLeft;\
        final int localTop = sAliceCardShadowCardTop;\
        final float screenLeft =\
                cardRoot.getLeft()\
                        + cardRoot.getTranslationX()\
                        + pivotX\
                        + (localLeft - pivotX) * scaleX;\
        final float screenTop =\
                cardRoot.getTop()\
                        + cardRoot.getTranslationY()\
                        + pivotY\
                        + (localTop - pivotY) * scaleY;\
        final float bitmapLeft = screenLeft - (marginPx + localLeft) * scaleX;\
        final float bitmapTop = screenTop - (marginPx + localTop) * scaleY;\
        final float drawScaleX =\
                scaleX * ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE;\
        final float drawScaleY =\
                scaleY * ALICE_CARD_SHADOW_BITMAP_DRAW_SCALE;\
        final float bitmapRight = bitmapLeft + bitmap.getWidth() * drawScaleX;\
        final float bitmapBottom = bitmapTop + bitmap.getHeight() * drawScaleY;\
        if (!canvas.getClipBounds(sAliceCardShadowScratchClip)\
                || bitmapRight <= sAliceCardShadowScratchClip.left\
                || bitmapLeft >= sAliceCardShadowScratchClip.right\
                || bitmapBottom <= sAliceCardShadowScratchClip.top\
                || bitmapTop >= sAliceCardShadowScratchClip.bottom) {\
            return;\
        }\
        leftCardPath.computeBounds(sAliceCardShadowScratchRect, true);\
        if (bitmapRight <= sAliceCardShadowScratchRect.left\
                || bitmapLeft >= sAliceCardShadowScratchRect.right\
                || bitmapBottom <= sAliceCardShadowScratchRect.top\
                || bitmapTop >= sAliceCardShadowScratchRect.bottom) {\
            return;\
        }\
        final int saveCount = canvas.save();\
        canvas.clipPath(leftCardPath);\
        if (!currentCardPath.isEmpty()) canvas.clipOutPath(currentCardPath);\
        canvas.translate(bitmapLeft, bitmapTop);\
        canvas.scale(drawScaleX, drawScaleY);\
        canvas.drawBitmap(\
                bitmap,\
                0f,\
                0f,\
                sAliceCardShadowBitmapPaint);\
        canvas.restoreToCount(saveCount);\
    }\
\
    public static void clearCardShadowCache() {\
        sAliceCardShadowCompositePaint.setShader(null);\
        sAliceCardShadowBitmap = null;\
        sAliceCardShadowCoverageBitmap = null;\
        sAliceCardShadowShaderCoverageBitmap = null;\
        sAliceCardShadowBitmapShaders = null;\
        sAliceCardShadowComposeShaders = null;\
        sAliceCardShadowLayoutClass = null;\
        sAliceCardShadowFirstVisibleView = null;\
        sAliceCardShadowBaseVisibleCount = 0;\
        sAliceCardShadowRootWidth = 0;\
        sAliceCardShadowRootHeight = 0;\
        sAliceCardShadowCardLeft = 0;\
        sAliceCardShadowCardTop = 0;\
        sAliceCardShadowCardRight = 0;\
        sAliceCardShadowCardBottom = 0;\
        sAliceCardShadowMarginPx = 0;\
        sAliceCardShadowDensity = 0f;\
        sAliceCardShadowCornerRadiusPx = 0f;\
        sAliceCardShadowNightMode = false;\
        sAliceCardShadowCacheValidated = false;\
    }\
    // Alice patch end 0102\
\
' "$path1"

# 退出横向布局时释放缓存位图。
sed -i '/^        int\[\] previousHorizontalPadding = sPreviousHorizontalPaddings\.remove(recyclerView);$/a\
        // Alice patch start 0102\
        if (getEffectiveStyle() != STYLE_HORIZONTAL) clearCardShadowCache();\
        // Alice patch end 0102
' "$path1"
