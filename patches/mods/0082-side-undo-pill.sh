#!/bin/bash
# 标签页关闭撤销气泡：默认左下角，可切换为右下角；圆角柔光阴影，非线性沿侧滑入和滑出。
# 与 0002/0029/0034/0102 兼容：保留现有显示时长、层级和导航栏/底栏避让。

set -e

path1="chrome/browser/ui/messages/android/java/src/org/chromium/chrome/browser/ui/messages/snackbar/SnackbarView.java"
path2="chrome/android/java/res/xml/appearance_preferences.xml"
path3="chrome/android/java/src/org/chromium/chrome/browser/appearance/settings/AppearanceSettingsFragment.java"

# 检测是否已应用
if grep -q 'Alice patch start 0082' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

sed -i '/^import android\.animation\.ObjectAnimator;$/a\
// Alice patch start 0082\
import android.animation.TimeInterpolator;\
// Alice patch end 0082\
' "$path1"

sed -i '/^import android\.app\.Activity;$/a\
// Alice patch start 0082\
import android.content.res.Configuration;\
import android.graphics.Bitmap;\
import android.graphics.Canvas;\
import android.graphics.Outline;\
import android.graphics.Paint;\
import android.graphics.PorterDuff;\
import android.graphics.PorterDuffXfermode;\
import android.graphics.RectF;\
// Alice patch end 0082\
' "$path1"

sed -i '/^import android\.util\.Pair;$/a\
// Alice patch start 0082\
import android.util.TypedValue;\
// Alice patch end 0082\
' "$path1"

sed -i '/^import android\.view\.LayoutInflater;$/a\
// Alice patch start 0082\
import android.view.MotionEvent;\
// Alice patch end 0082\
' "$path1"

sed -i '/^import android\.view\.ViewGroup;$/a\
// Alice patch start 0082\
import android.view.ViewOutlineProvider;\
// Alice patch end 0082\
' "$path1"

sed -i '/^import androidx\.core\.view\.ViewCompat;$/a\
// Alice patch start 0082\
import androidx.core.view.animation.PathInterpolatorCompat;\
// Alice patch end 0082\
' "$path1"

sed -i '/^import org\.chromium\.build\.annotations\.Nullable;$/a\
// Alice patch start 0082\
import org.chromium.chrome.browser.preferences.ChromeSharedPreferences;\
// Alice patch end 0082\
' "$path1"

sed -i '/^    private static final int DEFAULT_LINES = 2;$/a\
    // Alice patch start 0082\
    private static final String ALICE_UNDO_PILL_ON_RIGHT_PREF = "alice_undo_pill_on_right";\
    private static final float ALICE_UNDO_PILL_CORNER_RADIUS_DP = 18f;\
    private static final float ALICE_MESSAGE_SHADOW_RADIUS_DP = 54f;\
    private static final float ALICE_MESSAGE_SHADOW_BITMAP_MARGIN_DP = 128f;\
    private static final float ALICE_MESSAGE_SHADOW_BITMAP_SCALE = 0.25f;\
    private static final int ALICE_MESSAGE_SHADOW_ALPHA_PERCENT_LIGHT = 14;\
    private static final int ALICE_MESSAGE_SHADOW_ALPHA_PERCENT_DARK = 26;\
    private static final int[] ALICE_MESSAGE_SHADOW_DITHER = {\
            0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5\
    };\
    private static final TimeInterpolator ALICE_UNDO_PILL_INTERPOLATOR =\
            PathInterpolatorCompat.create(0.22f, 0.38f, 0.24f, 1.0f);\
    private static final ViewOutlineProvider ALICE_NO_SHADOW_OUTLINE_PROVIDER =\
            new ViewOutlineProvider() {\
                @Override\
                public void getOutline(View view, Outline outline) {\
                    outline.setRoundRect(\
                            0,\
                            0,\
                            view.getWidth(),\
                            view.getHeight(),\
                            getAliceUndoCornerRadiusPx(view));\
                    outline.setAlpha(0f);\
                }\
            };\
    // Alice patch end 0082\
' "$path1"

sed -i '/^    private final int mSnackbarMargin;$/a\
    // Alice patch start 0082\
    private @Nullable Drawable mAliceOriginalActionButtonBackground;\
    private @Nullable Drawable mAliceUndoActionButtonBackground;\
    private final Paint mAliceMessageShadowBitmapPaint =\
            new Paint(Paint.FILTER_BITMAP_FLAG | Paint.DITHER_FLAG);\
    private final RectF mAliceMessageShadowDrawBounds = new RectF();\
    private @Nullable Bitmap mAliceMessageShadowBitmap;\
    private @Nullable AliceUndoShadowView mAliceUndoShadowView;\
    private int mAliceMessageShadowBubbleWidth;\
    private int mAliceMessageShadowBubbleHeight;\
    private int mAliceMessageShadowMarginPx;\
    private float mAliceMessageShadowDensity;\
    private float mAliceMessageShadowCornerRadius;\
    private int mAliceMessageShadowVisibleWidthPx;\
    private boolean mAliceMessageShadowNightMode;\
    // Alice patch end 0082\
' "$path1"

sed -i '/^        mActionButtonView\.setOnClickListener(manager);$/a\
        // Alice patch start 0082\
        mAliceOriginalActionButtonBackground = mActionButtonView.getBackground();\
        TypedValue aliceUndoRippleValue = new TypedValue();\
        if (mActionButtonView\
                        .getContext()\
                        .getTheme()\
                        .resolveAttribute(\
                                android.R.attr.selectableItemBackground,\
                                aliceUndoRippleValue,\
                                true)\
                \&\& aliceUndoRippleValue.resourceId != 0) {\
            mAliceUndoActionButtonBackground =\
                    mActionButtonView\
                            .getContext()\
                            .getDrawable(aliceUndoRippleValue.resourceId);\
        }\
        mActionButtonView.setOutlineProvider(\
                new ViewOutlineProvider() {\
                    @Override\
                    public void getOutline(View view, Outline outline) {\
                        outline.setRoundRect(\
                                0,\
                                0,\
                                view.getWidth(),\
                                view.getHeight(),\
                                getAliceUndoCornerRadiusPx(view));\
                    }\
                });\
        mActionButtonView.setClipToOutline(true);\
        mActionButtonView.setOnTouchListener(\
                (view, event) -> {\
                    if (isAliceActionOnlyUndoSnackbar()\
                            \&\& swipeGestureListener.onTouchEvent(event)) {\
                        return true;\
                    }\
                    return false;\
                });\
        // Alice patch end 0082\
' "$path1"

# 只对通过 UndoBarController 创建的撤销气泡启用单按钮形态。
# 标签组合并仍保留原有消息和按钮，避免扩大改动范围。
sed -i '/^    void adjustViewPosition() {$/i\
    // Alice patch start 0082\
    private boolean isAliceActionOnlyUndoSnackbar() {\
        int identifier = mSnackbar.getIdentifier();\
        return identifier == Snackbar.UMA_TAB_CLOSE_UNDO\
                || identifier == Snackbar.UMA_TAB_CLOSE_ALL_UNDO\
                || identifier == Snackbar.UMA_TAB_CLOSE_MULTIPLE_UNDO\
                || identifier == Snackbar.UMA_TAB_GROUP_DELETE_UNDO\
                || identifier == Snackbar.UMA_SINGLE_TAB_GROUP_DELETE_UNDO;\
    }\
\
    private boolean isAliceUndoPillOnRight() {\
        return ChromeSharedPreferences.getInstance()\
                .readBoolean(ALICE_UNDO_PILL_ON_RIGHT_PREF, false);\
    }\
\
    private void updateAliceActionButtonBackground() {\
        Drawable aliceTargetBackground =\
                isAliceActionOnlyUndoSnackbar()\
                        ? mAliceUndoActionButtonBackground\
                        : mAliceOriginalActionButtonBackground;\
        if (aliceTargetBackground != null\
                \&\& mActionButtonView.getBackground() != aliceTargetBackground) {\
            mActionButtonView.setBackground(aliceTargetBackground);\
            mActionButtonView.invalidateOutline();\
        }\
    }\
    // Alice patch end 0082\
' "$path1"

sed -i '/^    void adjustViewPosition() {$/i\
    // Alice patch start 0082\
    private static float getAliceUndoCornerRadiusPx(View view) {\
        return ALICE_UNDO_PILL_CORNER_RADIUS_DP\
                * view.getResources().getDisplayMetrics().density;\
    }\
\
    private void updateAliceUndoShadowState() {\
        final boolean aliceUndo = isAliceActionOnlyUndoSnackbar();\
        mContainerView.setOutlineProvider(\
                aliceUndo\
                        ? ALICE_NO_SHADOW_OUTLINE_PROVIDER\
                        : ViewOutlineProvider.BACKGROUND);\
        mContainerView.invalidateOutline();\
        if (aliceUndo) {\
            if (mContainerView.getParent() == mParent) {\
                syncAliceUndoShadowView();\
            }\
        } else {\
            removeAliceUndoShadowView();\
        }\
    }\
\
    private void prepareAliceMessageShadow() {\
        if (!isAliceActionOnlyUndoSnackbar()) return;\
        final int aliceWidth = mContainerView.getWidth();\
        final int aliceHeight = mContainerView.getHeight();\
        if (aliceWidth <= 0 || aliceHeight <= 0) return;\
        getAliceMessageShadowBitmap(aliceWidth, aliceHeight);\
        invalidateAliceUndoShadow();\
    }\
\
    private float getAliceUndoOffset() {\
        prepareAliceMessageShadow();\
        final int aliceEdgeDistance =\
                isAliceUndoPillOnRight()\
                        ? mParent.getWidth() - mContainerView.getLeft()\
                        : mContainerView.getRight();\
        return aliceEdgeDistance + mAliceMessageShadowVisibleWidthPx;\
    }\
\
    private void invalidateAliceUndoShadow() {\
        if (mAliceUndoShadowView != null) {\
            mAliceUndoShadowView.invalidate();\
        }\
    }\
\
    private void syncAliceUndoShadowView() {\
        if (!isAliceActionOnlyUndoSnackbar()\
                || mContainerView.getParent() != mParent) {\
            return;\
        }\
        @Nullable AliceUndoShadowView aliceShadowView = mAliceUndoShadowView;\
        if (aliceShadowView == null) {\
            aliceShadowView = new AliceUndoShadowView(this);\
            mAliceUndoShadowView = aliceShadowView;\
        }\
        if (aliceShadowView.getParent() != mParent) {\
            if (aliceShadowView.getParent() instanceof ViewGroup aliceOldParent) {\
                aliceOldParent.removeView(aliceShadowView);\
            }\
            final int aliceIndex =\
                    Math.max(0, mParent.indexOfChild(mContainerView));\
            mParent.addView(\
                    aliceShadowView,\
                    aliceIndex,\
                    new FrameLayout.LayoutParams(\
                            ViewGroup.LayoutParams.MATCH_PARENT,\
                            ViewGroup.LayoutParams.MATCH_PARENT));\
        }\
        aliceShadowView.setZ(Math.max(0f, mContainerView.getZ() - 0.1f));\
        aliceShadowView.invalidate();\
    }\
\
    private void removeAliceUndoShadowView() {\
        final @Nullable AliceUndoShadowView aliceShadowView = mAliceUndoShadowView;\
        if (aliceShadowView != null\
                \&\& aliceShadowView.getParent() instanceof ViewGroup aliceParent) {\
            aliceParent.removeView(aliceShadowView);\
        }\
    }\
\
    private Bitmap getAliceMessageShadowBitmap(int bubbleWidth, int bubbleHeight) {\
        final float density =\
                mContainerView.getResources().getDisplayMetrics().density;\
        final boolean nightMode =\
                (mContainerView.getResources().getConfiguration().uiMode\
                                \& Configuration.UI_MODE_NIGHT_MASK)\
                        == Configuration.UI_MODE_NIGHT_YES;\
        final float cornerRadius = getAliceUndoCornerRadiusPx(mContainerView);\
        final @Nullable Bitmap cachedBitmap = mAliceMessageShadowBitmap;\
        if (cachedBitmap != null\
                \&\& mAliceMessageShadowBubbleWidth == bubbleWidth\
                \&\& mAliceMessageShadowBubbleHeight == bubbleHeight\
                \&\& mAliceMessageShadowDensity == density\
                \&\& mAliceMessageShadowCornerRadius == cornerRadius\
                \&\& mAliceMessageShadowNightMode == nightMode) {\
            return cachedBitmap;\
        }\
        final int radiusPx = Math.round(ALICE_MESSAGE_SHADOW_RADIUS_DP * density);\
        final int marginPx =\
                Math.round(ALICE_MESSAGE_SHADOW_BITMAP_MARGIN_DP * density);\
        final int alphaPercent =\
                nightMode\
                        ? ALICE_MESSAGE_SHADOW_ALPHA_PERCENT_DARK\
                        : ALICE_MESSAGE_SHADOW_ALPHA_PERCENT_LIGHT;\
        final int maxAlpha = Math.round(255f * alphaPercent / 100f);\
        final int logicalWidth = bubbleWidth + 2 * marginPx;\
        final int logicalHeight = bubbleHeight + 2 * marginPx;\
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
                radiusPx * ALICE_MESSAGE_SHADOW_BITMAP_SCALE,\
                0f,\
                0f,\
                0xff000000);\
        final float cornerRadiusInBitmap =\
                cornerRadius * ALICE_MESSAGE_SHADOW_BITMAP_SCALE;\
        final RectF shadowBounds =\
                new RectF(\
                        marginPx * ALICE_MESSAGE_SHADOW_BITMAP_SCALE,\
                        marginPx * ALICE_MESSAGE_SHADOW_BITMAP_SCALE,\
                        (marginPx + bubbleWidth) * ALICE_MESSAGE_SHADOW_BITMAP_SCALE,\
                        (marginPx + bubbleHeight) * ALICE_MESSAGE_SHADOW_BITMAP_SCALE);\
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
        mAliceMessageShadowVisibleWidthPx =\
                ditherAliceMessageShadowBitmap(\
                        bitmap,\
                        maxAlpha,\
                        marginPx,\
                        bubbleWidth,\
                        logicalWidth);\
        mAliceMessageShadowBitmap = bitmap;\
        mAliceMessageShadowBubbleWidth = bubbleWidth;\
        mAliceMessageShadowBubbleHeight = bubbleHeight;\
        mAliceMessageShadowMarginPx = marginPx;\
        mAliceMessageShadowDensity = density;\
        mAliceMessageShadowCornerRadius = cornerRadius;\
        mAliceMessageShadowNightMode = nightMode;\
        return bitmap;\
    }\
\
    private static int ditherAliceMessageShadowBitmap(\
            Bitmap bitmap,\
            int maxAlpha,\
            int marginPx,\
            int bubbleWidth,\
            int logicalWidth) {\
        final int width = bitmap.getWidth();\
        final int height = bitmap.getHeight();\
        final int[] pixels = new int[width * height];\
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height);\
        int firstVisibleX = width;\
        int lastVisibleX = -1;\
        for (int y = 0; y < height; y++) {\
            final int rowOffset = y * width;\
            final int ditherRow = (y \& 3) << 2;\
            for (int x = 0; x < width; x++) {\
                final int sourceAlpha = pixels[rowOffset + x] >>> 24;\
                final float scaledAlpha = sourceAlpha * maxAlpha / 255f;\
                final int dither =\
                        ALICE_MESSAGE_SHADOW_DITHER[ditherRow + (x \& 3)];\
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
                if (alpha > 0) {\
                    firstVisibleX = Math.min(firstVisibleX, x);\
                    lastVisibleX = Math.max(lastVisibleX, x);\
                }\
            }\
        }\
        bitmap.setPixels(pixels, 0, width, 0, 0, width, height);\
        if (lastVisibleX < firstVisibleX) return 0;\
        final float scaleX = logicalWidth / (float) width;\
        final float leftVisible = marginPx - firstVisibleX * scaleX;\
        final float rightVisible =\
                (lastVisibleX + 1) * scaleX - (marginPx + bubbleWidth);\
        return Math.max(\
                0,\
                (int) Math.ceil(Math.max(leftVisible, rightVisible)));\
    }\
\
    private void drawAliceMessageShadow(Canvas canvas) {\
        if (!isAliceActionOnlyUndoSnackbar()\
                || mContainerView.getVisibility() != View.VISIBLE\
                || mContainerView.getWidth() <= 0\
                || mContainerView.getHeight() <= 0) {\
            return;\
        }\
        final int bubbleWidth = mContainerView.getWidth();\
        final int bubbleHeight = mContainerView.getHeight();\
        final Bitmap shadowBitmap =\
                getAliceMessageShadowBitmap(bubbleWidth, bubbleHeight);\
        final int marginPx = mAliceMessageShadowMarginPx;\
        final float translationX = mContainerView.getTranslationX();\
        final float translationY = mContainerView.getTranslationY();\
        mAliceMessageShadowDrawBounds.set(\
                mContainerView.getLeft() + translationX - marginPx,\
                mContainerView.getTop() + translationY - marginPx,\
                mContainerView.getRight() + translationX + marginPx,\
                mContainerView.getBottom() + translationY + marginPx);\
        mAliceMessageShadowBitmapPaint.setAlpha(\
                Math.round(255f * mContainerView.getAlpha()));\
        canvas.drawBitmap(\
                shadowBitmap,\
                null,\
                mAliceMessageShadowDrawBounds,\
                mAliceMessageShadowBitmapPaint);\
    }\
    // Alice patch end 0082\
' "$path1"

# 撤销关闭使用普通正文色，其他 Snackbar 保留原有按钮文本样式。
sed -i 's|^        mActionButtonView\.setTextAppearance(getButtonTextAppearance(snackbar));$|        // Alice patch start 0082\
        mActionButtonView.setTextAppearance(\
                isAliceActionOnlyUndoSnackbar()\
                        ? R.style.TextAppearance_TextMedium_Primary\
                        : getButtonTextAppearance(snackbar));\
        // Alice patch end 0082|' "$path1"

# 中文使用简短完整文案，其他语言沿用 Snackbar 已有的本地化操作文案。
sed -i '/^            mActionButtonView\.setContentDescription(snackbar\.getActionText());$/,/^            setViewText(mActionButtonView, snackbar\.getActionText(), animate);$/c\
            // Alice patch start 0082\
            if (isAliceActionOnlyUndoSnackbar()) {\
                String aliceLanguage =\
                        mContainerView\
                                .getResources()\
                                .getConfiguration()\
                                .getLocales()\
                                .get(0)\
                                .getLanguage();\
                @Nullable CharSequence aliceActionText =\
                        "zh".equals(aliceLanguage)\
                                ? "撤销关闭"\
                                : snackbar.getActionText();\
                mActionButtonView.setContentDescription(aliceActionText);\
                setViewText(mActionButtonView, aliceActionText, animate);\
            } else {\
                mActionButtonView.setContentDescription(snackbar.getActionText());\
                setViewText(mActionButtonView, snackbar.getActionText(), animate);\
            }\
            // Alice patch end 0082' "$path1"

# 撤销胶囊深色背景与翻译气泡一致，其他 Snackbar 保持默认背景色。
sed -i '/^        mBackgroundColor = calculateBackgroundColor(mContainerView, snackbar);$/a\
        // Alice patch start 0082\
        if (isAliceActionOnlyUndoSnackbar()) {\
            boolean aliceDarkMode =\
                    (mContainerView.getResources().getConfiguration().uiMode\
                                    \& android.content.res.Configuration\
                                            .UI_MODE_NIGHT_MASK)\
                            == android.content.res.Configuration.UI_MODE_NIGHT_YES;\
            mBackgroundColor =\
                    aliceDarkMode\
                            ? 0xFF2D2D2D\
                            : mContainerView\
                                    .getContext()\
                                    .getColor(\
                                            org.chromium.components.browser_ui.styles.R.color\
                                                    .alice_fixed_browser_surface_bright);\
        }\
        // Alice patch end 0082\
' "$path1"

# 单按钮撤销气泡按内容测量宽度，其他 Snackbar 保持原有最大宽度规则。
sed -i 's|^        int targetWidth = Math\.min(mMaxWidth, mParent\.getWidth() - 2 \* mSnackbarMargin);$|        // Alice patch start 0082\
        boolean aliceCompactUndo = isAliceActionOnlyUndoSnackbar();\
        int targetWidth =\
                aliceCompactUndo\
                        ? ViewGroup.LayoutParams.WRAP_CONTENT\
                        : Math.min(mMaxWidth, mParent.getWidth() - 2 * mSnackbarMargin);\
        // Alice patch end 0082|' "$path1"

# 撤销气泡固定使用 18dp 圆角，按钮点击态同步使用相同圆角裁切。
sed -i '/^        boolean isFullscreen = mIsFullscreenSupplier\.get();$/i\
        // Alice patch start 0082\
        if (aliceCompactUndo \&\& mSnackbarView.getHeight() > 0) {\
            Drawable aliceBackgroundDrawable = mSnackbarView.getBackground();\
            if (aliceBackgroundDrawable instanceof GradientDrawable) {\
                ((GradientDrawable) aliceBackgroundDrawable.mutate())\
                        .setCornerRadius(\
                                getAliceUndoCornerRadiusPx(mSnackbarView));\
            }\
            mActionButtonView.invalidateOutline();\
        }\
        // Alice patch end 0082' "$path1"

# 撤销气泡按开关贴左或贴右；端部间距保持 floating snackbar 的 margin。
sed -i '/^        int targetGravity = Gravity\.CENTER_HORIZONTAL | Gravity\.BOTTOM;$/,/^        }$/c\
        // Alice patch start 0082\
        boolean aliceUndoOnRight = aliceCompactUndo \&\& isAliceUndoPillOnRight();\
        int targetGravity =\
                aliceCompactUndo\
                        ? (aliceUndoOnRight\
                                ? Gravity.RIGHT | Gravity.BOTTOM\
                                : Gravity.LEFT | Gravity.BOTTOM)\
                        : Gravity.CENTER_HORIZONTAL | Gravity.BOTTOM;\
        int targetMargin =\
                aliceCompactUndo\
                        ? mSnackbarMargin\
                        : mContainerView\
                                .getResources()\
                                .getDimensionPixelSize(R.dimen.snackbar_margin);\
\
        if (lp.width != targetWidth\
                || lp.bottomMargin != targetBottomMargin\
                || lp.gravity != targetGravity\
                || lp.getMarginStart() != targetMargin\
                || lp.getMarginEnd() != targetMargin) {\
            lp.width = targetWidth;\
            lp.gravity = targetGravity;\
            lp.bottomMargin = targetBottomMargin;\
            lp.setMarginStart(targetMargin);\
            lp.setMarginEnd(targetMargin);\
            mContainerView.setLayoutParams(lp);\
        }\
        // Alice patch end 0082' "$path1"

sed -i '/^        if (mIsBeingDragged) {$/i\
        // Alice patch start 0082\
        prepareAliceMessageShadow();\
        final @Nullable AliceUndoShadowView aliceUndoShadowView =\
                mAliceUndoShadowView;\
        if (aliceUndoShadowView != null\
                \&\& aliceUndoShadowView.getParent() == mParent) {\
            aliceUndoShadowView.setZ(\
                    Math.max(0f, mContainerView.getZ() - 0.1f));\
            aliceUndoShadowView.invalidate();\
        }\
        // Alice patch end 0082\
' "$path1"

sed -i '/^            mContainerView\.setTranslationX(translate\.first);$/a\
            // Alice patch start 0082\
            invalidateAliceUndoShadow();\
            // Alice patch end 0082\
' "$path1"

sed -i '/^        mParent\.addView(mContainerView);$/a\
        // Alice patch start 0082\
        if (isAliceActionOnlyUndoSnackbar()) syncAliceUndoShadowView();\
        // Alice patch end 0082\
' "$path1"

sed -i '/^        mParent\.removeOnLayoutChangeListener(mLayoutListener);$/a\
        // Alice patch start 0082\
        removeAliceUndoShadowView();\
        // Alice patch end 0082\
' "$path1"

sed -i '/^    private @Px int getMaximumTranslateX() {$/i\
    // Alice patch start 0082\
    private static final class AliceUndoShadowView extends View {\
        private final SnackbarView mSnackbarView;\
\
        AliceUndoShadowView(SnackbarView snackbarView) {\
            super(snackbarView.mContainerView.getContext());\
            mSnackbarView = snackbarView;\
            setClickable(false);\
            setFocusable(false);\
            setImportantForAccessibility(\
                    View.IMPORTANT_FOR_ACCESSIBILITY_NO);\
            setWillNotDraw(false);\
        }\
\
        @Override\
        protected void onDraw(Canvas canvas) {\
            super.onDraw(canvas);\
            mSnackbarView.drawAliceMessageShadow(canvas);\
        }\
    }\
    // Alice patch end 0082\
\
' "$path1"

# 单按钮撤销气泡隐藏消息和图片，只显示操作按钮。
sed -i '/^        Drawable profileImage = snackbar\.getProfileImage();$/i\
        // Alice patch start 0082\
        updateAliceActionButtonBackground();\
        mMessageView.setVisibility(\
                isAliceActionOnlyUndoSnackbar() ? View.GONE : View.VISIBLE);\
        updateAliceUndoShadowState();\
        // Alice patch end 0082\
' "$path1"

# 只允许撤销气泡沿当前所在侧滑动，普通 Snackbar 保持双向滑动。
sed -i '/^        SwipeGestureListener swipeGestureListener =$/,/^                new SwipeGestureListener(activity, mSnackbarSwipeHandler);$/c\
        // Alice patch start 0082\
        SwipeGestureListener swipeGestureListener =\
                new SwipeGestureListener(activity, mSnackbarSwipeHandler) {\
                    @Override\
                    public boolean shouldRecognizeSwipe(MotionEvent e1, MotionEvent e2) {\
                        if (!isAliceActionOnlyUndoSnackbar()) return true;\
                        float aliceSwipeDistance = e2.getRawX() - e1.getRawX();\
                        return isAliceUndoPillOnRight()\
                                ? aliceSwipeDistance > 0f\
                                : aliceSwipeDistance < 0f;\
                    }\
                };\
        // Alice patch end 0082' "$path1"

# 显示时从气泡所在侧滑入，其他 Snackbar 继续从底部滑入。
sed -i '/^                        mContainerView\.setTranslationY(getYPositionForMoveAnimation());$/,/^                                ObjectAnimator\.ofFloat(mContainerView, View\.TRANSLATION_Y, 0);$/c\
                        // Alice patch start 0082\
                        Animator animator;\
                        if (isAliceActionOnlyUndoSnackbar()) {\
                            float aliceUndoOffset = getAliceUndoOffset();\
                            mContainerView.setTranslationX(\
                                    isAliceUndoPillOnRight()\
                                            ? aliceUndoOffset\
                                            : -aliceUndoOffset);\
                            mContainerView.setTranslationY(0);\
                            invalidateAliceUndoShadow();\
                            ObjectAnimator aliceHorizontalAnimator =\
                                    ObjectAnimator.ofFloat(\
                                            mContainerView, View.TRANSLATION_X, 0);\
                            aliceHorizontalAnimator.addUpdateListener(\
                                    animation -> invalidateAliceUndoShadow());\
                            animator = aliceHorizontalAnimator;\
                        } else {\
                            mContainerView.setTranslationY(\
                                    getYPositionForMoveAnimation());\
                            animator =\
                                    ObjectAnimator.ofFloat(\
                                            mContainerView, View.TRANSLATION_Y, 0);\
                        }\
                        // Alice patch end 0082' "$path1"

sed -i 's|^                        animator\.setInterpolator(Interpolators\.STANDARD_INTERPOLATOR);$|                        // Alice patch start 0082\
                        animator.setInterpolator(\
                                isAliceActionOnlyUndoSnackbar()\
                                        ? ALICE_UNDO_PILL_INTERPOLATOR\
                                        : Interpolators.STANDARD_INTERPOLATOR);\
                        // Alice patch end 0082|' "$path1"

# 消失时向气泡所在侧滑出，不执行普通 Snackbar 的垂直下落或透明度淡出。
sed -i '/^        if (translateData\.first != 0) {$/,/^        }$/c\
        // Alice patch start 0082\
        if (isAliceActionOnlyUndoSnackbar()) {\
            float aliceUndoOffset = getAliceUndoOffset();\
            ObjectAnimator aliceTranslateAnimator =\
                    ObjectAnimator.ofFloat(\
                            mContainerView,\
                            View.TRANSLATION_X,\
                            isAliceUndoPillOnRight()\
                                    ? aliceUndoOffset\
                                    : -aliceUndoOffset);\
            aliceTranslateAnimator.addUpdateListener(\
                    animation -> invalidateAliceUndoShadow());\
            moveAnimator.play(aliceTranslateAnimator);\
        } else if (translateData.first != 0) {\
            Animator translate =\
                    ObjectAnimator.ofFloat(\
                            mContainerView,\
                            View.TRANSLATION_X,\
                            (translateData.first > 0 ? 1 : -1) * getMaximumTranslateX());\
            moveAnimator = new AnimatorSet();\
            moveAnimator.playTogether(\
                    translate, ObjectAnimator.ofFloat(mContainerView, View.ALPHA, 0));\
        } else {\
            moveAnimator.play(\
                    ObjectAnimator.ofFloat(\
                            mContainerView, View.TRANSLATION_Y, getYPositionForMoveAnimation()));\
        }\
        // Alice patch end 0082' "$path1"

sed -i '/^        Animator moveAnimator = ObjectAnimator\.ofFloat(mContainerView, View\.TRANSLATION_X, 0);$/c\
        // Alice patch start 0082\
        ObjectAnimator moveAnimator =\
                ObjectAnimator.ofFloat(mContainerView, View.TRANSLATION_X, 0);\
        moveAnimator.addUpdateListener(\
                animation -> invalidateAliceUndoShadow());\
        // Alice patch end 0082' "$path1"

sed -i 's|^        moveAnimator\.setInterpolator(Interpolators\.DECELERATE_INTERPOLATOR);$|        // Alice patch start 0082\
        moveAnimator.setInterpolator(\
                isAliceActionOnlyUndoSnackbar()\
                        ? ALICE_UNDO_PILL_INTERPOLATOR\
                        : Interpolators.DECELERATE_INTERPOLATOR);\
        // Alice patch end 0082|' "$path1"

sed -i '/^                        mParent\.removeView(mContainerView);$/i\
                        // Alice patch start 0082\
                        removeAliceUndoShadowView();\
                        // Alice patch end 0082\
' "$path1"

# 外观设置页增加撤销气泡左右位置开关，默认关闭即显示在左侧。
sed -i 's|^        android:summary="@string/bookmark_bar_setting_subtitle" />$|&\
\
    <!-- Alice patch start 0082 -->\
    <org.chromium.components.browser_ui.settings.ChromeSwitchPreference\
        android:key="alice_undo_pill_on_right_switch"\
        android:order="5"\
        android:title="Show undo bubble on the right"\
        android:summary="Off: left side. On: right side. Swipe toward that side to dismiss." />\
    <!-- Alice patch end 0082 -->|' "$path2"

sed -i '/^    public static final String PREF_UI_THEME = "ui_theme";$/a\
    // Alice patch start 0082\
    public static final String PREF_ALICE_UNDO_PILL_ON_RIGHT =\
            "alice_undo_pill_on_right_switch";\
    // Alice patch end 0082\
' "$path3"

sed -i '/^        initTabPositionPref();$/a\
        // Alice patch start 0082\
        initAliceUndoPillSidePref();\
        // Alice patch end 0082\
' "$path3"

sed -i '/^    private void updateUiThemePref() {$/i\
    // Alice patch start 0082\
    /** Alice: 撤销气泡左右位置开关。 */\
    private void initAliceUndoPillSidePref() {\
        ChromeSwitchPreference switchPref =\
                (ChromeSwitchPreference)\
                        findPreference(PREF_ALICE_UNDO_PILL_ON_RIGHT);\
        String aliceLanguage =\
                getResources().getConfiguration().getLocales().get(0).getLanguage();\
        if ("zh".equals(aliceLanguage)) {\
            switchPref.setTitle("撤销气泡显示在右侧");\
            switchPref.setSummary(\
                    "关闭时显示在左侧；开启后显示在右侧，沿气泡所在侧滑动即可清除。");\
        }\
        switchPref.setChecked(\
                org.chromium.chrome.browser.preferences.ChromeSharedPreferences.getInstance()\
                        .readBoolean(\
                                "alice_undo_pill_on_right",\
                                false));\
        switchPref.setOnPreferenceChangeListener(\
                (preference, newValue) -> {\
                    org.chromium.chrome.browser.preferences.ChromeSharedPreferences.getInstance()\
                            .writeBoolean(\
                                    "alice_undo_pill_on_right",\
                                    (boolean) newValue);\
                    return true;\
                });\
    }\
    // Alice patch end 0082\
' "$path3"
