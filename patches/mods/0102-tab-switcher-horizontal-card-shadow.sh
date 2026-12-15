#!/bin/bash
# 标签管理页横向牌堆：为每张卡片添加柔和的圆角阴影。
# 依赖 0036-tab-switcher-horizontal.sh。
# 预览层按卡片圆角挖空，并在预览图上方只绘制一层圆角阴影。
# 卡片外阴影按最大透明度合并成一层，避免多张卡片的阴影互相叠加。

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
import android.graphics.BlendMode;\
import android.graphics.Canvas;\
import android.graphics.ColorMatrix;\
import android.graphics.ColorMatrixColorFilter;\
import android.graphics.Matrix;\
import android.graphics.Paint;\
import android.graphics.Path;\
import android.graphics.PorterDuff;\
import android.graphics.PorterDuffXfermode;\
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
    private final Path mAliceCardShadowUnionPath = new Path();\
    // Alice patch end 0102
' "$path2"

# hub 目标通过标准 JDK 回调转发阴影操作，避免跨模块嵌套类型依赖。
sed -i '/^import org\.chromium\.build\.annotations\.NullMarked;$/i\
// Alice patch start 0102\
import java.util.List;\
import java.util.function.BiConsumer;\
import java.util.function.Supplier;\
// Alice patch end 0102
' "$path5"

sed -i '/^public class HubAnimationConstants {$/a\
    // Alice patch start 0102\
    private static volatile @Nullable Supplier<?> sAliceCardShadowPreviewSource;\
    private static volatile @Nullable BiConsumer<\
                    android.graphics.Canvas, android.view.View>\
            sAliceCardShadowPreviewDrawer;\
\
    public static void setAliceCardShadowPreviewDrawer(\
            BiConsumer<android.graphics.Canvas, android.view.View> drawer) {\
        sAliceCardShadowPreviewDrawer = drawer;\
    }\
\
    public static void setAliceCardShadowPreviewSource(\
            @Nullable Supplier<?> source) {\
        sAliceCardShadowPreviewSource = source;\
    }\
\
    public static @Nullable List<?> getAliceCardShadowPreviewCards() {\
        final @Nullable Supplier<?> source = sAliceCardShadowPreviewSource;\
        if (source == null) return null;\
        final Object cards = source.get();\
        return cards instanceof List<?> list ? list : null;\
    }\
\
    public static void drawAliceCardShadowPreview(\
            android.graphics.Canvas canvas,\
            android.view.View preview) {\
        final @Nullable BiConsumer<\
                        android.graphics.Canvas, android.view.View>\
                drawer = sAliceCardShadowPreviewDrawer;\
        if (drawer != null) drawer.accept(canvas, preview);\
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
    private static float getAliceCardCornerRadius(View card) {\
        final @Nullable Drawable background =\
                card.getBackground();\
        if (background instanceof GradientDrawable gradientDrawable) {\
            final float @Nullable [] radii = gradientDrawable.getCornerRadii();\
            if (radii != null && radii.length > 0 && radii[0] > 0f) {\
                return radii[0];\
            }\
            final float radius = gradientDrawable.getCornerRadius();\
            if (radius > 0f) return radius;\
        }\
        final android.graphics.Outline outline = new android.graphics.Outline();\
        card.getOutlineProvider().getOutline(card, outline);\
        if (outline.getRadius() > 0f) return outline.getRadius();\
        return 24f * card.getResources().getDisplayMetrics().density;\
    }\
    // Alice patch end 0102
' "$path6"

sed -i '/^        mAliceRightCardViewsSupplier = supplier;$/a\
        // Alice patch start 0102\
        HubAnimationConstants.setAliceCardShadowPreviewSource(supplier);\
        // Alice patch end 0102
' "$path6"

sed -i '/^            RectF cardBounds = new RectF(0f, 0f, card.getWidth(), card.getHeight());$/,/^            canvas\.clipOutRect(cardBounds);$/c\
            // Alice patch start 0102\
            cardToGlobal.postConcat(globalToPreview);\
            final Path aliceCardPath = new Path();\
            final float aliceCornerRadius = getAliceCardCornerRadius(card);\
            aliceCardPath.addRoundRect(\
                    new RectF(0f, 0f, card.getWidth(), card.getHeight()),\
                    aliceCornerRadius,\
                    aliceCornerRadius,\
                    Path.Direction.CW);\
            aliceCardPath.transform(cardToGlobal);\
            canvas.clipOutPath(aliceCardPath);\
            // Alice patch end 0102
' "$path6"

sed -i '/^        canvas\.restoreToCount(saveCount);$/a\
        // Alice patch start 0102\
        HubAnimationConstants.drawAliceCardShadowPreview(canvas, this);\
        // Alice patch end 0102
' "$path6"

sed -i '/^    protected void onLayout(boolean changed, int l, int t, int r, int b) {$/i\
    // Alice patch start 0102\
    public void dispatchDraw(Canvas canvas) {\
        AliceTabStackHelper.buildCardShadowClipPath(this, mAliceCardShadowUnionPath);\
        AliceTabStackHelper.drawCardShadowBase(canvas, this);\
        super.dispatchDraw(canvas);\
    }\
\
    @Override\
    public boolean drawChild(Canvas canvas, View child, long drawingTime) {\
        AliceTabStackHelper.drawCardShadow(\
                canvas, this, child, mAliceCardShadowUnionPath);\
        return super.drawChild(canvas, child, drawingTime);\
    }\
    // Alice patch end 0102\
\
    @Override\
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

sed -i '/^import java\.util\.ArrayList;$/a\
// Alice patch start 0102\
import java.util.List;\
// Alice patch end 0102
' "$path1"

# 只生成一套阴影位图；当前最上层画布负责把它画到每张卡片后方。
sed -i '/^    private static final WeakHashMap<View, Boolean> sStackCards = new WeakHashMap<>();$/a\
    // Alice patch start 0102\
    private static final float ALICE_CARD_SHADOW_RADIUS_DP = 54f;\
    private static final float ALICE_CARD_SHADOW_BITMAP_MARGIN_DP = 128f;\
    private static final int ALICE_CARD_SHADOW_ALPHA_PERCENT_LIGHT = 14;\
    private static final int ALICE_CARD_SHADOW_ALPHA_PERCENT_DARK = 26;\
    private static final int[] ALICE_CARD_SHADOW_DITHER = {\
            0, 8, 2, 10,\
            12, 4, 14, 6,\
            3, 11, 1, 9,\
            15, 7, 13, 5\
    };\
    private static final Paint sAliceCardShadowBitmapPaint =\
            new Paint(\
                    Paint.ANTI_ALIAS_FLAG\
                            | Paint.DITHER_FLAG\
                            | Paint.FILTER_BITMAP_FLAG);\
    private static final Paint sAliceCardShadowUnionPaint =\
            createCardShadowUnionPaint();\
    private static final Paint sAliceCardShadowCompositePaint =\
            createCardShadowCompositePaint();\
    private static final Path sAliceCardShadowLocalPath = new Path();\
    private static final Matrix sAliceCardShadowCardMatrix = new Matrix();\
    private static @Nullable Bitmap sAliceCardShadowBitmap;\
    private static int sAliceCardShadowBitmapWidth;\
    private static int sAliceCardShadowBitmapHeight;\
    private static int sAliceCardShadowCardLeft;\
    private static int sAliceCardShadowCardTop;\
    private static int sAliceCardShadowCardRight;\
    private static int sAliceCardShadowCardBottom;\
    private static int sAliceCardShadowRadiusPx;\
    private static int sAliceCardShadowMarginPx;\
    private static int sAliceCardShadowMaxAlpha;\
    private static float sAliceCardShadowCornerRadiusPx;\
\
    static {\
        HubAnimationConstants.setAliceCardShadowPreviewDrawer(\
                AliceTabStackHelper::drawCurrentPreviewCardShadows);\
    }\
\
    private static Paint createCardShadowUnionPaint() {\
        final Paint paint =\
                new Paint(\
                        Paint.ANTI_ALIAS_FLAG\
                                | Paint.DITHER_FLAG\
                                | Paint.FILTER_BITMAP_FLAG);\
        paint.setColorFilter(\
                new ColorMatrixColorFilter(\
                        new ColorMatrix(\
                                new float[] {\
                                    0f, 0f, 0f, 1f, 0f,\
                                    0f, 0f, 0f, 1f, 0f,\
                                    0f, 0f, 0f, 1f, 0f,\
                                    0f, 0f, 0f, 0f, 255f\
                                })));\
        paint.setBlendMode(BlendMode.LIGHTEN);\
        return paint;\
    }\
\
    private static Paint createCardShadowCompositePaint() {\
        final Paint paint = new Paint();\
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

# 预览层接管右侧卡片阴影时，RecyclerView 跳过同一张卡片，避免两层叠加。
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
    private static boolean isCardShadowDrawnByPreview(View cardRoot) {\
        final @Nullable List<?> previewCards =\
                HubAnimationConstants.getAliceCardShadowPreviewCards();\
        if (previewCards == null) return false;\
        for (Object previewCard : previewCards) {\
            if (previewCard instanceof View view\
                    && findCardRoot(view) == cardRoot) return true;\
        }\
        return false;\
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
    private static @Nullable Bitmap getCardShadowBitmap(\
            View resourceHost, View cardRoot) {\
        @Nullable View contentView = cardRoot.findViewById(R.id.content_view);\
        @Nullable View cardView = cardRoot.findViewById(R.id.card_view);\
        if (contentView == null || cardView == null) return null;\
        final int cardRootWidth = cardRoot.getWidth();\
        final int cardRootHeight = cardRoot.getHeight();\
        if (cardRootWidth == 0 || cardRootHeight == 0) return null;\
        final float density = resourceHost.getResources().getDisplayMetrics().density;\
        final int radiusPx = Math.round(ALICE_CARD_SHADOW_RADIUS_DP * density);\
        final int marginPx =\
                Math.round(ALICE_CARD_SHADOW_BITMAP_MARGIN_DP * density);\
        final int uiMode =\
                resourceHost.getResources().getConfiguration().uiMode\
                        & android.content.res.Configuration.UI_MODE_NIGHT_MASK;\
        final int alphaPercent =\
                uiMode == android.content.res.Configuration.UI_MODE_NIGHT_YES\
                        ? ALICE_CARD_SHADOW_ALPHA_PERCENT_DARK\
                        : ALICE_CARD_SHADOW_ALPHA_PERCENT_LIGHT;\
        final int maxAlpha = Math.round(255f * alphaPercent / 100f);\
        final float cornerRadiusPx =\
                resourceHost.getResources().getDimension(R.dimen.tab_grid_card_bg_radius);\
        final int localLeft = contentView.getLeft() + cardView.getLeft();\
        final int localTop = contentView.getTop() + cardView.getTop();\
        final int localRight = contentView.getLeft() + cardView.getRight();\
        final int localBottom = contentView.getTop() + cardView.getBottom();\
        final int bitmapWidth = cardRootWidth + 2 * marginPx;\
        final int bitmapHeight = cardRootHeight + 2 * marginPx;\
        if (sAliceCardShadowBitmap == null\
                || sAliceCardShadowBitmapWidth != bitmapWidth\
                || sAliceCardShadowBitmapHeight != bitmapHeight\
                || sAliceCardShadowCardLeft != localLeft\
                || sAliceCardShadowCardTop != localTop\
                || sAliceCardShadowCardRight != localRight\
                || sAliceCardShadowCardBottom != localBottom\
                || sAliceCardShadowRadiusPx != radiusPx\
                || sAliceCardShadowMarginPx != marginPx\
                || sAliceCardShadowMaxAlpha != maxAlpha\
                || sAliceCardShadowCornerRadiusPx != cornerRadiusPx) {\
            final Bitmap bitmap =\
                    Bitmap.createBitmap(\
                            bitmapWidth, bitmapHeight, Bitmap.Config.ARGB_8888);\
            final Canvas shadowCanvas = new Canvas(bitmap);\
            final Paint shadowPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
            shadowPaint.setStyle(Paint.Style.FILL);\
            shadowPaint.setColor(0xff000000);\
            shadowPaint.setDither(true);\
            shadowPaint.setShadowLayer(\
                    radiusPx,\
                    0f,\
                    0f,\
                    0xff000000);\
            final RectF shadowBounds =\
                    new RectF(\
                            marginPx + localLeft,\
                            marginPx + localTop,\
                            marginPx + localRight,\
                            marginPx + localBottom);\
            shadowCanvas.drawRoundRect(\
                    shadowBounds,\
                    cornerRadiusPx,\
                    cornerRadiusPx,\
                    shadowPaint);\
            final Paint clearPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
            clearPaint.setXfermode(\
                    new PorterDuffXfermode(PorterDuff.Mode.CLEAR));\
            shadowCanvas.drawRoundRect(\
                    shadowBounds,\
                    cornerRadiusPx,\
                    cornerRadiusPx,\
                    clearPaint);\
            ditherCardShadowBitmap(bitmap, maxAlpha);\
            sAliceCardShadowBitmap = bitmap;\
            sAliceCardShadowBitmapWidth = bitmapWidth;\
            sAliceCardShadowBitmapHeight = bitmapHeight;\
            sAliceCardShadowCardLeft = localLeft;\
            sAliceCardShadowCardTop = localTop;\
            sAliceCardShadowCardRight = localRight;\
            sAliceCardShadowCardBottom = localBottom;\
            sAliceCardShadowRadiusPx = radiusPx;\
            sAliceCardShadowMarginPx = marginPx;\
            sAliceCardShadowMaxAlpha = maxAlpha;\
            sAliceCardShadowCornerRadiusPx = cornerRadiusPx;\
        }\
        return sAliceCardShadowBitmap;\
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
    private static boolean appendCardShadowOutline(\
            Path out,\
            View resourceHost,\
            View cardRoot,\
            Matrix cardToHost) {\
        @Nullable View contentView = cardRoot.findViewById(R.id.content_view);\
        @Nullable View cardView = cardRoot.findViewById(R.id.card_view);\
        if (contentView == null\
                || cardView == null\
                || cardView.getWidth() <= 0\
                || cardView.getHeight() <= 0) {\
            return false;\
        }\
        final float cornerRadiusPx =\
                resourceHost.getResources().getDimension(R.dimen.tab_grid_card_bg_radius);\
        final RectF bounds =\
                new RectF(\
                        contentView.getLeft() + cardView.getLeft(),\
                        contentView.getTop() + cardView.getTop(),\
                        contentView.getLeft() + cardView.getRight(),\
                        contentView.getTop() + cardView.getBottom());\
        sAliceCardShadowLocalPath.reset();\
        sAliceCardShadowLocalPath.addRoundRect(\
                bounds,\
                cornerRadiusPx,\
                cornerRadiusPx,\
                Path.Direction.CW);\
        sAliceCardShadowLocalPath.transform(cardToHost);\
        out.addPath(sAliceCardShadowLocalPath);\
        return true;\
    }\
\
    public static void buildCardShadowClipPath(\
            RecyclerView parent, Path out) {\
        out.reset();\
        if (!isStackLayout(parent)) return;\
        for (int i = 0; i < parent.getChildCount(); i++) {\
            final @Nullable View child = parent.getChildAt(i);\
            if (child == null || !shouldDrawCardShadow(child)) continue;\
            setCardToParentMatrix(child, sAliceCardShadowCardMatrix);\
            appendCardShadowOutline(\
                    out, parent, child, sAliceCardShadowCardMatrix);\
        }\
    }\
\
    public static void drawCardShadowBase(\
            Canvas canvas, RecyclerView parent) {\
        if (!isStackLayout(parent) || parent.getChildCount() == 0) return;\
        // 先把所有卡片阴影按 alpha 最大值合成一层，再统一绘制到卡片下方。\
        final int saveCount =\
                canvas.saveLayer(null, sAliceCardShadowCompositePaint);\
        canvas.drawColor(0xff000000, PorterDuff.Mode.SRC);\
        for (int i = 0; i < parent.getChildCount(); i++) {\
            final @Nullable View child = parent.getChildAt(i);\
            if (child == null || !shouldDrawCardShadow(child)) continue;\
            final @Nullable Bitmap bitmap = getCardShadowBitmap(parent, child);\
            if (bitmap == null) continue;\
            setCardToParentMatrix(child, sAliceCardShadowCardMatrix);\
            final int cardSaveCount = canvas.save();\
            canvas.concat(sAliceCardShadowCardMatrix);\
            canvas.translate(\
                    -sAliceCardShadowMarginPx,\
                    -sAliceCardShadowMarginPx);\
            canvas.drawBitmap(\
                    bitmap,\
                    0f,\
                    0f,\
                    sAliceCardShadowUnionPaint);\
            canvas.restoreToCount(cardSaveCount);\
        }\
        canvas.restoreToCount(saveCount);\
    }\
\
    private static void drawCurrentPreviewCardShadows(\
            Canvas canvas, View preview) {\
        drawPreviewCardShadows(\
                canvas,\
                preview,\
                HubAnimationConstants.getAliceCardShadowPreviewCards());\
    }\
\
    private static void drawPreviewCardShadows(\
            Canvas canvas, View preview, @Nullable List<?> cardViews) {\
        if (cardViews == null || cardViews.isEmpty()) return;\
        // 预览动画中的右侧卡片同样只合成一层阴影，避免彼此叠加。\
        final Matrix previewToGlobal = new Matrix();\
        preview.transformMatrixToGlobal(previewToGlobal);\
        final Matrix globalToPreview = new Matrix();\
        if (!previewToGlobal.invert(globalToPreview)) return;\
        final int layerSaveCount =\
                canvas.saveLayer(null, sAliceCardShadowCompositePaint);\
        canvas.drawColor(0xff000000, PorterDuff.Mode.SRC);\
        final Matrix cardToPreview = new Matrix();\
        for (Object previewCard : cardViews) {\
            if (!(previewCard instanceof View cardView)) continue;\
            final @Nullable View cardRoot = findCardRoot(cardView);\
            if (cardRoot == null) continue;\
            final @Nullable Bitmap bitmap =\
                    getCardShadowBitmap(preview, cardRoot);\
            if (bitmap == null) continue;\
            cardToPreview.reset();\
            cardRoot.transformMatrixToGlobal(cardToPreview);\
            cardToPreview.postConcat(globalToPreview);\
            final int saveCount = canvas.save();\
            canvas.concat(cardToPreview);\
            canvas.translate(\
                    -sAliceCardShadowMarginPx,\
                    -sAliceCardShadowMarginPx);\
            canvas.drawBitmap(\
                    bitmap,\
                    0f,\
                    0f,\
                    sAliceCardShadowUnionPaint);\
            canvas.restoreToCount(saveCount);\
        }\
        canvas.restoreToCount(layerSaveCount);\
    }\
\
    public static void drawCardShadow(\
            Canvas canvas,\
            RecyclerView parent,\
            View cardRoot,\
            Path cardClipPath) {\
        if (!shouldDrawCardShadow(cardRoot)\
                || isCardShadowDrawnByPreview(cardRoot)) return;\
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
        final int saveCount = canvas.save();\
        // 逐卡阴影只允许覆盖其他卡片轮廓，卡片外统一使用合并后的底层阴影。\
        if (!cardClipPath.isEmpty()) canvas.clipPath(cardClipPath);\
        canvas.translate(bitmapLeft, bitmapTop);\
        canvas.scale(scaleX, scaleY);\
        canvas.drawBitmap(\
                bitmap,\
                0f,\
                0f,\
                sAliceCardShadowBitmapPaint);\
        canvas.restoreToCount(saveCount);\
    }\
\
    public static void clearCardShadowCache() {\
        sAliceCardShadowBitmap = null;\
    }\
    // Alice patch end 0102\
\
' "$path1"

# 退出横向布局时释放缓存位图。
sed -i '/^        int\[\] previousHorizontalPadding = sPreviousHorizontalPaddings\.remove(recyclerView);$/a\
        // Alice patch start 0102\
        clearCardShadowCache();\
        // Alice patch end 0102
' "$path1"
