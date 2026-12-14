#!/bin/bash
# 标签管理页横向牌堆：底色按卡片的牌堆距离调制。
# 浅色模式最右保持原色并向左变暗；深色模式最左保持原色并向右变亮。
# 依赖 0036-tab-switcher-horizontal.sh、0071-oklab-color-blend.sh。

set -e

path1="alice/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/tasks/tab_management/AliceTabStackHelper.java"
path2="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabGridViewBinder.java"

# 检测是否已应用
if grep -q 'Alice patch start 0101' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 添加 HSL 颜色调制所需的类型。
sed -i '/^import android\.app\.Activity;$/a\
// Alice patch start 0101\
import android.content.res.ColorStateList;\
import android.content.res.Configuration;\
import android.graphics.Color;\
// Alice patch end 0101
' "$path1"

# 浅色模式只降低亮度，深色模式只提升亮度。
sed -i '/^    private static final int MAX_ATTACHED_RIGHT_CARDS = 3;$/a\
    // Alice patch start 0101\
    /** 浅色模式最左侧卡片向黑色混合的最大比例。 */\
    private static final float CARD_TONE_DARKEN_STRENGTH = 0.16f;\
\
    /** 深色模式最右侧卡片向白色混合的最大比例。 */\
    private static final float CARD_TONE_LIGHTEN_SHIFT = 0.18f;\
\
    /** 焦点左侧最多参与两张、右侧最多参与一张可见卡片。 */\
    private static final float CARD_TONE_MAX_LEFT_SPAN = 2f;\
    private static final float CARD_TONE_MAX_RIGHT_SPAN = 1f;\
\
    /** 中点向左侧移动，缩小左侧两张卡的颜色跨度。 */\
    private static final float CARD_TONE_LIGHT_MIDPOINT = 0.50f;\
    private static final float CARD_TONE_DARK_MIDPOINT = 0.50f;\
\
    private static final WeakHashMap<View, ColorStateList> sCardBaseTints =\
            new WeakHashMap<>();\
    private static final WeakHashMap<View, Float> sCardTonePositions = new WeakHashMap<>();\
    // Alice patch end 0101
' "$path1"

# 记录卡片未调制前的底色。调用位置在原始 updateColor 设置底色之后。
sed -i '/^        titleView.setTextColor($/i\
        // Alice patch start 0101\
        AliceTabStackHelper.captureCardBackgroundTint(rootView);\
        // Alice patch end 0101\
' "$path2"

# 卡片进入进程内缓存前恢复原底色。
sed -i '/^    public static void onViewRecycled(PropertyModel model, View view) {$/a\
        // Alice patch start 0101\
        AliceTabStackHelper.resetCardBackgroundTint(view);\
        // Alice patch end 0101\
' "$path2"

# 退出横向样式时由既有的变换清理一并恢复原底色。
sed -i '/^    private static void resetChildTransform(View child) {$/a\
        // Alice patch start 0101\
        resetCardBackgroundTint(child);\
        // Alice patch end 0101\
' "$path1"

# 插入底色快照、可见区位置计算和恢复逻辑。
sed -i '/^    \/\*\* 按相对中心卡的距离更新缩放。 \*\/$/i\
    // Alice patch start 0101\
    /** 记录原始卡片底色；不是横向样式时不参与颜色调制。 */\
    public static void captureCardBackgroundTint(View rootView) {\
        if (getEffectiveStyle() != STYLE_HORIZONTAL) {\
            resetCardBackgroundTint(rootView);\
            return;\
        }\
        @Nullable View cardView = rootView.findViewById(R.id.card_view);\
        if (cardView == null) return;\
        sCardBaseTints.remove(cardView);\
        @Nullable ColorStateList baseTint = ViewCompat.getBackgroundTintList(cardView);\
        if (baseTint == null) return;\
        sCardBaseTints.put(cardView, baseTint);\
        sCardTonePositions.remove(cardView);\
\
        @Nullable RecyclerView recyclerView = findAncestorRecyclerView(rootView);\
        if (recyclerView == null || !isStackLayout(recyclerView)) return;\
        final int position = recyclerView.getChildAdapterPosition(rootView);\
        if (position == RecyclerView.NO_POSITION) return;\
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();\
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {\
            applyStackCardBackgroundTint(\
                    rootView, stackLayoutManager.getEffectiveDistance(position));\
        }\
    }\
\
    /** 恢复卡片原始底色并删除位置状态。 */\
    public static void resetCardBackgroundTint(View rootView) {\
        @Nullable View cardView = rootView.findViewById(R.id.card_view);\
        if (cardView == null) return;\
        @Nullable ColorStateList baseTint = sCardBaseTints.remove(cardView);\
        sCardTonePositions.remove(cardView);\
        if (baseTint != null) {\
            ViewCompat.setBackgroundTintList(cardView, baseTint);\
        }\
    }\
\
    private static @Nullable RecyclerView findAncestorRecyclerView(View view) {\
        ViewParent parent = view.getParent();\
        while (parent != null) {\
            if (parent instanceof RecyclerView recyclerView) return recyclerView;\
            parent = parent.getParent();\
        }\
        return null;\
    }\
\
    /** 用连续牌堆层级驱动颜色曲线。 */\
    private static void applyStackCardBackgroundTint(View rootView, float distance) {\
        @Nullable View cardView = rootView.findViewById(R.id.card_view);\
        if (cardView == null) return;\
        @Nullable ColorStateList baseTint = sCardBaseTints.get(cardView);\
        if (baseTint == null) return;\
\
        @Nullable RecyclerView recyclerView = findAncestorRecyclerView(rootView);\
        if (recyclerView == null || recyclerView.getWidth() == 0) return;\
        if (!isStackLayout(recyclerView)) return;\
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();\
        if (!(layoutManager instanceof AliceStackLayoutManager stackLayoutManager)) return;\
        final boolean isDarkMode =\
                (rootView.getResources().getConfiguration().uiMode\
                                \& Configuration.UI_MODE_NIGHT_MASK)\
                        == Configuration.UI_MODE_NIGHT_YES;\
\
        final float tonePosition =\
                getStackToneProgress(distance, recyclerView, stackLayoutManager, isDarkMode);\
        @Nullable Float previousPosition = sCardTonePositions.get(cardView);\
        if (previousPosition != null && previousPosition.floatValue() == tonePosition) return;\
        sCardTonePositions.put(cardView, tonePosition);\
\
        if (tonePosition <= 0f) {\
            ViewCompat.setBackgroundTintList(cardView, baseTint);\
            return;\
        }\
\
        final int normalColor = baseTint.getDefaultColor();\
        final int hoveredColor =\
                baseTint.getColorForState(\
                        new int[] {android.R.attr.state_hovered}, normalColor);\
        ViewCompat.setBackgroundTintList(\
                cardView,\
                new ColorStateList(\
                        new int[][] {\
                            new int[] {android.R.attr.state_hovered}, new int[] {}\
                        },\
                        new int[] {\
                            getTonedColor(hoveredColor, tonePosition, isDarkMode),\
                            getTonedColor(normalColor, tonePosition, isDarkMode)\
                        }));\
    }\
\
    /** 根据焦点左右实际可见跨度归一化，再使用 smoothstep 分配颜色。 */\
    private static float getStackToneProgress(\
            float distance,\
            RecyclerView recyclerView,\
            AliceStackLayoutManager stackLayoutManager,\
            boolean isDarkMode) {\
        final int itemCount =\
                recyclerView.getAdapter() == null ? 0 : recyclerView.getAdapter().getItemCount();\
        if (itemCount <= 1) return 0f;\
        final float focusProgress = stackLayoutManager.mProgress;\
        final float leftSpan =\
                Math.max(0f, Math.min(CARD_TONE_MAX_LEFT_SPAN, focusProgress));\
        final float rightSpan =\
                Math.max(\
                        0f,\
                        Math.min(\
                                CARD_TONE_MAX_RIGHT_SPAN,\
                                itemCount - 1 - focusProgress));\
        final float visibleSpan = leftSpan + rightSpan;\
        if (visibleSpan < 0.001f) return 0f;\
        final float stackPosition =\
                Math.max(0f, Math.min(1f, (distance + leftSpan) / visibleSpan));\
        final float progressFromBase = isDarkMode ? stackPosition : 1f - stackPosition;\
        final float smoothstep =\
                progressFromBase * progressFromBase * (3f - 2f * progressFromBase);\
        final float midpoint =\
                isDarkMode ? CARD_TONE_DARK_MIDPOINT : CARD_TONE_LIGHT_MIDPOINT;\
        final float midpointOffset =\
                (midpoint - 0.5f) * 4f * progressFromBase * (1f - progressFromBase);\
        return Math.max(0f, Math.min(1f, smoothstep + midpointOffset));\
    }\
\
    /** 在 OkLab 中向黑白目标色插值，让相邻色阶更符合感知。 */\
    private static int getTonedColor(int baseColor, float progress, boolean isDarkMode) {\
        final float amount =\
                (isDarkMode ? CARD_TONE_LIGHTEN_SHIFT : CARD_TONE_DARKEN_STRENGTH)\
                        * progress;\
        final int targetColor = isDarkMode ? Color.WHITE : Color.BLACK;\
        final int tonedColor =\
                org.chromium.ui.util.ColorUtils.blendColorsOklab(\
                        baseColor, targetColor, amount);\
        return Color.argb(\
                Color.alpha(baseColor),\
                Color.red(tonedColor),\
                Color.green(tonedColor),\
                Color.blue(tonedColor));\
    }\
    // Alice patch end 0101\
\
' "$path1"

# 横向牌堆快速吸附和缩放更新路径也同步刷新底色。
sed -i '/^    private static void applyChildTransform(View child, float distance) {$/,/^    }$/ s|^        final float scale = getScaleForDistance(distance);$|&\
        // Alice patch start 0101\
        applyStackCardBackgroundTint(child, distance);\
        // Alice patch end 0101|' "$path1"

# 横向牌堆每次布局和滚动更新卡片位置时刷新底色。
sed -i '/^        private void applyLayoutChildTransform(View child, float distance) {$/,/^        }$/ s|^            final float scale = getLayoutScale(distance);$|&\
            // Alice patch start 0101\
            AliceTabStackHelper.applyStackCardBackgroundTint(child, distance);\
            // Alice patch end 0101|' "$path1"
