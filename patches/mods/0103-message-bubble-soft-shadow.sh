#!/bin/bash
# 翻译、下载等消息气泡：0 偏移柔和阴影，收窄压扁并居中，按卡片边缘和阴影半径实现滑入/滑出。
# 阴影半径、透明度与位图缩放参考 0102 的卡片阴影。

set -e

path1="components/messages/android/internal/java/res/values/dimens.xml"
path2="components/messages/android/internal/java/src/org/chromium/components/messages/MessageBannerView.java"
path3="components/messages/android/internal/java/src/org/chromium/components/messages/MessageBannerViewBinder.java"
path4="components/messages/android/internal/java/src/org/chromium/components/messages/MessageBannerMediator.java"
path5="components/messages/android/internal/java/src/org/chromium/components/messages/MessageBannerCoordinator.java"

# 检测是否已应用
if grep -q 'Alice patch start 0103' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 1) 增大圆角，降低最大宽度和高度，上移气泡，并增加左右留白。
sed -i 's|^    <dimen name="message_banner_radius">12dp</dimen>$|    <!-- Alice patch start 0103 -->\
    <dimen name="message_banner_radius">18dp</dimen>\
    <!-- Alice patch end 0103 -->|' "$path1"

sed -i 's|^    <dimen name="message_banner_main_content_height">72dp</dimen>$|    <!-- Alice patch start 0103 -->\
    <dimen name="message_banner_main_content_height">72dp</dimen>\
    <!-- Alice patch end 0103 -->|' "$path1"

sed -i 's|^    <dimen name="message_banner_vertical_padding">12dp</dimen>$|    <!-- Alice patch start 0103 -->\
    <dimen name="message_banner_vertical_padding">10dp</dimen>\
    <!-- Alice patch end 0103 -->|' "$path1"

sed -i 's|^    <dimen name="message_max_width">380dp</dimen>$|    <!-- Alice patch start 0103 -->\
    <dimen name="message_max_width">354dp</dimen>\
    <!-- Alice patch end 0103 -->|' "$path1"

sed -i 's|^    <dimen name="message_shadow_lateral_margin">12dp</dimen>$|    <!-- Alice patch start 0103 -->\
    <dimen name="message_shadow_lateral_margin">20dp</dimen>\
    <!-- Alice patch end 0103 -->|' "$path1"

sed -i 's|^    <dimen name="message_shadow_bottom_margin">16dp</dimen>$|    <!-- Alice patch start 0103 -->\
    <dimen name="message_shadow_bottom_margin">24dp</dimen>\
    <!-- Alice patch end 0103 -->|' "$path1"

# 2) MessageBannerView 补充阴影位图绘制所需类型。
sed -i '/^import android\.graphics\.Outline;$/i\
// Alice patch start 0103\
import android.content.res.Resources;\
import android.graphics.Bitmap;\
import android.graphics.Canvas;\
// Alice patch end 0103
' "$path2"

sed -i '/^import android\.graphics\.Rect;$/i\
// Alice patch start 0103\
import android.graphics.Paint;\
import android.graphics.PorterDuff;\
import android.graphics.PorterDuffXfermode;\
// Alice patch end 0103
' "$path2"

sed -i '/^import android\.graphics\.Rect;$/a\
// Alice patch start 0103\
import android.graphics.RectF;\
// Alice patch end 0103
' "$path2"

sed -i '/^import android\.view\.ViewGroup;$/a\
// Alice patch start 0103\
import android.view.ViewOutlineProvider;\
// Alice patch end 0103
' "$path2"

# 3) 缓存一套气泡阴影位图；远处透明像素通过 4x4 抖动减少色带。
sed -i '/^    private @Nullable Supplier<Boolean> mIsWithinTapProtectionPeriodSupplier;$/a\
    // Alice patch start 0103\
    private static final float ALICE_MESSAGE_SHADOW_RADIUS_DP = 34f;\
    private static final float ALICE_MESSAGE_SHADOW_BITMAP_SCALE = 0.25f;\
    private static final int ALICE_MESSAGE_SHADOW_ALPHA_PERCENT_LIGHT = 12;\
    private static final int ALICE_MESSAGE_SHADOW_ALPHA_PERCENT_DARK = 24;\
    private static final int[] ALICE_MESSAGE_SHADOW_DITHER = {\
            0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5\
    };\
    private final Paint mAliceMessageShadowBitmapPaint =\
            new Paint(Paint.FILTER_BITMAP_FLAG | Paint.DITHER_FLAG);\
    private final RectF mAliceMessageShadowDrawBounds = new RectF();\
    private @Nullable Bitmap mAliceMessageShadowBitmap;\
    private int mAliceMessageShadowBubbleWidth;\
    private int mAliceMessageShadowBubbleHeight;\
    private int mAliceMessageShadowMarginPx;\
    private float mAliceMessageShadowDensity;\
    private float mAliceMessageShadowCornerRadius;\
    private float mAliceMessageShadowContentAlpha = 1f;\
    private float mAliceMessageVisualHeight = 1f;\
    private boolean mAliceMessageShadowNightMode;\
\
    static float getAliceMessageShadowRadiusPx(Resources resources) {\
        return Math.round(\
                resources.getDisplayMetrics().density\
                        * ALICE_MESSAGE_SHADOW_RADIUS_DP);\
    }\
    // Alice patch end 0103
' "$path2"

# 4) 保留 elevation 用于前后层级，但关闭平台偏移阴影；同时移除与居中冲突的起始约束。
sed -i '/^        int radius = getResources()\.getDimensionPixelOffset(R\.dimen\.message_close_button_size) \/ 2;$/i\
        // Alice patch start 0103\
        mMessageBanner.setOutlineProvider(\
                new ViewOutlineProvider() {\
                    @Override\
                    public void getOutline(View view, Outline outline) {\
                        outline.setRoundRect(\
                                0,\
                                0,\
                                view.getWidth(),\
                                view.getHeight(),\
                                getResources().getDimension(R.dimen.message_banner_radius));\
                        outline.setAlpha(0f);\
                    }\
                });\
        RelativeLayout.LayoutParams aliceBannerParams =\
                (RelativeLayout.LayoutParams) mMessageBanner.getLayoutParams();\
        aliceBannerParams.removeRule(RelativeLayout.ALIGN_PARENT_START);\
        aliceBannerParams.addRule(RelativeLayout.CENTER_HORIZONTAL, RelativeLayout.TRUE);\
        mMessageBanner.setLayoutParams(aliceBannerParams);\
        // Alice patch end 0103
' "$path2"

# 4b) 气泡根视图和卡片一起参与层级排序，避免双气泡切换时自定义阴影被另一气泡覆盖。
sed -i '/^    public void setElevation(float elevation) {$/,/^    }$/c\
    // Alice patch start 0103\
    public void setElevation(float elevation) {\
        super.setElevation(elevation);\
        mMessageBanner.setElevation(elevation);\
    }\
    // Alice patch end 0103
' "$path2"

# 5) 在子视图之前绘制阴影，并允许其越过气泡自身边界自然衰减。
sed -i '/^    public View getMainContentForTesting() {$/i\
    // Alice patch start 0103\
    private int getAliceSlideContainerWidth() {\
        if (getParent() instanceof View aliceParent && aliceParent.getWidth() > 0) {\
            return aliceParent.getWidth();\
        }\
        return getResources().getDisplayMetrics().widthPixels;\
    }\
\
    private void ensureAliceSlideMeasured() {\
        if (mMessageBanner.getWidth() > 0 || mMessageBanner.getMeasuredWidth() > 0) {\
            return;\
        }\
        if (getWidth() <= 0) {\
            final int aliceWidth =\
                    View.MeasureSpec.makeMeasureSpec(\
                            getAliceSlideContainerWidth(), View.MeasureSpec.AT_MOST);\
            final int aliceHeight =\
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED);\
            measure(aliceWidth, aliceHeight);\
        }\
    }\
\
    private int getAliceSlideCardWidth() {\
        ensureAliceSlideMeasured();\
        if (mMessageBanner.getWidth() > 0) return mMessageBanner.getWidth();\
        if (mMessageBanner.getMeasuredWidth() > 0) {\
            return mMessageBanner.getMeasuredWidth();\
        }\
        return getResources().getDimensionPixelSize(R.dimen.message_max_width);\
    }\
\
    private int getAliceSlideCardHeight() {\
        ensureAliceSlideMeasured();\
        if (mMessageBanner.getHeight() > 0) return mMessageBanner.getHeight();\
        if (mMessageBanner.getMeasuredHeight() > 0) {\
            return mMessageBanner.getMeasuredHeight();\
        }\
        return getResources().getDimensionPixelSize(R.dimen.message_banner_main_content_height);\
    }\
\
    private float getAliceSlideCardLeft() {\
        final int aliceContainerWidth = getAliceSlideContainerWidth();\
        final int aliceCardWidth = getAliceSlideCardWidth();\
        if (getWidth() > 0 && mMessageBanner.getWidth() > 0) {\
            return getLeft() + mMessageBanner.getLeft();\
        }\
        return (aliceContainerWidth - aliceCardWidth) / 2f;\
    }\
\
    float getAliceEnterTranslationX() {\
        final int aliceCardWidth = getAliceSlideCardWidth();\
        final float aliceCardRight = getAliceSlideCardLeft() + aliceCardWidth;\
        return -(aliceCardRight + getAliceMessageShadowRadiusPx(getResources()));\
    }\
\
    float getAliceExitTranslationX() {\
        final int aliceContainerWidth = getAliceSlideContainerWidth();\
        final float aliceCardLeft = getAliceSlideCardLeft();\
        return aliceContainerWidth - aliceCardLeft\
                + getAliceMessageShadowRadiusPx(getResources());\
    }\
\
    @Override\
    public void onAttachedToWindow() {\
        super.onAttachedToWindow();\
        setClipToOutline(false);\
        if (getLayoutParams() instanceof FrameLayout.LayoutParams aliceLayoutParams) {\
            aliceLayoutParams.gravity =\
                    android.view.Gravity.BOTTOM | android.view.Gravity.CENTER_HORIZONTAL;\
            setLayoutParams(aliceLayoutParams);\
        }\
        if (getParent() instanceof ViewGroup aliceParent) {\
            aliceParent.setClipChildren(false);\
            aliceParent.setClipToPadding(false);\
            if (aliceParent.getParent() instanceof ViewGroup aliceGrandParent) {\
                aliceGrandParent.setClipChildren(false);\
                aliceGrandParent.setClipToPadding(false);\
            }\
        }\
        invalidate();\
    }\
\
    @Override\
    protected void dispatchDraw(Canvas canvas) {\
        drawAliceMessageShadow(canvas);\
        if (mAliceMessageVisualHeight < 1f) {\
            final int aliceSaveCount = canvas.save();\
            canvas.clipRect(\
                    0f,\
                    0f,\
                    getWidth(),\
                    Math.round(getHeight() * mAliceMessageVisualHeight));\
            super.dispatchDraw(canvas);\
            canvas.restoreToCount(aliceSaveCount);\
        } else {\
            super.dispatchDraw(canvas);\
        }\
    }\
\
    void setAliceMessageVisualHeight(float visualHeight) {\
        visualHeight = Math.max(0f, Math.min(1f, visualHeight));\
        if (mAliceMessageVisualHeight == visualHeight) return;\
        mAliceMessageVisualHeight = visualHeight;\
        invalidate();\
    }\
\
    void setAliceMessageShadowAlpha(float alpha) {\
        if (!Float.isFinite(alpha)) alpha = 1f;\
        alpha = Math.max(0f, Math.min(1f, alpha));\
        if (mAliceMessageShadowContentAlpha == alpha) return;\
        mAliceMessageShadowContentAlpha = alpha;\
        invalidate();\
    }\
\
    private void drawAliceMessageShadow(Canvas canvas) {\
        if (mMessageBanner.getVisibility() != VISIBLE\
                || mAliceMessageShadowContentAlpha <= 0f) {\
            return;\
        }\
        final int bannerWidth = mMessageBanner.getWidth();\
        final int bannerHeight = mMessageBanner.getHeight();\
        if (bannerWidth <= 0 || bannerHeight <= 0) return;\
        final Bitmap shadowBitmap =\
                getAliceMessageShadowBitmap(bannerWidth, bannerHeight);\
        final int marginPx = mAliceMessageShadowMarginPx;\
        final float translationX = mMessageBanner.getTranslationX();\
        final float translationY = mMessageBanner.getTranslationY();\
        final float aliceVisibleBannerHeight =\
                bannerHeight * mAliceMessageVisualHeight;\
        mAliceMessageShadowDrawBounds.set(\
                mMessageBanner.getLeft() + translationX - marginPx,\
                mMessageBanner.getTop() + translationY - marginPx,\
                mMessageBanner.getRight() + translationX + marginPx,\
                mMessageBanner.getTop() + translationY + aliceVisibleBannerHeight + marginPx);\
        mAliceMessageShadowBitmapPaint.setAlpha(\
                Math.round(255f * Math.min(1f, mAliceMessageShadowContentAlpha)));\
        canvas.drawBitmap(\
                shadowBitmap,\
                null,\
                mAliceMessageShadowDrawBounds,\
                mAliceMessageShadowBitmapPaint);\
    }\
\
    private Bitmap getAliceMessageShadowBitmap(int bannerWidth, int bannerHeight) {\
        final float density = getResources().getDisplayMetrics().density;\
        final float cornerRadius =\
                getResources().getDimension(R.dimen.message_banner_radius);\
        final boolean nightMode =\
                (getResources().getConfiguration().uiMode\
                                & Configuration.UI_MODE_NIGHT_MASK)\
                        == Configuration.UI_MODE_NIGHT_YES;\
        if (mAliceMessageShadowBitmap != null\
                && mAliceMessageShadowBubbleWidth == bannerWidth\
                && mAliceMessageShadowBubbleHeight == bannerHeight\
                && mAliceMessageShadowDensity == density\
                && mAliceMessageShadowCornerRadius == cornerRadius\
                && mAliceMessageShadowNightMode == nightMode) {\
            return mAliceMessageShadowBitmap;\
        }\
        final int radiusPx = Math.round(ALICE_MESSAGE_SHADOW_RADIUS_DP * density);\
        // 位图只保留到阴影半径，避免模糊核的不可见尾迹撑大滑入/滑出行程。\
        final int marginPx = radiusPx;\
        final int alphaPercent =\
                nightMode\
                        ? ALICE_MESSAGE_SHADOW_ALPHA_PERCENT_DARK\
                        : ALICE_MESSAGE_SHADOW_ALPHA_PERCENT_LIGHT;\
        final int maxAlpha = Math.round(255f * alphaPercent / 100f);\
        final int logicalWidth = bannerWidth + 2 * marginPx;\
        final int logicalHeight = bannerHeight + 2 * marginPx;\
        final int bitmapWidth =\
                Math.max(\
                        1,\
                        Math.round(\
                                logicalWidth * ALICE_MESSAGE_SHADOW_BITMAP_SCALE));\
        final int bitmapHeight =\
                Math.max(\
                        1,\
                        Math.round(\
                                logicalHeight * ALICE_MESSAGE_SHADOW_BITMAP_SCALE));\
        final Bitmap bitmap =\
                Bitmap.createBitmap(bitmapWidth, bitmapHeight, Bitmap.Config.ARGB_8888);\
        final Canvas shadowCanvas = new Canvas(bitmap);\
        final Paint shadowPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
        shadowPaint.setStyle(Paint.Style.FILL);\
        shadowPaint.setColor(0xff000000);\
        shadowPaint.setDither(true);\
        shadowPaint.setShadowLayer(\
                radiusPx * ALICE_MESSAGE_SHADOW_BITMAP_SCALE, 0f, 0f, 0xff000000);\
        final float cornerRadiusInBitmap =\
                cornerRadius * ALICE_MESSAGE_SHADOW_BITMAP_SCALE;\
        final RectF shadowBounds =\
                new RectF(\
                        marginPx * ALICE_MESSAGE_SHADOW_BITMAP_SCALE,\
                        marginPx * ALICE_MESSAGE_SHADOW_BITMAP_SCALE,\
                        (marginPx + bannerWidth) * ALICE_MESSAGE_SHADOW_BITMAP_SCALE,\
                        (marginPx + bannerHeight) * ALICE_MESSAGE_SHADOW_BITMAP_SCALE);\
        shadowCanvas.drawRoundRect(\
                shadowBounds,\
                cornerRadiusInBitmap,\
                cornerRadiusInBitmap,\
                shadowPaint);\
        final Paint clearPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
        clearPaint.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.CLEAR));\
        shadowCanvas.drawRoundRect(\
                shadowBounds,\
                cornerRadiusInBitmap,\
                cornerRadiusInBitmap,\
                clearPaint);\
        ditherAliceMessageShadowBitmap(bitmap, maxAlpha);\
        mAliceMessageShadowBitmap = bitmap;\
        mAliceMessageShadowBubbleWidth = bannerWidth;\
        mAliceMessageShadowBubbleHeight = bannerHeight;\
        mAliceMessageShadowMarginPx = marginPx;\
        mAliceMessageShadowDensity = density;\
        mAliceMessageShadowCornerRadius = cornerRadius;\
        mAliceMessageShadowNightMode = nightMode;\
        return bitmap;\
    }\
\
    private static void ditherAliceMessageShadowBitmap(Bitmap bitmap, int maxAlpha) {\
        final int width = bitmap.getWidth();\
        final int height = bitmap.getHeight();\
        final int[] pixels = new int[width * height];\
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height);\
        for (int y = 0; y < height; y++) {\
            final int rowOffset = y * width;\
            final int ditherRow = (y & 3) << 2;\
            for (int x = 0; x < width; x++) {\
                final int sourceAlpha = pixels[rowOffset + x] >>> 24;\
                final float scaledAlpha = sourceAlpha * maxAlpha / 255f;\
                final int dither =\
                        ALICE_MESSAGE_SHADOW_DITHER[ditherRow + (x & 3)];\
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
    // Alice patch end 0103\
\
' "$path2"

# 6) 竖直手势收起时只裁切气泡内容，允许阴影越过气泡边界。
sed -i '/^        } else if (propertyKey == VISUAL_HEIGHT) {$/,/^        } else if (propertyKey == TRANSLATION_X) {$/c\
        } else if (propertyKey == VISUAL_HEIGHT) {\
            // Alice patch start 0103\
            final float p = model.get(VISUAL_HEIGHT);\
            view.setAliceMessageShadowAlpha(model.get(CONTENT_ALPHA));\
            view.setAliceMessageVisualHeight(p);\
            // 内容裁切由 MessageBannerView 单独处理，阴影不能被根 View 的 outline 截断。\
            view.setClipToOutline(false);\
            view.setOutlineProvider(ViewOutlineProvider.BACKGROUND);\
            // Alice patch end 0103\
        } else if (propertyKey == TRANSLATION_X) {' "$path3"

# 7) 阴影透明度真正跟随气泡内容透明度，供滑入、滑出和后排气泡淡出使用。
sed -i '/^        } else if (propertyKey == VISUAL_HEIGHT) {$/i\
            // Alice patch start 0103\
            view.setAliceMessageShadowAlpha(model.get(CONTENT_ALPHA));\
            // Alice patch end 0103
' "$path3"

# 8) 消息气泡滑入/滑出使用 0036 进出标签管理页预览缩放的同一非线性曲线。
sed -i '/^import androidx\.annotation\.IntDef;$/a\
// Alice patch start 0103\
import androidx.core.view.animation.PathInterpolatorCompat;\
// Alice patch end 0103
' "$path4"

sed -i '/^    private static final TimeInterpolator EXIT_INTERPOLATOR = Interpolators\.DEFAULT_SPATIAL;$/a\
    // Alice patch start 0103\
    private static final TimeInterpolator ALICE_BUBBLE_SLIDE_INTERPOLATOR =\
            PathInterpolatorCompat.create(0.22f, 0.38f, 0.24f, 1.0f);\
    private static final int ALICE_BUBBLE_SLIDE_EXIT_DURATION_MS = 550;\
    // Alice patch end 0103
' "$path4"

# 9) 运行时由 MessageBannerView 按实际卡片左右边界和阴影半径计算滑入/滑出位置。
sed -i '/^    private final float mMaxHorizontalTranslationPx;$/a\
    // Alice patch start 0103\
    private final float mAliceFallbackExitTranslationPx;\
    private @Nullable MessageBannerView mAliceMessageView;\
    // Alice patch end 0103
' "$path4"

sed -i '/^        mMaxHorizontalTranslationPx = resources\.getDisplayMetrics()\.widthPixels;$/a\
        // Alice patch start 0103\
        final float aliceScreenWidth = resources.getDisplayMetrics().widthPixels;\
        final float aliceLateralMargin =\
                resources.getDimension(R.dimen.message_shadow_lateral_margin);\
        final float aliceBubbleWidth =\
                Math.min(\
                        resources.getDimension(R.dimen.message_max_width),\
                        Math.max(0f, aliceScreenWidth - 2f * aliceLateralMargin));\
        mAliceFallbackExitTranslationPx =\
                aliceScreenWidth / 2f\
                        + aliceBubbleWidth / 2f\
                        + MessageBannerView.getAliceMessageShadowRadiusPx(resources);\
        // Alice patch end 0103
' "$path4"

# 10) 首次出场从屏幕左侧屏外滑入；层叠气泡按底部基准用 TRANSLATION_Y 上下错开，不改 marginTop。
sed -i '/^    Animator show($/,/^    }$/c\
    // Alice patch start 0103\
    Animator show(\
            @Position int fromIndex,\
            @Position int toIndex,\
            int verticalOffset,\
            Runnable messageShown) {\
        final boolean aliceSlideIn =\
                fromIndex == Position.INVISIBLE && toIndex == Position.FRONT;\
        final float aliceTargetTranslationY =\
                toIndex == Position.BACK ? -(mPeekingMarginTop + verticalOffset) : 0.f;\
        if (mCurrentState == State.HIDDEN) {\
            mModel.set(TRANSLATION_X, 0.f);\
            mModel.set(TRANSLATION_Y, fromIndex == Position.FRONT ? 0 : -mTopOffsetSupplier.get());\
            mModel.set(MARGIN_TOP, mDefaultMarginTop);\
            mModel.set(CONTENT_ALPHA, 0.f);\
            mModel.set(VISUAL_HEIGHT, 1.f);\
        } else if (mCurrentState == State.IDLE && toIndex == Position.FRONT) {\
            // 后排气泡用 TRANSLATION_Y 保持底部基准，切到前景时不再改 marginTop。\
            assert fromIndex == Position.BACK;\
            mModel.set(MARGIN_TOP, mDefaultMarginTop);\
        }\
        mInFront = toIndex == Position.FRONT;\
        long protectionDuration = getTapProtectionDuration();\
        if (mInFront && protectionDuration > 0) {\
            // The banner takes ENTER_DURATION_MS to animate in and becomes sufficiently visible\
            // around the halfway point (~275ms). Add half the entrance animation duration so that\
            // tap protection lasts the full protection duration once the banner is visible.\
            mTapProtectionEndTimestamp =\
                    TimeUtils.elapsedRealtimeMillis() + ENTER_DURATION_MS / 2 + protectionDuration;\
            mModel.set(\
                    IS_WITHIN_TAP_PROTECTION_PERIOD_SUPPLIER,\
                    () -> TimeUtils.elapsedRealtimeMillis() < mTapProtectionEndTimestamp);\
        } else if (!mInFront) {\
            mTapProtectionEndTimestamp = 0;\
        }\
        mModel.set(\
                ENABLE_CLOSE_BUTTON,\
                MessageFeatureList.isCloseButtonEnabled() && toIndex == Position.FRONT);\
        cancelAnyAnimations();\
        if (aliceSlideIn) {\
            mModel.set(TRANSLATION_X, getAliceEnterTranslationX());\
            mModel.set(TRANSLATION_Y, 0.f);\
            mModel.set(MARGIN_TOP, mDefaultMarginTop);\
            mModel.set(CONTENT_ALPHA, 1.f);\
            mModel.set(VISUAL_HEIGHT, 1.f);\
            return startAliceSlideAnimation(0.f, /* isShow= */ true, messageShown);\
        }\
        return startAliceStackAnimation(aliceTargetTranslationY, messageShown);\
    }\
    // Alice patch end 0103
' "$path4"

# 11) 主气泡从屏幕中心滑向右侧屏外；仅移除后排气泡时原地淡出，避免从前景后方横穿。
sed -i '/^        float translateTo = toIndex == Position\.FRONT ? 0 : -mTopOffsetSupplier\.get();$/,/^        return startAnimation(true, false, translateTo, mDefaultMarginTop, messageHidden);$/c\
        // Alice patch start 0103\
        final boolean aliceSlideOut = toIndex == Position.INVISIBLE;\
        float translateTo = toIndex == Position.FRONT ? 0 : -mTopOffsetSupplier.get();\
        if (!animate) {\
            mModel.set(CONTENT_ALPHA, 0.f);\
            mModel.set(VISUAL_HEIGHT, 1.f);\
            mModel.set(TRANSLATION_X, 0.f);\
            mModel.set(TRANSLATION_Y, translateTo);\
            mCurrentState = State.HIDDEN;\
        }\
\
        if (mCurrentState == State.HIDDEN) {\
            messageHidden.run();\
            return null;\
        }\
        mModel.set(VISUAL_HEIGHT, 1.f);\
        if (aliceSlideOut) {\
            mModel.set(CONTENT_ALPHA, 1.f);\
            return startAliceSlideAnimation(\
                    getAliceExitTranslationX(),\
                    /* isShow= */ false,\
                    messageHidden);\
        }\
        return startAliceFadeOutAnimation(messageHidden);\
        // Alice patch end 0103
' "$path4"

# 12) 手势滑出回弹时也使用实际卡片边缘加阴影半径的屏外位置。
sed -i '/^            final boolean withinHideThreshold = Math\.abs(translationX) < mHorizontalHideThresholdPx;$/,/^                            : MathUtils\.flipSignIf(mMaxHorizontalTranslationPx, translationX < 0);$/c\
            // Alice patch start 0103\
            final boolean withinHideThreshold =\
                    Math.abs(translationX) < mHorizontalHideThresholdPx;\
            translateTo =\
                    withinHideThreshold\
                            ? 0\
                            : MathUtils.flipSignIf(\
                                    getAliceExitTranslationX(), translationX < 0);\
            // Alice patch end 0103
' "$path4"

sed -i '/^                translateTo = MathUtils\.flipSignIf(mMaxHorizontalTranslationPx, translationX < 0);$/c\
                // Alice patch start 0103\
                translateTo =\
                        MathUtils.flipSignIf(\
                                getAliceExitTranslationX(), translationX < 0);\
                // Alice patch end 0103
' "$path4"

# 13) 左右滑入/滑出只改横向位移；层叠气泡切前后景时通过 TRANSLATION_Y 上下移动。
sed -i '/^    private void cancelAnyAnimations() {$/i\
    // Alice patch start 0103\
    void setAliceMessageView(MessageBannerView view) {\
        mAliceMessageView = view;\
    }\
\
    private float getAliceEnterTranslationX() {\
        if (mAliceMessageView != null) {\
            return mAliceMessageView.getAliceEnterTranslationX();\
        }\
        return -mAliceFallbackExitTranslationPx;\
    }\
\
    private float getAliceExitTranslationX() {\
        if (mAliceMessageView != null) {\
            return mAliceMessageView.getAliceExitTranslationX();\
        }\
        return mAliceFallbackExitTranslationPx;\
    }\
\
    private Animator startAliceStackAnimation(\
            float targetTranslationY, Runnable onEndCallback) {\
        final Animator translationAnimation =\
                PropertyModelAnimatorFactory.ofFloat(\
                        mModel, TRANSLATION_Y, targetTranslationY);\
        translationAnimation.setInterpolator(TRANSLATION_ENTER_INTERPOLATOR);\
        translationAnimation.setDuration(ENTER_DURATION_MS);\
\
        final Animator alphaAnimation =\
                PropertyModelAnimatorFactory.ofFloat(mModel, CONTENT_ALPHA, 1.f);\
        alphaAnimation.setInterpolator(ALPHA_ENTER_INTERPOLATOR);\
        alphaAnimation.setDuration(ENTER_DURATION_MS);\
\
        final AnimatorSet animatorSet = new AnimatorSet();\
        animatorSet.playTogether(translationAnimation, alphaAnimation);\
        animatorSet.addListener(\
                new CancelAwareAnimatorListener() {\
                    @Override\
                    public void onStart(Animator animator) {\
                        mCurrentState = State.ANIMATING;\
                    }\
\
                    @Override\
                    public void onEnd(Animator animator) {\
                        mModel.set(MARGIN_TOP, mDefaultMarginTop);\
                        mModel.set(TRANSLATION_Y, targetTranslationY);\
                        mModel.set(CONTENT_ALPHA, 1.f);\
                        mCurrentState = State.IDLE;\
                        onEndCallback.run();\
                        mAnimation = null;\
                    }\
                });\
\
        mAnimation = animatorSet;\
        return animatorSet;\
    }\
\
    private Animator startAliceSlideAnimation(\
            float targetTranslationX, boolean isShow, Runnable onEndCallback) {\
        final long duration =\
                isShow ? ENTER_DURATION_MS : ALICE_BUBBLE_SLIDE_EXIT_DURATION_MS;\
        final Animator translationAnimation =\
                PropertyModelAnimatorFactory.ofFloat(\
                        mModel, TRANSLATION_X, targetTranslationX);\
        translationAnimation.setInterpolator(ALICE_BUBBLE_SLIDE_INTERPOLATOR);\
        translationAnimation.setDuration(duration);\
\
        final AnimatorSet animatorSet = new AnimatorSet();\
        animatorSet.play(translationAnimation);\
        animatorSet.addListener(\
                new CancelAwareAnimatorListener() {\
                    @Override\
                    public void onStart(Animator animator) {\
                        mCurrentState = State.ANIMATING;\
                    }\
\
                    @Override\
                    public void onEnd(Animator animator) {\
                        if (isShow) {\
                            mModel.set(MARGIN_TOP, mDefaultMarginTop);\
                            mModel.set(TRANSLATION_Y, 0.f);\
                            mModel.set(TRANSLATION_X, 0.f);\
                            mCurrentState = State.IDLE;\
                        } else {\
                            mModel.set(TRANSLATION_X, targetTranslationX);\
                            mModel.set(CONTENT_ALPHA, 0.f);\
                            mCurrentState = State.HIDDEN;\
                        }\
                        onEndCallback.run();\
                        mAnimation = null;\
                    }\
                });\
\
        mAnimation = animatorSet;\
        return animatorSet;\
    }\
\
    private Animator startAliceFadeOutAnimation(Runnable onEndCallback) {\
        final Animator alphaAnimation =\
                PropertyModelAnimatorFactory.ofFloat(mModel, CONTENT_ALPHA, 0.f);\
        alphaAnimation.setInterpolator(ALICE_BUBBLE_SLIDE_INTERPOLATOR);\
        alphaAnimation.setDuration(EXIT_DURATION_MS);\
\
        final AnimatorSet animatorSet = new AnimatorSet();\
        animatorSet.play(alphaAnimation);\
        animatorSet.addListener(\
                new CancelAwareAnimatorListener() {\
                    @Override\
                    public void onStart(Animator animator) {\
                        mCurrentState = State.ANIMATING;\
                    }\
\
                    @Override\
                    public void onEnd(Animator animator) {\
                        mCurrentState = State.HIDDEN;\
                        onEndCallback.run();\
                        mAnimation = null;\
                    }\
                });\
\
        mAnimation = animatorSet;\
        return animatorSet;\
    }\
    // Alice patch end 0103\
\
' "$path4"

# 14) 把实际气泡视图交给 Mediator，确保使用卡片真实左右边界而不是估算值。
sed -i '/^                        swipeAnimationHandler);$/a\
        // Alice patch start 0103\
        mMediator.setAliceMessageView(view);\
        // Alice patch end 0103
' "$path5"

# 15) 防止纵向手势在 topOffset 为 0 时算出 NaN，使阴影透明度失效。
sed -i '/^    private float calculateAlphaForTranslation(boolean vertical) {$/,/^    }$/c\
    // Alice patch start 0103\
    private float calculateAlphaForTranslation(boolean vertical) {\
        final float displacementRatio =\
                vertical\
                        ? Math.abs(mModel.get(TRANSLATION_Y))\
                                / Math.max(1f, mTopOffsetSupplier.get())\
                        : Math.abs(mModel.get(TRANSLATION_X))\
                                / Math.max(1f, mMaxHorizontalTranslationPx);\
        return Math.max(0f, Math.min(1f, 1f - displacementRatio));\
    }\
    // Alice patch end 0103
' "$path4"
