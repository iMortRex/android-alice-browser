#!/bin/bash
# Hub 预览动画：逐帧读取网格卡片位置，避免预览图与卡片错位。
# 动画期间只重算卡片位置；窗口模式、工具栏高度等不变量只在首帧获取一次。

set -e

path1="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandAnimationData.java"
path2="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabSwitcherPaneBase.java"
path3="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandHubLayoutAnimatorProvider.java"
path4="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandAnimator.java"

# 检测是否已应用
if grep -q 'Alice patch start 0068' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 动画数据保存实时卡片位置供应商。
sed -i '/^import android\.util\.Size;$/a\
// Alice patch start 0068\
import java.util.function.Supplier;\
// Alice patch end 0068' "$path1"
sed -i '/^    private final int mBottomMargin;$/a\
    // Alice patch start 0068\
    private @Nullable Supplier<@Nullable Rect> mLiveCardRectSupplier;\
    // Alice patch end 0068' "$path1"
sed -i '/^    \/\*\* Returns whether to use the fallback animation\. \*\/$/,/^    }$/c\
    public boolean shouldUseFallbackAnimation() {\
        return mUseFallbackAnimation;\
    }\
\
    // Alice patch start 0068\
    public void setLiveCardRectSupplier(@Nullable Supplier<@Nullable Rect> supplier) {\
        mLiveCardRectSupplier = supplier;\
    }\
\
    public @Nullable Supplier<@Nullable Rect> getLiveCardRectSupplier() {\
        return mLiveCardRectSupplier;\
    }\
    // Alice patch end 0068' "$path1"

# 动画数据发布时绑定实时卡片位置查询。
sed -i '/^                                    bottomMargin));$/a\
        // Alice patch start 0068\
        @Nullable ShrinkExpandAnimationData aliceAnimationData =\
                animationDataSupplier.get();\
        if (aliceAnimationData != null) {\
            final android.graphics.Matrix aliceLiveHubMatrix =\
                    new android.graphics.Matrix();\
            final float[] aliceLiveHubOrigin = {0f, 0f};\
            final int[] aliceLiveBottomMargin = {0};\
            final boolean[] aliceLiveGeometryReady = {false};\
            aliceAnimationData.setLiveCardRectSupplier(\
                    () -> {\
                        Rect aliceLiveRect = coordinator.getTabThumbnailRect(tabId);\
                        if (aliceLiveRect.isEmpty()) return null;\
                        aliceLiveHubMatrix.reset();\
                        hubContainerView.transformMatrixToGlobal(\
                                aliceLiveHubMatrix);\
                        aliceLiveHubOrigin[0] = 0f;\
                        aliceLiveHubOrigin[1] = 0f;\
                        aliceLiveHubMatrix.mapPoints(aliceLiveHubOrigin);\
                        if (!aliceLiveGeometryReady[0]) {\
                            @Nullable View aliceLiveHubToolbar =\
                                    hubContainerView.findViewById(R.id.hub_toolbar);\
                            int aliceLiveHubToolbarHeight =\
                                    aliceLiveHubToolbar == null\
                                            ? 0\
                                            : aliceLiveHubToolbar.getHeight();\
                            int aliceLiveToolbarOffset =\
                                    Math.max(\
                                            mBottomBarHeight,\
                                            aliceLiveHubToolbarHeight);\
                            int aliceBottomMargin = aliceLiveToolbarOffset;\
                            android.app.Activity aliceLiveActivity =\
                                    org.chromium.base.ContextUtils.activityFromContext(\
                                            hubContainerView.getContext());\
                            boolean aliceLiveMultiWindow =\
                                    org.chromium.ui.UiUtils\
                                            .isInMultiWindowOrNarrowWindow(\
                                                    aliceLiveActivity);\
                            if (mIsBottomBarEnabledOnGts\
                                    \&\& !aliceLiveMultiWindow) {\
                                EdgeToEdgeController aliceEdgeToEdge =\
                                        mEdgeToEdgeSupplier.get();\
                                if (aliceEdgeToEdge != null) {\
                                    aliceBottomMargin +=\
                                            aliceEdgeToEdge.getSystemBottomInsetPx();\
                                }\
                            }\
                            aliceLiveBottomMargin[0] = aliceBottomMargin;\
                            aliceLiveGeometryReady[0] = true;\
                        }\
                        aliceLiveRect.offset(\
                                -Math.round(aliceLiveHubOrigin[0]),\
                                -Math.round(aliceLiveHubOrigin[1]));\
                        aliceLiveRect.bottom =\
                                Math.min(\
                                        aliceLiveRect.bottom,\
                                        hubContainerView.getHeight()\
                                                - aliceLiveBottomMargin[0]);\
                        return aliceLiveRect;\
                    });\
        }\
        // Alice patch end 0068
' "$path2"

# 动画帧中按进度插值实时卡片位置。
sed -i '/^import java\.util\.function\.DoubleConsumer;$/a\
// Alice patch start 0068\
import java.util.function.Supplier;\
// Alice patch end 0068' "$path3"
sed -i '/^                        new RectEvaluator(),$/c\
                        // Alice patch start 0068\
                        new android.animation.TypeEvaluator<Rect>() {\
                            @Override\
                            public Rect evaluate(\
                                    float aliceFraction,\
                                    Rect aliceStart,\
                                    Rect aliceEnd) {\
                                @Nullable Rect aliceLiveCard = null;\
                                Supplier<@Nullable Rect> aliceLiveSupplier =\
                                        animationData.getLiveCardRectSupplier();\
                                if (aliceLiveSupplier != null) {\
                                    aliceLiveCard = aliceLiveSupplier.get();\
                                }\
                                Rect aliceFrom;\
                                Rect aliceTo;\
                                if (aliceLiveCard == null || aliceLiveCard.isEmpty()) {\
                                    aliceFrom = aliceStart;\
                                    aliceTo = aliceEnd;\
                                } else {\
                                    aliceFrom = isShrink ? aliceStart : aliceLiveCard;\
                                    aliceTo = isShrink ? aliceLiveCard : aliceEnd;\
                                }\
                                return new Rect(\
                                        Math.round(\
                                                aliceFrom.left\
                                                        + (aliceTo.left - aliceFrom.left)\
                                                                * aliceFraction),\
                                        Math.round(\
                                                aliceFrom.top\
                                                        + (aliceTo.top - aliceFrom.top)\
                                                                * aliceFraction),\
                                        Math.round(\
                                                aliceFrom.right\
                                                        + (aliceTo.right - aliceFrom.right)\
                                                                * aliceFraction),\
                                        Math.round(\
                                                aliceFrom.bottom\
                                                        + (aliceTo.bottom - aliceFrom.bottom)\
                                                                * aliceFraction));\
                            }\
                        },\
                        // Alice patch end 0068' "$path3"

# 首次显示和收缩结束时使用实时卡片位置。
sed -i '/^                        mShrinkExpandImageView\.setVisibility(View\.VISIBLE);$/a\
                        // Alice patch start 0068\
                        if (!isShrink) {\
                            Supplier<@Nullable Rect> aliceStartSupplier =\
                                    animationData.getLiveCardRectSupplier();\
                            if (aliceStartSupplier != null) {\
                                Rect aliceStartCard = aliceStartSupplier.get();\
                                if (aliceStartCard != null \&\& !aliceStartCard.isEmpty()) {\
                                    assumeNonNull(mShrinkExpandAnimator)\
                                            .setRect(aliceStartCard);\
                                }\
                            }\
                        }\
                        // Alice patch end 0068' "$path3"
sed -i '/^                        mShrinkExpandImageView\.resetKeepingBitmap(animationData\.getFinalRect());$/c\
                        // Alice patch start 0068\
                        Rect aliceEndRect = animationData.getFinalRect();\
                        if (isShrink) {\
                            Supplier<@Nullable Rect> aliceEndSupplier =\
                                    animationData.getLiveCardRectSupplier();\
                            if (aliceEndSupplier != null) {\
                                Rect aliceEndCard = aliceEndSupplier.get();\
                                if (aliceEndCard != null \&\& !aliceEndCard.isEmpty()) {\
                                    aliceEndRect = aliceEndCard;\
                                }\
                            }\
                        }\
                        mShrinkExpandImageView.resetKeepingBitmap(aliceEndRect);\
                        // Alice patch end 0068' "$path3"

# 横向预览沿用卡片 ThumbnailView 的缩放规则：等比填满视口后顶部居中对齐。
# 不要单独按宽度缩放，否则图片较扁时会露出卡片会裁掉的工具栏 hairline 区域。
# 进入标签管理页时保持预览顶边不动，只把纵向缩放向下延展 0 个屏幕像素。
sed -i '/^        final float scale = (float) currentRectWidth \/ bitmapWidth;$/c\
        // Alice patch start 0068\
        float imageScaleX = (float) currentRectWidth / bitmapWidth;\
        float imageScaleY = imageScaleX;\
        if (HubAnimationConstants.isAliceHorizontalStyle()) {\
            imageScaleX =\
                    Math.max(\
                            (float) currentRectWidth / bitmapWidth,\
                            (float) currentRectHeight / bitmap.getHeight());\
            imageScaleY = imageScaleX;\
        }\
        // Alice patch end 0068' "$path4"

sed -i '/^        final float xFactor = scale \/ scaleX;$/,/^        final float yFactor = scale \/ scaleY;$/c\
        // Alice patch start 0068\
        final float xFactor = imageScaleX / scaleX;\
        final float yFactor = imageScaleY / scaleY;\
        // Alice patch end 0068' "$path4"

# 只有进入标签管理页的收缩动画使用向下拉伸，返回标签页时保持原尺寸。
sed -i '/^    private @Nullable Size mThumbnailSize;$/a\
    // Alice patch start 0068\
    private boolean mAliceStretchBottom;\
\
    public void setAliceStretchBottom(boolean stretchBottom) {\
        mAliceStretchBottom = stretchBottom;\
    }\
    // Alice patch end 0068' "$path4"

sed -i '/^        mShrinkExpandAnimator\.setThumbnailSizeForOffset(animationData\.getThumbnailSize());$/i\
        // Alice patch start 0068\
        mShrinkExpandAnimator.setAliceStretchBottom(\
                isShrink \&\& HubAnimationConstants.isAliceHorizontalStyle());\
        // Alice patch end 0068\
' "$path3"

# 收缩进入标签管理页时保持顶边锚定，仅把预览视图的底边向下拉伸 3px。
sed -i '/^        final float scaleY = (float) currentRectHeight \/ initialRectHeight;$/a\
        // Alice patch start 0068\
        float alicePreviewScaleY = scaleY;\
        if (mAliceStretchBottom\
                \&\& currentRectHeight > 0) {\
            alicePreviewScaleY =\
                    scaleY * (currentRectHeight + 0f) / currentRectHeight;\
        }\
        // Alice patch end 0068' "$path4"

sed -i '/^        mView\.setScaleY(scaleY);$/c\
        // Alice patch start 0068\
        mView.setScaleY(alicePreviewScaleY);\
        // Alice patch end 0068' "$path4"

sed -i 's|^        mView\.setScaleType(ImageView\.ScaleType\.MATRIX);$|        // Alice patch start 0068\
        if (mView.getScaleType() != ImageView.ScaleType.MATRIX) {\
            mView.setScaleType(ImageView.ScaleType.MATRIX);\
        }\
        // Alice patch end 0068|' "$path4"

sed -i '/^        mView\.setTranslationY($/,/^                        - Math\.round(mInitialRect\.top + (1\.0 - scaleY) \* initialRectHeight \/ 2\.0));$/c\
        // Alice patch start 0068\
        mView.setTranslationY(\
                (float) rect.top\
                        - Math.round(\
                                mInitialRect.top\
                                        + (1.0 - alicePreviewScaleY)\
                                                * initialRectHeight\
                                                / 2.0));\
        // Alice patch end 0068' "$path4"
