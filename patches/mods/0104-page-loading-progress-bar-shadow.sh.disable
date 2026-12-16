#!/bin/bash
# 网页加载条：在顶边绘制 0 偏移柔和阴影，并随加载条同步渐显、渐隐。
# 阴影半径、透明度、位图缩放和抖动参考 0102 的卡片阴影。

set -e

path1="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/ToolbarProgressBar.java"
path2="chrome/browser/ui/android/toolbar/java/res/layout/toolbar_progress_bar.xml"
path3="components/browser_ui/widget/android/java/src/org/chromium/components/browser_ui/widget/ClipDrawableProgressBar.java"
path4="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/load_progress/LoadProgressSimulator.java"
path5="chrome/browser/ui/android/toolbar/java/src/org/chromium/chrome/browser/toolbar/load_progress/LoadProgressMediator.java"

# 检测是否已应用
if grep -q 'Alice patch start 0104' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 放慢加载条及其阴影的入场渐显、出场渐隐。
sed -i '/^    private static final long ALPHA_ANIMATION_DURATION_MS = 140;$/c\
    // Alice patch start 0104\
    private static final long ALPHA_ANIMATION_DURATION_MS = 300;\
    // Alice patch end 0104
' "$path1"

# 完成时即使命中无渐隐分支，也统一走渐隐动画，避免进度条和阴影瞬间消失。
sed -i '/^                postDelayed(mHideProgressBarRunnableWithoutFade, HIDE_DELAY_MS_WITH_JUMP_TO_END);$/c\
                // Alice patch start 0104\
                removeCallbacks(mHideProgressBarRunnable);\
                postDelayed(mHideProgressBarRunnable, HIDE_DELAY_MS);\
                // Alice patch end 0104
' "$path1"

# 合成进度条路径下逐帧刷新原生层透明度，避免只有阴影渐隐而进度条本体直接消失。
sed -i '/^        if (ChromeFeatureList\.sAndroidApbJumpToCompletionWithFade\.getValue()) {$/c\
        // Alice patch start 0104\
        if (ChromeFeatureList.sAndroidApbJumpToCompletionWithFade.getValue()\
                || shouldAnimateCompositedLayer()) {\
        // Alice patch end 0104
' "$path3"

# 停止模拟进度时只取消待处理消息，不再提前把完成状态改成“无动画”。
sed -i '/^    \/\*\* Cancels simulating load progress\. \*\/$/i\
    // Alice patch start 0104\
    /** Stops pending simulator updates without changing completion state. */\
    void stop() {\
        mHandler.removeMessages(MSG_ID_UPDATE_PROGRESS);\
    }\
\
    // Alice patch end 0104\
' "$path4"

# 正常完成时使用 stop()，避免先触发 FINISHED_DONT_ANIMATE 把进度条立即隐藏。
sed -i '/^    private void finishLoadProgress(boolean animateCompletion) {$/,/^    }$/c\
    // Alice patch start 0104\
    private void finishLoadProgress(boolean animateCompletion) {\
        mLoadProgressSimulator.stop();\
        @CompletionState\
        int completionState =\
                animateCompletion\
                        ? CompletionState.FINISHED_DO_ANIMATE\
                        : CompletionState.FINISHED_DONT_ANIMATE;\
        mModel.set(LoadProgressProperties.COMPLETION_STATE, completionState);\
    }\
    // Alice patch end 0104
' "$path5"

# 在加载条上方放置独立阴影层，让阴影完整落在自身边界内，随加载条一起做 Alpha 动画。
sed -i '/^    android:layout_height="wrap_content">$/a\
    <!-- Alice patch start 0104 -->\
    <ImageView\
        android:id="@+id/toolbar_progress_bar_shadow"\
        android:layout_width="match_parent"\
        android:layout_height="128dp"\
        android:layout_gravity="top"\
        android:contentDescription="@null"\
        android:importantForAccessibility="no"\
        android:scaleType="fitXY"\
        android:translationY="-128dp"\
        android:visibility="invisible" />\
    <!-- Alice patch end 0104 -->
' "$path2"

# 阴影位图绘制所需的类型。
sed -i '/^import android\.content\.Context;$/a\
// Alice patch start 0104\
import android.content.res.Configuration;\
// Alice patch end 0104
' "$path1"

sed -i '/^import android\.graphics\.Color;$/i\
// Alice patch start 0104\
import android.graphics.Bitmap;\
import android.graphics.Canvas;\
// Alice patch end 0104
' "$path1"

sed -i '/^import android\.graphics\.Color;$/a\
// Alice patch start 0104\
import android.graphics.Paint;\
import android.graphics.PorterDuff;\
import android.graphics.PorterDuffXfermode;\
// Alice patch end 0104
' "$path1"

sed -i '/^import android\.graphics\.PorterDuffXfermode;$/a\
// Alice patch start 0104\
import android.graphics.drawable.BitmapDrawable;\
// Alice patch end 0104
' "$path1"

sed -i '/^import android\.view\.View;$/a\
// Alice patch start 0104\
import android.view.ViewGroup;\
import android.view.ViewParent;\
// Alice patch end 0104
' "$path1"

sed -i '/^import android\.widget\.ProgressBar;$/i\
// Alice patch start 0104\
import android.widget.ImageView;\
// Alice patch end 0104
' "$path1"

# 缓存一套按 1/4 分辨率生成的横向阴影，远处透明像素使用 4x4 抖动减少色带。
sed -i '/^    private @Nullable Animator mFadeAnimator;$/a\
    // Alice patch start 0104\
    private static final float ALICE_PROGRESS_BAR_SHADOW_RADIUS_DP = 4f;\
    private static final float ALICE_PROGRESS_BAR_SHADOW_MARGIN_DP = 128f;\
    private static final float ALICE_PROGRESS_BAR_SHADOW_BITMAP_SCALE = 0.25f;\
    private static final int ALICE_PROGRESS_BAR_SHADOW_ALPHA_PERCENT_LIGHT = 10;\
    private static final int ALICE_PROGRESS_BAR_SHADOW_ALPHA_PERCENT_DARK = 32;\
    private static final int[] ALICE_PROGRESS_BAR_SHADOW_DITHER = {\
            0, 8, 2, 10,\
            12, 4, 14, 6,\
            3, 11, 1, 9,\
            15, 7, 13, 5\
    };\
    private @Nullable ImageView mAliceProgressBarShadowView;\
    private @Nullable Bitmap mAliceProgressBarShadowBitmap;\
    private int mAliceProgressBarShadowWidth;\
    private int mAliceProgressBarShadowHeight;\
    private float mAliceProgressBarShadowDensity;\
    private float mAliceProgressBarShadowCornerRadius;\
    private boolean mAliceProgressBarShadowNightMode;\
    private int mAliceProgressBarShadowVisibility = View.VISIBLE;\
    // Alice patch end 0104
' "$path1"

# 加载条顶边上方绘制柔和阴影，并由加载条同步驱动阴影的显隐和渐显、渐隐。
sed -i '/^    \/\*\* Start showing progress bar animation\. \*\/$/i\
    // Alice patch start 0104\
    @Override\
    public void onAttachedToWindow() {\
        super.onAttachedToWindow();\
        if (getParent() instanceof ViewGroup parentGroup) {\
            @Nullable View shadowView =\
                    parentGroup.findViewById(R.id.toolbar_progress_bar_shadow);\
            if (shadowView instanceof ImageView shadowImageView) {\
                mAliceProgressBarShadowView = shadowImageView;\
                // 主题色背景由后绘制的控制容器承载，提升层级避免遮住顶部阴影。\
                parentGroup.setTranslationZ(1f);\
                shadowImageView.setAlpha(getAlpha());\
                shadowImageView.setVisibility(mAliceProgressBarShadowVisibility);\
            }\
        }\
        @Nullable ViewParent parent = getParent();\
        for (int i = 0; i < 2 && parent != null; i++) {\
            if (parent instanceof ViewGroup group) {\
                group.setClipChildren(false);\
                group.setClipToPadding(false);\
            }\
            parent = parent.getParent();\
        }\
        setClipToOutline(false);\
        updateAliceProgressBarShadow(getWidth(), getHeight());\
    }\
\
    private void updateAliceProgressBarShadow(int barWidth, int barHeight) {\
        if (mAliceProgressBarShadowView == null || barWidth <= 0 || barHeight <= 0) return;\
        final BitmapDrawable shadowDrawable =\
                new BitmapDrawable(\
                        getResources(),\
                        getAliceProgressBarShadowBitmap(barWidth, barHeight));\
        shadowDrawable.setFilterBitmap(true);\
        mAliceProgressBarShadowView.setImageDrawable(shadowDrawable);\
    }\
\
    private Bitmap getAliceProgressBarShadowBitmap(int barWidth, int barHeight) {\
        final float density = getResources().getDisplayMetrics().density;\
        final float cornerRadius = useGradientDrawable() ? barHeight / 2f : 0f;\
        final boolean nightMode =\
                (getResources().getConfiguration().uiMode\
                                & Configuration.UI_MODE_NIGHT_MASK)\
                        == Configuration.UI_MODE_NIGHT_YES;\
        if (mAliceProgressBarShadowBitmap != null\
                && mAliceProgressBarShadowWidth == barWidth\
                && mAliceProgressBarShadowHeight == barHeight\
                && mAliceProgressBarShadowDensity == density\
                && mAliceProgressBarShadowCornerRadius == cornerRadius\
                && mAliceProgressBarShadowNightMode == nightMode) {\
            return mAliceProgressBarShadowBitmap;\
        }\
        final int marginPx = Math.round(ALICE_PROGRESS_BAR_SHADOW_MARGIN_DP * density);\
        final int radiusPx = Math.round(ALICE_PROGRESS_BAR_SHADOW_RADIUS_DP * density);\
        final int maxAlpha =\
                Math.round(\
                        255f\
                                * (nightMode\
                                        ? ALICE_PROGRESS_BAR_SHADOW_ALPHA_PERCENT_DARK\
                                        : ALICE_PROGRESS_BAR_SHADOW_ALPHA_PERCENT_LIGHT)\
                                / 100f);\
        final int bitmapWidth =\
                Math.max(\
                        1,\
                        Math.round(\
                                barWidth * ALICE_PROGRESS_BAR_SHADOW_BITMAP_SCALE));\
        final int shadowHeight =\
                Math.max(\
                        1,\
                        Math.round(\
                                marginPx * ALICE_PROGRESS_BAR_SHADOW_BITMAP_SCALE));\
        final int workHeight = shadowHeight * 2;\
        final Bitmap workBitmap =\
                Bitmap.createBitmap(\
                        bitmapWidth, workHeight, Bitmap.Config.ARGB_8888);\
        final Canvas shadowCanvas = new Canvas(workBitmap);\
        final Paint shadowPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
        shadowPaint.setStyle(Paint.Style.FILL);\
        shadowPaint.setColor(Color.BLACK);\
        shadowPaint.setDither(true);\
        shadowPaint.setShadowLayer(\
                radiusPx * ALICE_PROGRESS_BAR_SHADOW_BITMAP_SCALE,\
                0f,\
                0f,\
                Color.BLACK);\
        final float cornerRadiusInBitmap =\
                cornerRadius * ALICE_PROGRESS_BAR_SHADOW_BITMAP_SCALE;\
        shadowCanvas.drawRoundRect(\
                0f,\
                shadowHeight,\
                bitmapWidth,\
                workHeight,\
                cornerRadiusInBitmap,\
                cornerRadiusInBitmap,\
                shadowPaint);\
        final Paint clearPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
        clearPaint.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.CLEAR));\
        shadowCanvas.drawRect(0f, shadowHeight, bitmapWidth, workHeight, clearPaint);\
        ditherAliceProgressBarShadowBitmap(workBitmap, maxAlpha);\
        final Bitmap shadowBitmap =\
                Bitmap.createBitmap(\
                        workBitmap, 0, 0, bitmapWidth, shadowHeight);\
        mAliceProgressBarShadowBitmap = shadowBitmap;\
        mAliceProgressBarShadowWidth = barWidth;\
        mAliceProgressBarShadowHeight = barHeight;\
        mAliceProgressBarShadowDensity = density;\
        mAliceProgressBarShadowCornerRadius = cornerRadius;\
        mAliceProgressBarShadowNightMode = nightMode;\
        return shadowBitmap;\
    }\
\
    private static void ditherAliceProgressBarShadowBitmap(\
            Bitmap bitmap, int maxAlpha) {\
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
                        ALICE_PROGRESS_BAR_SHADOW_DITHER[ditherRow + (x & 3)];\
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
    // Alice patch end 0104\
' "$path1"

# 尺寸变化时同步重建阴影位图。
sed -i '/^        super\.onSizeChanged(width, height, oldWidth, oldHeight);$/a\
        // Alice patch start 0104\
        updateAliceProgressBarShadow(width, height);\
        // Alice patch end 0104
' "$path1"

# 阴影透明度复用加载条现有的入场/出场 Alpha 动画。
sed -i '/^        super\.setAlpha(alpha);$/a\
        // Alice patch start 0104\
        if (mAliceProgressBarShadowView != null) {\
            mAliceProgressBarShadowView.setAlpha(alpha);\
        }\
        // Alice patch end 0104
' "$path1"

# 外部强制隐藏或显示加载条时，独立阴影层保持同步。
sed -i '/^        super\.setVisibility(visibility);$/a\
        // Alice patch start 0104\
        mAliceProgressBarShadowVisibility = visibility;\
        if (mAliceProgressBarShadowView != null) {\
            mAliceProgressBarShadowView.setVisibility(visibility);\
        }\
        // Alice patch end 0104
' "$path1"
