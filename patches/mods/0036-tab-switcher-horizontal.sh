#!/bin/bash
# 标签切换器「横向」样式（类 iOS 后台的横向堆叠卡片）
#   - 只有 设置-标签页和标签页分组-标签切换器 选中「横向」或「横向（不重排标签）」时生效，
#     且只作用于标签切换器网格
#     （TabComponentId.GRID_TAB_SWITCHER）；标签组对话框 / 标签编辑器 / 底部标签条不受影响。
#   - 未保存设置时默认使用「横向（不重排标签）」。
#   - 卡片高度 =（标签列表可视区高度 - 顶部工具栏 - 底部控制栏）×
#     AliceTabStackHelper.CARD_HEIGHT_FRACTION；宽度按当前窗口的网页内容区宽高比计算，
#     并同时受当前窗口宽度约束，小窗或横屏小窗中宽高会一起等比缩小。
#   - 普通标签卡片优先使用网页主题色作为背景；主题色是否可用沿用状态栏/工具栏的深浅色
#     判断（浅色模式排除过亮色，深色模式只接受足够深的颜色），否则使用默认卡片配色。
#   - 「横向」会把当前标签固定排在最后一张；「横向（不重排标签）」保持标签模型顺序。
#     中心卡前的卡片按紧凑间距向左堆叠，中心卡后的卡片按大跨度向右展开；
#     所有卡片左边不会越过屏幕左侧。
#   - 滚动停止时把离屏幕中心最近的卡片平滑吸附到中心。
#   - 第一张和最后一张卡片允许继续向外拖拽，正常拖拽极限为 156dp；
#     正常拖向首尾时也会逐渐增加阻力。只有最终卡片是首尾，且投影落点越过边界的
#     距离超过容差时，才按速度吸附到不同距离的外扩位置并回弹；速度越快外扩越远。
#     进入外扩区域和返回中心使用独立动画，进入阶段快速起步并随外扩距离增加而减速。
#     回弹速度随松手速度提高，并有最短动画时长限制，避免回弹过快。
#   - 向上滑关闭标签；长按水平拖拽调整顺序，普通左右滑仍用来滚动卡片列表。
#   - 长按排序时所有卡片缩放到 50% 并紧挨展开，松手后还原并吸附落位。
#   - 上滑关闭时左侧卡片会向右挤压；点击时中心卡和邻卡严格跟随 Hub 预览图动画进度。
#   - 上滑拖动和松手共用同一补位进度，连续关闭会合并到同一次布局事务。
#   - 小窗中的卡片和 Hub 预览图统一使用视图全局变换坐标，卡片高度避开底部工具栏，
#     小窗中列表容器左右 padding 清零，并且不使用底部搜索框的额外留白。
#   - 设置里改样式后不用重启浏览器：下次打开标签管理页时会自动切换布局。
#   - 横向样式捕获缩略图时使用更高倍率；默认样式继续沿用 0038 的清晰度设置。
#   - 横向样式隐藏标签管理页后保留协调器骨架和缩略图缓存，暂时移除卡片 fetcher；
#     再进入时先恢复当前卡，动画结束后再分帧恢复其余卡片，避免首帧集中上传位图。
#   - 入场动画创建前复用 Hub 已启动的新鲜截图，截图返回后立即刷新当前标签卡片。
#   - 横向 Hub 隐藏后保留视图骨架，但停止逐标签观察和远端卡片 fetcher 更新。
#   - 横向 LayoutManager 在尺寸变化时才重算卡片尺寸/Insets，滚动优先平移现有子 View。
#   - 新建标签页时保留列表观察者并延后卡片插入，重入时只增量补卡，避免全量重建。
#   - 冷启动首次建卡优先装配当前标签附近卡片，入场后按距离逐帧补装远端卡片。
#   - 冷启动空闲时分帧预建 Hub 根层级、横向牌堆模型和首屏卡片视图，
#     首次打开 Hub 不再同步 inflate 整条视图链。

set -e

# 目标文件路径
path1="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListCoordinator.java"
path2="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabGridItemTouchHelperCallback.java"
path3="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListContainerViewBinder.java"
path4="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabSwitcherPaneBase.java"
path5="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabContentManager.java"
path6="alice/chromium_src/chrome/android/chrome_java_ext_sources.gni"
path7="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/pinned_tabs/PinnedTabStripCoordinator.java"
path8="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListMediator.java"
path9="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/SingleChildViewManager.java"
path10="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/HubManagerImpl.java"
path11="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandHubLayoutAnimatorProvider.java"
path12="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabGridView.java"
path13="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabSwitcherPaneCoordinator.java"
path14="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListRecyclerView.java"
path15="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandAnimationData.java"
path16="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/HubAnimationConstants.java"
path17="chrome/browser/hub/android/java/src/org/chromium/chrome/browser/hub/ShrinkExpandImageView.java"
path18="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabGridViewBinder.java"
path19="third_party/androidx/local_modifications/recyclerview/java/org/chromium/ui/recyclerview/widget/ItemTouchHelper2.java"
path20="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabSwipeHandler.java"
path21="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/ThumbnailProvider.java"
path22="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabContentManagerThumbnailProvider.java"
path23="chrome/browser/hub/internal/android/java/src/org/chromium/chrome/browser/hub/HubCoordinator.java"
path24="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/MultiThumbnailCardProvider.java"
path25="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListObserverManager.java"
path26="chrome/android/java/src/org/chromium/chrome/browser/hub/HubLayout.java"
path27="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabProperties.java"
path28="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListLayoutDelegate.java"
path29="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabThumbnailView.java"
path30="chrome/android/features/tab_ui/java/src/org/chromium/chrome/browser/tasks/tab_management/TabListItemAnimator.java"

# 检测是否已应用
if grep -q 'Alice patch start 0036' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# ---------- 新增文件 ----------
mkdir -p "alice/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/tasks/tab_management"
cat > "alice/chromium_src/chrome/android/java/src/org/chromium/chrome/browser/tasks/tab_management/AliceTabStackHelper.java" << 'ALICE_EOF'
// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package org.chromium.chrome.browser.tasks.tab_management;

import android.animation.ValueAnimator;
import android.app.Activity;
import android.content.res.ColorStateList;
import android.graphics.Rect;
import android.os.Handler;
import android.os.Looper;
import android.util.SparseArray;
import android.view.Choreographer;
import android.view.View;
import android.view.ViewParent;
import android.view.ViewTreeObserver;
import android.view.VelocityTracker;
import androidx.annotation.ColorInt;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.recyclerview.widget.ItemTouchHelper;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import org.chromium.build.annotations.NullMarked;
import org.chromium.build.annotations.Nullable;
import org.chromium.chrome.browser.browser_controls.BrowserControlsStateProvider;
import org.chromium.chrome.browser.preferences.ChromeSharedPreferences;
import org.chromium.chrome.browser.tab.Tab;
import org.chromium.chrome.browser.tab.TabState;
import org.chromium.chrome.tab_ui.R;
import org.chromium.content_public.browser.WebContents;
import org.chromium.ui.modelutil.PropertyModel;
import org.chromium.ui.modelutil.SimpleRecyclerViewAdapter;
import java.util.ArrayList;
import java.util.WeakHashMap;

/**
 * Alice: 标签切换器的「横向」样式（iOS 后台 / App Switcher 那样）。
 *
 * <p>卡片高度 = 去掉顶部工具栏和底部控制栏后的可视区高度 × {@link #CARD_HEIGHT_FRACTION}，
 * 宽度按当前窗口的网页内容区宽高比计算，并受当前窗口宽度上限等比约束。中心卡由滚动进度决定，
 * 左侧卡片紧凑堆叠，右侧卡片大跨度展开；缩放随卡片相对中心卡的距离逐帧更新。
 *
 * <p>滚动时由 {@link #applyStackScales} 逐帧重算所有可见卡片的缩放，
 * 因此滑动过程中整组卡片都会连续变化。
 */
@NullMarked
public final class AliceTabStackHelper {

    /** SharedPreferences key（与设置页保持一致）。 */
    public static final String PREF_TAB_SWITCHER_STYLE = "alice_tab_switcher_style";

    /** 默认（上游样式）。 */
    public static final int STYLE_DEFAULT = 0;

    /** 竖向堆叠（暂未支持）。 */
    public static final int STYLE_VERTICAL = 1;

    /** 横向堆叠。 */
    public static final int STYLE_HORIZONTAL = 2;

    /** 横向堆叠，但不重排标签。 */
    public static final int STYLE_HORIZONTAL_NO_REORDER = 3;

    /** 未保存设置时使用的默认样式：横向（不重排标签）。 */
    public static final int DEFAULT_STYLE = STYLE_HORIZONTAL_NO_REORDER;

    /** 离开标签管理页后，围绕当前标签保留缩略图的卡片数量半径。 */
    public static final int RETAINED_TAB_RADIUS = 3;

    /** 冷启动首帧只装配当前标签附近这些卡片，其余卡片入场后逐帧恢复。 */
    public static final int INITIAL_THUMBNAIL_TAB_RADIUS = RETAINED_TAB_RADIUS;

    /** 进入标签管理页后，按与当前标签的距离异步预取缩略图的最大数量。 */
    public static final int PREFETCH_TAB_COUNT = 16;

    /** 当前标签截图完成后再等一段时间，避开页面稳定和用户操作。 */
    static final long PREFETCH_INITIAL_DELAY_MS = 320L;

    /** 相邻两次后台缩略图预热之间的间隔，优先保证前台流畅。 */
    static final long PREFETCH_INTERVAL_MS = 180L;

    /** 上滑关闭后卡片重定向补位、让位动画的时长。 */
    private static final long SWIPE_REPLACEMENT_DURATION_MS = 180L;

    /** 横向牌堆显示时的 ViewHolder 缓存数量。 */
    private static final int VISIBLE_VIEW_CACHE_SIZE = 8;

    /** 横向牌堆隐藏后只保留当前标签附近的卡片视图。 */
    private static final int HIDDEN_VIEW_CACHE_SIZE = RETAINED_TAB_RADIUS * 2 + 1;

    /** 左侧重叠卡片只附着有限层数，避免标签很多时把全部历史卡片都留在 RecyclerView。 */
    private static final int MAX_ATTACHED_LEFT_CARDS = 5;

    /** 右侧预附着三张，关闭卡片后每张幸存卡都能从真实当前位置开始补位。 */
    private static final int MAX_ATTACHED_RIGHT_CARDS = 3;

    /** 卡片高度 = 去掉浏览器顶部/底部控制栏后的可用高度 × 这个比例。 */
    public static final float CARD_HEIGHT_FRACTION = 0.85f;

    /** 小窗中再缩小一档，避免卡片贴近可用区域边缘。 */
    private static final float COMPACT_CARD_HEIGHT_FRACTION = 0.80f;

    /** 与 0092 的深色模式网页主题色亮度上限保持一致。 */
    private static final float MAX_NIGHT_WEB_THEME_LIGHTNESS = 0.30f;

    /** 拖动一张卡片所需的位移。 */
    private static final float SCROLL_STEP_FRACTION = 0.5f;

    /** 长按排序时卡片缩放比例。 */
    private static final float REORDER_SCALE = 0.75f;

    /** 长按排序时卡片缩放到 50% 后的中心间距。 */
    private static final float REORDER_STEP_FRACTION = REORDER_SCALE;

    /** 进入和退出长按排序展开状态的时长。 */
    private static final long REORDER_ANIMATION_DURATION_MS = 220L;

    /** 其他卡片为拖拽卡片让位时的动画时长。 */
    private static final long REORDER_AVOIDANCE_DURATION_MS = 520L;

    /** 长按拖到边缘时普通和近边缘两档固定滚动距离。 */
    private static final float REORDER_AUTO_SCROLL_MIN_STEP_DP = 3.5f;

    private static final float REORDER_AUTO_SCROLL_MAX_STEP_DP = 15f;

    private static final android.view.animation.Interpolator REORDER_AVOIDANCE_INTERPOLATOR =
            org.chromium.chrome.browser.hub.HubAnimationConstants
                    .ALICE_HUB_PREVIEW_INTERPOLATOR;

    /** 中心卡左侧卡片的紧凑间距。 */
    private static final float LEFT_OFFSET_FRACTION = 0.16f;

    /** 中心卡到左侧第一张卡的单独间距。 */
    private static final float FIRST_LEFT_OFFSET_FRACTION = 0.15f;

    /** 首卡向左越界时，整组卡片向右位移的缩放比例。 */
    private static final float LEFT_EDGE_EXPANSION_FACTOR = 0.3f;

    /** 右侧位移的线性分量。 */
    private static final float RIGHT_OFFSET_LINEAR_FRACTION = 0.48f;

    /** 右侧位移的二次加速分量，越大则后续卡片递增越快。 */
    private static final float RIGHT_OFFSET_QUADRATIC_FRACTION = 0.18f;

    private static final float MIN_SCALE = 0.5f;
    private static final float MAX_SCALE = 1.2f;

    /** 右侧缩放的线性基础项，保证中心附近仍有即时响应。 */
    private static final float RIGHT_SCALE_LINEAR = 0f;

    /** 右侧缩放的幂函数增幅。 */
    private static final float RIGHT_SCALE_AMPLITUDE = 0.025f;

    /** 竖直居中的微调：正数 = 整组卡片往下挪「可视区高度 × 这个比例」。 */
    private static final float VERTICAL_BIAS_FRACTION = 0.05f;

    /** 上滑关闭时左侧卡片的向右挤压幅度。 */
    private static final float SWIPE_PUSH_FRACTION = 0.8f;

    /** 快速斜上滑关闭所需的最小纵向距离（dp）。 */
    private static final float FAST_SWIPE_MIN_DISTANCE_DP = 24f;

    /** 快速斜上滑关闭所需的最小平均速度（px/ms）。 */
    private static final float FAST_SWIPE_MIN_VELOCITY_PX_PER_MS = 1.6f;

    /** 松手速度换算惯性距离的时间窗口。 */
    private static final float SNAP_PROJECTION_TIME_MS = 280f;

    /** 首尾回弹检测使用的较短投影窗口，避免把实际停在边界内的惯性误判为回弹。 */
    private static final float EDGE_BOUNCE_PROJECTION_TIME_MS = 140f;

    /** 回弹被触摸打断后，使用这段反向拖动距离收回剩余外扩。 */
    private static final float INTERRUPTED_EDGE_HANDOFF_DRAG_DP = 24f;

    /** 首尾卡片正常拖拽能够到达的最大滚动距离。 */
    private static final float EDGE_OVERSCROLL_DISTANCE_DP = 156f;

    /** 动画吸附时允许到达的最大外扩距离。 */
    private static final float EDGE_ANIMATION_EXTENSION_DISTANCE_DP = 100f;

    /** 达到正常拖拽极限所需的额外拖拽距离倍率；越向外阻尼越强。 */
    private static final float EDGE_OVERSCROLL_DRAG_DISTANCE_MULTIPLIER = 2.5f;

    /** 普通卡片离开中心时逐渐增加的最大阻力比例。 */
    private static final float NORMAL_DRAG_MAX_RESISTANCE_FRACTION = 0.35f;

    /** 距离首尾一张半卡片时开始增加普通拖拽阻力。 */
    private static final float NORMAL_EDGE_RESISTANCE_RANGE_PROGRESS = 1.5f;

    /** 首尾边界处的普通拖拽阻力比例。 */
    private static final float NORMAL_EDGE_MAX_RESISTANCE_FRACTION = 0.35f;

    /** 用于动画判断的有效滑动速度上下限（px/ms）。 */
    private static final float EDGE_MOTION_MIN_INPUT_VELOCITY_PX_PER_MS = 1f;

    private static final float EDGE_MOTION_MAX_INPUT_VELOCITY_PX_PER_MS = 8f;

    /** 投影落点越过首尾边界但不超过该距离时，仍吸附到首尾卡片。 */
    private static final float EDGE_BOUNCE_LANDING_TOLERANCE_DP = 8f;

    /** 进入外扩和回落共用同一组速度时长，保证两段动画同步。 */
    private static final long EDGE_MOTION_MAX_DURATION_MS = 320L;

    private static final long EDGE_MOTION_MIN_DURATION_MS = 180L;

    /** 扩张和回落共用一条起止速度都为零的平滑曲线。 */
    private static final android.view.animation.Interpolator EDGE_MOTION_INTERPOLATOR =
            input -> input * input * input * (input * (input * 6f - 15f) + 10f);

    /** 点击卡片时，焦点左右两侧所有邻卡统一放大的增量。 */
    private static final float TAP_NEIGHBOR_SCALE_GAIN = 0.10f;

    /** 左侧邻卡被焦点卡整体向外推开的距离占卡片宽度的比例。 */
    private static final float TAP_LEFT_NEIGHBOR_SQUEEZE_FRACTION = 0.80f;

    /** 右侧卡片原本间距更大，只做较轻的整体外推。 */
    private static final float TAP_RIGHT_NEIGHBOR_SQUEEZE_FRACTION = 0.52f;

    /** 近邻相对远卡最多额外压缩的卡宽比例，限制整体挤压幅度。 */
    private static final float TAP_NEIGHBOR_SQUEEZE_FRONT_FRACTION = 0.10f;

    /** 第一张邻卡的额外挤压量向更远卡片衰减的速度。 */
    private static final float TAP_NEIGHBOR_SQUEEZE_FALLOFF = 0.75f;

    /** 点击后第一张邻卡对齐屏幕边缘时保留的内侧距离。 */
    private static final float TAP_NEIGHBOR_EDGE_INSET_DP = 12f;

    /** 每远一张卡片，传递到的推力衰减比例。 */
    private static final float TAP_NEIGHBOR_PUSH_DECAY_PER_CARD = 0.06f;

    /** 最远卡片仍保留的最小推力，避免首卡与后卡速度差不断放大。 */
    private static final float TAP_NEIGHBOR_MIN_PUSH_FACTOR = 0.78f;

    /** 点击后邻卡被焦点卡挤压避让的时长。 */
    private static final long TAP_CARD_EXIT_DURATION_MS = 200L;

    /** 横向 Hub 预览图缩放动画时长。 */
    private static final long HUB_PREVIEW_DURATION_MS = 240L;

    /** 主线程 Handler：把可能触发布局的动作挪出当前布局流程。 */
    private static final Handler sMainHandler = new Handler(Looper.getMainLooper());

    /** 已经装到某个标签列表上的横向样式状态，卸载时要还回去。 */
    private static final WeakHashMap<RecyclerView, Integer> sPreviousOverScrollModes =
            new WeakHashMap<>();
    private static final WeakHashMap<RecyclerView, int[]> sPreviousHorizontalPaddings =
            new WeakHashMap<>();
    private static final WeakHashMap<View, Boolean> sStackCards = new WeakHashMap<>();
    private AliceTabStackHelper() {}

    /** 把动作放到主线程的下一个消息执行（不要在布局过程中直接改视图）。 */
    public static void postDeferred(Runnable runnable) {
        sMainHandler.post(runnable);
    }

    /** 把动作排到下一帧，避免连续缩略图回调在同一帧集中执行。 */
    public static void postOnNextFrame(Runnable runnable) {
        Choreographer.getInstance()
                .postFrameCallback(frameTimeNanos -> runnable.run());
    }

    /** 延后若干帧执行低优先级维护工作，给布局、绘制和用户手势让路。 */
    public static void postOnNextFrameDelayed(Runnable runnable, long delayMs) {
        Choreographer.getInstance()
                .postFrameCallbackDelayed(frameTimeNanos -> runnable.run(), delayMs);
    }

    /** @return 用户选择的标签切换器样式。 */
    public static int getStyle() {
        return ChromeSharedPreferences.getInstance()
                .readInt(PREF_TAB_SWITCHER_STYLE, DEFAULT_STYLE);
    }

    /** @return 实际生效的样式（竖向还没做，按上游样式处理）。 */
    public static int getEffectiveStyle() {
        int style = getStyle();
        return style == STYLE_HORIZONTAL || style == STYLE_HORIZONTAL_NO_REORDER
                ? STYLE_HORIZONTAL
                : STYLE_DEFAULT;
    }

    /** @return 当前样式是否允许把激活标签移动到模型末尾。 */
    public static boolean shouldReorderTabs() {
        return getStyle() != STYLE_HORIZONTAL_NO_REORDER;
    }

    /**
     * @return 横向普通标签卡片背景色：网页主题色通过当前深浅色模式判断时优先使用，
     *         否则沿用默认背景色。
     */
    public static @ColorInt int resolveHorizontalCardBackgroundColor(
            android.content.Context context,
            boolean isIncognito,
            boolean isTabGroup,
            @ColorInt int webThemeColor,
            @ColorInt int defaultColor) {
        if (!shouldUseHorizontalWebThemeColor(
                context, isIncognito, isTabGroup, webThemeColor)) {
            return defaultColor;
        }
        return org.chromium.ui.util.ColorUtils.getOpaqueColor(webThemeColor);
    }

    /**
     * @return 横向普通标签卡片文字颜色：使用网页主题色时按背景明暗选择对比色。
     */
    public static @ColorInt int resolveHorizontalCardForegroundColor(
            android.content.Context context,
            boolean isIncognito,
            boolean isTabGroup,
            @ColorInt int webThemeColor,
            @ColorInt int defaultColor) {
        if (!shouldUseHorizontalWebThemeColor(
                context, isIncognito, isTabGroup, webThemeColor)) {
            return defaultColor;
        }
        return getHorizontalThemeForegroundColor(webThemeColor);
    }

    /**
     * @return 横向普通标签卡片图标颜色：使用网页主题色时按背景明暗选择对比色。
     */
    public static ColorStateList resolveHorizontalCardForegroundTintList(
            android.content.Context context,
            boolean isIncognito,
            boolean isTabGroup,
            @ColorInt int webThemeColor,
            ColorStateList defaultTintList) {
        if (!shouldUseHorizontalWebThemeColor(
                context, isIncognito, isTabGroup, webThemeColor)) {
            return defaultTintList;
        }
        return ColorStateList.valueOf(getHorizontalThemeForegroundColor(webThemeColor));
    }

    public static boolean shouldUseHorizontalWebThemeColor(
            android.content.Context context,
            boolean isIncognito,
            boolean isTabGroup,
            @ColorInt int webThemeColor) {
        if (isIncognito
                || isTabGroup
                || getEffectiveStyle() != STYLE_HORIZONTAL
                || webThemeColor == android.graphics.Color.TRANSPARENT) {
            return false;
        }
        if (org.chromium.ui.util.ColorUtils.inNightMode(context)) {
            return org.chromium.ui.util.ColorUtils.getLightnessForColor(webThemeColor)
                    <= MAX_NIGHT_WEB_THEME_LIGHTNESS;
        }
        return !org.chromium.ui.util.ColorUtils.isThemeColorTooBright(webThemeColor);
    }

    private static @ColorInt int getHorizontalThemeForegroundColor(@ColorInt int webThemeColor) {
        return org.chromium.ui.util.ColorUtils.shouldUseLightForegroundOnBackground(webThemeColor)
                ? android.graphics.Color.WHITE
                : android.graphics.Color.BLACK;
    }

    /** @return 网页主题色；后台标签优先直接读取 WebContents，避免 Tab 缓存尚未同步。 */
    public static @ColorInt int getTabThemeColor(@Nullable Tab tab) {
        if (tab == null
                || tab.isIncognito()
                || !tab.isThemingAllowed()
                || tab.isNativePage()) {
            return TabState.UNSPECIFIED_THEME_COLOR;
        }
        @Nullable WebContents webContents = tab.getWebContents();
        final @ColorInt int webThemeColor =
                webContents != null
                        ? webContents.getThemeColor()
                        : TabState.UNSPECIFIED_THEME_COLOR;
        final @ColorInt int themeColor =
                webThemeColor != TabState.UNSPECIFIED_THEME_COLOR
                        ? webThemeColor
                        : tab.getThemeColor();
        return themeColor == TabState.UNSPECIFIED_THEME_COLOR
                ? TabState.UNSPECIFIED_THEME_COLOR
                : themeColor;
    }

    /** @return Hub 预览动画时长；默认样式保持上游时长。 */
    public static long getHubAnimationDurationMs() {
        return getEffectiveStyle() == STYLE_HORIZONTAL
                ? HUB_PREVIEW_DURATION_MS
                : 325L;
    }

    /** @return 这个容器是不是标签切换器网格（只有它受「标签切换器」设置影响）。 */
    public static boolean isGridTabSwitcher(int componentId) {
        return componentId == TabComponentId.GRID_TAB_SWITCHER;
    }

    /** @return 这个 RecyclerView 当前是不是横向堆叠布局。 */
    public static boolean isStackLayout(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return false;
        return recyclerView.getLayoutManager() instanceof AliceStackLayoutManager;
    }

    /** @return 该 View 是否属于横向牌堆，包括尚未直接挂到 RecyclerView 的阶段。 */
    public static boolean isInStackLayout(@Nullable View view) {
        if (view == null) return false;
        if (getEffectiveStyle() != STYLE_HORIZONTAL) return false;
        if (sStackCards.containsKey(view)) return true;
        ViewParent parent = view.getParent();
        while (parent != null) {
            if (parent instanceof RecyclerView recyclerView) {
                return isStackLayout(recyclerView);
            }
            parent = parent.getParent();
        }
        return false;
    }

    /** @return 列表可视区高度（去掉 padding）。 */
    private static int getContentHeight(RecyclerView recyclerView) {
        return getContentHeight(recyclerView, /* reserveToolbar= */ true);
    }

    private static int getContentHeight(
            RecyclerView recyclerView, boolean reserveToolbar) {
        int contentBottom =
                recyclerView.getHeight() - recyclerView.getPaddingBottom();
        @Nullable Activity activity =
                org.chromium.base.ContextUtils.activityFromContext(
                        recyclerView.getContext());
        final boolean aliceReserveCompactToolbar =
                reserveToolbar && isAliceCompactWindow(activity);
        if (aliceReserveCompactToolbar) {
            contentBottom -=
                    recyclerView
                            .getResources()
                            .getDimensionPixelSize(
                                    org.chromium.chrome.R.dimen.toolbar_height_no_shadow);
        }
        return Math.max(
                0,
                contentBottom - recyclerView.getPaddingTop());
    }

    /** @return 小窗牌堆需要整体下移的距离：实际扣除工具栏高度的一半。 */
    private static int getCompactToolbarHalfHeightPx(RecyclerView recyclerView) {
        @Nullable Activity activity =
                org.chromium.base.ContextUtils.activityFromContext(
                        recyclerView.getContext());
        if (!isAliceCompactWindow(activity)) return 0;
        final int fullContentHeight =
                getContentHeight(recyclerView, /* reserveToolbar= */ false);
        final int cardContentHeight =
                getContentHeight(recyclerView, /* reserveToolbar= */ true);
        return Math.max(
                0,
                (fullContentHeight - cardContentHeight) / 2);
    }

    /** @return 当前窗口是否比实际屏幕更窄或更矮；安卓小窗可能只缩短高度。 */
    @SuppressWarnings("deprecation")
    private static boolean isAliceCompactWindow(@Nullable Activity activity) {
        if (activity == null) return false;
        if (org.chromium.ui.UiUtils.isInMultiWindowOrNarrowWindow(activity)) {
            return true;
        }
        android.view.WindowManager windowManager = activity.getWindowManager();
        final Rect currentBounds = getCurrentWindowBoundsPx(activity);
        final int maximumWidthPx;
        final int maximumHeightPx;
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.R) {
            final Rect maximumBounds =
                    windowManager.getMaximumWindowMetrics().getBounds();
            maximumWidthPx = maximumBounds.width();
            maximumHeightPx = maximumBounds.height();
        } else {
            final android.util.DisplayMetrics realMetrics = new android.util.DisplayMetrics();
            windowManager.getDefaultDisplay().getRealMetrics(realMetrics);
            maximumWidthPx = realMetrics.widthPixels;
            maximumHeightPx = realMetrics.heightPixels;
        }
        if (maximumWidthPx <= 0 || maximumHeightPx <= 0) {
            return false;
        }
        return (long) currentBounds.width() * 100L
                        < (long) maximumWidthPx * 90L
                || (long) currentBounds.height() * 100L
                        < (long) maximumHeightPx * 90L;
    }

    /** @return 当前 App 窗口的真实边界；小窗不能回退到整块屏幕的 DisplayMetrics。 */
    @SuppressWarnings("deprecation")
    private static Rect getCurrentWindowBoundsPx(Activity activity) {
        final Rect bounds = new Rect();
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.R) {
            bounds.set(activity.getWindowManager().getCurrentWindowMetrics().getBounds());
            if (bounds.width() > 0 && bounds.height() > 0) return bounds;
        }
        final View decorView = activity.getWindow().getDecorView();
        if (decorView.getWidth() > 0 && decorView.getHeight() > 0) {
            bounds.set(0, 0, decorView.getWidth(), decorView.getHeight());
            return bounds;
        }
        decorView.getWindowVisibleDisplayFrame(bounds);
        if (bounds.width() > 0 && bounds.height() > 0) {
            bounds.set(0, 0, bounds.width(), bounds.height());
            return bounds;
        }
        final android.util.DisplayMetrics metrics = activity.getResources().getDisplayMetrics();
        bounds.set(0, 0, Math.max(1, metrics.widthPixels), Math.max(1, metrics.heightPixels));
        return bounds;
    }

    /** @return RecyclerView 当前实际可用的内容宽度（不含 padding）。 */
    private static int getRecyclerViewViewportWidth(RecyclerView recyclerView) {
        return Math.max(
                0,
                recyclerView.getWidth()
                        - recyclerView.getPaddingLeft()
                        - recyclerView.getPaddingRight());
    }

    /** @return RecyclerView 当前实际可用的内容高度（不含 padding）。 */
    private static int getRecyclerViewViewportHeight(RecyclerView recyclerView) {
        return Math.max(
                0,
                recyclerView.getHeight()
                        - recyclerView.getPaddingTop()
                        - recyclerView.getPaddingBottom());
    }

    /**
     * @return 卡片可用高度（px）：窗口内容区与 RecyclerView 实际可视区取较小值，
     *         避免某些小窗实现返回整屏窗口指标时卡片仍然过大。
     */
    private static int getCardAreaHeight(
            RecyclerView recyclerView, BrowserControlsStateProvider browserControls) {
        @Nullable Activity activity =
                org.chromium.base.ContextUtils.activityFromContext(
                        recyclerView.getContext());
        final int contentHeight =
                activity == null
                        ? getContentHeight(recyclerView, /* reserveToolbar= */ true)
                        : getFullWindowContentHeightPx(activity);
        final int cardAreaHeight;
        if (isAliceCompactWindow(activity)) {
            cardAreaHeight =
                    Math.max(
                            0,
                            contentHeight
                                    - recyclerView
                                            .getResources()
                                            .getDimensionPixelSize(
                                                    org.chromium.chrome.R.dimen
                                                            .toolbar_height_no_shadow));
        } else {
            // 整个窗口比原卡片祖容器多包含一条 Hub 工具栏；扣回固定工具栏高度以保持卡片原尺寸。
            final int aliceHubToolbarReserve =
                    activity != null
                            ? recyclerView
                                    .getResources()
                                    .getDimensionPixelSize(
                                            org.chromium.chrome.R.dimen
                                                    .toolbar_height_no_shadow)
                            : 0;
            cardAreaHeight =
                    Math.max(
                            0,
                            contentHeight
                                    - getVisibleBrowserControlsHeight(
                                            recyclerView, browserControls)
                                    - aliceHubToolbarReserve);
        }
        final int viewportHeight = getRecyclerViewViewportHeight(recyclerView);
        return viewportHeight > 0
                ? Math.min(cardAreaHeight, viewportHeight)
                : cardAreaHeight;
    }

    /** @return 整个窗口内容区高度，不依赖卡片祖容器高度。 */
    private static int getFullWindowContentHeightPx(Activity activity) {
        final Rect windowBounds = getCurrentWindowBoundsPx(activity);
        return Math.max(0, windowBounds.height() - getWindowSystemBarsHeightPx(activity));
    }

    /**
     * @return 横向卡片尺寸 [宽, 高]：先按实际可视区高度取固定比例，再按当前窗口的页面宽高比
     *         求宽度；宽度受实际可视区宽度等比约束，因此小窗和横屏小窗都会整体缩小。
     */
    private static int[] getCardSizePx(
            RecyclerView recyclerView,
            BrowserControlsStateProvider browserControls) {
        final int cardAreaHeight = getCardAreaHeight(recyclerView, browserControls);
        @Nullable Activity activity =
                org.chromium.base.ContextUtils.activityFromContext(
                        recyclerView.getContext());
        if (activity == null) {
            return new int[] {
                1, Math.max(1, Math.round(cardAreaHeight * CARD_HEIGHT_FRACTION))
            };
        }
        final float cardHeightFraction =
                isAliceCompactWindow(activity)
                        ? COMPACT_CARD_HEIGHT_FRACTION
                        : CARD_HEIGHT_FRACTION;
        float cardHeight = cardAreaHeight * cardHeightFraction;
        if (!isAliceCompactWindow(activity)) {
            final int hairlineHeightPx =
                    recyclerView
                            .getResources()
                            .getDimensionPixelSize(
                                    org.chromium.chrome.R.dimen.toolbar_hairline_height);
            cardHeight += hairlineHeightPx * 0.5f;
        }
        int cardHeightPx = Math.max(1, Math.round(cardHeight));
        final int viewportHeight = getRecyclerViewViewportHeight(recyclerView);
        if (viewportHeight > 0) {
            cardHeightPx =
                    Math.min(
                            cardHeightPx,
                            Math.max(
                                    1,
                                    Math.round(viewportHeight * cardHeightFraction)));
        }

        final android.content.res.Resources resources = activity.getResources();
        final int cardMarginPx =
                resources.getDimensionPixelSize(R.dimen.tab_grid_card_margin);
        final int headerHeightPx =
                resources.getDimensionPixelSize(R.dimen.tab_grid_card_header_height);
        final int thumbnailMarginPx =
                resources.getDimensionPixelSize(R.dimen.tab_grid_card_thumbnail_margin);
        final int verticalInsetsPx =
                headerHeightPx + 2 * cardMarginPx + thumbnailMarginPx;
        final int horizontalInsetsPx = 2 * (cardMarginPx + thumbnailMarginPx);
        final Rect windowBounds = getCurrentWindowBoundsPx(activity);
        final int viewportWidth = getRecyclerViewViewportWidth(recyclerView);
        final int windowWidthPx =
                Math.max(
                        1,
                        viewportWidth > 0
                                ? Math.min(windowBounds.width(), viewportWidth)
                                : windowBounds.width());
        final int chromeHeightPx = getWindowChromeHeightPx(activity);
        final int inferredWindowHeightPx =
                viewportHeight > 0
                        ? viewportHeight + chromeHeightPx
                        : windowBounds.height();
        final int effectiveWindowHeightPx =
                Math.max(
                        1,
                        windowBounds.height() > 0
                                ? Math.min(windowBounds.height(), inferredWindowHeightPx)
                                : inferredWindowHeightPx);
        final float aspectRatio =
                Math.max(
                        0.01f,
                        computePageAspectRatio(
                                windowWidthPx, effectiveWindowHeightPx, chromeHeightPx));
        int contentHeightPx = Math.max(1, cardHeightPx - verticalInsetsPx);
        int contentWidthPx = Math.max(1, (int) Math.ceil(contentHeightPx * aspectRatio));

        final int maxCardWidthPx =
                Math.max(
                        1,
                        Math.min(
                                windowWidthPx,
                                Math.max(
                                        horizontalInsetsPx + 1,
                                        Math.round(windowWidthPx * cardHeightFraction))));
        final int maxContentWidthPx = Math.max(1, maxCardWidthPx - horizontalInsetsPx);
        if (contentWidthPx > maxContentWidthPx) {
            contentWidthPx = maxContentWidthPx;
            contentHeightPx = Math.max(1, (int) Math.floor(contentWidthPx / aspectRatio));
            cardHeightPx = contentHeightPx + verticalInsetsPx;
        }
        final int cardWidthPx = Math.max(1, contentWidthPx + horizontalInsetsPx);
        return new int[] {cardWidthPx, cardHeightPx};
    }

    /** @return 卡片高度（px）：不含顶部工具栏和底部控制栏。 */
    public static int getCardHeightPx(
            RecyclerView recyclerView, BrowserControlsStateProvider browserControls) {
        return getCardSizePx(recyclerView, browserControls)[1];
    }

    /**
     * @return 卡片宽度（px）：按窗口（App 窗口）的宽高比算，也就是「窗口高矮比例」，
     *         卡片形状和窗口一致；显式传入高度时仍沿用同一比例。
     */
    public static int getCardWidthPx(
            Activity activity,
            int cardHeightPx,
            BrowserControlsStateProvider browserControls) {
        return getCardWidthPxFromHeight(activity, cardHeightPx, browserControls);
    }

    public static int getCardWidthPx(
            RecyclerView recyclerView, BrowserControlsStateProvider browserControls) {
        return getCardSizePx(recyclerView, browserControls)[0];
    }

    private static int getCardWidthPxFromHeight(
            Activity activity,
            int cardHeightPx,
            BrowserControlsStateProvider browserControls) {
        final android.content.res.Resources resources = activity.getResources();
        final int cardMarginPx =
                resources.getDimensionPixelSize(R.dimen.tab_grid_card_margin);
        final int headerHeightPx =
                resources.getDimensionPixelSize(R.dimen.tab_grid_card_header_height);
        final int thumbnailMarginPx =
                resources.getDimensionPixelSize(R.dimen.tab_grid_card_thumbnail_margin);
        final int verticalInsetsPx =
                headerHeightPx + 2 * cardMarginPx + thumbnailMarginPx;
        final int horizontalInsetsPx = 2 * (cardMarginPx + thumbnailMarginPx);
        final int contentHeightPx = Math.max(1, cardHeightPx - verticalInsetsPx);
        final int contentWidthPx =
                (int) Math.ceil(contentHeightPx * getPageAspectRatio(activity, browserControls));
        return Math.max(1, contentWidthPx + horizontalInsetsPx);
    }

    /** @return 网页内容区的宽高比（不含顶部工具栏和底部控制栏）。 */
    public static float getPageAspectRatio(
            Activity activity, BrowserControlsStateProvider browserControls) {
        final Rect windowBounds = getCurrentWindowBoundsPx(activity);
        return computePageAspectRatio(
                windowBounds.width(),
                windowBounds.height(),
                getWindowChromeHeightPx(activity));
    }

    private static float computePageAspectRatio(
            int windowWidth, int windowHeight, int chromeHeight) {
        final int pageHeight = windowHeight - chromeHeight;
        if (windowWidth <= 0 || pageHeight <= 0) return 0.5f;
        return (float) windowWidth / pageHeight;
    }

    /** @return 状态栏、工具栏、hairline 和系统导航栏占用的总高度。 */
    private static int getWindowChromeHeightPx(Activity activity) {
        android.content.res.Resources resources = activity.getResources();
        int toolbarHeight =
                resources.getDimensionPixelSize(
                        org.chromium.chrome.R.dimen.toolbar_height_no_shadow);
        int hairlineHeight =
                resources.getDimensionPixelSize(
                        org.chromium.chrome.R.dimen.toolbar_hairline_height);
        return getWindowSystemBarsHeightPx(activity)
                + toolbarHeight
                + hairlineHeight;
    }

    /** @return 状态栏和系统导航栏占用的总高度。 */
    private static int getWindowSystemBarsHeightPx(Activity activity) {
        final View rootView = activity.getWindow().getDecorView();
        int navigationBarHeight = 0;
        @Nullable View navigationBar =
                rootView.findViewById(org.chromium.chrome.R.id.edge_to_edge_bottom_chin);
        if (navigationBar != null) {
            navigationBarHeight = navigationBar.getHeight();
        }
        int statusBarHeight = 0;
        WindowInsetsCompat insets = ViewCompat.getRootWindowInsets(rootView);
        if (insets != null) {
            statusBarHeight =
                    insets.getInsets(
                                    WindowInsetsCompat.Type.statusBars()
                                            | WindowInsetsCompat.Type.displayCutout())
                            .top;
            navigationBarHeight =
                    Math.max(
                            navigationBarHeight,
                            insets.getInsets(
                                            WindowInsetsCompat.Type.navigationBars()
                                                    | WindowInsetsCompat.Type
                                                            .mandatorySystemGestures()
                                                    | WindowInsetsCompat.Type.tappableElement())
                                    .bottom);
        }
        if (org.chromium.ui.UiUtils.isInMultiWindowOrNarrowWindow(activity)) {
            navigationBarHeight = 0;
        }
        return statusBarHeight + navigationBarHeight;
    }

    /** @return 当前实际占用网页高度的顶部和底部浏览器控制栏。 */
    private static int getVisibleBrowserControlsHeight(
            RecyclerView recyclerView, BrowserControlsStateProvider browserControls) {
        final int topControlsHeight =
                Math.max(0, browserControls.getTopControlsHeight());
        final int hairlineHeight =
                recyclerView
                        .getResources()
                        .getDimensionPixelSize(
                                org.chromium.chrome.R.dimen.toolbar_hairline_height);
        final int bottomControlsHeight =
                Math.max(0, browserControls.getBottomControlsHeight() - hairlineHeight);
        return topControlsHeight + bottomControlsHeight;
    }

    /** 与参考 HTML 一致：按相对中心卡距离计算非线性缩放。 */
    private static float getScaleForDistance(float distance) {
        float scale = 1f;
        if (distance > 0) {
            scale =
                    1f
                            + distance * RIGHT_SCALE_LINEAR
                            + distance
                                    * RIGHT_SCALE_AMPLITUDE;
        } else if (distance < 0) {
            final float leftDistance = -distance;
            final float fourthRoot =
                    (float) Math.sqrt(Math.sqrt(leftDistance));
            scale = 1f - leftDistance * fourthRoot * 0.02f;
        }
        return Math.max(MIN_SCALE, Math.min(MAX_SCALE, scale));
    }

    /** @return 卡片相对中心卡的横向位移，左侧紧凑、右侧大跨度，并贴合屏幕左边缘。 */
    private static float getTranslationForDistance(
            float distance,
            int viewportWidth,
            int cardWidthPx,
            float scale,
            int cardInsetPx) {
        float translation;
        if (distance >= 0) {
            translation =
                    cardWidthPx
                            * (distance * RIGHT_OFFSET_LINEAR_FRACTION
                                    + distance
                                            * distance
                                            * RIGHT_OFFSET_QUADRATIC_FRACTION);
        } else {
            final float firstGapProgress = Math.min(1f, -distance);
            translation =
                    -firstGapProgress * cardWidthPx * FIRST_LEFT_OFFSET_FRACTION;
            if (distance < -1f) {
                translation +=
                        (distance + 1f) * cardWidthPx * LEFT_OFFSET_FRACTION;
            }
        }
        final float leftEdgeTranslation =
                -viewportWidth / 2f + cardWidthPx * scale / 2f - cardInsetPx;
        return distance < 0 ? Math.max(translation, leftEdgeTranslation) : translation;
    }

    /** @return 指定索引在当前滚动进度下的屏幕左边位置。 */
    private static int getCardLeftPx(
            float progress,
            int position,
            int viewportWidth,
            int cardWidthPx,
            int cardInsetPx) {
        return getCardLeftPx(
                position - progress, viewportWidth, cardWidthPx, cardInsetPx);
    }

    private static int getCardLeftPx(
            float distance, int viewportWidth, int cardWidthPx, int cardInsetPx) {
        final float scale = getScaleForDistance(distance);
        final float translation =
                getTranslationForDistance(
                        distance, viewportWidth, cardWidthPx, scale, cardInsetPx);
        return Math.round((viewportWidth - cardWidthPx) / 2f + translation);
    }

    /** @return 卡片居中时的左边位置。 */
    private static int getCurrentCardScreenLeftPx(int parentWidth, int cardWidthPx) {
        return Math.max(0, (parentWidth - cardWidthPx) / 2);
    }

    /** @return 当前卡片居中时的滚动偏移。 */
    public static int getCardLeftPx(
            BrowserControlsStateProvider browserControls,
            RecyclerView recyclerView) {
        if (recyclerView.getAdapter() == null) return 0;
        final int itemCount = recyclerView.getAdapter().getItemCount();
        if (itemCount <= 0) return 0;
        final int cardWidthPx = getCardWidthPx(recyclerView, browserControls);
        return getCurrentCardScreenLeftPx(recyclerView.getWidth(), cardWidthPx);
    }

    /**
     * 装上横向牌堆滚动实现。所有卡片位置由自定义 LayoutManager 统一计算，不使用负 ItemDecoration。
     *
     * @param recyclerView 标签列表的 RecyclerView。
     * @param browserControls 用于计算卡片可用高度。
     * @param onLayoutCompleted 布局完成后的回调。
     */
    public static void setUp(
            RecyclerView recyclerView,
            BrowserControlsStateProvider browserControls,
            @Nullable Runnable onLayoutCompleted) {
        tearDown(recyclerView);
        final int previousOverScrollMode = recyclerView.getOverScrollMode();
        sPreviousOverScrollModes.put(recyclerView, previousOverScrollMode);
        recyclerView.setOverScrollMode(View.OVER_SCROLL_NEVER);
        sPreviousHorizontalPaddings.put(
                recyclerView,
                new int[] {
                    recyclerView.getPaddingStart(), recyclerView.getPaddingEnd()
                });
        recyclerView.setPaddingRelative(
                0,
                recyclerView.getPaddingTop(),
                0,
                recyclerView.getPaddingBottom());
        AliceStackLayoutManager layoutManager =
                new AliceStackLayoutManager(
                        recyclerView, browserControls, onLayoutCompleted);
        recyclerView.setLayoutManager(layoutManager);
        // 横向卡片较复杂，显示时保留一圈 ViewHolder，避免反复滚动时重新 inflate。
        recyclerView.setItemViewCacheSize(VISIBLE_VIEW_CACHE_SIZE);
        recyclerView.setChildDrawingOrderCallback(layoutManager::getChildDrawingOrder);
        RecyclerView.OnScrollListener snapListener =
                new RecyclerView.OnScrollListener() {
                    @Override
                    public void onScrollStateChanged(RecyclerView recyclerView, int newState) {
                        if (newState == RecyclerView.SCROLL_STATE_DRAGGING) {
                            layoutManager.onDragStarted();
                        } else if (newState == RecyclerView.SCROLL_STATE_IDLE) {
                            layoutManager.snapToNearestCard();
                        }
                    }
                };
        layoutManager.mSnapListener = snapListener;
        recyclerView.addOnScrollListener(snapListener);
        RecyclerView.OnItemTouchListener interactionListener =
                new RecyclerView.OnItemTouchListener() {
                    @Override
                    public boolean onInterceptTouchEvent(
                            RecyclerView recyclerView, android.view.MotionEvent event) {
                        int action = event.getActionMasked();
                        if (action == android.view.MotionEvent.ACTION_DOWN) {
                            layoutManager.onUserInteractionStarted();
                        } else if (action == android.view.MotionEvent.ACTION_UP
                                || action == android.view.MotionEvent.ACTION_CANCEL) {
                            layoutManager.onUserInteractionEnded();
                        }
                        return false;
                    }

                    @Override
                    public void onTouchEvent(
                            RecyclerView recyclerView, android.view.MotionEvent event) {
                        int action = event.getActionMasked();
                        if (action == android.view.MotionEvent.ACTION_UP
                                || action == android.view.MotionEvent.ACTION_CANCEL) {
                            layoutManager.onUserInteractionEnded();
                        }
                    }

                    @Override
                    public void onRequestDisallowInterceptTouchEvent(boolean disallowIntercept) {}
                };
        layoutManager.mInteractionListener = interactionListener;
        recyclerView.addOnItemTouchListener(interactionListener);
        recyclerView.requestLayout();
    }

    /** 隐藏后只保留当前标签附近的卡片视图，减少协调器常驻内存。 */
    public static void trimViewCacheForHiddenSwitcher(RecyclerView recyclerView) {
        if (!isStackLayout(recyclerView)) return;
        recyclerView.setItemViewCacheSize(HIDDEN_VIEW_CACHE_SIZE);
    }

    /** 重新显示横向牌堆时恢复显示期间的 ViewHolder 缓存。 */
    public static void restoreViewCacheForVisibleSwitcher(RecyclerView recyclerView) {
        if (!isStackLayout(recyclerView)) return;
        recyclerView.setItemViewCacheSize(VISIBLE_VIEW_CACHE_SIZE);
    }

    /** 更新上滑关闭时左侧卡片的挤压滚动。 */
    public static void updateSwipePush(
            @Nullable RecyclerView recyclerView,
            int anchorPosition,
            float pushProgress,
            boolean active) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.setSwipePush(anchorPosition, pushProgress, active);
        }
    }

    /** 在 RecyclerView 处理触摸前记录斜上滑意图。 */
    public static boolean onStackPreTouch(
            @Nullable RecyclerView recyclerView, android.view.MotionEvent event) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            return stackLayoutManager.onPreTouchEvent(event);
        }
        return false;
    }

    /** 触摸按下时无条件停止扩张、惯性和回弹动画。 */
    public static void stopEdgeMotionForTouchDown(
            @Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.stopEdgeMotionForTouchDown();
        }
    }

    /** 标记长按拖拽排序状态，并避免拖拽结束时按甩动速度跨过多张卡片。 */
    public static void setStackDragActive(
            @Nullable RecyclerView recyclerView,
            boolean active,
            @Nullable View selectedView) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.setStackDragActive(active, selectedView);
        }
    }

    /** 记录拖拽结束后的落点，收缩动画结束后把该卡片吸附到中心。 */
    public static void setStackDragTarget(
            @Nullable RecyclerView recyclerView, int position) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.setStackDragTarget(position);
        }
    }

    /** 排序过程中 ViewHolder 被复用时，同步新的 itemView 和子 View 顺序。 */
    public static void updateStackDragSelectedView(
            @Nullable RecyclerView recyclerView, @Nullable View selectedView) {
        if (recyclerView == null || selectedView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.updateStackDragSelectedView(selectedView);
        }
    }

    /** 按横向牌堆的实际绘制层级和缩放边界查找触摸目标。 */
    public static @Nullable View findStackChildUnder(
            @Nullable RecyclerView recyclerView, float x, float y) {
        if (recyclerView == null) return null;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            return stackLayoutManager.findStackChildUnder(x, y);
        }
        return null;
    }

    /** 记录其他卡片当前位置，供下一次排序交换时做柔和让位动画。 */
    public static void prepareReorderAvoidance(
            @Nullable RecyclerView recyclerView, View selectedView) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.prepareReorderAvoidance(selectedView);
        }
    }

    /** 在真实 ACTION_UP 处理完成后立即接管为吸附动画。 */
    public static void startPredictiveSnap(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.beginPredictiveSnap();
        }
    }

    /** @return 当前手势是否应按斜上滑处理。 */
    public static boolean isDiagonalUpSwipeCandidate(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        return layoutManager instanceof AliceStackLayoutManager stackLayoutManager
                && stackLayoutManager.isDiagonalUpSwipeCandidate();
    }

    /** @return 本手势是否已经先横向滚动，因此不能再进入上滑关闭。 */
    public static boolean shouldBlockUpSwipeAfterHorizontalDrag(
            @Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        return layoutManager instanceof AliceStackLayoutManager stackLayoutManager
                && stackLayoutManager.shouldBlockUpSwipeAfterHorizontalDrag();
    }

    /** 只放行一次横向方向位，让 ItemTouchHelper 进入 swipe；随后仍按仅上滑处理。 */
    public static boolean consumeDiagonalUpSwipeDirectionBypass(
            @Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        return layoutManager instanceof AliceStackLayoutManager stackLayoutManager
                && stackLayoutManager.consumeDiagonalUpSwipeDirectionBypass();
    }

    /** @return 当前手势是否达到快速斜上滑关闭条件。 */
    public static boolean shouldCommitFastUpSwipe(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        return layoutManager instanceof AliceStackLayoutManager stackLayoutManager
                && stackLayoutManager.shouldCommitFastUpSwipe();
    }

    /** @return 快速上滑兜底使用的最小距离（px）。 */
    public static float getFastSwipeMinDistancePx(RecyclerView recyclerView) {
        return FAST_SWIPE_MIN_DISTANCE_DP
                * recyclerView.getResources().getDisplayMetrics().density;
    }

    /** 松手飞出时继续推进上滑挤压进度。 */
    public static boolean updateSwipeReplacement(
            @Nullable RecyclerView recyclerView,
            int anchorPosition,
            float swipeProgress) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.updateSwipeReplacement(anchorPosition, swipeProgress);
            return true;
        }
        return false;
    }

    /** 飞出结束后从列表移除标签，并结束同一条挤压动画状态。 */
    public static boolean finishSwipeReplacementAndThen(
            @Nullable RecyclerView recyclerView,
            int anchorPosition,
            int tabId,
            @Nullable Runnable onComplete) {
        if (recyclerView == null || anchorPosition == RecyclerView.NO_POSITION) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.finishSwipeReplacementAndThen(
                    anchorPosition, tabId, onComplete);
            return true;
        }
        return false;
    }

    /** ItemTouchHelper 绘制前读取补位卡片的当前水平位移。 */
    public static float getSwipeFillTranslationX(
            @Nullable RecyclerView recyclerView, @Nullable View child) {
        if (recyclerView == null || child == null) return 0f;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        return layoutManager instanceof AliceStackLayoutManager stackLayoutManager
                ? stackLayoutManager.getSwipeFillTranslationX(child)
                : 0f;
    }

    /** ItemTouchHelper 覆盖 translationX 后，把补位动画的当前帧写回卡片。 */
    public static void restoreSwipeFillTranslationX(
            @Nullable RecyclerView recyclerView,
            @Nullable View child,
            float translationX) {
        if (recyclerView == null || child == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.restoreSwipeFillTranslationX(child, translationX);
        }
    }

    public static int getFirstVisibleItemPosition(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return RecyclerView.NO_POSITION;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            return stackLayoutManager.findFirstVisibleItemPosition();
        }
        return layoutManager instanceof LinearLayoutManager linearLayoutManager
                ? linearLayoutManager.findFirstVisibleItemPosition()
                : RecyclerView.NO_POSITION;
    }

    public static void scrollToPositionWithOffset(
            @Nullable RecyclerView recyclerView, int position, int offset) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.scrollToPositionWithOffset(position, offset);
        } else if (layoutManager instanceof LinearLayoutManager linearLayoutManager) {
            linearLayoutManager.scrollToPositionWithOffset(position, offset);
        }
    }

    public static int getLastVisibleItemPosition(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return RecyclerView.NO_POSITION;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            return stackLayoutManager.findLastVisibleItemPosition();
        }
        return layoutManager instanceof LinearLayoutManager linearLayoutManager
                ? linearLayoutManager.findLastVisibleItemPosition()
                : RecyclerView.NO_POSITION;
    }

    public static int getFirstCompletelyVisibleItemPosition(
            @Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return RecyclerView.NO_POSITION;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            return stackLayoutManager.findFirstCompletelyVisibleItemPosition();
        }
        return layoutManager instanceof LinearLayoutManager linearLayoutManager
                ? linearLayoutManager.findFirstCompletelyVisibleItemPosition()
                : RecyclerView.NO_POSITION;
    }

    public static int getLastCompletelyVisibleItemPosition(
            @Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return RecyclerView.NO_POSITION;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            return stackLayoutManager.findLastCompletelyVisibleItemPosition();
        }
        return layoutManager instanceof LinearLayoutManager linearLayoutManager
                ? linearLayoutManager.findLastCompletelyVisibleItemPosition()
                : RecyclerView.NO_POSITION;
    }

    /** 点击发生时冻结补位，保留卡片当前屏幕位置。 */
    public static boolean finishSwipeFillForTap(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        return layoutManager instanceof AliceStackLayoutManager stackLayoutManager
                && stackLayoutManager.finishSwipeFillForTap();
    }

    /** 上滑未达到关闭阈值或手势结束时清理挤压状态。 */
    public static void onSwipeCleared(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.clearSwipePushUnlessCommitted();
        }
    }

    /** super 处理完真实松手事件后，确保交互状态和吸附不会再被旧手势卡住。 */
    public static void onStackTouchFinished(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.onUserInteractionEnded();
        }
    }

    /** 撤销关闭后，把牌堆恢复到真实插入位置。 */
    public static boolean restoreSwipeUndoPosition(
            @Nullable RecyclerView recyclerView, int position) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (!(layoutManager instanceof AliceStackLayoutManager stackLayoutManager)) {
            return false;
        }
        stackLayoutManager.restoreSwipeUndoPosition(position);
        return true;
    }

    /** 点击卡片时立即启动中心卡缩放和左右邻卡避让。 */
    public static boolean animateNeighborAvoidance(
            @Nullable RecyclerView recyclerView, int focusedPosition) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (!(layoutManager instanceof AliceStackLayoutManager stackLayoutManager)) {
            return false;
        }
        stackLayoutManager.animateNeighborAvoidance(focusedPosition);
        return true;
    }

    public static void resetAfterHiding(RecyclerView recyclerView) {
        if (recyclerView.getLayoutManager() instanceof AliceStackLayoutManager stack) {
            stack.resetAfterHiding();
        }
    }

    public static boolean isStackEntering(View card) {
        return card.getParent() instanceof RecyclerView recyclerView
                && recyclerView.getLayoutManager() instanceof AliceStackLayoutManager stack
                && stack.mEnterFocusPosition != RecyclerView.NO_POSITION;
    }

    /** 重新进入 Hub 时强制把当前标签所在的最后一张卡重置到中心。 */
    public static boolean resetToLastCard(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (!(layoutManager instanceof AliceStackLayoutManager stackLayoutManager)) {
            return false;
        }
        stackLayoutManager.resetToLastCard();
        return true;
    }

    /** 把指定的标签卡滚动到中心。 */
    public static boolean resetToCard(@Nullable RecyclerView recyclerView, int position) {
        if (recyclerView == null) return false;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (!(layoutManager instanceof AliceStackLayoutManager stackLayoutManager)) {
            return false;
        }
        stackLayoutManager.resetToCard(position);
        return true;
    }

    /** 卸载横向堆叠样式（切回「默认」样式之前调用）。 */
    public static void tearDown(@Nullable RecyclerView recyclerView) {
        if (recyclerView == null) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (layoutManager instanceof AliceStackLayoutManager stackLayoutManager) {
            stackLayoutManager.shutdown();
        }
        recyclerView.setChildDrawingOrderCallback(null);
        recyclerView.stopScroll();
        Integer previousOverScrollMode = sPreviousOverScrollModes.remove(recyclerView);
        if (previousOverScrollMode != null) {
            recyclerView.setOverScrollMode(previousOverScrollMode);
        }
        int[] previousHorizontalPadding = sPreviousHorizontalPaddings.remove(recyclerView);
        if (previousHorizontalPadding != null) {
            recyclerView.setPaddingRelative(
                    previousHorizontalPadding[0],
                    recyclerView.getPaddingTop(),
                    previousHorizontalPadding[1],
                    recyclerView.getPaddingBottom());
        }
        for (int i = 0; i < recyclerView.getChildCount(); i++) {
            View child = recyclerView.getChildAt(i);
            if (child == null) continue;
            resetCardTransform(child);
        }
    }

    /** 清理横向动画留下的 View 变换，避免回收后污染默认样式。 */
    public static void resetCardTransform(@Nullable View child) {
        if (child == null) return;
        sStackCards.remove(child);
        child.animate().cancel();
        resetChildTransform(child);
        child.setPivotX(child.getWidth() / 2f);
        child.setPivotY(child.getHeight() / 2f);
    }

    /** 按相对中心卡的距离更新缩放。 */
    public static void applyStackScales(RecyclerView recyclerView) {
        if (!isStackLayout(recyclerView)) return;
        RecyclerView.LayoutManager layoutManager = recyclerView.getLayoutManager();
        if (!(layoutManager instanceof AliceStackLayoutManager stackLayoutManager)) return;
        for (int i = 0; i < recyclerView.getChildCount(); i++) {
            View child = recyclerView.getChildAt(i);
            if (child == null) continue;
            if (stackLayoutManager.isTapAnimating(child)
                    || stackLayoutManager.isSwipeFillAnimating(child)) {
                continue;
            }
            final int position = recyclerView.getChildAdapterPosition(child);
            if (position == RecyclerView.NO_POSITION) continue;
            applyChildTransform(
                    child,
                    stackLayoutManager.getEffectiveDistance(position));
        }
    }

    private static void applyChildTransform(View child, float distance) {
        final float scale = getScaleForDistance(distance);
        child.setPivotX(child.getWidth() / 2f);
        child.setPivotY(child.getHeight() / 2f);
        child.setScaleX(scale);
        child.setScaleY(scale);
        child.setTranslationX(0f);
    }

    private static void resetChildTransform(View child) {
        child.setScaleX(1f);
        child.setScaleY(1f);
        child.setTranslationX(0f);
        child.setTranslationY(0f);
        child.setTranslationZ(0f);
    }

    /** 一次虚拟删除及其真实关闭回调。 */
    private static final class AliceSwipeDismissal {
        int position;
        int tabId;
        @Nullable Runnable completion;
        boolean releaseAnimationStarted;
        boolean committed;
        boolean targetShifted;

        AliceSwipeDismissal(int position, int tabId) {
            this.position = position;
            this.tabId = tabId;
        }
    }

    /** 用中心卡进度驱动整组卡片布局。 */
    private static final class AliceStackLayoutManager extends RecyclerView.LayoutManager
            implements ItemTouchHelper.ViewDropHandler {
        private final RecyclerView mRecyclerView;
        private RecyclerView.@Nullable OnScrollListener mSnapListener;
        private RecyclerView.@Nullable OnItemTouchListener mInteractionListener;
        private final BrowserControlsStateProvider mBrowserControls;
        private @Nullable Runnable mOnLayoutCompleted;
        private final Runnable mTapStarter = this::startTapAnimationNow;
        private final Runnable mEnterStarter = this::startEnterAnimationNow;
        private final float mDensity;

        private int mCachedWidth = -1;
        private int mCachedHeight = -1;
        private int mCachedWindowWidth = -1;
        private int mCachedWindowHeight = -1;
        private int mCachedTopControlsHeight = -1;
        private int mCachedBottomControlsHeight = -1;
        private int mCachedPaddingTop = -1;
        private int mCachedPaddingBottom = -1;
        private int mCachedCardWidthPx;
        private int mCachedCardHeightPx;
        private int mCachedCardInsetPx;
        private int mCachedTopPx;

        private float mProgress;
        private boolean mPendingScroll;
        private int mPendingPosition = RecyclerView.NO_POSITION;
        private boolean mDidInitialLayout;
        private boolean mUserInteractionActive;
        private final int mTouchSlop;
        private float mTouchDownX;
        private float mTouchDownY;
        private long mTouchDownTime;
        private long mLastMoveTime;
        private float mLastMoveY;
        private boolean mDiagonalSwipeCandidate;
        private boolean mDiagonalDirectionBypassPending;
        private boolean mHorizontalDragStarted;
        private boolean mStackDragActive;
        private @Nullable View mReorderSelectedView;
        private int[] mChildDrawingOrder = new int[0];
        private int mDrawingOrderCount;
        private float mReorderExpansionProgress;
        private @Nullable ValueAnimator mReorderAnimator;
        private final WeakHashMap<View, Integer> mReorderAvoidanceStartLefts =
                new WeakHashMap<>();
        private final WeakHashMap<View, Boolean> mReorderAvoidingViews = new WeakHashMap<>();
        private final WeakHashMap<View, Integer> mReorderAvoidanceGenerations =
                new WeakHashMap<>();
        private int mReorderAvoidanceGeneration;
        private @Nullable VelocityTracker mTouchVelocityTracker;
        private float mLastHorizontalVelocityPxPerMs;
        private float mLastReleaseVelocityPxPerMs;
        private float mPredictedSnapProgress;
        private boolean mHasPredictedSnapProgress;
        private boolean mEdgeBounceRequested;
        private boolean mEdgeDragOverscrollAllowed;
        private boolean mInterruptedEdgeDragActive;
        private float mInterruptedEdgeDragProgressRemaining;
        private float mInterruptedEdgeDragTravelPxRemaining;
        private boolean mPredictiveSnapRequested;
        private boolean mSnapPending;
        private @Nullable ValueAnimator mEdgeMotionAnimator;
        private @Nullable ValueAnimator mEdgeBounceAnimator;
        private int mSwipePushAnchor = RecyclerView.NO_POSITION;
        private float mSwipePushProgress;
        private boolean mSwipePushActive;
        private boolean mSwipeCommitted;
        private int mDismissingPosition = RecyclerView.NO_POSITION;
        private boolean mSwipeReplacementActive;
        private boolean mSwipeVirtualTargetActive;
        private float mSwipeReplacementStartProgress;
        private float mSwipeReplacementTargetProgress;
        private final ArrayList<AliceSwipeDismissal> mSwipeDismissals = new ArrayList<>();
        private boolean mSwipeReplacementCompletionInProgress;
        private boolean mSwipeAwaitingDataRemoval;
        private boolean mSwipeUndoOffsetValid;
        private float mSwipeUndoRelativeOffset;
        private int mSwipeUndoRestoredPosition = RecyclerView.NO_POSITION;
        private float mSwipeUndoAvoidanceProgress;
        private boolean mSwipeUndoAvoidRight;
        private float mSwipeUndoDropProgress;
        private @Nullable View mSwipeUndoRestoredView;
        private @Nullable ValueAnimator mSwipeUndoAnimator;
        private final SparseArray<Float> mSwipeFillStartDistances = new SparseArray<>();
        private @Nullable ValueAnimator mSwipeFillAnimator;
        private float mSwipeFillProgress;
        private boolean mSwipeFillPending;
        private boolean mSwipeFillFrozen;
        private int mTapFocusPosition = RecyclerView.NO_POSITION;
        private @Nullable View mTapFocusView;
        private @Nullable ValueAnimator mTapAnimator;
        private int mEnterFocusPosition = RecyclerView.NO_POSITION;
        private @Nullable ValueAnimator mEnterAnimator;
        private final ViewTreeObserver.OnPreDrawListener mStartEnterAnimationOnPreDraw =
                this::startEnterAnimationOnPreDraw;
        private boolean mEnterAnimationPreDrawRegistered;
        private final WeakHashMap<View, Boolean> mTapAnimatingViews = new WeakHashMap<>();
        private RecyclerView.@Nullable ItemAnimator mSavedItemAnimator;
        private RecyclerView.@Nullable ItemAnimator mSwipeSavedItemAnimator;
        private boolean mSwipeItemAnimatorRestorePending;
        private RecyclerView.@Nullable ItemAnimator mReorderSavedItemAnimator;
        private final Runnable mSnapRunnable = this::performSnap;
        private final Runnable mSnapAfterRemoval = this::snapToNearestCard;
        private final Runnable mTapResetRunnable = this::resetTapAnimationIfNotEntering;
        private final Runnable mSwipeClearRunnable =
                () -> {
                    if (mSwipeCommitted) return;
                    setSwipePush(RecyclerView.NO_POSITION, 0f, false);
                    snapToNearestCard();
                };

        AliceStackLayoutManager(
                RecyclerView recyclerView,
                BrowserControlsStateProvider browserControls,
                @Nullable Runnable onLayoutCompleted) {
            super();
            mRecyclerView = recyclerView;
            mBrowserControls = browserControls;
            mOnLayoutCompleted = onLayoutCompleted;
            mDensity = recyclerView.getResources().getDisplayMetrics().density;
            mTouchSlop =
                    android.view.ViewConfiguration.get(recyclerView.getContext())
                            .getScaledTouchSlop();
        }

        @Override
        public void onItemsAdded(
                RecyclerView recyclerView, int positionStart, int itemCount) {
            super.onItemsAdded(recyclerView, positionStart, itemCount);
            shiftSwipeDismissalsForInsertion(positionStart, itemCount);
            mDrawingOrderCount = 0;
        }

        @Override
        public void onItemsRemoved(
                RecyclerView recyclerView, int positionStart, int itemCount) {
            super.onItemsRemoved(recyclerView, positionStart, itemCount);
            shiftSwipeDismissalsForRemoval(positionStart, itemCount);
            mDrawingOrderCount = 0;
            if (!mSwipeAwaitingDataRemoval) return;
            mSwipeAwaitingDataRemoval = false;
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mSnapPending = false;
            final int remainingItemCount = getCurrentAdapterItemCount();
            mProgress =
                    remainingItemCount == 0
                            ? 0f
                            : clampProgress(mProgress, remainingItemCount);
            mPendingScroll = false;
            mPendingPosition = RecyclerView.NO_POSITION;
            mRecyclerView.requestLayout();
            mRecyclerView.post(mSnapAfterRemoval);
        }

        @Override
        public void onItemsMoved(
                RecyclerView recyclerView, int from, int to, int itemCount) {
            super.onItemsMoved(recyclerView, from, to, itemCount);
            remapSwipeDismissalsForMove(from, to);
            mDrawingOrderCount = 0;
        }

        @Override
        public void onLayoutChildren(RecyclerView.Recycler recycler, RecyclerView.State state) {
            final int itemCount = state.getItemCount();
            if (itemCount == 0) {
                cancelSwipeFillAnimations();
                removeAndRecycleAllViews(recycler);
                mProgress = 0f;
                mPendingScroll = false;
                mDidInitialLayout = false;
                runLayoutCompleted();
                return;
            }

            refreshLayoutMetricsIfNeeded();
            final int cardWidthPx = getLayoutCardWidthPx();
            final int cardHeightPx = getLayoutCardHeightPx();
            if (mPendingScroll && mPendingPosition != RecyclerView.NO_POSITION) {
                final int position =
                        Math.max(0, Math.min(itemCount - 1, mPendingPosition));
                mProgress = clampProgress(position, itemCount);
                mPendingScroll = false;
                mPendingPosition = RecyclerView.NO_POSITION;
            } else if (!mDidInitialLayout) {
                mProgress = itemCount - 1f;
            } else {
                mProgress = clampProgressWithEdgeOverscroll(mProgress, itemCount);
            }
            mDidInitialLayout = true;

            fillVisible(recycler, itemCount, cardWidthPx, cardHeightPx);
            mDrawingOrderCount = 0;
            if (mSwipeItemAnimatorRestorePending) {
                mRecyclerView.postOnAnimation(this::restoreSwipeItemAnimatorWhenIdle);
            }
            if (!mSwipeDismissals.isEmpty()) {
                mRecyclerView.post(this::completeSwipeReplacementAfterFillIfReady);
            }
            runLayoutCompleted();
        }

        @Override
        public int scrollHorizontallyBy(
                int dx, RecyclerView.Recycler recycler, RecyclerView.State state) {
            final int itemCount = state.getItemCount();
            if (itemCount == 0 || dx == 0) return 0;
            refreshLayoutMetricsIfNeeded(/* checkWindow= */ false);
            mHorizontalDragStarted = true;
            cancelEdgeMotion();
            cancelEdgeBounce();

            final int scrollDx;
            if (mStackDragActive) {
                final int minStepPx =
                        Math.max(
                                1,
                                Math.round(REORDER_AUTO_SCROLL_MIN_STEP_DP * mDensity));
                final int maxStepPx =
                        Math.max(
                                minStepPx,
                                Math.round(REORDER_AUTO_SCROLL_MAX_STEP_DP * mDensity));
                final int normalizedStepPx =
                        Math.max(minStepPx, Math.min(Math.abs(dx), maxStepPx));
                scrollDx = dx > 0 ? normalizedStepPx : -normalizedStepPx;
            } else {
                scrollDx = dx;
            }
            final int cardWidthPx = getLayoutCardWidthPx();
            final int cardHeightPx = getLayoutCardHeightPx();
            final float stepPx = cardWidthPx * SCROLL_STEP_FRACTION;
            final float progressDelta = scrollDx / stepPx;
            final float dragProgressDelta =
                    mUserInteractionActive && !mStackDragActive
                            ? applyNormalDragResistance(
                                    mProgress, progressDelta, itemCount)
                            : progressDelta;
            final float interruptedEdgeDelta =
                    applyInterruptedEdgeDragHandoff(scrollDx, itemCount);
            final float resistedProgressDelta =
                    dragProgressDelta + interruptedEdgeDelta;
            final float targetProgress =
                    applyEdgeOverscrollResistance(
                            mProgress, resistedProgressDelta, itemCount);
            if (targetProgress == mProgress) return 0;

            mProgress = targetProgress;
            fillVisible(recycler, itemCount, cardWidthPx, cardHeightPx);
            return scrollDx;
        }

        @Override
        public void collectAdjacentPrefetchPositions(
                int dx, int dy, RecyclerView.State state, LayoutPrefetchRegistry registry) {
            if (dx == 0 || mStackDragActive || mSwipeVirtualTargetActive) return;
            int direction = Integer.signum(dx);
            int edge = Math.round(mProgress)
                    + (dx > 0 ? MAX_ATTACHED_RIGHT_CARDS : -MAX_ATTACHED_LEFT_CARDS);
            int step = Math.max(1, Math.round(getLayoutCardWidthPx() * SCROLL_STEP_FRACTION));
            for (int i = 1; i <= 2; i++) {
                int position = edge + direction * i;
                if (position < 0 || position >= state.getItemCount()) break;
                registry.addPosition(position, i * step);
            }
        }

        private @Nullable AliceSwipeDismissal findSwipeDismissal(int position) {
            for (AliceSwipeDismissal dismissal : mSwipeDismissals) {
                if (dismissal.position == position) return dismissal;
            }
            return null;
        }

        private @Nullable AliceSwipeDismissal findSwipeDismissal(
                int position, int tabId) {
            if (tabId != Tab.INVALID_TAB_ID) {
                for (AliceSwipeDismissal dismissal : mSwipeDismissals) {
                    if (dismissal.tabId == tabId) return dismissal;
                }
            }
            return findSwipeDismissal(position);
        }

        private int resolveSwipeTabId(int position) {
            if (position == RecyclerView.NO_POSITION) return Tab.INVALID_TAB_ID;
            @Nullable View child = findViewByPosition(position);
            if (child == null) return Tab.INVALID_TAB_ID;
            RecyclerView.ViewHolder holder = mRecyclerView.getChildViewHolder(child);
            if (holder instanceof SimpleRecyclerViewAdapter.ViewHolder simpleHolder) {
                PropertyModel model = simpleHolder.model;
                if (model != null && model.containsKey(TabProperties.TAB_ID)) {
                    return model.get(TabProperties.TAB_ID);
                }
            }
            return Tab.INVALID_TAB_ID;
        }

        private @Nullable AliceSwipeDismissal findLastCommittedSwipeDismissal() {
            for (int i = mSwipeDismissals.size() - 1; i >= 0; i--) {
                AliceSwipeDismissal dismissal = mSwipeDismissals.get(i);
                if (dismissal.committed) return dismissal;
            }
            return null;
        }

        private @Nullable AliceSwipeDismissal
                findLastCommittedSwipeDismissalWithoutCompletion() {
            for (int i = mSwipeDismissals.size() - 1; i >= 0; i--) {
                AliceSwipeDismissal dismissal = mSwipeDismissals.get(i);
                if (dismissal.committed && dismissal.completion == null) {
                    return dismissal;
                }
            }
            return null;
        }

        private boolean isSwipeDismissed(int position) {
            return findSwipeDismissal(position) != null;
        }

        private int getSwipeDismissedCountBelow(int position) {
            int count = 0;
            for (AliceSwipeDismissal dismissal : mSwipeDismissals) {
                if (dismissal.position < position) count++;
            }
            return count;
        }

        private boolean hasSwipeDismissalCompletion() {
            for (AliceSwipeDismissal dismissal : mSwipeDismissals) {
                if (dismissal.completion != null) return true;
            }
            return false;
        }

        private void shiftSwipeDismissalsForInsertion(
                int positionStart, int itemCount) {
            if (itemCount <= 0) return;
            for (AliceSwipeDismissal dismissal : mSwipeDismissals) {
                if (dismissal.position >= positionStart) dismissal.position += itemCount;
            }
            if (mDismissingPosition >= positionStart) mDismissingPosition += itemCount;
            if (mSwipePushAnchor >= positionStart) mSwipePushAnchor += itemCount;
            mSwipeFillStartDistances.clear();
        }

        private void shiftSwipeDismissalsForRemoval(
                int positionStart, int itemCount) {
            if (itemCount <= 0) return;
            final int positionEnd = positionStart + itemCount;
            for (AliceSwipeDismissal dismissal : mSwipeDismissals) {
                if (dismissal.position >= positionEnd) {
                    dismissal.position -= itemCount;
                } else if (dismissal.position >= positionStart) {
                    dismissal.position = positionStart;
                }
            }
            if (mDismissingPosition >= positionEnd) {
                mDismissingPosition -= itemCount;
            } else if (mDismissingPosition >= positionStart) {
                mDismissingPosition = positionStart;
            }
            if (mSwipePushAnchor >= positionEnd) {
                mSwipePushAnchor -= itemCount;
            } else if (mSwipePushAnchor >= positionStart) {
                mSwipePushAnchor = positionStart;
            }
            mSwipeFillStartDistances.clear();
        }

        private void remapSwipeDismissalsForMove(int from, int to) {
            if (from == to) return;
            for (AliceSwipeDismissal dismissal : mSwipeDismissals) {
                dismissal.position = remapSwipePositionForMove(dismissal.position, from, to);
            }
            mDismissingPosition = remapSwipePositionForMove(mDismissingPosition, from, to);
            mSwipePushAnchor = remapSwipePositionForMove(mSwipePushAnchor, from, to);
            mSwipeFillStartDistances.clear();
        }

        private int remapSwipePositionForMove(int position, int from, int to) {
            if (position == RecyclerView.NO_POSITION) return RecyclerView.NO_POSITION;
            if (position == from) return to;
            if (from < to && position > from && position <= to) return position - 1;
            if (to < from && position >= to && position < from) return position + 1;
            return position;
        }

        void updateSwipeReplacement(int anchorPosition, float swipeProgress) {
            if (mSwipeFillFrozen) return;
            if (mSwipeCommitted) {
                AliceSwipeDismissal dismissal = findSwipeDismissal(anchorPosition);
                if (mSwipeVirtualTargetActive
                        && dismissal != null
                        && !dismissal.releaseAnimationStarted
                        && mSwipeFillAnimator == null) {
                    beginSwipeReplacementFill(anchorPosition);
                }
                return;
            }
            final float clampedSwipeProgress = Math.max(0f, Math.min(1f, swipeProgress));
            if (!prepareSwipeReplacement(anchorPosition, clampedSwipeProgress)) return;
            beginSwipeReplacementFill(anchorPosition);
        }

        private boolean prepareSwipeReplacement(int anchorPosition, float swipeProgress) {
            if (mSwipeReplacementActive) return true;
            final int itemCount = getCurrentAdapterItemCount();
            if (itemCount == 0) return false;
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mRecyclerView.removeCallbacks(mSwipeClearRunnable);
            // 上滑开始时列表可能仍在执行上一次横向滚动的吸附。先把滚动停在当时
            // 的可见帧，后面记录到的才是卡片真实起点，而不是吸附终点。
            if (mRecyclerView.getScrollState() != RecyclerView.SCROLL_STATE_IDLE) {
                mRecyclerView.stopScroll();
            }
            mDismissingPosition = anchorPosition;
            mSwipeDismissals.clear();
            mSwipeDismissals.add(
                    new AliceSwipeDismissal(
                            anchorPosition, resolveSwipeTabId(anchorPosition)));
            mSwipeReplacementActive = true;
            mSwipeReplacementStartProgress = mProgress;
            final int nearestProgress = Math.round(mProgress);
            // 删除发生在当前中心或其左侧时，焦点槽位同步左移一格；删除右侧卡片
            // 保持当前中心不动。目标进度必须按删除后的卡片数约束，避免末位留空。
            mSwipeReplacementTargetProgress =
                    clampProgress(
                            anchorPosition <= nearestProgress
                                    ? mProgress - 1f
                                    : mProgress,
                            Math.max(0, itemCount - 1));
            return true;
        }

        void finishSwipeReplacementAndThen(
                int anchorPosition, int tabId, @Nullable Runnable onComplete) {
            if (mSwipeFillFrozen) {
                if (onComplete != null) {
                    runWithoutItemAnimations(onComplete);
                }
                return;
            }
            AliceSwipeDismissal dismissal =
                    findSwipeDismissal(anchorPosition, tabId);
            if (dismissal != null) {
                if (tabId != Tab.INVALID_TAB_ID) dismissal.tabId = tabId;
                if (anchorPosition != RecyclerView.NO_POSITION
                        && dismissal.position != anchorPosition) {
                    if (mDismissingPosition == dismissal.position) {
                        mDismissingPosition = anchorPosition;
                    }
                    dismissal.position = anchorPosition;
                    mSwipeFillStartDistances.clear();
                }
            }
            if (dismissal == null && mSwipeCommitted && mSwipeVirtualTargetActive) {
                dismissal = findLastCommittedSwipeDismissalWithoutCompletion();
                if (dismissal != null) {
                    if (tabId != Tab.INVALID_TAB_ID) dismissal.tabId = tabId;
                    if (anchorPosition != RecyclerView.NO_POSITION) {
                        if (mDismissingPosition == dismissal.position) {
                            mDismissingPosition = anchorPosition;
                        }
                        dismissal.position = anchorPosition;
                        mSwipeFillStartDistances.clear();
                    }
                } else {
                    addSwipeDismissalDuringFill(anchorPosition, 1f);
                    dismissal = findSwipeDismissal(anchorPosition, tabId);
                }
            }
            if (dismissal == null) {
                if (!prepareSwipeReplacement(anchorPosition, 1f)) {
                    runWithoutItemAnimations(
                            () -> {
                                if (onComplete != null) onComplete.run();
                            });
                    return;
                }
                dismissal = findSwipeDismissal(anchorPosition, tabId);
            }
            if (dismissal == null) return;
            if (tabId != Tab.INVALID_TAB_ID) dismissal.tabId = tabId;
            dismissal.completion = onComplete != null ? onComplete : () -> {};
            if (!dismissal.releaseAnimationStarted) {
                beginSwipeReplacementFill(anchorPosition);
            }
            mRecyclerView.requestLayout();
            mRecyclerView.post(this::completeSwipeReplacementAfterFillIfReady);
        }

        /**
         * ItemTouchHelper 判定成功并开始飞出时立即接管补位。不能等到 {@code onSwiped}
         * 才启动，否则飞出期间 clearView 或重新布局会先清掉卡片当前的挤压位置。
         */
        private void beginSwipeReplacementFill(int anchorPosition) {
            AliceSwipeDismissal dismissal = findSwipeDismissal(anchorPosition);
            if (dismissal != null) {
                dismissal.committed = true;
                dismissal.releaseAnimationStarted = true;
            }
            if (mSwipeFillAnimator != null) return;
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mRecyclerView.removeCallbacks(mSwipeClearRunnable);
            suspendSwipeItemAnimator();
            if (!mSwipeVirtualTargetActive) {
                // onSwiped 直接到达时可能还没有拖动预览，先建立同一条虚拟布局。
                captureSwipeFillStartDistances();
                mSwipeVirtualTargetActive = true;
                mProgress = mSwipeReplacementTargetProgress;
                mSwipeFillProgress = 0f;
            }
            mSwipeCommitted = true;
            mSwipeUndoRelativeOffset =
                    anchorPosition - Math.round(mSwipeReplacementStartProgress);
            mSwipeUndoOffsetValid = true;
            mSwipePushProgress = 0f;
            mSwipePushActive = false;
            mSwipePushAnchor = RecyclerView.NO_POSITION;
            mSwipeFillPending = true;
            mRecyclerView.requestLayout();
            final float startFillProgress = mSwipeFillProgress;
            ValueAnimator animator =
                    ValueAnimator.ofFloat(startFillProgress, 1f);
            mSwipeFillAnimator = animator;
            animator.setDuration(SWIPE_REPLACEMENT_DURATION_MS);
            animator.setInterpolator(
                    org.chromium.chrome.browser.hub.HubAnimationConstants
                            .ALICE_STACK_INTERPOLATOR);
            animator.addUpdateListener(
                    animation -> {
                        mSwipeFillProgress = (float) animation.getAnimatedValue();
                        mRecyclerView.requestLayout();
                    });
            animator.addListener(
                    new android.animation.AnimatorListenerAdapter() {
                        @Override
                        public void onAnimationEnd(android.animation.Animator animation) {
                            if (mSwipeFillAnimator != animator) return;
                            mSwipeFillAnimator = null;
                            mSwipeFillProgress = 1f;
                            mSwipeFillPending = false;
                            mRecyclerView.requestLayout();
                            mRecyclerView.post(
                                    () -> completeSwipeReplacementAfterFillIfReady());
                        }
                    });
            animator.start();
        }

        /**
         * 记录当前事务中每张卡的逻辑槽位。正在补位或正在上滑的卡也必须记录
         * 当前帧，后续合并删除只能从这里继续，不能退回第一次事务的旧槽位。
         */
        private void captureSwipeFillStartDistances() {
            mSwipeFillStartDistances.clear();
            for (int i = 0; i < getChildCount(); i++) {
                View child = getChildAt(i);
                if (child == null) continue;
                int position = mRecyclerView.getChildAdapterPosition(child);
                if (position == RecyclerView.NO_POSITION) continue;
                mSwipeFillStartDistances.put(position, getEffectiveDistance(position));
            }
        }

        private void cancelSwipeFillAnimations() {
            cancelSwipeFillMotion();
            if (hasSwipeDismissalCompletion() && !mSwipeDismissals.isEmpty()) {
                completeSwipeReplacementAfterFill(/* force= */ true);
                return;
            }
            mSwipeDismissals.clear();
            restoreSwipeItemAnimatorWhenIdle();
        }

        private void cancelSwipeFillMotion() {
            clearSwipeFillAnimation();
            if (mSwipeVirtualTargetActive) {
                mProgress = mSwipeReplacementTargetProgress;
                mSwipePushProgress = 0f;
                mSwipePushActive = false;
                mSwipePushAnchor = RecyclerView.NO_POSITION;
            }
        }

        private void clearSwipeFillAnimation() {
            ValueAnimator animator = mSwipeFillAnimator;
            mSwipeFillAnimator = null;
            if (animator != null) animator.cancel();
            mSwipeFillStartDistances.clear();
            mSwipeFillProgress = 0f;
            mSwipeFillPending = false;
        }

        private void completeSwipeReplacementAfterFillIfReady() {
            if (mSwipeDismissals.isEmpty() || !hasSwipeDismissalCompletion()) return;
            if (mSwipeFillAnimator != null) return;
            completeSwipeReplacementAfterFill(/* force= */ false);
        }

        private void completeSwipeReplacementAfterFill(boolean force) {
            if (mSwipeDismissals.isEmpty() || mSwipeReplacementCompletionInProgress) {
                return;
            }
            if (!force && mSwipeFillAnimator != null) {
                return;
            }
            mSwipeReplacementCompletionInProgress = true;
            if (force) {
                cancelSwipeFillMotion();
            }
            final ArrayList<AliceSwipeDismissal> dismissals =
                    new ArrayList<>(mSwipeDismissals);
            mSwipeDismissals.clear();
            mSwipeCommitted = false;
            mSwipePushAnchor = RecyclerView.NO_POSITION;
            mSwipePushProgress = 0f;
            mSwipePushActive = false;
            mDismissingPosition = RecyclerView.NO_POSITION;
            mSwipeReplacementActive = false;
            mSwipeVirtualTargetActive = false;
            mSwipeFillStartDistances.clear();
            mSwipeFillProgress = 0f;
            mSwipeFillPending = false;
            mDiagonalSwipeCandidate = false;
            mDiagonalDirectionBypassPending = false;
            mSwipeAwaitingDataRemoval = true;
            final int itemCountBeforeRemoval = getCurrentAdapterItemCount();
            runWithoutItemAnimations(
                    () -> {
                        for (AliceSwipeDismissal dismissal : dismissals) {
                            if (dismissal.completion != null) dismissal.completion.run();
                        }
                    });
            mSwipeReplacementCompletionInProgress = false;
            if (getCurrentAdapterItemCount() >= itemCountBeforeRemoval) {
                mSwipeAwaitingDataRemoval = false;
                mProgress =
                        clampProgress(
                                mSwipeReplacementStartProgress,
                                itemCountBeforeRemoval);
            }
            mRecyclerView.requestLayout();
            mRecyclerView.post(this::restoreSwipeItemAnimatorWhenIdle);
            if (!mSwipeAwaitingDataRemoval) {
                snapToNearestCard();
            }
        }

        boolean isSwipeFillAnimating(View child) {
            return mSwipeFillAnimator != null && mSwipeVirtualTargetActive;
        }

        float getSwipeFillTranslationX(View child) {
            return isSwipeFillAnimating(child) ? child.getTranslationX() : 0f;
        }

        void restoreSwipeFillTranslationX(View child, float translationX) {
            if (isSwipeFillAnimating(child)) child.setTranslationX(translationX);
        }

        boolean finishSwipeFillForTap() {
            if (!mSwipeReplacementActive && !mSwipePushActive && !mSwipeFillPending) {
                return false;
            }
            mSwipeFillFrozen = true;
            mSwipeFillPending = mSwipeFillAnimator != null;
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mSnapPending = false;
            if (mRecyclerView.getScrollState() != RecyclerView.SCROLL_STATE_IDLE) {
                mRecyclerView.stopScroll();
            }
            return true;
        }

        private void runWithoutItemAnimations(Runnable action) {
            suspendSwipeItemAnimator();
            action.run();
        }

        private void suspendSwipeItemAnimator() {
            if (mSwipeSavedItemAnimator != null) {
                return;
            }
            final RecyclerView.ItemAnimator itemAnimator = mRecyclerView.getItemAnimator();
            if (itemAnimator == null) {
                return;
            }
            // 横向牌堆的补位完全由卡片目标动画驱动。删除期间直接卸下
            // ItemAnimator，避免它同时执行渐隐、移动和回弹。
            itemAnimator.endAnimations();
            mSwipeSavedItemAnimator = itemAnimator;
            mRecyclerView.setItemAnimator(null);
            if (mSwipeItemAnimatorRestorePending) return;
            mSwipeItemAnimatorRestorePending = true;
            mRecyclerView.post(this::restoreSwipeItemAnimatorWhenIdle);
        }

        private void restoreSwipeItemAnimatorWhenIdle() {
            if (!mSwipeItemAnimatorRestorePending) return;
            if (!mSwipeDismissals.isEmpty()) return;
            if (mSwipeFillAnimator != null) return;
            RecyclerView.ItemAnimator itemAnimator = mSwipeSavedItemAnimator;
            mSwipeSavedItemAnimator = null;
            mSwipeItemAnimatorRestorePending = false;
            if (itemAnimator == null) return;
            itemAnimator.endAnimations();
            mRecyclerView.setItemAnimator(itemAnimator);
        }

        private void cancelSwipeUndoAnimation() {
            ValueAnimator animator = mSwipeUndoAnimator;
            final boolean hadUndoAnimation =
                    animator != null
                            || mSwipeUndoRestoredPosition
                                    != RecyclerView.NO_POSITION;
            mSwipeUndoAnimator = null;
            if (animator != null) animator.cancel();
            mSwipeUndoRestoredPosition = RecyclerView.NO_POSITION;
            mSwipeUndoAvoidanceProgress = 0f;
            mSwipeUndoAvoidRight = false;
            mSwipeUndoDropProgress = 0f;
            if (mSwipeUndoRestoredView != null) {
                mSwipeUndoRestoredView.setTranslationY(0f);
                mSwipeUndoRestoredView = null;
            }
            if (hadUndoAnimation) mRecyclerView.requestLayout();
        }

        void onDragStarted() {
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mRecyclerView.removeCallbacks(mSwipeClearRunnable);
            mSnapPending = false;
            if (mSwipeDismissals.isEmpty()) {
                mSwipeCommitted = false;
            }
            clearStaleSwipeStateForNewGesture();
            cancelEdgeMotion();
            cancelEdgeBounce();
            cancelSwipeUndoAnimation();
            mDismissingPosition = RecyclerView.NO_POSITION;
            mSwipeReplacementActive = false;
            mSwipeVirtualTargetActive = false;
            mSwipeFillFrozen = false;
            cancelHubTapAnimation();
        }

        private void clearStaleSwipeStateForNewGesture() {
            // 松手后到 onSwiped 之间 completion 还可能为空，committed 同样必须保留。
            if (mSwipeCommitted || !mSwipeDismissals.isEmpty()) return;
            final boolean hadSwipeState =
                    mSwipeCommitted
                            || mSwipePushActive
                            || mSwipeReplacementActive
                            || mDismissingPosition != RecyclerView.NO_POSITION
                            || mSwipeFillPending
                            || mSwipeFillFrozen;
            mSwipeCommitted = false;
            mSwipePushAnchor = RecyclerView.NO_POSITION;
            mSwipePushProgress = 0f;
            mSwipePushActive = false;
            mDismissingPosition = RecyclerView.NO_POSITION;
            mSwipeReplacementActive = false;
            mSwipeVirtualTargetActive = false;
            mSwipeFillPending = mSwipeFillAnimator != null;
            mSwipeFillFrozen = false;
            if (hadSwipeState) mRecyclerView.requestLayout();
        }

        void shutdown() {
            mOnLayoutCompleted = null;
            if (mSnapListener != null) {
                mRecyclerView.removeOnScrollListener(mSnapListener);
                mSnapListener = null;
            }
            if (mInteractionListener != null) {
                mRecyclerView.removeOnItemTouchListener(mInteractionListener);
                mInteractionListener = null;
            }
            mRecyclerView.removeCallbacks(mTapResetRunnable);
            mRecyclerView.removeCallbacks(mSwipeClearRunnable);
            releaseTouchVelocityTracker();
            removeEnterAnimationPreDrawListener();
            cancelEdgeMotion();
            cancelEdgeBounce();
            cancelSwipeUndoAnimation();
            cancelSwipeFillAnimations();
            mRecyclerView.removeCallbacks(mSnapAfterRemoval);
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mSnapPending = false;

            ValueAnimator tapAnimator = mTapAnimator;
            mTapAnimator = null;
            if (tapAnimator != null) tapAnimator.cancel();

            org.chromium.chrome.browser.hub.HubAnimationConstants
                    .clearAliceHubAnimationStarter(mTapStarter);
            org.chromium.chrome.browser.hub.HubAnimationConstants
                    .clearAliceHubAnimationStarter(mEnterStarter);
            ValueAnimator enterAnimator = mEnterAnimator;
            mEnterAnimator = null;
            if (enterAnimator != null) enterAnimator.cancel();

            mTapAnimatingViews.clear();
            mTapFocusPosition = RecyclerView.NO_POSITION;
            mTapFocusView = null;
            mEnterFocusPosition = RecyclerView.NO_POSITION;
            mSwipePushAnchor = RecyclerView.NO_POSITION;
            mSwipePushProgress = 0f;
            mSwipePushActive = false;
            mSwipeCommitted = false;
            mDismissingPosition = RecyclerView.NO_POSITION;
            mSwipeReplacementActive = false;
            mSwipeVirtualTargetActive = false;
            mSwipeDismissals.clear();
            mSwipeAwaitingDataRemoval = false;
            mSwipeFillFrozen = false;
            mUserInteractionActive = false;
            mHasPredictedSnapProgress = false;
            mEdgeBounceRequested = false;
            mEdgeDragOverscrollAllowed = false;
            cancelReorderExpansion();
            cancelReorderAvoidanceAnimations();
            mStackDragActive = false;
            clearReorderLayerState();

            if (mSavedItemAnimator != null) {
                mRecyclerView.setItemAnimator(mSavedItemAnimator);
                mSavedItemAnimator = null;
            }
            mRecyclerView.suppressLayout(false);
        }

        void onUserInteractionStarted() {
            cancelReorderExpansion();
            cancelReorderAvoidanceAnimations();
            cancelEdgeMotion();
            cancelEdgeBounce();
            clearStaleSwipeStateForNewGesture();
            mStackDragActive = false;
            clearReorderLayerState();
            mUserInteractionActive = true;
            mHasPredictedSnapProgress = false;
            mEdgeBounceRequested = false;
            mEdgeDragOverscrollAllowed = true;
            mPredictiveSnapRequested = false;
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mSnapPending = false;
            cancelSwipeUndoAnimation();
            if (mRecyclerView.getScrollState() != RecyclerView.SCROLL_STATE_IDLE) {
                mRecyclerView.stopScroll();
            }
        }

        private void clearReorderLayerState() {
            if (mReorderSelectedView == null && mDrawingOrderCount == 0) return;
            mReorderSelectedView = null;
            mDrawingOrderCount = 0;
            for (int i = 0; i < getChildCount(); i++) {
                View child = getChildAt(i);
                if (child == null) continue;
                if (Math.abs(child.getTranslationZ()) > 0.0001f) {
                    child.setTranslationZ(0f);
                }
            }
            mRecyclerView.requestLayout();
        }

        void setStackDragActive(boolean active, @Nullable View selectedView) {
            if (active) {
                mStackDragActive = true;
                mReorderSelectedView = selectedView;
                mDrawingOrderCount = 0;
                mRecyclerView.removeCallbacks(mSnapRunnable);
                mSnapPending = false;
                mRecyclerView.stopScroll();
                cancelSwipeUndoAnimation();
                cancelHubTapAnimation();
                disableReorderItemAnimator();
                animateReorderExpansion(1f);
                return;
            }
            final boolean wasActive = mStackDragActive;
            mStackDragActive = false;
            if (!wasActive) {
                clearReorderLayerState();
                return;
            }
            // 松手当帧解除拖拽卡片的额外 Z 层级；收缩动画只负责位置。
            clearReorderLayerState();
            animateReorderExpansion(0f);
        }

        void setStackDragTarget(int position) {
            if (position == RecyclerView.NO_POSITION) return;
            mPredictedSnapProgress = position;
            mHasPredictedSnapProgress = true;
        }

        void updateStackDragSelectedView(View selectedView) {
            if (!mStackDragActive) return;
            // 交换标签位置时 ViewHolder 可能没变，但绘制层级已经失效。
            if (mReorderSelectedView != selectedView) {
                mReorderSelectedView = selectedView;
            }
            mDrawingOrderCount = 0;
            mRecyclerView.requestLayout();
        }

        private @Nullable View findStackChildUnder(float x, float y) {
            final int childCount = getChildCount();
            for (int drawingIndex = childCount - 1; drawingIndex >= 0; drawingIndex--) {
                final int childIndex = getChildDrawingOrder(childCount, drawingIndex);
                final View child = getChildAt(childIndex);
                if (child == null || child.getVisibility() != View.VISIBLE) continue;
                final float scaleX = child.getScaleX();
                final float scaleY = child.getScaleY();
                if (scaleX <= 0f || scaleY <= 0f) continue;
                final float left = child.getLeft() + child.getTranslationX();
                final float top = child.getTop() + child.getTranslationY();
                final float visibleLeft =
                        left + child.getPivotX() * (1f - scaleX);
                final float visibleTop =
                        top + child.getPivotY() * (1f - scaleY);
                if (x >= visibleLeft
                        && x <= visibleLeft + child.getWidth() * scaleX
                        && y >= visibleTop
                        && y <= visibleTop + child.getHeight() * scaleY) {
                    return child;
                }
            }
            return null;
        }

        int getChildDrawingOrder(int childCount, int drawingIndex) {
            if (drawingIndex <= 0 || mDrawingOrderCount != childCount) {
                rebuildChildDrawingOrder(childCount);
            }
            return mChildDrawingOrder[drawingIndex];
        }

        private int getChildDrawingRank(View child) {
            // 被拖卡片始终最后绘制，拖到左侧时也不能被原来的右侧卡片盖住。
            if (child == mReorderSelectedView) return Integer.MAX_VALUE;
            int position = getPosition(child);
            return position == RecyclerView.NO_POSITION ? Integer.MAX_VALUE - 1 : position;
        }

        private void rebuildChildDrawingOrder(int childCount) {
            if (mChildDrawingOrder.length < childCount) {
                mChildDrawingOrder = new int[childCount];
            }
            mDrawingOrderCount = childCount;
            for (int i = 0; i < childCount; i++) {
                int insertionIndex = i;
                while (insertionIndex > 0
                        && getChildDrawingRank(getChildAt(mChildDrawingOrder[insertionIndex - 1]))
                                > getChildDrawingRank(getChildAt(i))) {
                    mChildDrawingOrder[insertionIndex] =
                            mChildDrawingOrder[insertionIndex - 1];
                    insertionIndex--;
                }
                mChildDrawingOrder[insertionIndex] = i;
            }
        }

        void prepareReorderAvoidance(View selectedView) {
            mReorderAvoidanceStartLefts.clear();
            for (int i = 0; i < getChildCount(); i++) {
                View child = getChildAt(i);
                if (child == null || child == selectedView) continue;
                mReorderAvoidanceStartLefts.put(
                        child,
                        Math.round(child.getLeft() + child.getTranslationX()));
            }
        }

        private void animateReorderExpansion(float target) {
            ValueAnimator animator = mReorderAnimator;
            mReorderAnimator = null;
            if (animator != null) animator.cancel();

            final float start = mReorderExpansionProgress;
            if (Math.abs(start - target) < 0.001f) {
                finishReorderExpansion(target);
                return;
            }
            final ValueAnimator nextAnimator = ValueAnimator.ofFloat(start, target);
            mReorderAnimator = nextAnimator;
            nextAnimator.setDuration(REORDER_ANIMATION_DURATION_MS);
            nextAnimator.setInterpolator(
                    org.chromium.chrome.browser.hub.HubAnimationConstants
                            .ALICE_HUB_PREVIEW_INTERPOLATOR);
            nextAnimator.addUpdateListener(
                    animation -> {
                        mReorderExpansionProgress =
                                (float) animation.getAnimatedValue();
                        mRecyclerView.requestLayout();
                    });
            nextAnimator.addListener(
                    new android.animation.AnimatorListenerAdapter() {
                        @Override
                        public void onAnimationEnd(android.animation.Animator animation) {
                            if (mReorderAnimator != nextAnimator) return;
                            mReorderAnimator = null;
                            finishReorderExpansion(target);
                        }
                    });
            nextAnimator.start();
        }

        private void finishReorderExpansion(float target) {
            mReorderExpansionProgress = target;
            mRecyclerView.requestLayout();
            if (target > 0f) return;
            mStackDragActive = false;
            clearReorderLayerState();
            mUserInteractionActive = false;
            restoreReorderItemAnimator();
            snapToNearestCard();
        }

        private void cancelReorderExpansion() {
            ValueAnimator animator = mReorderAnimator;
            mReorderAnimator = null;
            if (animator != null) animator.cancel();
            if (mReorderExpansionProgress == 0f) {
                restoreReorderItemAnimator();
                return;
            }
            mReorderExpansionProgress = 0f;
            restoreReorderItemAnimator();
            mRecyclerView.requestLayout();
        }

        private void disableReorderItemAnimator() {
            if (mReorderSavedItemAnimator != null) return;
            RecyclerView.ItemAnimator itemAnimator = mRecyclerView.getItemAnimator();
            if (itemAnimator == null) return;
            itemAnimator.endAnimations();
            mReorderSavedItemAnimator = itemAnimator;
            mRecyclerView.setItemAnimator(null);
        }

        private void restoreReorderItemAnimator() {
            if (mReorderSavedItemAnimator == null) return;
            mRecyclerView.setItemAnimator(mReorderSavedItemAnimator);
            mReorderSavedItemAnimator = null;
        }

        private void cancelReorderAvoidanceAnimations() {
            mReorderAvoidanceGeneration++;
            final View[] avoidingViews =
                    mReorderAvoidingViews.keySet().toArray(new View[0]);
            mReorderAvoidingViews.clear();
            mReorderAvoidanceGenerations.clear();
            for (View child : avoidingViews) {
                if (child == null) continue;
                child.animate().cancel();
                child.setTranslationX(0f);
            }
            mReorderAvoidanceStartLefts.clear();
        }

        boolean onPreTouchEvent(android.view.MotionEvent event) {
            final int action = event.getActionMasked();
            if (action == android.view.MotionEvent.ACTION_DOWN) {
                clearStaleSwipeStateForNewGesture();
                mTouchDownX = event.getX();
                mTouchDownY = event.getY();
                mTouchDownTime = event.getEventTime();
                mLastMoveTime = mTouchDownTime;
                mLastMoveY = mTouchDownY;
                mLastHorizontalVelocityPxPerMs = 0f;
                mLastReleaseVelocityPxPerMs = 0f;
                mEdgeBounceRequested = false;
                mEdgeDragOverscrollAllowed = true;
                cancelEdgeMotion();
                cancelEdgeBounce();
                releaseTouchVelocityTracker();
                mTouchVelocityTracker = VelocityTracker.obtain();
                mTouchVelocityTracker.addMovement(event);
                mDiagonalSwipeCandidate = false;
                mDiagonalDirectionBypassPending = false;
                mHorizontalDragStarted = false;
                return false;
            }
            if (action == android.view.MotionEvent.ACTION_UP
                    || action == android.view.MotionEvent.ACTION_CANCEL) {
                mUserInteractionActive = false;
                mEdgeDragOverscrollAllowed = false;
                if (mTouchVelocityTracker != null) {
                    mTouchVelocityTracker.addMovement(event);
                }
                if (mStackDragActive) {
                    releaseTouchVelocityTracker();
                    return false;
                }
                if (action == android.view.MotionEvent.ACTION_UP
                        && !mDiagonalSwipeCandidate) {
                    final float dx = Math.abs(event.getX() - mTouchDownX);
                    final float dy = Math.abs(event.getY() - mTouchDownY);
                    final boolean moved = dx > mTouchSlop || dy > mTouchSlop;
                    if (moved && dx > dy) {
                        float velocityX = 0f;
                        if (mTouchVelocityTracker != null) {
                            mTouchVelocityTracker.computeCurrentVelocity(1000);
                            velocityX = mTouchVelocityTracker.getXVelocity() / 1000f;
                        }
                        final long gestureDurationMs =
                                Math.max(
                                        1L,
                                        event.getEventTime() - mTouchDownTime);
                        final float averageVelocityPxPerMs =
                                Math.abs(event.getX() - mTouchDownX)
                                        / gestureDurationMs;
                        mLastReleaseVelocityPxPerMs = Math.abs(velocityX);
                        mLastHorizontalVelocityPxPerMs =
                                Math.min(
                                        Math.abs(velocityX),
                                        averageVelocityPxPerMs);
                        requestPredictiveSnap(velocityX);
                    }
                    clearInterruptedEdgeDragHandoff();
                    releaseTouchVelocityTracker();
                    return moved && !mEdgeBounceRequested;
                }
                clearInterruptedEdgeDragHandoff();
                releaseTouchVelocityTracker();
                return false;
            }
            if (action != android.view.MotionEvent.ACTION_MOVE) return false;
            mLastMoveTime = event.getEventTime();
            mLastMoveY = event.getY();
            if (mTouchVelocityTracker != null) {
                mTouchVelocityTracker.addMovement(event);
            }
            if (mStackDragActive) return false;
            final float dx = Math.abs(event.getX() - mTouchDownX);
            final float dy = event.getY() - mTouchDownY;
            if (!mHorizontalDragStarted
                    && !mDiagonalSwipeCandidate
                    && dy < 0f
                    && -dy > mTouchSlop
                    && -dy >= dx * 0.75f) {
                mDiagonalSwipeCandidate = true;
                mDiagonalDirectionBypassPending = true;
                mSwipeFillFrozen = false;
            }
            return false;
        }

        void stopEdgeMotionForTouchDown() {
            final boolean interruptedMotion =
                    mEdgeMotionAnimator != null || mEdgeBounceAnimator != null;
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mSnapPending = false;
            mPredictiveSnapRequested = false;
            mHasPredictedSnapProgress = false;
            mEdgeBounceRequested = false;
            beginInterruptedEdgeDragIfNeeded(interruptedMotion);
            cancelEdgeMotion();
            cancelEdgeBounce();
        }

        private void beginInterruptedEdgeDragIfNeeded(boolean interruptedMotion) {
            mInterruptedEdgeDragActive = false;
            mInterruptedEdgeDragProgressRemaining = 0f;
            mInterruptedEdgeDragTravelPxRemaining = 0f;
            final int itemCount = getCurrentAdapterItemCount();
            if (!interruptedMotion || itemCount <= 1) return;
            final float lastProgress = itemCount - 1f;
            final float outsideProgress =
                    mProgress < 0f
                            ? -mProgress
                            : mProgress > lastProgress
                                    ? mProgress - lastProgress
                                    : 0f;
            if (outsideProgress <= 0.001f) return;
            final float stepPx =
                    getLayoutCardWidthPx() * SCROLL_STEP_FRACTION;
            mInterruptedEdgeDragActive = true;
            mInterruptedEdgeDragProgressRemaining = outsideProgress;
            mInterruptedEdgeDragTravelPxRemaining =
                    Math.min(
                            INTERRUPTED_EDGE_HANDOFF_DRAG_DP * mDensity,
                            outsideProgress * stepPx);
        }

        private float applyInterruptedEdgeDragHandoff(int scrollDx, int itemCount) {
            if (!mInterruptedEdgeDragActive
                    || !mUserInteractionActive
                    || itemCount <= 1
                    || scrollDx == 0
                    || mInterruptedEdgeDragTravelPxRemaining <= 0f
                    || mInterruptedEdgeDragProgressRemaining <= 0f) {
                return 0f;
            }
            final float lastProgress = itemCount - 1f;
            final boolean movingInward =
                    (mProgress < 0f && scrollDx > 0)
                            || (mProgress > lastProgress && scrollDx < 0);
            if (!movingInward) return 0f;

            final float handoffPx =
                    Math.min(
                            Math.abs(scrollDx),
                            mInterruptedEdgeDragTravelPxRemaining);
            final float progressPerPx =
                    mInterruptedEdgeDragProgressRemaining
                            / mInterruptedEdgeDragTravelPxRemaining;
            final float handoffProgress =
                    Math.min(
                            mInterruptedEdgeDragProgressRemaining,
                            handoffPx * progressPerPx);
            mInterruptedEdgeDragTravelPxRemaining -= handoffPx;
            mInterruptedEdgeDragProgressRemaining -= handoffProgress;
            if (mInterruptedEdgeDragProgressRemaining <= 0.0001f
                    || mInterruptedEdgeDragTravelPxRemaining <= 0.5f) {
                mInterruptedEdgeDragActive = false;
                mInterruptedEdgeDragProgressRemaining = 0f;
                mInterruptedEdgeDragTravelPxRemaining = 0f;
            }
            return mProgress < 0f ? handoffProgress : -handoffProgress;
        }

        private void clearInterruptedEdgeDragHandoff() {
            mInterruptedEdgeDragActive = false;
            mInterruptedEdgeDragProgressRemaining = 0f;
            mInterruptedEdgeDragTravelPxRemaining = 0f;
        }

        private void releaseTouchVelocityTracker() {
            if (mTouchVelocityTracker != null) {
                mTouchVelocityTracker.recycle();
                mTouchVelocityTracker = null;
            }
        }

        boolean isDiagonalUpSwipeCandidate() {
            return mDiagonalSwipeCandidate;
        }

        boolean shouldBlockUpSwipeAfterHorizontalDrag() {
            return mHorizontalDragStarted;
        }

        boolean consumeDiagonalUpSwipeDirectionBypass() {
            if (!mDiagonalDirectionBypassPending) return false;
            mDiagonalDirectionBypassPending = false;
            return true;
        }

        boolean shouldCommitFastUpSwipe() {
            final long durationMs =
                    Math.max(1L, mLastMoveTime - mTouchDownTime);
            final float distancePx =
                    Math.max(0f, mTouchDownY - mLastMoveY);
            final float velocityPxPerMs = distancePx / durationMs;
            return mDiagonalSwipeCandidate
                    && distancePx >= getFastSwipeMinDistancePx(mRecyclerView)
                    && velocityPxPerMs >= FAST_SWIPE_MIN_VELOCITY_PX_PER_MS;
        }

        void onUserInteractionEnded() {
            mEdgeDragOverscrollAllowed = false;
            mUserInteractionActive = false;
            clearInterruptedEdgeDragHandoff();
            snapToNearestCard();
        }

        void cancelEnterAnimation() {
            cancelEnterAnimation(/* requestLayout= */ true);
        }

        private void cancelEnterAnimation(boolean requestLayout) {
            org.chromium.chrome.browser.hub.HubAnimationConstants
                    .clearAliceHubAnimationStarter(mEnterStarter);
            removeEnterAnimationPreDrawListener();
            ValueAnimator animator = mEnterAnimator;
            mEnterAnimator = null;
            boolean hadEnterAnimation =
                    animator != null || mEnterFocusPosition != RecyclerView.NO_POSITION;
            if (animator != null) animator.cancel();
            mEnterFocusPosition = RecyclerView.NO_POSITION;
            if (hadEnterAnimation) {
                mTapAnimatingViews.clear();
                if (requestLayout) {
                    mRecyclerView.requestLayout();
                } else {
                    resetVisibleChildTransforms();
                }
            }
        }

        void setSwipePush(int anchorPosition, float pushProgress, boolean active) {
            if (mSwipeFillFrozen) return;
            final float pushAmount =
                    Math.max(0f, Math.min(1f, pushProgress));
            if (mSwipeCommitted) {
                if (active && anchorPosition != RecyclerView.NO_POSITION) {
                    addSwipeDismissalDuringFill(anchorPosition, pushAmount);
                } else {
                    cancelSwipeDismissalCandidate(
                            anchorPosition != RecyclerView.NO_POSITION
                                    ? anchorPosition
                                    : mDismissingPosition);
                }
                return;
            }
            final boolean activeAnchorEligible =
                    mSwipeReplacementActive
                            ? anchorPosition == mDismissingPosition
                            : anchorPosition <= Math.round(mProgress);
            if (active
                    && anchorPosition != RecyclerView.NO_POSITION
                    && activeAnchorEligible) {
                updateSwipePreview(anchorPosition, pushAmount);
                return;
            }
            if (mSwipeVirtualTargetActive && mSwipeFillAnimator == null) {
                cancelSwipePreview();
            } else if (!mSwipeVirtualTargetActive) {
                mSwipePushAnchor = RecyclerView.NO_POSITION;
                mSwipePushProgress = 0f;
                mSwipePushActive = false;
                mRecyclerView.requestLayout();
            }
        }

        private void updateSwipePreview(int anchorPosition, float progress) {
            if (!mSwipeReplacementActive) {
                if (!prepareSwipeReplacement(anchorPosition, progress)) return;
                captureSwipeFillStartDistances();
                mSwipeVirtualTargetActive = true;
                mProgress = mSwipeReplacementTargetProgress;
            }
            if (anchorPosition != mDismissingPosition) return;
            mSwipeFillProgress = progress;
            mSwipeFillPending = progress > 0f;
            mRecyclerView.requestLayout();
        }

        private void addSwipeDismissalDuringFill(int anchorPosition, float progress) {
            final int tabId = resolveSwipeTabId(anchorPosition);
            AliceSwipeDismissal existing = findSwipeDismissal(anchorPosition, tabId);
            if (existing != null) {
                if (tabId != Tab.INVALID_TAB_ID) existing.tabId = tabId;
                if (anchorPosition != RecyclerView.NO_POSITION
                        && existing.position != anchorPosition) {
                    if (mDismissingPosition == existing.position) {
                        mDismissingPosition = anchorPosition;
                    }
                    existing.position = anchorPosition;
                    mSwipeFillStartDistances.clear();
                }
                mSwipeFillProgress = progress;
                mRecyclerView.requestLayout();
                return;
            }
            ValueAnimator runningAnimator = mSwipeFillAnimator;
            mSwipeFillAnimator = null;
            if (runningAnimator != null) runningAnimator.cancel();
            captureSwipeFillStartDistances();
            final int positionAfterPreviousRemovals =
                    anchorPosition - getSwipeDismissedCountBelow(anchorPosition);
            AliceSwipeDismissal candidate =
                    new AliceSwipeDismissal(anchorPosition, tabId);
            mSwipeDismissals.add(candidate);
            mDismissingPosition = anchorPosition;
            if (positionAfterPreviousRemovals
                    <= Math.round(mSwipeReplacementTargetProgress)) {
                candidate.targetShifted = true;
                mSwipeReplacementTargetProgress -= 1f;
            }
            mSwipeReplacementTargetProgress =
                    clampProgress(
                            mSwipeReplacementTargetProgress,
                            Math.max(
                                    0,
                                    getCurrentAdapterItemCount()
                                            - mSwipeDismissals.size()));
            mProgress = mSwipeReplacementTargetProgress;
            mSwipeFillProgress = progress;
            mSwipeFillPending = true;
            mRecyclerView.requestLayout();
        }

        private void cancelSwipeDismissalCandidate(int position) {
            AliceSwipeDismissal candidate = findSwipeDismissal(position);
            if (candidate == null || candidate.committed) return;
            captureSwipeFillStartDistances();
            mSwipeDismissals.remove(candidate);
            if (candidate.targetShifted) {
                mSwipeReplacementTargetProgress += 1f;
            }
            mSwipeReplacementTargetProgress =
                    clampProgress(
                            mSwipeReplacementTargetProgress,
                            Math.max(
                                    0,
                                    getCurrentAdapterItemCount()
                                            - mSwipeDismissals.size()));
            mSwipeFillProgress = 0f;
            mProgress = mSwipeReplacementTargetProgress;

            AliceSwipeDismissal committed = findLastCommittedSwipeDismissal();
            if (committed == null) {
                mSwipeDismissals.clear();
                mSwipeCommitted = false;
                mSwipeReplacementActive = false;
                mSwipeVirtualTargetActive = false;
                mDismissingPosition = RecyclerView.NO_POSITION;
                mSwipeFillStartDistances.clear();
                mSwipeFillPending = false;
                mProgress =
                        clampProgress(
                                mSwipeReplacementStartProgress,
                                getCurrentAdapterItemCount());
                mRecyclerView.requestLayout();
                return;
            }

            mDismissingPosition = committed.position;
            mSwipeFillPending = true;
            mRecyclerView.requestLayout();
            if (mSwipeFillAnimator == null) {
                beginSwipeReplacementFill(committed.position);
            }
        }

        private void cancelSwipePreview() {
            mSwipeVirtualTargetActive = false;
            mSwipeReplacementActive = false;
            mDismissingPosition = RecyclerView.NO_POSITION;
            mSwipeDismissals.clear();
            mProgress =
                    clampProgress(
                            mSwipeReplacementStartProgress,
                            getCurrentAdapterItemCount());
            mSwipeFillStartDistances.clear();
            mSwipeFillProgress = 0f;
            mSwipeFillPending = false;
            mSwipePushAnchor = RecyclerView.NO_POSITION;
            mSwipePushProgress = 0f;
            mSwipePushActive = false;
            mRecyclerView.requestLayout();
        }

        void clearSwipePushUnlessCommitted() {
            mRecyclerView.removeCallbacks(mSwipeClearRunnable);
            if (!mSwipeCommitted) {
                if (mSwipeVirtualTargetActive) {
                    cancelSwipePreview();
                } else {
                    setSwipePush(RecyclerView.NO_POSITION, 0f, false);
                }
                mDiagonalSwipeCandidate = false;
                mDiagonalDirectionBypassPending = false;
                snapToNearestCard();
            } else {
                cancelSwipeDismissalCandidate(mDismissingPosition);
            }
        }

        void animateNeighborAvoidance(int focusedPosition) {
            if (mTapFocusPosition == focusedPosition) return;
            onUserInteractionStarted();
            final int itemCount =
                    mRecyclerView.getAdapter() == null
                            ? 0
                            : mRecyclerView.getAdapter().getItemCount();
            if (itemCount == 0) {
                mRecyclerView.suppressLayout(false);
                if (mSavedItemAnimator != null) {
                    mRecyclerView.setItemAnimator(mSavedItemAnimator);
                    mSavedItemAnimator = null;
                }
                return;
            }
            if (mTapFocusPosition != RecyclerView.NO_POSITION) {
                cancelHubTapAnimation();
            }
            cancelEnterAnimation();
            mRecyclerView.suppressLayout(true);
            RecyclerView.ItemAnimator itemAnimator = mRecyclerView.getItemAnimator();
            if (itemAnimator != null) {
                itemAnimator.endAnimations();
                mSavedItemAnimator = itemAnimator;
                mRecyclerView.setItemAnimator(null);
            }
            mTapFocusView = findViewByPosition(focusedPosition);
            mTapFocusPosition =
                    Math.max(0, Math.min(itemCount - 1, focusedPosition));
            org.chromium.chrome.browser.hub.HubAnimationConstants
                    .setAliceHubTapAnimationStarter(mTapStarter);
        }

        void startTapAnimationNow() {
            if (mTapFocusView != null) {
                int currentFocusPosition = getPosition(mTapFocusView);
                if (currentFocusPosition != RecyclerView.NO_POSITION) {
                    mTapFocusPosition = currentFocusPosition;
                }
            }
            if (mTapFocusPosition == RecyclerView.NO_POSITION) {
                return;
            }
            org.chromium.chrome.browser.hub.HubAnimationConstants
                    .clearAliceHubAnimationStarter(mTapStarter);
            ValueAnimator animator = ValueAnimator.ofFloat(0f, 1f);
            mTapAnimator = animator;
            animator.setDuration(TAP_CARD_EXIT_DURATION_MS);
            animator.setInterpolator(
                    org.chromium.chrome.browser.hub.HubAnimationConstants
                            .ALICE_HUB_PREVIEW_INTERPOLATOR);
            final @Nullable View leftFirst =
                    findViewByPosition(mTapFocusPosition - 1);
            final @Nullable View rightFirst =
                    findViewByPosition(mTapFocusPosition + 1);
            final float leftGroupTranslation =
                    leftFirst == null
                            ? 0f
                            : getCardTapGroupTranslationX(
                                    leftFirst, mTapFocusPosition - 1);
            final float rightGroupTranslation =
                    rightFirst == null
                            ? 0f
                            : getCardTapGroupTranslationX(
                                    rightFirst, mTapFocusPosition + 1);
            animator.addUpdateListener(
                    animation -> {
                        final float progress = (float) animation.getAnimatedValue();
                        for (int i = 0; i < mRecyclerView.getChildCount(); i++) {
                            View child = mRecyclerView.getChildAt(i);
                            if (child == null) continue;
                            int position = mRecyclerView.getChildAdapterPosition(child);
                            if (position == RecyclerView.NO_POSITION) continue;
                            if (child == mTapFocusView
                                    || position == mTapFocusPosition) {
                                continue;
                            }
                            int distance = Math.abs(position - mTapFocusPosition);
                            float scaleGain =
                                    getTapNeighborScaleGain(
                                            position, mTapFocusPosition, distance);
                            float squeezeTranslation =
                                    position < mTapFocusPosition
                                            ? leftGroupTranslation
                                            : rightGroupTranslation;
                            squeezeTranslation *= getTapNeighborPushFactor(distance);

                            float baseScale =
                                    getScaleForDistance(getEffectiveDistance(position));
                            float targetScale = baseScale + scaleGain;
                            float cardProgress =
                                    getTapNeighborProgress(progress, distance);
                            child.setPivotX(child.getWidth() / 2f);
                            child.setPivotY(child.getHeight() / 2f);
                            child.setScaleX(
                                    baseScale + (targetScale - baseScale) * cardProgress);
                            child.setScaleY(
                                    baseScale + (targetScale - baseScale) * cardProgress);
                            child.setTranslationX(squeezeTranslation * cardProgress);
                            mTapAnimatingViews.put(child, true);
                        }
                        mRecyclerView.invalidate();
                    });
            animator.addListener(
                    new android.animation.AnimatorListenerAdapter() {
                        @Override
                        public void onAnimationEnd(android.animation.Animator animation) {
                            if (mTapAnimator == animator) mTapAnimator = null;
                        }
                    });
            animator.start();
            mRecyclerView.removeCallbacks(mTapResetRunnable);
            mRecyclerView.postDelayed(
                    mTapResetRunnable,
                    TAP_CARD_EXIT_DURATION_MS + 250);
        }

        void startEnterAnimationNow() {
            if (mEnterFocusPosition == RecyclerView.NO_POSITION) return;
            org.chromium.chrome.browser.hub.HubAnimationConstants
                    .clearAliceHubAnimationStarter(mEnterStarter);
            ValueAnimator previousAnimator = mEnterAnimator;
            mEnterAnimator = null;
            if (previousAnimator != null) previousAnimator.cancel();
            mTapAnimatingViews.clear();
            removeEnterAnimationPreDrawListener();
            ViewTreeObserver observer = mRecyclerView.getViewTreeObserver();
            if (observer.isAlive()) {
                observer.addOnPreDrawListener(mStartEnterAnimationOnPreDraw);
                mEnterAnimationPreDrawRegistered = true;
                mRecyclerView.invalidate();
            }
        }

        boolean startEnterAnimationOnPreDraw() {
            if (mEnterFocusPosition == RecyclerView.NO_POSITION
                    || !mRecyclerView.isAttachedToWindow()
                    || !mRecyclerView.isShown()
                    || !mRecyclerView.isLaidOut()
                    || mRecyclerView.getChildCount() == 0) {
                return true;
            }
            removeEnterAnimationPreDrawListener();
            startEnterAnimationAfterFrame();
            return true;
        }

        void removeEnterAnimationPreDrawListener() {
            if (!mEnterAnimationPreDrawRegistered) return;
            ViewTreeObserver observer = mRecyclerView.getViewTreeObserver();
            if (observer.isAlive()) {
                observer.removeOnPreDrawListener(mStartEnterAnimationOnPreDraw);
            }
            mEnterAnimationPreDrawRegistered = false;
        }

        void startEnterAnimationAfterFrame() {
            if (mEnterFocusPosition == RecyclerView.NO_POSITION) return;

            ValueAnimator animator = ValueAnimator.ofFloat(0f, 1f);
            mEnterAnimator = animator;
            animator.setDuration(HUB_PREVIEW_DURATION_MS);
            animator.setInterpolator(
                    org.chromium.chrome.browser.hub.HubAnimationConstants
                            .ALICE_HUB_PREVIEW_INTERPOLATOR);
            animator.addUpdateListener(
                    animation ->
                            applyEnterAnimationFrame(
                                    (float) animation.getAnimatedValue()));
            animator.addListener(
                    new android.animation.AnimatorListenerAdapter() {
                        @Override
                        public void onAnimationEnd(android.animation.Animator animation) {
                            if (mEnterAnimator != animator) return;
                            mEnterAnimator = null;
                            mEnterFocusPosition = RecyclerView.NO_POSITION;
                            mTapAnimatingViews.clear();
                            mRecyclerView.requestLayout();
                        }
                    });
            applyEnterAnimationFrame(0f);
            animator.start();
        }

        void applyEnterAnimationFrame(float progress) {
            final float clampedProgress = Math.max(0f, Math.min(1f, progress));
            for (int i = 0; i < mRecyclerView.getChildCount(); i++) {
                View child = mRecyclerView.getChildAt(i);
                if (child == null) continue;
                int position = mRecyclerView.getChildAdapterPosition(child);
                if (position == RecyclerView.NO_POSITION
                        || position == mEnterFocusPosition) {
                    continue;
                }
                int distance = Math.abs(position - mEnterFocusPosition);
                float scaleGain =
                        getTapNeighborScaleGain(
                                position, mEnterFocusPosition, distance);
                float baseScale = getScaleForDistance(getEffectiveDistance(position));
                float targetScale = baseScale + scaleGain;
                float cardProgress =
                        getTapNeighborProgress(clampedProgress, distance);
                float reverseProgress = 1f - cardProgress;
                float squeezeTranslation =
                        getCardSqueezeTranslationX(
                                child, position, mEnterFocusPosition);
                child.setPivotX(child.getWidth() / 2f);
                child.setPivotY(child.getHeight() / 2f);
                child.setScaleX(
                        baseScale + (targetScale - baseScale) * reverseProgress);
                child.setScaleY(
                        baseScale + (targetScale - baseScale) * reverseProgress);
                child.setTranslationX(squeezeTranslation * reverseProgress);
                mTapAnimatingViews.put(child, true);
            }
            mRecyclerView.invalidate();
        }

        private static float getTapNeighborProgress(float progress, int distance) {
            final float clampedProgress = Math.max(0f, Math.min(1f, progress));
            final float exponent =
                    Math.min(
                            1.06f,
                            0.86f + Math.min(4, Math.max(0, distance - 1)) * 0.05f);
            return (float) Math.pow(clampedProgress, exponent);
        }

        private static float getTapNeighborScaleGain(
                int position, int focusPosition, int distance) {
            return distance > 0 ? TAP_NEIGHBOR_SCALE_GAIN : 0f;
        }

        void resetTapAnimationIfNotEntering() {
            if (mEnterFocusPosition != RecyclerView.NO_POSITION
                    || mEnterAnimationPreDrawRegistered) {
                return;
            }
            cancelHubTapAnimation();
        }

        void cancelHubTapAnimation() {
            cancelHubTapAnimation(/* requestLayout= */ true);
        }

        private void cancelHubTapAnimation(boolean requestLayout) {
            mRecyclerView.removeCallbacks(mTapResetRunnable);
            org.chromium.chrome.browser.hub.HubAnimationConstants
                    .clearAliceHubAnimationStarter(mTapStarter);
            ValueAnimator tapAnimator = mTapAnimator;
            mTapAnimator = null;
            if (tapAnimator != null) tapAnimator.cancel();

            cancelEnterAnimation(requestLayout);
            for (View child : mTapAnimatingViews.keySet()) {
                if (child != null) {
                    child.animate().cancel();
                }
            }
            mTapAnimatingViews.clear();
            mTapFocusPosition = RecyclerView.NO_POSITION;
            mTapFocusView = null;
            if (mSavedItemAnimator != null) {
                mRecyclerView.setItemAnimator(mSavedItemAnimator);
                mSavedItemAnimator = null;
            }
            mRecyclerView.suppressLayout(false);
            if (requestLayout) {
                mRecyclerView.requestLayout();
            } else {
                resetVisibleChildTransforms();
            }
        }

        private void resetVisibleChildTransforms() {
            for (int i = 0; i < getChildCount(); i++) {
                View child = getChildAt(i);
                if (child == null) continue;
                int position = mRecyclerView.getChildAdapterPosition(child);
                if (position == RecyclerView.NO_POSITION) continue;
                applyLayoutChildTransform(child, getEffectiveDistance(position));
            }
        }

        boolean isTapAnimating(View child) {
            return !mTapAnimatingViews.isEmpty() && mTapAnimatingViews.containsKey(child);
        }

        float getEffectiveDistance(int position) {
            if (!mSwipeReplacementActive
                    && mDismissingPosition == RecyclerView.NO_POSITION
                    && !mSwipePushActive
                    && mSwipeUndoRestoredPosition == RecyclerView.NO_POSITION) {
                return position - mProgress;
            }
            if (mSwipeVirtualTargetActive) {
                Float startDistance = mSwipeFillStartDistances.get(position);
                if (isSwipeDismissed(position)) {
                    // 已进入补位事务、但尚未真实删除的卡片保持捕获时的可见槽位；
                    // 后续删除只重排幸存卡，不能把它们拽回首次事务的起点。
                    return startDistance != null
                            ? startDistance
                            : position - mSwipeReplacementStartProgress;
                }
                final int positionAfterRemoval =
                        position - getSwipeDismissedCountBelow(position);
                final float targetDistance =
                        positionAfterRemoval - mSwipeReplacementTargetProgress;
                if (startDistance == null) {
                    startDistance = position - mSwipeReplacementStartProgress;
                }
                return startDistance
                        + (targetDistance - startDistance) * mSwipeFillProgress;
            }
            float distance = position - mProgress;
            if (mSwipePushActive
                    && mSwipePushAnchor != RecyclerView.NO_POSITION
                    && position < mSwipePushAnchor) {
                distance += mSwipePushProgress * SWIPE_PUSH_FRACTION;
            }
            if (mSwipeUndoRestoredPosition != RecyclerView.NO_POSITION) {
                if (!mSwipeUndoAvoidRight
                        && position < mSwipeUndoRestoredPosition) {
                    distance += mSwipeUndoAvoidanceProgress;
                } else if (mSwipeUndoAvoidRight
                        && position > mSwipeUndoRestoredPosition) {
                    distance -= mSwipeUndoAvoidanceProgress;
                }
            }
            return distance;
        }

        float getCardSqueezeTranslationX(View card, int position, int focusPosition) {
            final int distance = Math.abs(position - focusPosition);
            if (distance <= 0 || card.getWidth() <= 0) return 0f;
            final float direction = position < focusPosition ? -1f : 1f;
            final float baseFraction =
                    position < focusPosition
                            ? TAP_LEFT_NEIGHBOR_SQUEEZE_FRACTION
                            : TAP_RIGHT_NEIGHBOR_SQUEEZE_FRACTION;
            final float squeezeFraction =
                    baseFraction
                            + TAP_NEIGHBOR_SQUEEZE_FRONT_FRACTION
                                    * (float)
                                    Math.pow(
                                            1f / distance,
                                            TAP_NEIGHBOR_SQUEEZE_FALLOFF);
            return direction * card.getWidth() * squeezeFraction;
        }

        float getCardTapGroupTranslationX(View firstCard, int firstPosition) {
            if (firstCard.getWidth() <= 0) return 0f;
            final float targetScale =
                    getScaleForDistance(getEffectiveDistance(firstPosition))
                            + TAP_NEIGHBOR_SCALE_GAIN;
            final float scaledWidth = firstCard.getWidth() * targetScale;
            final float scaledLeft =
                    firstCard.getLeft() + (firstCard.getWidth() - scaledWidth) / 2f;
            final float edgeInset = TAP_NEIGHBOR_EDGE_INSET_DP * mDensity;
            return firstPosition < mTapFocusPosition
                    ? Math.min(0f, edgeInset - scaledLeft - scaledWidth)
                    : Math.max(0f, getWidth() - edgeInset - scaledLeft);
        }

        private static float getTapNeighborPushFactor(int distance) {
            final int steps = Math.max(0, distance - 1);
            return Math.max(
                    TAP_NEIGHBOR_MIN_PUSH_FACTOR,
                    1f / (1f + steps * TAP_NEIGHBOR_PUSH_DECAY_PER_CARD));
        }

        private boolean requestPredictiveSnap(float velocityX) {
            final float speedPxPerMs = Math.abs(velocityX);
            if (speedPxPerMs < 0.01f || mPredictiveSnapRequested) return false;
            final int itemCount =
                    mRecyclerView.getAdapter() == null
                            ? 0
                            : mRecyclerView.getAdapter().getItemCount();
            if (itemCount == 0) return false;
            final int direction = velocityX > 0f ? -1 : 1;
            final float stepPx =
                    getLayoutCardWidthPx() * SCROLL_STEP_FRACTION;
            final float projectedSteps =
                    speedPxPerMs * SNAP_PROJECTION_TIME_MS / stepPx;
            final float projectedProgress =
                    mProgress + direction * projectedSteps;
            final float edgeBounceProjectedProgress =
                    mProgress
                            + direction
                                    * speedPxPerMs
                                    * EDGE_BOUNCE_PROJECTION_TIME_MS
                                    / stepPx;
            final int edgeTarget =
                    Math.max(
                            0,
                            Math.min(
                                    itemCount - 1,
                                    Math.round(projectedProgress)));
            final boolean movingPastFirst = edgeTarget == 0 && velocityX > 0f;
            final boolean movingPastLast =
                    edgeTarget == itemCount - 1 && velocityX < 0f;
            final float edgeOvershootProgress =
                    movingPastFirst
                            ? -edgeBounceProjectedProgress
                            : edgeBounceProjectedProgress - (itemCount - 1f);
            mEdgeBounceRequested =
                    (movingPastFirst || movingPastLast)
                            && edgeOvershootProgress
                                    > getEdgeBounceLandingToleranceProgress()
                            && getNormalizedEdgeBounceSpeed(
                                            mLastReleaseVelocityPxPerMs)
                                    > 0f;
            mPredictedSnapProgress = edgeTarget;
            mHasPredictedSnapProgress = !mEdgeBounceRequested;
            mPredictiveSnapRequested = true;
            return true;
        }

        void snapToNearestCard() {
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mSnapPending = true;
            if (mStackDragActive
                    || mReorderAnimator != null
                    || mReorderExpansionProgress > 0.001f
                    || mUserInteractionActive
                    || mSwipeCommitted
                    || mSwipeReplacementActive
                    || mSwipeAwaitingDataRemoval
                    || mSwipePushActive) {
                return;
            }
            mRecyclerView.post(mSnapRunnable);
        }

        private void beginPredictiveSnap() {
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mPredictiveSnapRequested = false;
            if (mStackDragActive
                    || mReorderAnimator != null
                    || mReorderExpansionProgress > 0.001f
                    || mUserInteractionActive
                    || mSwipeCommitted
                    || mSwipeAwaitingDataRemoval) {
                return;
            }
            if (mRecyclerView.getScrollState() != RecyclerView.SCROLL_STATE_IDLE) {
                mRecyclerView.stopScroll();
            }
            performSnap();
        }

        private void performSnap() {
            if (!mSnapPending) return;
            if (mStackDragActive
                    || mReorderAnimator != null
                    || mReorderExpansionProgress > 0.001f
                    || mUserInteractionActive
                    || mSwipeCommitted
                    || mSwipeReplacementActive
                    || mSwipeAwaitingDataRemoval
                    || mSwipePushActive) {
                return;
            }
            if (mRecyclerView.getScrollState() != RecyclerView.SCROLL_STATE_IDLE) {
                mRecyclerView.postOnAnimation(mSnapRunnable);
                return;
            }
            mSnapPending = false;
            final int itemCount =
                    mRecyclerView.getAdapter() == null
                            ? 0
                            : mRecyclerView.getAdapter().getItemCount();
            if (itemCount == 0) return;

            float target;
            if (mHasPredictedSnapProgress) {
                target = mPredictedSnapProgress;
                mHasPredictedSnapProgress = false;
            } else {
                target = Math.round(mProgress);
            }
            final boolean outsideCurrent = isOutsideEdge(mProgress, itemCount);
            if (!mEdgeBounceRequested && outsideCurrent) {
                startEdgeReturn(clampProgress(mProgress, itemCount));
                return;
            }
            if (mEdgeBounceRequested && outsideCurrent) {
                startEdgeBounce(itemCount);
                return;
            }
            if (Math.abs(target - mProgress) < 0.001f) return;

            final float stepPx =
                    getLayoutCardWidthPx() * SCROLL_STEP_FRACTION;
            final int snapDx =
                    Math.round((target - mProgress) * stepPx);
            if (snapDx != 0) {
                mRecyclerView.smoothScrollBy(
                        snapDx,
                        0,
                        org.chromium.chrome.browser.hub.HubAnimationConstants
                                .ALICE_SCROLL_INTERPOLATOR);
            }
        }

        void scrollToPositionWithOffset(int position, int offset) {
            mPendingScroll = true;
            mPendingPosition = position;
            requestLayout();
        }

        @Override
        public void prepareForDrop(View view, View target, int x, int y) {
            if (mStackDragActive) return;
            final int targetPosition = getPosition(target);
            final int itemCount = getCurrentAdapterItemCount();
            if (targetPosition == RecyclerView.NO_POSITION || itemCount == 0) return;
            final int cardWidthPx = getLayoutCardWidthPx();
            final int cardHeightPx = getLayoutCardHeightPx();
            final int targetLeft =
                    getCardLeftPx(targetPosition, cardWidthPx, itemCount);
            final int fromLeft = view.getLeft();
            layoutDecoratedWithMargins(
                    view,
                    targetLeft,
                    target.getTop(),
                    targetLeft + cardWidthPx,
                    target.getTop() + cardHeightPx);
            view.setTranslationX(fromLeft - targetLeft);
        }

        @Override
        public void scrollToPosition(int position) {
            scrollToPositionWithOffset(position, 0);
        }

        void restoreSwipeUndoPosition(int position) {
            final int itemCount =
                    mRecyclerView.getAdapter() == null
                            ? 0
                            : mRecyclerView.getAdapter().getItemCount();
            if (itemCount == 0) return;
            final boolean hasRelativeOffset = mSwipeUndoOffsetValid;
            final float relativeOffset = mSwipeUndoRelativeOffset;
            resetSwipeState();
            cancelSwipeUndoAnimation();
            final float restoreProgress =
                    hasRelativeOffset ? position - relativeOffset : position;
            final float targetProgress = clampProgress(restoreProgress, itemCount);
            mProgress = targetProgress;
            mPendingScroll = false;
            mPendingPosition = RecyclerView.NO_POSITION;
            mSwipeUndoOffsetValid = false;
            mSwipeUndoRestoredPosition =
                    Math.max(0, Math.min(itemCount - 1, position));
            mSwipeUndoAvoidanceProgress = 1f;
            mSwipeUndoAvoidRight =
                    position == 0
                            || (hasRelativeOffset && relativeOffset > 0.5f);
            mSwipeUndoDropProgress = 1f;
            mSwipeUndoRestoredView = null;
            ValueAnimator animator = ValueAnimator.ofFloat(1f, 0f);
            mSwipeUndoAnimator = animator;
            animator.setDuration(HUB_PREVIEW_DURATION_MS);
            animator.setInterpolator(
                    org.chromium.chrome.browser.hub.HubAnimationConstants
                            .ALICE_SWIPE_RETURN_INTERPOLATOR);
            animator.addUpdateListener(
                    animation -> {
                        final float progress = (float) animation.getAnimatedValue();
                        mSwipeUndoAvoidanceProgress = progress;
                        mSwipeUndoDropProgress = progress;
                        mRecyclerView.requestLayout();
                    });
            animator.addListener(
                    new android.animation.AnimatorListenerAdapter() {
                        @Override
                        public void onAnimationEnd(android.animation.Animator animation) {
                            if (mSwipeUndoAnimator != animator) return;
                            mSwipeUndoAvoidanceProgress = 0f;
                            mSwipeUndoAvoidRight = false;
                            mSwipeUndoDropProgress = 0f;
                            mSwipeUndoRestoredPosition = RecyclerView.NO_POSITION;
                            if (mSwipeUndoRestoredView != null) {
                                mSwipeUndoRestoredView.setTranslationY(0f);
                                mSwipeUndoRestoredView = null;
                            }
                            mSwipeUndoAnimator = null;
                            mRecyclerView.requestLayout();
                        }
                    });
            animator.start();
        }

        void resetAfterHiding() {
            // 先执行已提交的关闭回调，再清理补位，避免丢失关闭操作。
            cancelSwipeFillAnimations();
            cancelSwipeUndoAnimation();
            cancelEdgeMotion();
            cancelEdgeBounce();
            resetSwipeState();
            if (mTapFocusPosition != RecyclerView.NO_POSITION) {
                cancelHubTapAnimation(/* requestLayout= */ false);
            }
        }

        private void resetSwipeState() {
            mRecyclerView.removeCallbacks(mSnapAfterRemoval);
            mRecyclerView.removeCallbacks(mSnapRunnable);
            mSnapPending = false;
            mRecyclerView.removeCallbacks(mSwipeClearRunnable);
            clearSwipeFillAnimation();
            mSwipeDismissals.clear();
            mSwipeFillFrozen = false;
            mSwipeCommitted = false;
            mSwipeReplacementActive = false;
            mSwipeVirtualTargetActive = false;
            mDismissingPosition = RecyclerView.NO_POSITION;
            mSwipeAwaitingDataRemoval = false;
            mSwipePushAnchor = RecyclerView.NO_POSITION;
            mSwipePushProgress = 0f;
            mSwipePushActive = false;
            mDiagonalSwipeCandidate = false;
            mDiagonalDirectionBypassPending = false;
            mUserInteractionActive = false;
            restoreSwipeItemAnimatorWhenIdle();
        }

        void resetToLastCard() {
            final int itemCount =
                    mRecyclerView.getAdapter() == null
                            ? 0
                            : mRecyclerView.getAdapter().getItemCount();
            if (itemCount == 0) return;
            resetToCard(itemCount - 1);
        }

        void resetToCard(int position) {
            final int itemCount =
                    mRecyclerView.getAdapter() == null
                            ? 0
                            : mRecyclerView.getAdapter().getItemCount();
            if (itemCount == 0) return;
            final int targetPosition = Math.max(0, Math.min(itemCount - 1, position));
            final boolean hadTransientMotion =
                    mSwipeReplacementActive
                            || mSwipeVirtualTargetActive
                            || mSwipePushActive
                            || mSwipeFillAnimator != null
                            || mEdgeMotionAnimator != null
                            || mEdgeBounceAnimator != null;
            cancelEdgeMotion();
            cancelEdgeBounce();
            mHasPredictedSnapProgress = false;
            mEdgeBounceRequested = false;
            mEdgeDragOverscrollAllowed = false;
            mPredictiveSnapRequested = false;
            cancelSwipeFillAnimations();
            // 延迟到本次布局的删除通知不能再清掉当前标签的居中请求。
            resetSwipeState();
            // 上一次卡片的延迟 reset 不能取消新一轮进入动画。
            mRecyclerView.removeCallbacks(mTapResetRunnable);
            if (mTapFocusPosition != RecyclerView.NO_POSITION
                    || mTapAnimator != null
                    || mEnterFocusPosition != RecyclerView.NO_POSITION
                    || mEnterAnimationPreDrawRegistered) {
                cancelHubTapAnimation(/* requestLayout= */ false);
            }
            // 复用的列表可能还在播放上一次删除引起的移动，先结束再判断是否居中。
            RecyclerView.ItemAnimator itemAnimator = mRecyclerView.getItemAnimator();
            if (itemAnimator != null && itemAnimator.isRunning()) itemAnimator.endAnimations();
            final @Nullable View targetView = findViewByPosition(targetPosition);
            final boolean alreadySettled =
                    !hadTransientMotion
                            && mDidInitialLayout
                            && Math.abs(mProgress - targetPosition) < 0.001f
                            && targetView != null
                            && Math.abs(
                                            targetView.getLeft()
                                                    - getCardLeftPx(
                                                            targetPosition,
                                                            getLayoutCardWidthPx(),
                                                            itemCount))
                                    <= 1
                            && Math.abs(targetView.getTranslationX()) < 0.5f
                            && !mRecyclerView.isLayoutRequested();
            mPendingScroll = !alreadySettled;
            mPendingPosition =
                    alreadySettled ? RecyclerView.NO_POSITION : targetPosition;
            mEnterFocusPosition = targetPosition;
            org.chromium.chrome.browser.hub.HubAnimationConstants
                    .setAliceHubEnterAnimationStarter(mEnterStarter);
            if (!alreadySettled) mRecyclerView.requestLayout();
        }

        @Override
        public boolean canScrollHorizontally() {
            return !mDiagonalSwipeCandidate;
        }

        @Override
        public View findViewByPosition(int position) {
            for (int i = 0; i < getChildCount(); i++) {
                View child = getChildAt(i);
                if (child != null && getPosition(child) == position) return child;
            }
            return null;
        }

        public int findFirstVisibleItemPosition() {
            int first = RecyclerView.NO_POSITION;
            final int visibleStart = getPaddingLeft();
            for (int i = 0; i < getChildCount(); i++) {
                View child = getChildAt(i);
                if (child == null || child.getRight() <= visibleStart) continue;
                final int position = getPosition(child);
                if (first == RecyclerView.NO_POSITION || position < first) first = position;
            }
            return first;
        }

        public int findLastVisibleItemPosition() {
            int last = RecyclerView.NO_POSITION;
            final int visibleEnd = getWidth() - getPaddingRight();
            for (int i = 0; i < getChildCount(); i++) {
                View child = getChildAt(i);
                if (child == null || child.getLeft() >= visibleEnd) continue;
                final int position = getPosition(child);
                if (last == RecyclerView.NO_POSITION || position > last) last = position;
            }
            return last;
        }

        public int findFirstCompletelyVisibleItemPosition() {
            int first = RecyclerView.NO_POSITION;
            final int visibleStart = getPaddingLeft();
            final int visibleEnd = getWidth() - getPaddingRight();
            for (int i = 0; i < getChildCount(); i++) {
                View child = getChildAt(i);
                if (child == null
                        || child.getLeft() < visibleStart
                        || child.getRight() > visibleEnd) {
                    continue;
                }
                final int position = getPosition(child);
                if (first == RecyclerView.NO_POSITION || position < first) first = position;
            }
            return first;
        }

        public int findLastCompletelyVisibleItemPosition() {
            int last = RecyclerView.NO_POSITION;
            final int visibleStart = getPaddingLeft();
            final int visibleEnd = getWidth() - getPaddingRight();
            for (int i = 0; i < getChildCount(); i++) {
                View child = getChildAt(i);
                if (child == null
                        || child.getLeft() < visibleStart
                        || child.getRight() > visibleEnd) {
                    continue;
                }
                final int position = getPosition(child);
                if (last == RecyclerView.NO_POSITION || position > last) last = position;
            }
            return last;
        }

        @Override
        public int computeHorizontalScrollOffset(RecyclerView.State state) {
            return Math.round(
                    mProgress
                            * getLayoutCardWidthPx()
                            * SCROLL_STEP_FRACTION);
        }

        @Override
        public int computeHorizontalScrollExtent(RecyclerView.State state) {
            return Math.max(0, getWidth() - getPaddingLeft() - getPaddingRight());
        }

        @Override
        public int computeHorizontalScrollRange(RecyclerView.State state) {
            final int itemCount = state.getItemCount();
            if (itemCount == 0) return 0;
            final int cardWidthPx = getLayoutCardWidthPx();
            return Math.round(
                            (itemCount - 1)
                                    * cardWidthPx
                                    * SCROLL_STEP_FRACTION)
                    + computeHorizontalScrollExtent(state);
        }

        @Override
        public RecyclerView.LayoutParams generateDefaultLayoutParams() {
            return new RecyclerView.LayoutParams(
                    RecyclerView.LayoutParams.WRAP_CONTENT,
                    RecyclerView.LayoutParams.MATCH_PARENT);
        }

        @Override
        public boolean supportsPredictiveItemAnimations() {
            return false;
        }

        private void fillVisible(
                RecyclerView.Recycler recycler,
                int itemCount,
                int cardWidthPx,
                int cardHeightPx) {
            final float layoutAnchorProgress =
                    mSwipeVirtualTargetActive
                            ? mSwipeReplacementStartProgress
                            : mProgress;
            final int anchor =
                    Math.max(
                            0,
                            Math.min(itemCount - 1, Math.round(layoutAnchorProgress)));
            int firstVisible = Math.max(0, anchor - MAX_ATTACHED_LEFT_CARDS);
            int lastVisible = Math.min(itemCount - 1, anchor + MAX_ATTACHED_RIGHT_CARDS);

            for (int i = getChildCount() - 1; i >= 0; i--) {
                View child = getChildAt(i);
                if (child == null) continue;
                final int position = getPosition(child);
                final int adapterPosition =
                        mRecyclerView.getChildAdapterPosition(child);
                if (position == RecyclerView.NO_POSITION
                        || (!mSwipeVirtualTargetActive
                                && !mSwipeReplacementCompletionInProgress
                                && adapterPosition == RecyclerView.NO_POSITION)) {
                    cancelSwipeFillAnimation(child);
                    sStackCards.remove(child);
                    removeAndRecycleViewAt(i, recycler);
                    continue;
                }
                if (position < firstVisible || position > lastVisible) {
                    cancelSwipeFillAnimation(child);
                    sStackCards.remove(child);
                    removeAndRecycleViewAt(i, recycler);
                }
            }

            final int top = mCachedTopPx;

            for (int position = firstVisible; position <= lastVisible; position++) {
                if (mSwipeVirtualTargetActive && isSwipeDismissed(position)) continue;
                final float effectiveDistance = getEffectiveDistance(position);
                final int left =
                        getCardLeftPx(position, effectiveDistance, cardWidthPx, itemCount);

                View child = findViewByPosition(position);
                if (child == null) {
                    child = recycler.getViewForPosition(position);
                    int insertionIndex = 0;
                    for (int i = 0; i < getChildCount(); i++) {
                        View attachedChild = getChildAt(i);
                        if (attachedChild != null && getPosition(attachedChild) < position) {
                            insertionIndex++;
                        }
                    }
                    addView(child, insertionIndex);
                }
                final boolean needsMeasure =
                        child.getWidth() != cardWidthPx
                                || child.getHeight() != cardHeightPx
                                || child.isLayoutRequested();
                if (needsMeasure) {
                    child.measure(
                            View.MeasureSpec.makeMeasureSpec(
                                    cardWidthPx, View.MeasureSpec.EXACTLY),
                            View.MeasureSpec.makeMeasureSpec(
                                    cardHeightPx, View.MeasureSpec.EXACTLY));
                }
                if (!needsMeasure) {
                    final int offsetX = left - child.getLeft();
                    final int offsetY = top - child.getTop();
                    if (offsetX != 0) child.offsetLeftAndRight(offsetX);
                    if (offsetY != 0) child.offsetTopAndBottom(offsetY);
                } else {
                    layoutDecoratedWithMargins(
                            child, left, top, left + cardWidthPx, top + cardHeightPx);
                }
                sStackCards.put(child, true);
                if (!isTapAnimating(child)) {
                    applyLayoutChildTransform(child, effectiveDistance);
                }
                // 普通卡片的堆叠顺序由 ChildDrawingOrderCallback 控制，
                // 保持 translationZ=0，避免硬件绘制时卡片盖住画布上的逐卡阴影。
                final float targetZ = child == mReorderSelectedView ? 1f : 0f;
                if (Math.abs(child.getTranslationZ() - targetZ) > 0.0001f) {
                    child.setTranslationZ(targetZ);
                }
                applyReorderAvoidanceTranslation(child, left);
                applySwipeUndoDropTranslation(child, position);
            }
        }

        private int getCardLeftPx(int position, int cardWidthPx, int itemCount) {
            return getCardLeftPx(
                    position, getEffectiveDistance(position), cardWidthPx, itemCount);
        }

        private int getCardLeftPx(
                int position,
                float effectiveDistance,
                int cardWidthPx,
                int itemCount) {
            final int normalLeft =
                    AliceTabStackHelper.getCardLeftPx(
                            getLayoutDistance(effectiveDistance),
                            getWidth(),
                            cardWidthPx,
                            getCardInsetPx());
            if (mReorderExpansionProgress <= 0f) return normalLeft;
            final float reorderExpandedLeft =
                    (getWidth() - cardWidthPx) / 2f
                            + (position - mProgress)
                                    * cardWidthPx
                                    * REORDER_STEP_FRACTION;
            return Math.round(
                    normalLeft
                            + (reorderExpandedLeft - normalLeft)
                                    * mReorderExpansionProgress);
        }

        private float getLayoutDistance(float distance) {
            return mProgress < 0f
                    ? distance + mProgress * (1f - LEFT_EDGE_EXPANSION_FACTOR)
                    : distance;
        }

        private float getLayoutScale(float distance) {
            final float normalScale = getScaleForDistance(distance);
            return normalScale
                    + (REORDER_SCALE - normalScale) * mReorderExpansionProgress;
        }

        private void cancelSwipeFillAnimation(View child) {
            child.animate().cancel();
        }

        private void applyLayoutChildTransform(View child, float distance) {
            final float scale = getLayoutScale(distance);
            final float pivotX = child.getWidth() / 2f;
            final float pivotY = child.getHeight() / 2f;
            if (child.getPivotX() != pivotX) child.setPivotX(pivotX);
            if (child.getPivotY() != pivotY) child.setPivotY(pivotY);
            if (Math.abs(child.getScaleX() - scale) > 0.001f) child.setScaleX(scale);
            if (Math.abs(child.getScaleY() - scale) > 0.001f) child.setScaleY(scale);
            if (!mStackDragActive
                    && (mReorderAvoidingViews.isEmpty()
                            || !mReorderAvoidingViews.containsKey(child))
                    && child.getTranslationX() != 0f) {
                child.setTranslationX(0f);
            }
        }

        private void applyReorderAvoidanceTranslation(View child, int newLeft) {
            if (mReorderAvoidanceStartLefts.isEmpty()) return;
            Integer startLeft = mReorderAvoidanceStartLefts.remove(child);
            if (startLeft == null) return;
            final int startTranslationX = startLeft - newLeft;
            if (startTranslationX == 0) return;
            child.animate().cancel();
            final int generation = ++mReorderAvoidanceGeneration;
            mReorderAvoidingViews.put(child, true);
            mReorderAvoidanceGenerations.put(child, generation);
            child.setTranslationX(startTranslationX);
            child.animate()
                    .translationX(0f)
                    .setDuration(REORDER_AVOIDANCE_DURATION_MS)
                    .setInterpolator(REORDER_AVOIDANCE_INTERPOLATOR)
                    .withEndAction(
                            () -> {
                                if (!Integer.valueOf(generation)
                                        .equals(mReorderAvoidanceGenerations.get(child))) {
                                    return;
                                }
                                mReorderAvoidanceGenerations.remove(child);
                                mReorderAvoidingViews.remove(child);
                                child.setTranslationX(0f);
                            })
                    .start();
        }

        private void applySwipeUndoDropTranslation(View child, int position) {
            if (mSwipeUndoRestoredPosition == RecyclerView.NO_POSITION
                    || position != mSwipeUndoRestoredPosition) {
                return;
            }
            mSwipeUndoRestoredView = child;
            final float startOffset = -(child.getTop() + child.getHeight());
            child.setTranslationY(startOffset * mSwipeUndoDropProgress);
        }

        private float getMaxEdgeOverscrollProgress() {
            final float stepPx =
                    getLayoutCardWidthPx() * SCROLL_STEP_FRACTION;
            return EDGE_OVERSCROLL_DISTANCE_DP * mDensity / stepPx;
        }

        private float getMaxAnimatedEdgeExtensionProgress() {
            final float stepPx =
                    getLayoutCardWidthPx() * SCROLL_STEP_FRACTION;
            return EDGE_ANIMATION_EXTENSION_DISTANCE_DP * mDensity / stepPx;
        }

        private float applyEdgeOverscrollResistance(
                float progress, float progressDelta, int itemCount) {
            final float lastProgress = Math.max(0, itemCount - 1);
            final float maxOverscrollProgress =
                    mUserInteractionActive && mEdgeDragOverscrollAllowed
                            ? getMaxEdgeOverscrollProgress()
                            : getMaxAnimatedEdgeExtensionProgress()
                                    * getNormalizedEdgeBounceSpeed(
                                            mLastReleaseVelocityPxPerMs);
            if (!mUserInteractionActive && progress < -maxOverscrollProgress) {
                return progressDelta > 0f ? progress + progressDelta : progress;
            }
            if (!mUserInteractionActive
                    && progress > lastProgress + maxOverscrollProgress) {
                return progressDelta < 0f ? progress + progressDelta : progress;
            }
            if (!mUserInteractionActive
                    && !mEdgeBounceRequested) {
                return clampProgress(progress + progressDelta, itemCount);
            }
            if (progress < 0f && progressDelta > 0f) {
                return progress + progressDelta;
            }
            if (progress > lastProgress && progressDelta < 0f) {
                return progress + progressDelta;
            }

            if (progress < 0f) {
                final float resistance =
                        1f - 0.8f * Math.min(1f, -progress / maxOverscrollProgress);
                return Math.max(
                        -maxOverscrollProgress,
                        progress + progressDelta * resistance);
            }
            if (progress > lastProgress) {
                final float resistance =
                        1f
                                - 0.8f
                                        * Math.min(
                                                1f,
                                                (progress - lastProgress)
                                                        / maxOverscrollProgress);
                return Math.min(
                        lastProgress + maxOverscrollProgress,
                        progress + progressDelta * resistance);
            }

            final float targetProgress = progress + progressDelta;
            if (targetProgress < 0f) {
                return -getResistedEdgeOverscroll(
                        -targetProgress, maxOverscrollProgress);
            }
            if (targetProgress > lastProgress) {
                return lastProgress
                        + getResistedEdgeOverscroll(
                                targetProgress - lastProgress,
                                maxOverscrollProgress);
            }
            return targetProgress;
        }

        private float applyNormalDragResistance(
                float progress, float progressDelta, int itemCount) {
            if (progressDelta == 0f) return progressDelta;
            final float cardOutwardFraction =
                    Math.min(1f, Math.abs(progress - Math.round(progress)) * 2f);
            float resistance =
                    1f
                            - NORMAL_DRAG_MAX_RESISTANCE_FRACTION
                                    * cardOutwardFraction
                                    * cardOutwardFraction;
            if (itemCount <= 1) return progressDelta * resistance;

            final float lastProgress = itemCount - 1f;
            final float resistanceRange =
                    Math.min(NORMAL_EDGE_RESISTANCE_RANGE_PROGRESS, lastProgress);
            if (resistanceRange <= 0f) return progressDelta * resistance;

            final float outwardFraction;
            if (progressDelta < 0f) {
                outwardFraction =
                        Math.max(0f, Math.min(1f, (resistanceRange - progress) / resistanceRange));
            } else {
                outwardFraction =
                        Math.max(
                                0f,
                                Math.min(
                                        1f,
                                        (progress - (lastProgress - resistanceRange))
                                                / resistanceRange));
            }
            resistance *=
                    1f
                            - NORMAL_EDGE_MAX_RESISTANCE_FRACTION
                                    * outwardFraction
                                    * outwardFraction;
            return progressDelta * resistance;
        }

        private float getResistedEdgeOverscroll(
                float rawOverscrollProgress, float maxOverscrollProgress) {
            if (maxOverscrollProgress <= 0f) return 0f;
            final float rawFraction =
                    Math.min(
                            1f,
                            rawOverscrollProgress
                                    / (maxOverscrollProgress
                                            * EDGE_OVERSCROLL_DRAG_DISTANCE_MULTIPLIER));
            final float inverse = 1f - rawFraction;
            return maxOverscrollProgress * (1f - inverse * inverse);
        }

        private float clampProgressWithEdgeOverscroll(float progress, int itemCount) {
            final float lastProgress = Math.max(0, itemCount - 1);
            final float overscrollProgress = getMaxEdgeOverscrollProgress();
            return Math.max(
                    -overscrollProgress,
                    Math.min(lastProgress + overscrollProgress, progress));
        }

        private boolean isOutsideEdge(float progress, int itemCount) {
            final float lastProgress = Math.max(0, itemCount - 1);
            return progress < -0.001f || progress > lastProgress + 0.001f;
        }

        private void startEdgeReturn(float targetProgress) {
            final float startProgress = mProgress;
            if (Math.abs(targetProgress - startProgress) < 0.001f) return;

            cancelEdgeMotion();
            cancelEdgeBounce();
            mPredictiveSnapRequested = false;
            final ValueAnimator animator = ValueAnimator.ofFloat(0f, 1f);
            mEdgeMotionAnimator = animator;
            animator.setDuration(getEdgeMotionDurationMs());
            animator.setInterpolator(EDGE_MOTION_INTERPOLATOR);
            animator.addUpdateListener(
                    animation -> {
                        if (mEdgeMotionAnimator != animator) return;
                        final float fraction =
                                (float) animation.getAnimatedValue();
                        mProgress =
                                startProgress
                                        + (targetProgress - startProgress) * fraction;
                        mRecyclerView.requestLayout();
                    });
            animator.addListener(
                    new android.animation.AnimatorListenerAdapter() {
                        @Override
                        public void onAnimationEnd(android.animation.Animator animation) {
                            if (mEdgeMotionAnimator != animator) return;
                            mEdgeMotionAnimator = null;
                            mProgress = targetProgress;
                            mRecyclerView.requestLayout();
                        }
                    });
            animator.start();
        }

        private long getEdgeMotionDurationMs() {
            final float normalizedSpeed =
                    getNormalizedEdgeBounceSpeed(mLastHorizontalVelocityPxPerMs);
            return Math.round(
                    EDGE_MOTION_MAX_DURATION_MS
                            - (EDGE_MOTION_MAX_DURATION_MS
                                            - EDGE_MOTION_MIN_DURATION_MS)
                                    * normalizedSpeed);
        }

        private void cancelEdgeMotion() {
            final ValueAnimator animator = mEdgeMotionAnimator;
            mEdgeMotionAnimator = null;
            if (animator != null) animator.cancel();
        }

        private int getCurrentAdapterItemCount() {
            return mRecyclerView.getAdapter() == null
                    ? 0
                    : mRecyclerView.getAdapter().getItemCount();
        }

        private void startEdgeBounce(int itemCount) {
            final float startProgress = mProgress;
            final float endProgress = startProgress < 0f ? 0f : itemCount - 1f;
            if (Math.abs(endProgress - startProgress) < 0.001f) return;

            cancelEdgeBounce();
            mPredictiveSnapRequested = false;
            mEdgeBounceRequested = false;
            final ValueAnimator animator = ValueAnimator.ofFloat(0f, 1f);
            mEdgeBounceAnimator = animator;
            animator.setDuration(getEdgeMotionDurationMs());
            animator.setInterpolator(EDGE_MOTION_INTERPOLATOR);
            animator.addUpdateListener(
                    animation -> {
                        if (mEdgeBounceAnimator != animator) return;
                        final float fraction =
                                (float) animation.getAnimatedValue();
                        mProgress =
                                startProgress
                                        + (endProgress - startProgress) * fraction;
                        mRecyclerView.requestLayout();
                    });
            animator.addListener(
                    new android.animation.AnimatorListenerAdapter() {
                        @Override
                        public void onAnimationEnd(android.animation.Animator animation) {
                            if (mEdgeBounceAnimator != animator) return;
                            mEdgeBounceAnimator = null;
                            mProgress = endProgress;
                            mRecyclerView.requestLayout();
                        }
                    });
            animator.start();
        }

        private float getNormalizedEdgeBounceSpeed(float velocityPxPerMs) {
            final float clampedSpeed =
                    Math.max(
                            EDGE_MOTION_MIN_INPUT_VELOCITY_PX_PER_MS,
                            Math.min(
                                    EDGE_MOTION_MAX_INPUT_VELOCITY_PX_PER_MS,
                                    Math.abs(velocityPxPerMs)));
            return (clampedSpeed - EDGE_MOTION_MIN_INPUT_VELOCITY_PX_PER_MS)
                    / (EDGE_MOTION_MAX_INPUT_VELOCITY_PX_PER_MS
                            - EDGE_MOTION_MIN_INPUT_VELOCITY_PX_PER_MS);
        }

        private float getEdgeBounceLandingToleranceProgress() {
            final float stepPx =
                    getLayoutCardWidthPx() * SCROLL_STEP_FRACTION;
            return EDGE_BOUNCE_LANDING_TOLERANCE_DP * mDensity / stepPx;
        }

        private void cancelEdgeBounce() {
            final ValueAnimator animator = mEdgeBounceAnimator;
            mEdgeBounceAnimator = null;
            if (animator != null) animator.cancel();
        }

        private float clampProgress(float progress, int itemCount) {
            return Math.max(0f, Math.min(Math.max(0, itemCount - 1), progress));
        }

        float getProgress() {
            return mProgress;
        }

        private void refreshLayoutMetricsIfNeeded() {
            refreshLayoutMetricsIfNeeded(/* checkWindow= */ true);
        }

        private void refreshLayoutMetricsIfNeeded(boolean checkWindow) {
            final int width = mRecyclerView.getWidth();
            final int height = mRecyclerView.getHeight();
            final int topControlsHeight = mBrowserControls.getTopControlsHeight();
            final int bottomControlsHeight = mBrowserControls.getBottomControlsHeight();
            final int paddingTop = mRecyclerView.getPaddingTop();
            final int paddingBottom = mRecyclerView.getPaddingBottom();
            final boolean sameLayout =
                    width == mCachedWidth
                    && height == mCachedHeight
                    && topControlsHeight == mCachedTopControlsHeight
                    && bottomControlsHeight == mCachedBottomControlsHeight
                    && paddingTop == mCachedPaddingTop
                    && paddingBottom == mCachedPaddingBottom;
            // 布局时核对真实窗口；滚动时沿用上次布局的窗口边界。
            if (!checkWindow && sameLayout) return;
            @Nullable Activity activity =
                    org.chromium.base.ContextUtils.activityFromContext(
                            mRecyclerView.getContext());
            final Rect windowBounds =
                    activity == null ? new Rect() : getCurrentWindowBoundsPx(activity);
            final int windowWidth = windowBounds.width();
            final int windowHeight = windowBounds.height();
            if (sameLayout
                    && windowWidth == mCachedWindowWidth
                    && windowHeight == mCachedWindowHeight) {
                return;
            }

            mCachedWidth = width;
            mCachedHeight = height;
            mCachedWindowWidth = windowWidth;
            mCachedWindowHeight = windowHeight;
            mCachedTopControlsHeight = topControlsHeight;
            mCachedBottomControlsHeight = bottomControlsHeight;
            mCachedPaddingTop = paddingTop;
            mCachedPaddingBottom = paddingBottom;
            mCachedCardWidthPx = Math.max(1, getCardWidthPx(mRecyclerView, mBrowserControls));
            mCachedCardHeightPx = Math.max(1, getCardHeightPx(mRecyclerView, mBrowserControls));
            mCachedCardInsetPx =
                    mRecyclerView
                            .getResources()
                            .getDimensionPixelSize(R.dimen.tab_grid_card_margin);
            final int contentHeight = getContentHeight(mRecyclerView);
            mCachedTopPx =
                    paddingTop
                            + Math.max(
                                    0,
                                    (contentHeight - mCachedCardHeightPx) / 2
                                            + Math.round(
                                                    contentHeight * VERTICAL_BIAS_FRACTION))
                            + getCompactToolbarHalfHeightPx(mRecyclerView);
        }

        private int getLayoutCardWidthPx() {
            if (mCachedCardWidthPx <= 0) refreshLayoutMetricsIfNeeded();
            return mCachedCardWidthPx;
        }

        private int getLayoutCardHeightPx() {
            if (mCachedCardHeightPx <= 0) refreshLayoutMetricsIfNeeded();
            return mCachedCardHeightPx;
        }

        private int getCardInsetPx() {
            if (mCachedWidth < 0) refreshLayoutMetricsIfNeeded();
            return mCachedCardInsetPx;
        }

        private void runLayoutCompleted() {
            if (mOnLayoutCompleted != null) mOnLayoutCompleted.run();
        }
    }
}
ALICE_EOF

# ---------- 注册新增源文件（chrome_java 目标） ----------
sed -i 's|^  "java/src/org/chromium/chrome/browser/ChromeApplicationImplHooks.java",$|&\n  # Alice patch start 0036\n  "java/src/org/chromium/chrome/browser/tasks/tab_management/AliceTabStackHelper.java",\n  # Alice patch end 0036|' "$path6"

# ---------- 1) TabListCoordinator：GRID 分支记下网格布局管理器并应用当前样式 ----------
# 横滑和 RecyclerView 预取都会绑定卡片；隐藏时被清空的缓存卡片还会直接重新附着。
sed -i '/^                new SimpleRecyclerViewAdapter(mModelList) {$/a\
                    // Alice patch start 0036\
                    @Override\
                    public void onBindViewHolder(\
                            SimpleRecyclerViewAdapter.ViewHolder holder, int position) {\
                        restoreAliceThumbnailForCard(position);\
                        super.onBindViewHolder(holder, position);\
                    }\
\
                    @Override\
                    public void onViewAttachedToWindow(SimpleRecyclerViewAdapter.ViewHolder holder) {\
                        super.onViewAttachedToWindow(holder);\
                        restoreAliceThumbnailForCard(holder.getBindingAdapterPosition());\
                    }\
                    // Alice patch end 0036\
' "$path1"

# 上游的网格分支照常创建（这样切回「默认」样式时可以直接还原这个 LayoutManager），
# 建完再按设置看要不要换成横向堆叠布局。
sed -i '/^            mMediator.setRecyclerViewItemAnimationToggle(mRecyclerView::setDisableItemAnimations);$/a\
            // Alice patch start 0036\
            mMediator.setAliceSwipeUndoHandler(\
                    position ->\
                            AliceTabStackHelper.restoreSwipeUndoPosition(\
                                    mRecyclerView, position));\
            // Alice patch end 0036\
' "$path1"

sed -i '/^                updateGridCardLayout(frame.width());$/a\
                // Alice patch start 0036\
                // 记住上游的网格布局管理器：切回「默认」样式时用它还原。\
                mAliceGridLayoutManager = gridLayoutManager;\
                if (AliceTabStackHelper.isGridTabSwitcher(componentId)) {\
                    mAliceTabSwitcherGrid = true;\
                    updateAliceTabSwitcherStyleIfNeeded();\
                }\
                // Alice patch end 0036\
' "$path1"

# ---------- 2) TabListCoordinator：记录横向样式相关的状态 ----------
sed -i '/^    private @Nullable OnLayoutChangeListener mListLayoutListener;$/a\
    // Alice patch start 0036\
    /** 上游 GRID 模式创建的网格布局管理器（切回「默认」样式时还原用）。 */\
    private @Nullable GridLayoutManager mAliceGridLayoutManager;\
\
    /** 本协调器是不是标签切换器网格（只有它对「标签切换器」设置生效）。 */\
    private boolean mAliceTabSwitcherGrid;\
\
    /** 已经应用到界面上的样式；初始值按默认样式处理，避免改动上游首屏。 */\
    private int mAliceAppliedStyle = AliceTabStackHelper.STYLE_DEFAULT;\
\
    /** 重入后下一帧强制刷新所有可见卡片的缩略图。 */\
    private boolean mAliceRefreshVisibleThumbnailsAfterResume;\
\
    /** 横向卡片尺寸更新已经排到本次布局结束之后。 */\
    private boolean mAliceCardLayoutUpdateScheduled;\
    // Alice patch end 0036\
' "$path1"

# ---------- 3) TabListCoordinator：改设置后不用重启浏览器 ----------
sed -i '/^        mMediator.resetWithListOfTabs(tabs, tabGroupSyncIds, quickMode);$/i\
        // Alice patch start 0036\
        // 设置里换过「标签切换器」样式的话，这里就把布局换过来（不用重启浏览器）。\
        updateAliceTabSwitcherStyleIfNeeded();\
        // 模型绑定缩略图前先固定横向卡片尺寸，避免同一标签按临时尺寸重复解码。\
        if (AliceTabStackHelper.isStackLayout(mRecyclerView)) {\
            updateAliceStackCardLayout(mRecyclerView.getWidth());\
        }\
        // Alice patch end 0036\
' "$path1"


# ---------- 4) TabListCoordinator：横向样式的卡片尺寸 ----------
sed -i '/^    public void onDestroy() {$/a\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(mRecyclerView)) {\
            AliceTabStackHelper.tearDown(mRecyclerView);\
        }\
        // Alice patch end 0036' "$path1"

sed -i '/^    private void updateGridCardLayout(int viewWidth) {$/i\
    // Alice patch start 0036\
    /**\
     * 按设置里的「标签切换器」样式装上/卸掉横向堆叠布局。可以重复调用（幂等）：\
     * 设置里换成别的样式后，下一次打开标签管理页就会切过来，不用重启浏览器。\
     */\
    private void updateAliceTabSwitcherStyleIfNeeded() {\
        if (!mAliceTabSwitcherGrid) return;\
        final int selectedStyle = AliceTabStackHelper.getStyle();\
        final int style = AliceTabStackHelper.getEffectiveStyle();\
        final boolean horizontal = style == AliceTabStackHelper.STYLE_HORIZONTAL;\
        final boolean appliedHorizontal =\
                mAliceAppliedStyle == AliceTabStackHelper.STYLE_HORIZONTAL\
                        || mAliceAppliedStyle\
                                == AliceTabStackHelper.STYLE_HORIZONTAL_NO_REORDER;\
        if (horizontal == appliedHorizontal) {\
            mAliceAppliedStyle = selectedStyle;\
            return;\
        }\
        if (horizontal) {\
            mMediator.setAliceStackStyle(true);\
            AliceTabStackHelper.setUp(\
                    mRecyclerView,\
                    mBrowserControlsStateProvider,\
                    this::onAliceStackLayoutCompleted);\
            AliceTabStackHelper.postDeferred(\
                    () -> updateAliceStackCardLayout(mRecyclerView.getWidth()));\
        } else {\
            AliceTabStackHelper.tearDown(mRecyclerView);\
            mMediator.setAliceStackStyle(false);\
            mAliceRefreshVisibleThumbnailsAfterResume = false;\
            if (mAliceGridLayoutManager != null) {\
                mRecyclerView.setLayoutManager(mAliceGridLayoutManager);\
            }\
            updateGridCardLayout(mRecyclerView.getWidth());\
            mRecyclerView.requestLayout();\
        }\
        mAliceAppliedStyle = selectedStyle;\
    }\
\
    private void restoreAliceThumbnailForCard(int position) {\
        if (position != RecyclerView.NO_POSITION \&\& mMediator.isAliceTabListTracking()) {\
            mMediator.restoreAliceThumbnailAtPosition(position);\
        }\
    }\
\
    private void onAliceStackLayoutCompleted() {\
        if (AliceTabStackHelper.isStackLayout(mRecyclerView)\
                \&\& !mAliceCardLayoutUpdateScheduled) {\
            mAliceCardLayoutUpdateScheduled = true;\
            AliceTabStackHelper.postDeferred(\
                    () -> {\
                        mAliceCardLayoutUpdateScheduled = false;\
                        if (AliceTabStackHelper.isStackLayout(mRecyclerView)) {\
                            updateAliceStackCardLayout(mRecyclerView.getWidth());\
                        }\
                    });\
        }\
        checkAwaitingLayout();\
        if (mAliceRefreshVisibleThumbnailsAfterResume) {\
            AliceTabStackHelper.postOnNextFrame(\
                    this::refreshAliceVisibleThumbnailsAfterResume);\
        }\
    }\
\
    /**\
     * 横向样式的卡片尺寸：高度 = 窗口与 RecyclerView 实际可视区较小值 × CARD_HEIGHT_FRACTION，\
     * 宽度按窗口页面宽高比计算，并同时受实际可视区宽度等比约束，小窗切换后始终重新校准。\
     * 竖直方向的位置由 AliceTabStackHelper 的 ItemDecoration 居中。\
     */\
    private void updateAliceStackCardLayout(int viewWidth) {\
        if (!AliceTabStackHelper.isStackLayout(mRecyclerView)) return;\
        if (mRecyclerView.isInLayout()) {\
            if (mAliceCardLayoutUpdateScheduled) return;\
            mAliceCardLayoutUpdateScheduled = true;\
            AliceTabStackHelper.postDeferred(\
                    () -> {\
                        mAliceCardLayoutUpdateScheduled = false;\
                        if (AliceTabStackHelper.isStackLayout(mRecyclerView)) {\
                            updateAliceStackCardLayout(mRecyclerView.getWidth());\
                        }\
                    });\
            return;\
        }\
        if (mRecyclerView.getWidth() <= 0 || mRecyclerView.getHeight() <= 0) return;\
        final int cardHeightPx =\
                AliceTabStackHelper.getCardHeightPx(\
                        mRecyclerView, mBrowserControlsStateProvider);\
        final int cardWidthPx =\
                AliceTabStackHelper.getCardWidthPx(\
                        mRecyclerView, mBrowserControlsStateProvider);\
        final Size newDefaultSize = new Size(cardWidthPx, cardHeightPx);\
        if (newDefaultSize.equals(mMediator.getDefaultGridCardSize())) return;\
        mMediator.setDefaultGridCardSize(newDefaultSize);\
        for (int i = 0; i < mModelList.size(); i++) {\
            PropertyModel tabPropertyModel = mModelList.get(i).model;\
            if (TabProperties.isTabOrTabGroup(tabPropertyModel)) {\
                tabPropertyModel.set(\
                        TabProperties.GRID_CARD_SIZE, new Size(cardWidthPx, cardHeightPx));\
            }\
        }\
        for (TabListItemSizeChangedObserver observer : mTabListItemSizeChangedObserverList) {\
            observer.onSizeChanged(mMediator.getCurrentSpanCount(), newDefaultSize);\
        }\
        ViewUtils.requestLayout(mRecyclerView, "AliceTabStackHelper#updateAliceStackCardLayout");\
    }\
    // Alice patch end 0036\
' "$path1"


# Alice patch start 0036
sed -i '/^    private void updateAliceTabSwitcherStyleIfNeeded() {$/i\
    // Alice patch start 0036\
    /** 每次进入 Hub 时把横向牌堆恢复到当前标签所在卡片。 */\
    void resetAliceStackToCurrentTab() {\
        if (!AliceTabStackHelper.isStackLayout(mRecyclerView)) return;\
        @Nullable TabModel tabModel = mTabModelSupplier.get();\
        if (tabModel == null) return;\
        @Nullable Tab tab = tabModel.getTabAt(tabModel.index());\
        if (tab == null) return;\
        if (AliceTabStackHelper.shouldReorderTabs()) {\
            AliceTabStackHelper.resetToLastCard(mRecyclerView);\
            return;\
        }\
        int position = getIndexFromTabId(tab.getId());\
        if (position != TabModel.INVALID_TAB_INDEX) {\
            AliceTabStackHelper.resetToCard(mRecyclerView, position);\
        }\
    }\
    // Alice patch end 0036\
\
' "$path1"
# Alice patch end 0036


# ---------- 5) TabListCoordinator：横向样式不去算网格空位布局 ----------
sed -i '/^        final GridLayoutManager layoutManager =$/i\
        // Alice patch start 0036\
        // 横向堆叠样式下卡片大小是固定的（见 updateAliceStackCardLayout），不走网格那套。\
        if (AliceTabStackHelper.isStackLayout(mRecyclerView)) {\
            updateAliceStackCardLayout(viewWidth);\
            return;\
        }\
        // Alice patch end 0036\
' "$path1"

# 横向牌堆由 ItemTouchHelper 自己处理长按拖拽，外部拖拽会吞掉排序手势。
sed -i '/^        public boolean handleLongPress(MotionEvent event) {$/a\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(mRecyclerView)) return false;\
        // Alice patch end 0036\
' "$path1"

# ---------- 6) TabGridItemTouchHelperCallback：上滑关闭、水平拖拽排序 ----------
sed -i '/^import android.view.View;$/a\
// Alice patch start 0036\
import android.view.animation.Interpolator;\
// Alice patch end 0036\
' "$path2"

sed -i '/^    private final @Nullable Runnable mOnDragStateChangedListener;$/a\
    // Alice patch start 0036\
    private static final float ALICE_STACK_SWIPE_THRESHOLD_DP = 300f;\
    private static final float ALICE_STACK_SWIPE_EXIT_SPEED_PX_PER_MS = 8f;\
    private static final float ALICE_STACK_SWIPE_CANCEL_SPEED_PX_PER_MS = 2.4f;\
    private static final float ALICE_REORDER_AUTO_SCROLL_STEP_DP = 3.5f;\
    private static final float ALICE_REORDER_AUTO_SCROLL_EDGE_STEP_DP = 15f;\
    private int mAliceSwipePosition = RecyclerView.NO_POSITION;\
    private int mAliceRecoverAnimationType = ItemTouchHelper.ANIMATION_TYPE_SWIPE_CANCEL;\
    private boolean mAliceSwipeRecoveryStarted;\
    private int mAliceDragPosition = RecyclerView.NO_POSITION;\
    // Alice patch end 0036\
' "$path2"

sed -i '/^    public boolean canDropOver(/,/^    }$/ s#^    }$#    }\
\
    @Override\
    public RecyclerView.@Nullable ViewHolder chooseDropTarget(\
            RecyclerView.ViewHolder selected,\
            List<RecyclerView.ViewHolder> dropTargets,\
            int curX,\
            int curY) {\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(mRecyclerViewSupplier.get())) {\
            final int selectedLeft = selected.itemView.getLeft();\
            final int dragOffset = curX - selectedLeft;\
            if (dragOffset == 0) return null;\
            final int direction = dragOffset > 0 ? 1 : -1;\
            RecyclerView.@Nullable ViewHolder nearestTarget = null;\
            int nearestDistance = Integer.MAX_VALUE;\
            int nearestCenterDistance = Integer.MAX_VALUE;\
            for (RecyclerView.ViewHolder target : dropTargets) {\
                final int targetLeft = target.itemView.getLeft();\
                final int targetOffset = targetLeft - selectedLeft;\
                if (targetOffset * direction <= 0) continue;\
                final int midpoint = selectedLeft + targetOffset / 2;\
                if ((curX - midpoint) * direction < 0) continue;\
                final int distance = Math.abs(targetLeft - curX);\
                if (distance < nearestDistance\
                        || (distance == nearestDistance\
                                \&\& Math.abs(targetOffset) < nearestCenterDistance)) {\
                    nearestDistance = distance;\
                    nearestCenterDistance = Math.abs(targetOffset);\
                    nearestTarget = target;\
                }\
            }\
            return nearestTarget;\
        }\
        // Alice patch end 0036\
        return super.chooseDropTarget(selected, dropTargets, curX, curY);\
    }#' "$path2"

sed -i '/^        mSelectedTabIndex = toViewHolder.getAdapterPosition();$/i\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(recyclerView)) {\
            AliceTabStackHelper.prepareReorderAvoidance(\
                    recyclerView, fromViewHolder.itemView);\
        }\
        // Alice patch end 0036\
' "$path2"

sed -i '/^        RecordUserAction.record("TabGrid.Drag.Reordered." + mComponentName);$/i\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(recyclerView)) {\
            mAliceDragPosition = mSelectedTabIndex;\
            AliceTabStackHelper.updateStackDragSelectedView(\
                    recyclerView, fromViewHolder.itemView);\
        }\
        // Alice patch end 0036\
' "$path2"

sed -i '/^    public void onSelectedChanged(/,/^    }$/ s|^        @Nullable RecyclerView recyclerView = mRecyclerViewSupplier.get();$|&\n        // Alice patch start 0036\n        final boolean aliceSwipeSelected =\n                actionState == ItemTouchHelper.ACTION_STATE_SWIPE\n                        \&\& viewHolder != null\n                        \&\& AliceTabStackHelper.isStackLayout(recyclerView);\n        if (AliceTabStackHelper.isStackLayout(recyclerView)) {\n            if (actionState == ItemTouchHelper.ACTION_STATE_DRAG) {\n                assumeNonNull(viewHolder);\n                mAliceDragPosition = viewHolder.getBindingAdapterPosition();\n                mHoveredTabIndex = TabModel.INVALID_TAB_INDEX;\n                mPreviousArchivedMessageCardIndex = TabModel.INVALID_TAB_INDEX;\n                mUnGroupTabIndex = TabModel.INVALID_TAB_INDEX;\n                AliceTabStackHelper.setStackDragActive(\n                        recyclerView, true, viewHolder.itemView);\n            } else if (actionState == ItemTouchHelper.ACTION_STATE_IDLE) {\n                AliceTabStackHelper.setStackDragTarget(\n                        recyclerView, mAliceDragPosition);\n                AliceTabStackHelper.setStackDragActive(\n                        recyclerView, false, null);\n                mAliceDragPosition = RecyclerView.NO_POSITION;\n            }\n        }\n        if (aliceSwipeSelected) {\n            assumeNonNull(viewHolder);\n            mAliceSwipePosition = viewHolder.getBindingAdapterPosition();\n        }\n        // Alice patch end 0036|' "$path2"

sed -i '/^            mAliceSwipePosition = viewHolder.getBindingAdapterPosition();$/a\
            // Alice patch start 0036\
            mAliceSwipeRecoveryStarted = false;\
            // Alice patch end 0036\
' "$path2"

sed -i '/^    public int getMovementFlags(RecyclerView recyclerView, RecyclerView.ViewHolder viewHolder) {$/a\
        // Alice patch start 0036\
        // 横向堆叠样式：长按只做水平拖拽排序，扫动仍用于滚动，上滑用于关闭。\
        if (AliceTabStackHelper.isStackLayout(recyclerView)) {\
            final boolean blockUpSwipe =\
                    AliceTabStackHelper.shouldBlockUpSwipeAfterHorizontalDrag(\
                            recyclerView);\
            final int dragFlags =\
                    isMessageType(viewHolder)\
                            ? 0\
                            : ItemTouchHelper.START | ItemTouchHelper.END;\
            int swipeFlags = blockUpSwipe ? 0 : ItemTouchHelper.UP;\
            if (!blockUpSwipe\
                    \&\& AliceTabStackHelper.consumeDiagonalUpSwipeDirectionBypass(\
                            recyclerView)) {\
                swipeFlags |= ItemTouchHelper.LEFT | ItemTouchHelper.RIGHT;\
            }\
            return makeMovementFlags(\
                    dragFlags,\
                    mTabSwipeHandler.getSwipeFlags(viewHolder, mIsMouseInputSource) != 0\
                            ? swipeFlags\
                            : 0);\
        }\
        // Alice patch end 0036\
' "$path2"

sed -i '/^    public float getSwipeThreshold(RecyclerView.ViewHolder viewHolder) {$/a\
        // Alice patch start 0036\
        // 上滑关闭：固定 300dp，不随窗口高度变化。\
        @Nullable RecyclerView aliceRecyclerView = mRecyclerViewSupplier.get();\
        if (AliceTabStackHelper.isStackLayout(aliceRecyclerView)) {\
            assumeNonNull(aliceRecyclerView);\
            final float thresholdPx =\
                    AliceTabStackHelper.shouldCommitFastUpSwipe(aliceRecyclerView)\
                            ? AliceTabStackHelper.getFastSwipeMinDistancePx(\
                                    aliceRecyclerView)\
                            : ALICE_STACK_SWIPE_THRESHOLD_DP\
                                    * aliceRecyclerView\
                                            .getResources()\
                                            .getDisplayMetrics()\
                                            .density;\
            return thresholdPx / Math.max(1, aliceRecyclerView.getHeight());\
        }\
        // Alice patch end 0036\
' "$path2"

sed -i '/^    public float getSwipeThreshold(RecyclerView.ViewHolder viewHolder) {$/i\
    public long getAnimationDuration(\
            RecyclerView recyclerView,\
            int animationType,\
            float animateDx,\
            float animateDy) {\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(recyclerView)) {\
            mAliceRecoverAnimationType = animationType;\
            mAliceSwipeRecoveryStarted = true;\
            final float distance =\
                    (float) Math.hypot(animateDx, animateDy);\
            final float speedPxPerMs =\
                    animationType == ItemTouchHelper.ANIMATION_TYPE_SWIPE_SUCCESS\
                            ? ALICE_STACK_SWIPE_EXIT_SPEED_PX_PER_MS\
                            : ALICE_STACK_SWIPE_CANCEL_SPEED_PX_PER_MS;\
            final long duration =\
                    Math.max(\
                            1L,\
                            Math.round(\
                                    distance\
                                            / speedPxPerMs));\
            return animationType == ItemTouchHelper.ANIMATION_TYPE_SWIPE_CANCEL\
                    ? Math.max(180L, duration)\
                    : duration;\
        }\
        // Alice patch end 0036\
        return super.getAnimationDuration(\
                recyclerView, animationType, animateDx, animateDy);\
    }\
' "$path2"

sed -i '/^    public long getAnimationDuration($/i\
    public @Nullable Interpolator getAnimationInterpolator(int animationType) {\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(mRecyclerViewSupplier.get())\
                \&\& animationType == ItemTouchHelper.ANIMATION_TYPE_SWIPE_CANCEL) {\
            return org.chromium.chrome.browser.hub.HubAnimationConstants\
                    .ALICE_SWIPE_RETURN_INTERPOLATOR;\
        }\
        if (AliceTabStackHelper.isStackLayout(mRecyclerViewSupplier.get())\
                \&\& animationType == ItemTouchHelper.ANIMATION_TYPE_SWIPE_SUCCESS) {\
            return org.chromium.chrome.browser.hub.HubAnimationConstants\
                    .ALICE_STACK_INTERPOLATOR;\
        }\
        // Alice patch end 0036\
        return super.getAnimationInterpolator(animationType);\
    }\
    @Override\
' "$path2"

sed -i '/^    public float getSwipeThreshold(RecyclerView.ViewHolder viewHolder) {$/i\
    @Override\
    public float getDragItemRecoveryTranslationZ(\
            RecyclerView recyclerView, RecyclerView.ViewHolder viewHolder) {\
        // Alice patch start 0036\
        return 0f;\
        // Alice patch end 0036\
    }\
    @Override\
    public boolean shouldKeepDragItemElevatedDuringRecovery(\
            RecyclerView recyclerView, RecyclerView.ViewHolder viewHolder) {\
        // Alice patch start 0036\
        return !AliceTabStackHelper.isStackLayout(recyclerView);\
        // Alice patch end 0036\
    }\
    @Override\
    public boolean shouldCenterDragUnderTouch(\
            RecyclerView recyclerView, RecyclerView.ViewHolder viewHolder) {\
        // Alice patch start 0036\
        return AliceTabStackHelper.isStackLayout(recyclerView);\
        // Alice patch end 0036\
    }\
    @Override\
    public boolean shouldUseTransformedTouchBounds(\
            RecyclerView recyclerView, RecyclerView.ViewHolder viewHolder) {\
        // Alice patch start 0036\
        return AliceTabStackHelper.isStackLayout(recyclerView);\
        // Alice patch end 0036\
    }\
    @Override\
    public boolean shouldUseConstantOutOfBoundsScroll(RecyclerView recyclerView) {\
        // Alice patch start 0036\
        return AliceTabStackHelper.isStackLayout(recyclerView)\
                \&\& !shouldBlockOutOfBoundsScroll();\
        // Alice patch end 0036\
    }\
    @Override\
    public int getConstantOutOfBoundsScroll(\
            RecyclerView recyclerView,\
            int viewSize,\
            int viewSizeOutOfBounds,\
            int totalSize) {\
        // Alice patch start 0036\
        final float density = recyclerView.getResources().getDisplayMetrics().density;\
        final boolean nearEdge =\
                Math.abs(viewSizeOutOfBounds) >= viewSize / 3f;\
        final float stepDp =\
                nearEdge\
                        ? ALICE_REORDER_AUTO_SCROLL_EDGE_STEP_DP\
                        : ALICE_REORDER_AUTO_SCROLL_STEP_DP;\
        return Math.max(\
                1,\
                Math.round(stepDp * density));\
        // Alice patch end 0036\
    }\
    @Override\
    public float getMoveThreshold(RecyclerView.ViewHolder viewHolder) {\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(mRecyclerViewSupplier.get())) {\
            return 0.15f;\
        }\
        // Alice patch end 0036\
        return super.getMoveThreshold(viewHolder);\
    }\
    @Override\
    public float getSwipeEscapeVelocity(float defaultValue) {\
        // Alice patch start 0036\
        // 横向牌堆允许更短的上滑手势；速度快时不应因为位移不足而回弹。\
        if (AliceTabStackHelper.isStackLayout(mRecyclerViewSupplier.get())) {\
            return defaultValue * 0.6f;\
        }\
        // Alice patch end 0036\
        return super.getSwipeEscapeVelocity(defaultValue);\
    }\
    @Override\
' "$path2"

sed -i 's|^        if (actionState == ItemTouchHelper.ACTION_STATE_DRAG$|        if (actionState == ItemTouchHelper.ACTION_STATE_DRAG\n                // Alice patch start 0036\n                \&\& !AliceTabStackHelper.isStackLayout(recyclerView)\n                // Alice patch end 0036|' "$path2"

sed -i 's|^        } else if (actionState == ItemTouchHelper.ACTION_STATE_DRAG$|        } else if (actionState == ItemTouchHelper.ACTION_STATE_DRAG\n                // Alice patch start 0036\n                \&\& !AliceTabStackHelper.isStackLayout(recyclerView)\n                // Alice patch end 0036|' "$path2"

sed -i 's|^        if (mTabGridItemLongPressOrchestrator != null && viewHolder != null) {$|        if (mTabGridItemLongPressOrchestrator != null\n                // Alice patch start 0036\n                \&\& !AliceTabStackHelper.isStackLayout(recyclerView)\n                // Alice patch end 0036\n                \&\& viewHolder != null) {|' "$path2"

sed -i '/^        super.onChildDraw(c, recyclerView, viewHolder, dX, dY, actionState, isCurrentlyActive);$/i\
        // Alice patch start 0036\
        final float aliceSwipeFillTranslationX =\
                AliceTabStackHelper.getSwipeFillTranslationX(\
                        recyclerView, viewHolder.itemView);\
        // 斜上滑按关闭处理时，不允许横向分量拖动卡片。\
        if (actionState == ItemTouchHelper.ACTION_STATE_SWIPE\
                \&\& AliceTabStackHelper.isDiagonalUpSwipeCandidate(recyclerView)) {\
            dX = 0f;\
        }\
        // Alice patch end 0036\
' "$path2"

sed -i '/^        super.onChildDraw(c, recyclerView, viewHolder, dX, dY, actionState, isCurrentlyActive);$/a\
        // Alice patch start 0036\
        // 横向牌堆中禁止 ItemTouchHelper 提升被拖卡片层级。\
        if (actionState == ItemTouchHelper.ACTION_STATE_SWIPE\
                \&\& AliceTabStackHelper.isStackLayout(recyclerView)) {\
            AliceTabStackHelper.restoreSwipeFillTranslationX(\
                    recyclerView,\
                    viewHolder.itemView,\
                    aliceSwipeFillTranslationX);\
            viewHolder.itemView.setTranslationZ(0f);\
            viewHolder.itemView.setElevation(0f);\
            // 回收动画继续驱动挤压视觉，但不能覆盖最后一次真实上滑距离。\
            final int aliceAnchorPosition =\
                    isCurrentlyActive\
                            ? viewHolder.getBindingAdapterPosition()\
                            : mAliceSwipePosition;\
            if (aliceAnchorPosition == RecyclerView.NO_POSITION) return;\
            if (isCurrentlyActive) {\
                mAliceSwipePosition = aliceAnchorPosition;\
            }\
            final float aliceCloseProgress =\
                    Math.max(0f, -dY) / Math.max(1f, recyclerView.getHeight());\
            final float alicePushProgress =\
                    org.chromium.chrome.browser.hub.HubAnimationConstants\
                            .ALICE_STACK_INTERPOLATOR\
                            .getInterpolation(Math.min(1f, aliceCloseProgress));\
            if (!isCurrentlyActive\
                    \&\& mAliceSwipeRecoveryStarted\
                    \&\& mAliceRecoverAnimationType\
                            == ItemTouchHelper.ANIMATION_TYPE_SWIPE_SUCCESS) {\
                AliceTabStackHelper.updateSwipeReplacement(\
                        recyclerView, aliceAnchorPosition, alicePushProgress);\
            } else if (isCurrentlyActive\
                    || (mAliceSwipeRecoveryStarted\
                            \&\& mAliceRecoverAnimationType\
                                    == ItemTouchHelper.ANIMATION_TYPE_SWIPE_CANCEL)) {\
                AliceTabStackHelper.updateSwipePush(\
                        recyclerView,\
                        aliceAnchorPosition,\
                        alicePushProgress,\
                        alicePushProgress > 0f);\
            }\
        }\
        // Alice patch end 0036\
' "$path2"

sed -i '/^    public void onSwiped(RecyclerView.ViewHolder viewHolder, int i) {$/,/^    }$/c\
    // Alice patch start 0036\
    public boolean shouldDispatchSwipeWhileDetached(\
            RecyclerView recyclerView, RecyclerView.ViewHolder viewHolder) {\
        return AliceTabStackHelper.isStackLayout(recyclerView);\
    }\
\
    @Override\
    public void onSwiped(RecyclerView.ViewHolder viewHolder, int i) {\
        final int aliceClosePosition =\
                viewHolder.getBindingAdapterPosition() != RecyclerView.NO_POSITION\
                        ? viewHolder.getBindingAdapterPosition()\
                        : mAliceSwipePosition;\
        mTabSwipeHandler.onSwipedWithReplacement(\
                viewHolder, mRecyclerViewSupplier.get(), aliceClosePosition);\
        mAliceSwipePosition = RecyclerView.NO_POSITION;\
        mAliceSwipeRecoveryStarted = false;\
        mActionAttempted = true;\
    }\
    // Alice patch end 0036' "$path2"

# 上游把关闭动作移到了 TabSwipeHandler；横向样式提交模型删除后由卡片自行重定向补位。
sed -i '/^    \/\*\* Resets threshold haptic tracking\./i\
    // Alice patch start 0036\
    public void onSwipedWithReplacement(\
            RecyclerView.ViewHolder viewHolder,\
            @Nullable RecyclerView recyclerView,\
            int anchorPosition) {\
        if (!(viewHolder instanceof SimpleRecyclerViewAdapter.ViewHolder simpleViewHolder)\
                || simpleViewHolder.model == null\
                || !simpleViewHolder.model.containsKey(TabProperties.TAB_ID)) {\
            onSwiped(viewHolder);\
            return;\
        }\
        final int aliceTabId = simpleViewHolder.model.get(TabProperties.TAB_ID);\
        final View aliceItemView = viewHolder.itemView;\
        Runnable aliceCloseTab =\
                () -> {\
                    mRecentlySwipedTabIdSupplier.set(aliceTabId);\
                    mTabClosedListener.run(\
                            aliceItemView, aliceTabId, /* triggeringMotion= */ null);\
                    RecordUserAction.record(\
                            SWIPE_CLOSE_USER_ACTION_PREFIX + mComponentName);\
                };\
        if (!AliceTabStackHelper.isStackLayout(recyclerView)\
                || !AliceTabStackHelper.finishSwipeReplacementAndThen(\
                        assertNonNull(recyclerView),\
                        anchorPosition,\
                        aliceTabId,\
                        aliceCloseTab)) {\
            aliceCloseTab.run();\
        }\
    }\
    // Alice patch end 0036\
\
' "$path20"

sed -i '/^        super.clearView(recyclerView, viewHolder);$/a\
        // Alice patch start 0036\
        AliceTabStackHelper.onSwipeCleared(recyclerView);\
        mAliceSwipeRecoveryStarted = false;\
        // Alice patch end 0036\
' "$path2"

sed -i '/^                                    mRecyclerView.removeCallbacks(mScrollRunnable);$/,/^                                    mRecyclerView.invalidate();$/c\
                                    mRecyclerView.removeCallbacks(mScrollRunnable);\
                                    // Alice patch start 0036\
                                    if (mCallback.shouldUseConstantOutOfBoundsScroll(\
                                            mRecyclerView)) {\
                                        ViewCompat.postOnAnimation(\
                                                mRecyclerView, mScrollRunnable);\
                                    } else {\
                                    // Alice patch end 0036\
                                        mScrollRunnable.run();\
                                    // Alice patch start 0036\
                                    }\
                                    // Alice patch end 0036\
                                    mRecyclerView.invalidate();\
' "$path19"

sed -i '/^            mSelectedStartY = selected.itemView.getTop();$/a\
            // Alice patch start 0036\
            if (actionState == ACTION_STATE_DRAG\
                    \&\& mCallback.shouldCenterDragUnderTouch(mRecyclerView, selected)) {\
                mDx =\
                        mInitialTouchX\
                                - (mSelectedStartX + selected.itemView.getWidth() / 2f);\
                mInitialTouchX =\
                        mSelectedStartX + selected.itemView.getWidth() / 2f;\
            }\
            // Alice patch end 0036\
' "$path19"

sed -i '/^        if (scrollX != 0) {$/,/^        }$/c\
        if (scrollX != 0) {\
            // Alice patch start 0036\
            final boolean constantScroll =\
                    mCallback.shouldUseConstantOutOfBoundsScroll(mRecyclerView);\
            if (constantScroll) {\
                scrollX =\
                        Integer.signum(scrollX)\
                                * mCallback.getConstantOutOfBoundsScroll(\
                                        mRecyclerView,\
                                        mSelected.itemView.getWidth(),\
                                        scrollX,\
                                        mRecyclerView.getWidth());\
            } else {\
            // Alice patch end 0036\
                scrollX =\
                        mCallback.interpolateOutOfBoundsScroll(\
                                mRecyclerView,\
                                mSelected.itemView.getWidth(),\
                                scrollX,\
                                mRecyclerView.getWidth(),\
                                scrollDuration);\
            // Alice patch start 0036\
            }\
            // Alice patch end 0036\
        }\
' "$path19"

sed -i '/^        if (scrollY != 0) {$/,/^        }$/c\
        if (scrollY != 0) {\
            // Alice patch start 0036\
            if (mCallback.shouldUseConstantOutOfBoundsScroll(mRecyclerView)) {\
                scrollY =\
                        Integer.signum(scrollY)\
                                * mCallback.getConstantOutOfBoundsScroll(\
                                        mRecyclerView,\
                                        mSelected.itemView.getHeight(),\
                                        scrollY,\
                                        mRecyclerView.getHeight());\
            } else {\
            // Alice patch end 0036\
                scrollY =\
                        mCallback.interpolateOutOfBoundsScroll(\
                                mRecyclerView,\
                                mSelected.itemView.getHeight(),\
                                scrollY,\
                                mRecyclerView.getHeight(),\
                                scrollDuration);\
            // Alice patch start 0036\
            }\
            // Alice patch end 0036\
        }\
' "$path19"

sed -i '/^                mRecoverAnimations.add(rv);$/i\
                // Alice patch start 0036\
                if (prevActionState == ACTION_STATE_DRAG\
                        \&\& !mCallback.shouldKeepDragItemElevatedDuringRecovery(\
                                mRecyclerView, prevSelected)) {\
                    final View itemView = prevSelected.itemView;\
                    final Object originalElevation =\
                            itemView.getTag(R.id.item_touch_helper_previous_elevation);\
                    if (originalElevation instanceof Float) {\
                        ViewCompat.setElevation(itemView, (Float) originalElevation);\
                    }\
                    itemView.setTag(R.id.item_touch_helper_previous_elevation, null);\
                    itemView.setTranslationZ(\
                            mCallback.getDragItemRecoveryTranslationZ(\
                                    mRecyclerView, prevSelected));\
                    removeChildDrawingOrderCallbackIfNecessary(itemView);\
                }\
                // Alice patch end 0036\
' "$path19"

sed -i '/^        public int interpolateOutOfBoundsScroll(/,/^        }$/ s#^        }$#&\n        // Alice patch start 0036\n        public boolean shouldCenterDragUnderTouch(\n                @NonNull RecyclerView recyclerView, @NonNull ViewHolder viewHolder) {\n            return false;\n        }\n\n        public boolean shouldUseTransformedTouchBounds(\n                @NonNull RecyclerView recyclerView, @NonNull ViewHolder viewHolder) {\n            return false;\n        }\n\n        public boolean shouldDispatchSwipeWhileDetached(\n                @NonNull RecyclerView recyclerView, @NonNull ViewHolder viewHolder) {\n            return false;\n        }\n\n        public boolean shouldUseConstantOutOfBoundsScroll(\n                @NonNull RecyclerView recyclerView) {\n            return false;\n        }\n\n        public int getConstantOutOfBoundsScroll(\n                @NonNull RecyclerView recyclerView,\n                int viewSize,\n                int viewSizeOutOfBounds,\n                int totalSize) {\n            return 0;\n        }\n        // Alice patch end 0036#' "$path19"

sed -i '/^    private static boolean hitTest(View child, float x, float y, float left, float top) {$/,/^    }$/c\
    // Alice patch start 0036\
    private boolean hitTest(\
            ViewHolder viewHolder, View child, float x, float y, float left, float top) {\
        float scaleX = 1f;\
        float scaleY = 1f;\
        if (mCallback.shouldUseTransformedTouchBounds(mRecyclerView, viewHolder)) {\
            scaleX = child.getScaleX();\
            scaleY = child.getScaleY();\
        }\
        if (scaleX <= 0f || scaleY <= 0f) return false;\
\
        final float visibleLeft = left + child.getPivotX() * (1f - scaleX);\
        final float visibleTop = top + child.getPivotY() * (1f - scaleY);\
        return x >= visibleLeft\
                \&\& x <= visibleLeft + child.getWidth() * scaleX\
                \&\& y >= visibleTop\
                \&\& y <= visibleTop + child.getHeight() * scaleY;\
    }\
    // Alice patch end 0036' "$path19"

sed -i 's|^            if (hitTest(selectedView, x, y, mSelectedStartX + mDx, mSelectedStartY + mDy)) {$|            // Alice patch start 0036\n            if (hitTest(\n                    mSelected,\n                    selectedView,\n                    x,\n                    y,\n                    mSelectedStartX + mDx,\n                    mSelectedStartY + mDy)) {\n            // Alice patch end 0036|' "$path19"

sed -i 's|^            if (hitTest(view, x, y, anim.mX, anim.mY)) {$|            // Alice patch start 0036\n            if (hitTest(anim.mViewHolder, view, x, y, anim.mX, anim.mY)) {\n            // Alice patch end 0036|' "$path19"

sed -i '/^        public boolean shouldCenterDragUnderTouch($/i\
        public float getDragItemRecoveryTranslationZ(\
                @NonNull RecyclerView recyclerView, @NonNull ViewHolder viewHolder) {\
            return 0f;\
        }\
\
        public boolean shouldKeepDragItemElevatedDuringRecovery(\
                @NonNull RecyclerView recyclerView, @NonNull ViewHolder viewHolder) {\
            return true;\
        }\
\
' "$path19"

sed -i '/^                rv.setDuration(duration);$/a\
                // Alice patch start 0036\
                final @Nullable Interpolator aliceInterpolator =\
                        mCallback.getAnimationInterpolator(animationType);\
                if (aliceInterpolator != null) {\
                    rv.mValueAnimator.setInterpolator(aliceInterpolator);\
                }\
                // Alice patch end 0036\
' "$path19"

sed -i '/^        public long getAnimationDuration(/,/^        }$/ s#^        }$#&\n        // Alice patch start 0036\n        /** Returns an optional interpolator for the recover animation. */\n        public @Nullable Interpolator getAnimationInterpolator(int animationType) {\n            return null;\n        }\n        // Alice patch end 0036#' "$path19"

sed -i '/^                        if (mRecyclerView != null$/,/^                                        != RecyclerView.NO_POSITION) {$/c\
                        // Alice patch start 0036\
                        if (mRecyclerView != null\
                                \&\& !anim.mOverridden\
                                \&\& anim.mViewHolder.getAbsoluteAdapterPosition()\
                                        != RecyclerView.NO_POSITION\
                                \&\& (mRecyclerView.isAttachedToWindow()\
                                        || mCallback.shouldDispatchSwipeWhileDetached(\
                                                mRecyclerView, anim.mViewHolder))) {\
                            // Alice patch end 0036' "$path19"

# ---------- 7) TabListContainerViewBinder：初始滚动偏移（当前卡片居中） ----------
sed -i '/^                        LinearLayoutManager layoutManager =$/,/^                        int end = layoutManager.findLastCompletelyVisibleItemPosition();$/c\
                        // Alice patch start 0036\
                        int start =\
                                AliceTabStackHelper.getFirstCompletelyVisibleItemPosition(\
                                        recyclerView);\
                        int end =\
                                AliceTabStackHelper.getLastCompletelyVisibleItemPosition(\
                                        recyclerView);\
                        // Alice patch end 0036\
' "$path3"

sed -i '/^        LinearLayoutManager layoutManager = (LinearLayoutManager) view.getLayoutManager();$/i\
        // Alice patch start 0036\
        // 横向样式：当前卡片是牌堆最后一张，初始位置居中。\
        if (AliceTabStackHelper.isStackLayout(view)) {\
            return AliceTabStackHelper.getCardLeftPx(\
                    model.get(BROWSER_CONTROLS_STATE_PROVIDER), view);\
        }\
        // Alice patch end 0036\
' "$path3"

sed -i '/^            int index = model.get(INITIAL_SCROLL_INDEX);$/a\
            // Alice patch start 0036\
            if (AliceTabStackHelper.isStackLayout(recyclerView)) {\
                if (AliceTabStackHelper.shouldReorderTabs()) {\
                    AliceTabStackHelper.resetToLastCard(recyclerView);\
                } else {\
                    AliceTabStackHelper.resetToCard(recyclerView, index);\
                }\
                return;\
            }\
            // Alice patch end 0036\
' "$path3"

# ---------- 8) TabSwitcherPaneBase：允许非 GridLayoutManager ----------
# 这里原来直接强转 GridLayoutManager，横向样式下会 ClassCastException。
sed -i '/^                    GridLayoutManager lm =$/,/^                    int last = lm.findLastVisibleItemPosition();$/c\
                    // Alice patch start 0036\
                    int first =\
                            AliceTabStackHelper.getFirstVisibleItemPosition(\
                                    tabListRecyclerView);\
                    int last =\
                            AliceTabStackHelper.getLastVisibleItemPosition(\
                                    tabListRecyclerView);\
                    RecyclerView.LayoutManager lm = tabListRecyclerView.getLayoutManager();\
                    if (lm == null) return;\
                    // Alice patch end 0036\
' "$path4"

# ---------- 8.0) TabListRecyclerView：可见位置查询兼容纯自定义 LayoutManager ----------
sed -i '/^    private boolean mBlockTouchInput;$/a\
    // Alice patch start 0036\
    private static int sAliceLayoutPassCount;\
\
    static boolean isAliceLayoutInProgress() {\
        return sAliceLayoutPassCount > 0;\
    }\
    // Alice patch end 0036\
' "$path14"

sed -i '/^    protected void onLayout(boolean changed, int l, int t, int r, int b) {$/a\
        // Alice patch start 0036\
        sAliceLayoutPassCount++;\
        try {\
        // Alice patch end 0036\
' "$path14"

sed -i '/^        runOnNextLayoutRunnables();$/a\
        // Alice patch start 0036\
        } finally {\
            sAliceLayoutPassCount--;\
        }\
        // Alice patch end 0036\
' "$path14"

sed -i '/^        assumeNonNull(layoutManager);$/c\
        // Alice patch start 0036\
        // The layout manager can be replaced while switching Alice layouts.\
        // Alice patch end 0036' "$path14"

sed -i 's|^        LinearLayoutManager layoutManager = (LinearLayoutManager) getLayoutManager();$|        // Alice patch start 0036\n        RecyclerView.LayoutManager layoutManager = getLayoutManager();\n        // Alice patch end 0036|' "$path14"

sed -i 's|^        int position = layoutManager.findFirstVisibleItemPosition();$|        // Alice patch start 0036\n        int position = AliceTabStackHelper.getFirstVisibleItemPosition(this);\n        // Alice patch end 0036|' "$path14"

sed -i '/^        layoutManager.scrollToPositionWithOffset($/,/^                recyclerViewPosition.getPosition(), recyclerViewPosition.getOffset());$/c\
        // Alice patch start 0036\
        AliceTabStackHelper.scrollToPositionWithOffset(\
                this,\
                recyclerViewPosition.getPosition(),\
                recyclerViewPosition.getOffset());\
        // Alice patch end 0036\
' "$path14"

# ---------- 8.1) 横向样式：保留完整卡片骨架并后台预热 ----------
# 上游会在隐藏 3 秒后移除所有缩略图 fetcher、30 秒后清空列表、60 秒后销毁协调器。
# 横向样式保留协调器和全部卡片 fetcher，只缩减 ViewHolder；预览由后台任务串行预热。
sed -i '/^import org.chromium.base.ResettersForTesting;$/a\
// Alice patch start 0036\
import org.chromium.base.SysUtils;\
// Alice patch end 0036\
' "$path8"

sed -i '/^        mTrackingTabs = tabs != null;$/i\
        // Alice patch start 0036\
        boolean aliceWasTracking =\
                shouldRetainAliceTabListTracking() \&\& mTrackingTabs;\
        int alicePreviousVisualSelectedTabId = mAliceVisualSelectedTabId;\
        boolean aliceDeferInitialThumbnailFetchers =\
                shouldRetainAliceTabListTracking() \&\& tabs != null \&\& !aliceWasTracking;\
        // Alice patch end 0036\
' "$path8"

sed -i '/^        \/\/ TODO(crbug.com\/562590772): Remove the legacy TabModel-backed tab\/group path$/i\
        // Alice patch start 0036\
        boolean tabsUnchanged = tabGroupSyncIds == null \&\& areTabsUnchanged(tabs);\
        if (aliceWasTracking \&\& tabs != null \&\& tabsUnchanged) {\
            mInBatchReset = false;\
            mTrackPricesOnTabsEnabledForBatch = null;\
            int previousIndex = getIndexFromTabId(alicePreviousVisualSelectedTabId);\
            if (previousIndex != TabModel.INVALID_TAB_INDEX) {\
                mModelList.get(previousIndex).model.set(TabProperties.IS_SELECTED, false);\
            }\
            int selectedIndex = getIndexFromTabId(mAliceVisualSelectedTabId);\
            if (selectedIndex != TabModel.INVALID_TAB_INDEX) {\
                mModelList.get(selectedIndex).model.set(TabProperties.IS_SELECTED, true);\
            }\
            mLastSelectedTabListModelIndex = TabList.INVALID_TAB_INDEX;\
            return;\
        }\
        // Alice patch end 0036\
' "$path8"

sed -i '/^        mModelList.clear();$/i\
        // Alice patch start 0036\
        mAliceDeferInitialThumbnailFetchers = aliceDeferInitialThumbnailFetchers;\
        // Alice patch end 0036\
' "$path8"

sed -i '/^        mModelList.clear();$/,/^        mSuppressUpdateLayout = false;$/ s|^        mSuppressUpdateLayout = false;$|        // Alice patch start 0036\
        if (mAliceDeferInitialThumbnailFetchers) {\
            mAliceDeferInitialThumbnailFetchers = false;\
            int currentIndex = getIndexFromTabId(mAliceVisualSelectedTabId);\
            for (int distance = 0;\
                    distance <= AliceTabStackHelper.INITIAL_THUMBNAIL_TAB_RADIUS\
                            \&\& currentIndex != TabModel.INVALID_TAB_INDEX;\
                    distance++) {\
                restoreAliceInitialThumbnailAt(currentIndex - distance);\
                if (distance > 0) restoreAliceInitialThumbnailAt(currentIndex + distance);\
            }\
        }\
        // Alice patch end 0036\
        mSuppressUpdateLayout = false;|' "$path8"

sed -i '/^            createTabSwitcherPaneCoordinator();$/i\
            // Alice patch start 0036\
            @Nullable TabSwitcherPaneCoordinator warmAliceCoordinator =\
                    mTabSwitcherPaneCoordinatorSupplier.get();\
            boolean reuseAliceTabList =\
                    warmAliceCoordinator != null\
                            \&\& shouldRetainAliceTabSwitcherCoordinator()\
                            \&\& warmAliceCoordinator.isAliceTabListTracking();\
            // Alice patch end 0036\
' "$path4"

sed -i 's|^            showAllTabs();$|            // Alice patch start 0036\
            if (reuseAliceTabList) {\
                assumeNonNull(warmAliceCoordinator).resumeAliceTabList();\
            } else {\
                showAllTabs();\
            }\
            // Alice patch end 0036|' "$path4"

sed -i '/^            setInitialScrollIndexOffset();$/a\
            // Alice patch start 0036\
            if (isVisible \&\& shouldRetainAliceTabSwitcherCoordinator()) {\
                @Nullable TabSwitcherPaneCoordinator visibleCoordinator =\
                        mTabSwitcherPaneCoordinatorSupplier.get();\
                if (visibleCoordinator != null) {\
                    visibleCoordinator.refreshAliceCurrentTabPreviewBeforeEntry();\
                }\
            }\
            // Alice patch end 0036\
' "$path4"

sed -i '/^    private boolean mNativeInitialized;$/a\
    // Alice patch start 0036\
    /** 原生初始化完成后提前建好横向牌堆，避开第一次点击标签管理页时的同步 inflate。 */\
    private boolean mAlicePrepareWarmTabList;\
    /** 允许 WARM 预热在面板尚未可见时填充标签模型。 */\
    private boolean mAlicePreparingWarmTabList;\
    // Alice patch end 0036\
' "$path4"

sed -i '/^            } else if (shouldEagerlyCreateCoordinator()) {$/,/^            }$/ s|^            }$|            }\
            // Alice patch start 0036\
            if (shouldRetainAliceTabSwitcherCoordinator()) {\
                mAlicePrepareWarmTabList = true;\
                mHandler.post(this::prepareAliceTabListForWarmStart);\
            }\
            // Alice patch end 0036|' "$path4"

sed -i 's#^        return mIsPreviewing || (mIsVisibleSupplier.get() \&\& tabModel.isActiveModel());$#        // Alice patch start 0036\
        return (mAlicePreparingWarmTabList \&\& tabModel.isActiveModel())\
                || mIsPreviewing\
                || (mIsVisibleSupplier.get() \&\& tabModel.isActiveModel());\
        // Alice patch end 0036#' "$path4"

sed -i '/^    public void initWithNative() {$/,/^    }$/ s|^        }$|        }\
        // Alice patch start 0036\
        if (shouldRetainAliceTabSwitcherCoordinator()) {\
            mAlicePrepareWarmTabList = true;\
            mHandler.post(this::prepareAliceTabListForWarmStart);\
        }\
        // Alice patch end 0036|' "$path4"

sed -i 's|^    private final Runnable mDestroyCoordinatorRunnable = this::destroyTabSwitcherPaneCoordinator;$|    // Alice patch start 0036\n    private final Runnable mDestroyCoordinatorRunnable = this::destroyCoordinatorAfterDelay;\n    // Alice patch end 0036|' "$path4"

sed -i '/^    protected void onNewTabButtonClicked(@Nullable View view) {$/,/^    }$/c\
    // Alice patch start 0036\
    protected void onNewTabButtonClicked(@Nullable View view) {\
        @Nullable TabSwitcherPaneCoordinator coordinator =\
                getTabSwitcherPaneCoordinator();\
        if (coordinator != null) {\
            if (AliceTabStackHelper.getEffectiveStyle()\
                    == AliceTabStackHelper.STYLE_HORIZONTAL) {\
                coordinator.prepareAliceNewTabHiding();\
            } else {\
                coordinator.prepareHiding();\
            }\
        }\
        mNewTabButtonClickListener.onClick(view);\
    }\
    // Alice patch end 0036
' "$path4"

sed -i '/^    private void softCleanupInternal() {$/i\
    // Alice patch start 0036\
    /** 横向牌堆保留轻量骨架；低内存设备继续使用上游完整清理。 */\
    private boolean shouldRetainAliceTabSwitcherCoordinator() {\
        return !SysUtils.isLowEndDevice()\
                \&\& AliceTabStackHelper.getEffectiveStyle()\
                        == AliceTabStackHelper.STYLE_HORIZONTAL;\
    }\
\
    // Alice patch end 0036\
\
    // Alice patch start 0036\
    /** 冷启动空闲时提前建好横向牌堆骨架、标签模型和少量 ViewHolder。 */\
    private void prepareAliceTabListForWarmStart() {\
        if (!mAlicePrepareWarmTabList\
                || !mNativeInitialized\
                || !shouldRetainAliceTabSwitcherCoordinator()) {\
            return;\
        }\
        @Nullable TabSwitcherPaneCoordinator coordinator =\
                mTabSwitcherPaneCoordinatorSupplier.get();\
        if (coordinator == null) {\
            createTabSwitcherPaneCoordinator();\
            coordinator = mTabSwitcherPaneCoordinatorSupplier.get();\
        }\
        if (coordinator == null) return;\
        if (coordinator.isAliceTabListTracking()) {\
            mAlicePrepareWarmTabList = false;\
            return;\
        }\
        mAlicePreparingWarmTabList = true;\
        showAllTabs();\
        mAlicePreparingWarmTabList = false;\
        if (coordinator.isAliceTabListTracking()) {\
            mAlicePrepareWarmTabList = false;\
        }\
        coordinator.prepareAliceTabSwitcherViewPool();\
    }\
    // Alice patch end 0036\
' "$path4"

sed -i 's|^        coordinator.softCleanup();$|        // Alice patch start 0036\
        if (shouldRetainAliceTabSwitcherCoordinator()) {\
            coordinator.softCleanupNearCurrent();\
        } else {\
            coordinator.softCleanup();\
        }\
        // Alice patch end 0036|' "$path4"

sed -i 's|^        coordinator.hardCleanup();$|        // Alice patch start 0036\
        if (shouldRetainAliceTabSwitcherCoordinator()) {\
            coordinator.softCleanupNearCurrent();\
            return;\
        }\
        // Alice patch end 0036\
        coordinator.hardCleanup();|' "$path4"

sed -i '/^    private void removeDelayedCallbacks() {$/i\
    // Alice patch start 0036\
    private void destroyCoordinatorAfterDelay() {\
        if (shouldRetainAliceTabSwitcherCoordinator()) return;\
        destroyTabSwitcherPaneCoordinator();\
    }\
    // Alice patch end 0036\
\
' "$path4"

sed -i '/^    void updateTab(int index, Tab tab, boolean isUpdatingId, boolean quickMode) {$/i\
    // Alice patch start 0036\
    /** 隐藏期间只保留当前卡附近的数据，缩略图 Bitmap 缓存不受影响。 */\
    void softCleanupNearCurrent() {\
        assert !mTrackingTabs || shouldRetainAliceTabListTracking();\
        if (mTrackingTabs \&\& !mAliceTabObserversDetached) {\
            @Nullable TabModel tabModel = mCurrentTabModelSupplier.get();\
            if (tabModel != null) {\
                for (Tab tab : tabModel) {\
                    removeObserversForTab(tab);\
                    mAliceDetachedTabObservers.add(tab);\
                }\
                mAliceTabObserversDetached = true;\
            }\
        }\
        int currentIndex = getIndexFromTabId(mAliceVisualSelectedTabId);\
        if (currentIndex == TabModel.INVALID_TAB_INDEX) {\
            @Nullable TabModel tabModel = mCurrentTabModelSupplier.get();\
            @Nullable Tab currentTab =\
                    tabModel == null ? null : tabModel.getCurrentTabSupplier().get();\
            if (currentTab == null) return;\
            currentIndex = getIndexFromTabId(currentTab.getId());\
        }\
        if (currentIndex == TabModel.INVALID_TAB_INDEX) return;\
\
        int firstRetained =\
                Math.max(0, currentIndex - AliceTabStackHelper.RETAINED_TAB_RADIUS);\
        int lastRetained =\
                Math.min(\
                        mModelList.size() - 1,\
                        currentIndex + AliceTabStackHelper.RETAINED_TAB_RADIUS);\
        for (int i = 0; i < mModelList.size(); i++) {\
            if (i >= firstRetained \&\& i <= lastRetained) continue;\
            PropertyModel model = mModelList.get(i).model;\
            if (!TabProperties.isTabOrTabGroup(model)) continue;\
            updateThumbnailFetcher(model, Tab.INVALID_TAB_ID);\
        }\
    }\
\
    private boolean shouldRetainAliceTabListTracking() {\
        return mAliceStackStyle\
                \&\& mTabListConfig.dataProvider == null\
                \&\& !SysUtils.isLowEndDevice();\
    }\
\
    /** @return 横向牌堆是否正在直接跟踪当前 TabModel，可跳过重入时的全量 reset。 */\
    boolean isAliceTabListTracking() {\
        return shouldRetainAliceTabListTracking() \&\& mTrackingTabs;\
    }\
\
    /** 重入时只刷新当前选中卡，不重建全部标签模型。 */\
    void resumeAliceTabList() {\
        if (!isAliceTabListTracking()) return;\
        mAliceDeferNewTabModelUpdate = false;\
        @Nullable TabModel tabModel = mCurrentTabModelSupplier.get();\
        if (tabModel != null) {\
            for (int i = 0; i < tabModel.getCount(); i++) {\
                @Nullable Tab tab = tabModel.getTabAt(i);\
                if (tab == null) continue;\
                int deferredIndex = mAliceDeferredNewTabLaunchTypes.indexOfKey(tab.getId());\
                if (deferredIndex < 0) continue;\
                mTabListLayoutDelegate.didAddTab(\
                        tab, mAliceDeferredNewTabLaunchTypes.valueAt(deferredIndex));\
            }\
        }\
        mAliceDeferredNewTabLaunchTypes.clear();\
        if (tabModel == null) return;\
        List<Tab> tabs = tabModel.getRepresentativeTabList();\
        if (!areTabsUnchanged(tabs)) {\
            resetWithListOfTabs(tabs, /* tabGroupSyncIds= */ null, /* quickMode= */ false);\
            return;\
        }\
        if (mAliceTabObserversDetached) {\
            for (Tab tab : mAliceDetachedTabObservers) {\
                if (tabModel.getTabById(tab.getId()) != null) {\
                    addObserversForTab(tab);\
                }\
            }\
            mAliceDetachedTabObservers.clear();\
            mAliceTabObserversDetached = false;\
        }\
        @Nullable Tab currentTab = tabModel.getCurrentTabSupplier().get();\
        if (currentTab == null) return;\
\
        if (currentTab.getId() != mAliceVisualSelectedTabId) {\
            int previousIndex = getIndexFromTabId(mAliceVisualSelectedTabId);\
            if (previousIndex != TabModel.INVALID_TAB_INDEX) {\
                mModelList.get(previousIndex).model.set(TabProperties.IS_SELECTED, false);\
            }\
            mAliceVisualSelectedTabId = currentTab.getId();\
            int selectedIndex = getIndexFromTabId(mAliceVisualSelectedTabId);\
            if (selectedIndex != TabModel.INVALID_TAB_INDEX) {\
                mModelList.get(selectedIndex).model.set(TabProperties.IS_SELECTED, true);\
            }\
            mLastSelectedTabListModelIndex = TabList.INVALID_TAB_INDEX;\
        }\
\
        int currentIndex = getIndexFromTabId(currentTab.getId());\
        if (currentIndex == TabModel.INVALID_TAB_INDEX) return;\
\
        restoreAliceInitialThumbnailAt(currentIndex);\
    }\
\
    void restoreAliceThumbnailAtPosition(int modelIndex) {\
        restoreAliceInitialThumbnailAt(modelIndex);\
    }\
\
    void refreshAliceThumbnailAtPosition(int modelIndex) {\
        if (!mModelList.isValidIndex(modelIndex)) return;\
        PropertyModel model = mModelList.get(modelIndex).model;\
        if (!TabProperties.isTabOrTabGroup(model) || TabProperties.isTabGroupHeader(model)) {\
            return;\
        }\
        int tabId = model.get(TAB_ID);\
        if (tabId != Tab.INVALID_TAB_ID) updateThumbnailFetcher(model, tabId);\
    }\
\
    private void restoreAliceInitialThumbnailAt(int modelIndex) {\
        if (!mModelList.isValidIndex(modelIndex)) return;\
        PropertyModel model = mModelList.get(modelIndex).model;\
        if (!TabProperties.isTabOrTabGroup(model) || TabProperties.isTabGroupHeader(model)) {\
            return;\
        }\
        if (model.get(THUMBNAIL_FETCHER) != null) return;\
        int tabId = model.get(TAB_ID);\
        if (tabId != Tab.INVALID_TAB_ID) updateThumbnailFetcher(model, tabId);\
    }\
\
    /** 每次进入 Hub 都重新捕获当前标签，完成后替换当前卡片 fetcher。 */\
    void refreshAliceCurrentThumbnail() {\
        if (!isAliceTabListTracking() || mThumbnailProvider == null) return;\
        @Nullable TabModel tabModel = mCurrentTabModelSupplier.get();\
        @Nullable Tab currentTab =\
                tabModel == null ? null : tabModel.getCurrentTabSupplier().get();\
        if (currentTab == null) return;\
        int currentIndex = getIndexFromTabId(currentTab.getId());\
        if (currentIndex == TabModel.INVALID_TAB_INDEX) return;\
        final int tabId = currentTab.getId();\
        mThumbnailProvider.refreshTabThumbnail(\
                currentTab,\
                () -> {\
                    if (!isAliceTabListTracking()) return;\
                    @Nullable TabModel latestTabModel = mCurrentTabModelSupplier.get();\
                    @Nullable Tab latestCurrentTab =\
                            latestTabModel == null\
                                    ? null\
                                    : latestTabModel.getCurrentTabSupplier().get();\
                    if (latestCurrentTab == null || latestCurrentTab.getId() != tabId) return;\
                    int latestIndex = getIndexFromTabId(tabId);\
                    if (!mModelList.isValidIndex(latestIndex)) return;\
                    updateThumbnailFetcher(mModelList.get(latestIndex).model, tabId);\
                });\
    }\
\
    /** 按离当前标签的距离串行预取缩略图，避免异步结果集中回到主线程。 */\
    void prefetchAliceThumbnails(int maxCount) {\
        if (!mAliceStackStyle || mThumbnailProvider == null || maxCount <= 0) return;\
\
        @Nullable TabModel tabModel = mCurrentTabModelSupplier.get();\
        @Nullable Tab currentTab =\
                tabModel == null ? null : tabModel.getCurrentTabSupplier().get();\
        @Nullable Size thumbnailSize = mDefaultGridCardSize;\
        int currentIndex =\
                currentTab == null\
                        ? TabModel.INVALID_TAB_INDEX\
                        : getIndexFromTabId(currentTab.getId());\
        if (tabModel == null\
                || currentTab == null\
                || thumbnailSize == null\
                || currentIndex == TabModel.INVALID_TAB_INDEX) {\
            return;\
        }\
\
        List<Integer> tabIds = new ArrayList<>(maxCount);\
        for (int distance = 0;\
                distance < mModelList.size() \&\& tabIds.size() < maxCount;\
                distance++) {\
            addAlicePrefetchTabId(tabIds, currentIndex - distance);\
            if (distance > 0) {\
                addAlicePrefetchTabId(tabIds, currentIndex + distance);\
            }\
        }\
        if (tabIds.isEmpty()) return;\
\
        final int generation = ++mAlicePrefetchGeneration;\
        final Size size = org.chromium.chrome.browser.tab.TabUtils.deriveThumbnailSize(\
                thumbnailSize, mActivity);\
        final int selectedTabId = currentTab.getId();\
        final ThumbnailProvider provider = assumeNonNull(mThumbnailProvider);\
        AliceTabStackHelper.postOnNextFrameDelayed(\
                () ->\
                        prefetchAliceThumbnailAt(\
                                generation,\
                                tabIds,\
                                /* prefetchIndex= */ 0,\
                                size,\
                                selectedTabId,\
                                provider,\
                                tabModel),\
                AliceTabStackHelper.PREFETCH_INITIAL_DELAY_MS);\
    }\
\
    private void addAlicePrefetchTabId(List<Integer> tabIds, int modelIndex) {\
        if (!mModelList.isValidIndex(modelIndex)) return;\
        PropertyModel model = mModelList.get(modelIndex).model;\
        if (!TabProperties.isTabOrTabGroup(model) || TabProperties.isTabGroupHeader(model)) {\
            return;\
        }\
        int tabId = model.get(TAB_ID);\
        if (tabId == Tab.INVALID_TAB_ID || tabIds.contains(tabId)) return;\
        tabIds.add(tabId);\
    }\
\
    private void prefetchAliceThumbnailAt(\
            int generation,\
            List<Integer> tabIds,\
            int prefetchIndex,\
            Size thumbnailSize,\
            int selectedTabId,\
            ThumbnailProvider thumbnailProvider,\
            TabModel tabModel) {\
        if (!mAliceStackStyle\
                || generation != mAlicePrefetchGeneration\
                || !mTrackingTabs\
                || prefetchIndex >= tabIds.size()) {\
            return;\
        }\
\
        int tabId = tabIds.get(prefetchIndex);\
        Runnable prefetchNext =\
                () ->\
                        prefetchAliceThumbnailAt(\
                                generation,\
                                tabIds,\
                                prefetchIndex + 1,\
                                thumbnailSize,\
                                selectedTabId,\
                                thumbnailProvider,\
                                tabModel);\
        if (tabModel.getTabById(tabId) == null) {\
            AliceTabStackHelper.postOnNextFrameDelayed(\
                    prefetchNext, AliceTabStackHelper.PREFETCH_INTERVAL_MS);\
            return;\
        }\
\
        if (tabId == selectedTabId) {\
            AliceTabStackHelper.postOnNextFrameDelayed(\
                    prefetchNext, AliceTabStackHelper.PREFETCH_INTERVAL_MS);\
            return;\
        }\
\
        thumbnailProvider.prefetchTabThumbnail(\
                MultiThumbnailMetadata.createMetadataForSingleTab(tabId),\
                thumbnailSize,\
                /* isSelected= */ false,\
                () ->\
                        AliceTabStackHelper.postOnNextFrameDelayed(\
                                prefetchNext,\
                                AliceTabStackHelper.PREFETCH_INTERVAL_MS));\
    }\
    // Alice patch end 0036\
\
' "$path8"

sed -i 's|^        if (mTrackingTabs) {$|        // Alice patch start 0036\
        if (mTrackingTabs \&\& !mAliceDeferInitialThumbnailFetchers) {\
        // Alice patch end 0036|' "$path8"

sed -i '/^                    public void didAddTab(/,/^                    }$/ s|^                        addObserversForTab(tab);$|                        addObserversForTab(tab);\
                        // Alice patch start 0036\
                        if (mAliceDeferNewTabModelUpdate) {\
                            mAliceDeferredNewTabLaunchTypes.put(tab.getId(), type);\
                            return;\
                        }\
                        // Alice patch end 0036|' "$path8"

# ---------- 19) 横向牌堆：新卡直接出现，不走整卡透明渐入 ----------
sed -i '/^    public boolean animateAdd(ViewHolder holder) {$/,/^    }$/ s|^        endAnimation(holder);$|        endAnimation(holder);\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isInStackLayout(holder.itemView)) {\
            holder.itemView.setAlpha(1f);\
            dispatchAddFinished(holder);\
            return false;\
        }\
        // Alice patch end 0036|' "$path30"

# 入场布局已将当前卡放到中心，不能再从删除前的旧坐标平移回来。
sed -i '/^    public boolean animateMove(ViewHolder holder, int fromX, int fromY, int toX, int toY) {$/,/^    }$/ s|^        endAnimation(holder);$|        endAnimation(holder);\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackEntering(view)) {\
            dispatchMoveFinished(holder);\
            return false;\
        }\
        // Alice patch end 0036|' "$path30"

sed -i '/^        mObserverManager.addTabGroupObserver(tabModel);$/a\
        // Alice patch start 0036\
        mAliceDetachedTabObservers.clear();\
        mAliceTabObserversDetached = false;\
        // Alice patch end 0036\
' "$path8"

sed -i '/^    void prepareHiding() {$/a\
        // Alice patch start 0036\
        mAlicePrefetchGeneration++;\
        if (shouldRetainAliceTabListTracking()) return;\
        // Alice patch end 0036\
' "$path8"

sed -i '/^        prepareHiding();$/a\
        // Alice patch start 0036\
        if (shouldRetainAliceTabListTracking() \&\& mAliceDeferNewTabModelUpdate) {\
            AliceTabStackHelper.postOnNextFrame(this::resumeAliceTabList);\
        }\
        // Alice patch end 0036\
' "$path8"

sed -i '/^    void postHiding() {$/i\
    // Alice patch start 0036\
    /** 新建标签页时保留列表观察者，只延后卡片插入，避免下次进入时全量重建。 */\
    void prepareAliceTabListForNewTab() {\
        if (!shouldRetainAliceTabListTracking()) {\
            prepareHiding();\
            return;\
        }\
        mAlicePrefetchGeneration++;\
        if (!mTrackingTabs) return;\
        if (!mAliceDeferNewTabModelUpdate) {\
            mAliceDeferredNewTabLaunchTypes.clear();\
            mAliceDeferNewTabModelUpdate = true;\
        }\
    }\
\
    // Alice patch end 0036\
\
' "$path8"

sed -i '/^    void prepareTabListView() {$/a\
        // Alice patch start 0036\
        AliceTabStackHelper.restoreViewCacheForVisibleSwitcher(mRecyclerView);\
        // Alice patch end 0036\
' "$path1"

sed -i '/^    static final boolean CONTEXT_MENU_FOCUSABLE = true;$/a\
    // Alice patch start 0036\
    private static final int ALICE_HUB_PREWARM_VIEW_COUNT = 3;\
    private static final long ALICE_HUB_PREWARM_FRAME_DELAY_MS = 32L;\
    // Alice patch end 0036\
' "$path13"

sed -i '/^    private int mEdgeToEdgeBottomInsets;$/a\
    // Alice patch start 0036\
    private final Runnable mAlicePrewarmViewHolderRunnable =\
            this::prewarmAliceTabViewHolder;\
    private boolean mAliceViewPoolPrepared;\
    private boolean mAlicePrewarmingViewHolders;\
    private int mAlicePrewarmViewHoldersRemaining;\
    // Alice patch end 0036\
' "$path13"

sed -i '/^    public void resetWithListOfTabs(@Nullable List<Tab> tabs) {$/i\
    // Alice patch start 0036\
    /** 分帧预建首屏 Tab ViewHolder，避免第一次进入 Hub 时集中 inflate。 */\
    void prepareAliceTabSwitcherViewPool() {\
        if (mAliceViewPoolPrepared\
                || mAlicePrewarmingViewHolders\
                || mIsVisibleSupplier.get()) {\
            return;\
        }\
        TabListRecyclerView recyclerView = mTabListCoordinator.getContainerView();\
        if (recyclerView.getAdapter() == null) return;\
        mAliceViewPoolPrepared = true;\
        recyclerView\
                .getRecycledViewPool()\
                .setMaxRecycledViews(\
                        TabProperties.UiType.TAB, ALICE_HUB_PREWARM_VIEW_COUNT);\
        mAlicePrewarmViewHoldersRemaining = ALICE_HUB_PREWARM_VIEW_COUNT;\
        mAlicePrewarmingViewHolders = true;\
        AliceTabStackHelper.postOnNextFrameDelayed(\
                mAlicePrewarmViewHolderRunnable, ALICE_HUB_PREWARM_FRAME_DELAY_MS);\
    }\
\
    @SuppressWarnings("unchecked")\
    private void prewarmAliceTabViewHolder() {\
        if (!mAlicePrewarmingViewHolders\
                || mAlicePrewarmViewHoldersRemaining <= 0\
                || mIsVisibleSupplier.get()\
                || mIsAnimatingSupplier.get()) {\
            mAlicePrewarmingViewHolders = false;\
            return;\
        }\
        TabListRecyclerView recyclerView = mTabListCoordinator.getContainerView();\
        RecyclerView.Adapter<RecyclerView.ViewHolder> adapter =\
                (RecyclerView.Adapter<RecyclerView.ViewHolder>) recyclerView.getAdapter();\
        if (adapter == null) {\
            mAlicePrewarmingViewHolders = false;\
            return;\
        }\
        RecyclerView.ViewHolder holder =\
                adapter.createViewHolder(recyclerView, TabProperties.UiType.TAB);\
        recyclerView.getRecycledViewPool().putRecycledView(holder);\
        mAlicePrewarmViewHoldersRemaining--;\
        if (mAlicePrewarmViewHoldersRemaining <= 0) {\
            mAlicePrewarmingViewHolders = false;\
            return;\
        }\
        AliceTabStackHelper.postOnNextFrameDelayed(\
                mAlicePrewarmViewHolderRunnable, ALICE_HUB_PREWARM_FRAME_DELAY_MS);\
    }\
    // Alice patch end 0036\
\
' "$path13"

sed -i '/^            mTabListCoordinator = tabListCoordinator;$/a\
            // Alice patch start 0036\
            if (AliceTabStackHelper.getEffectiveStyle()\
                    == AliceTabStackHelper.STYLE_HORIZONTAL) {\
                prepareAliceTabSwitcherViewPool();\
            }\
            // Alice patch end 0036\
' "$path13"

sed -i '/^    public void destroy() {$/a\
        // Alice patch start 0036\
        mAlicePrewarmingViewHolders = false;\
        // Alice patch end 0036\
' "$path13"

sed -i '/^    void softCleanup() {$/,/^    }$/ s|^    }$|    }\
\
    // Alice patch start 0036\
    /** 横向牌堆隐藏后保留全部 fetcher，只缩减 ViewHolder。 */\
    void softCleanupNearCurrent() {\
        AliceTabStackHelper.trimViewCacheForHiddenSwitcher(mRecyclerView);\
        mMediator.softCleanupNearCurrent();\
    }\
    // Alice patch end 0036|' "$path1"

sed -i '/^    private void registerLayoutChangeListener() {$/i\
    // Alice patch start 0036\
    /** 在显示动画结束后按距离异步预热缩略图。 */\
    void prefetchAliceThumbnails() {\
        mMediator.prefetchAliceThumbnails(AliceTabStackHelper.PREFETCH_TAB_COUNT);\
    }\
\
    /** @return 横向牌堆是否可直接复用当前已跟踪的 TabModel。 */\
    boolean isAliceTabListTracking() {\
        return mMediator.isAliceTabListTracking();\
    }\
\
    /** @return 已布局过的横向牌堆是否可直接作为入场动画几何。 */\
    boolean isAliceTabListGeometryReusable() {\
        return mMediator.isAliceTabListTracking()\
                \&\& mRecyclerView.getWidth() > 0\
                \&\& mRecyclerView.getHeight() > 0;\
    }\
\
    /** 跳过全量 reset，只同步重入时可能变化的当前选中卡。 */\
    void resumeAliceTabList() {\
        mAliceRefreshVisibleThumbnailsAfterResume = true;\
        mMediator.resumeAliceTabList();\
        AliceTabStackHelper.postOnNextFrame(this::refreshAliceVisibleThumbnailsAfterResume);\
    }\
\
    private void refreshAliceVisibleThumbnailsAfterResume() {\
        if (!mAliceRefreshVisibleThumbnailsAfterResume\
                || !AliceTabStackHelper.isStackLayout(mRecyclerView)\
                || mRecyclerView.getChildCount() == 0) {\
            return;\
        }\
        mAliceRefreshVisibleThumbnailsAfterResume = false;\
        for (int i = 0; i < mRecyclerView.getChildCount(); i++) {\
            @Nullable View child = mRecyclerView.getChildAt(i);\
            if (child == null) continue;\
            int position = mRecyclerView.getChildAdapterPosition(child);\
            if (position != RecyclerView.NO_POSITION) {\
                mMediator.refreshAliceThumbnailAtPosition(position);\
            }\
        }\
    }\
\
    /** 当前标签截图返回后立即刷新卡片 fetcher。 */\
    void refreshAliceCurrentThumbnail() {\
        mMediator.refreshAliceCurrentThumbnail();\
    }\
\
    /** 新建标签页前停止保留列表更新。 */\
    void prepareAliceTabListForNewTab() {\
        mMediator.prepareAliceTabListForNewTab();\
    }\
\
    // Alice patch end 0036\
\
' "$path1"

sed -i '/^    public void softCleanup() {$/,/^    }$/ s|^    }$|    }\
\
    // Alice patch start 0036\
    /** 保留全部卡片 fetcher，只缩减隐藏期间的 ViewHolder。 */\
    public void softCleanupNearCurrent() {\
        mTabListCoordinator.softCleanupNearCurrent();\
    }\
    // Alice patch end 0036|' "$path13"

sed -i '/^    \/\*\* Performs hard cleanup which saves price drop information\. \*\/$/i\
    // Alice patch start 0036\
    /** 在显示动画结束后异步预热当前标签附近的缩略图。 */\
    public void prefetchAliceThumbnails() {\
        mTabListCoordinator.prefetchAliceThumbnails();\
    }\
\
    /** 在入场动画创建前接入同一次当前标签截图，完成后立即刷新当前卡。 */\
    public void refreshAliceCurrentTabPreviewBeforeEntry() {\
        mTabListCoordinator.refreshAliceCurrentThumbnail();\
    }\
\
    /** 新建标签页前停止保留列表更新，避免新卡提前插入 Hub。 */\
    public void prepareAliceNewTabHiding() {\
        mTabListCoordinator.prepareAliceTabListForNewTab();\
    }\
\
    /** @return 横向牌堆是否可直接复用当前已跟踪的标签列表。 */\
    public boolean isAliceTabListTracking() {\
        return mTabListCoordinator.isAliceTabListTracking();\
    }\
\
    /** 重入时跳过全量标签 reset。 */\
    public void resumeAliceTabList() {\
        mTabListCoordinator.resumeAliceTabList();\
    }\
    // Alice patch end 0036\
\
' "$path13"

sed -i '/^                    mIsAnimatingSupplier.set(false);$/a\
                    // Alice patch start 0036\
                    @Nullable TabSwitcherPaneCoordinator coordinator =\
                            mTabSwitcherPaneCoordinatorSupplier.get();\
                    if (mIsVisibleSupplier.get()\
                            \&\& coordinator != null\
                            \&\& shouldRetainAliceTabSwitcherCoordinator()) {\
                        coordinator.prefetchAliceThumbnails();\
                    }\
                    // Alice patch end 0036\
' "$path4"

# 小窗中 Hub 和卡片必须使用同一套视图全局变换坐标；自由窗口下
# getGlobalVisibleRect() 与 transformMatrixToGlobal() 可能混用窗口和屏幕坐标。
sed -i '/^                    Rect hubRect = new Rect();$/a\
                    // Alice patch start 0036\
                    if (AliceTabStackHelper.getEffectiveStyle()\
                            == AliceTabStackHelper.STYLE_HORIZONTAL) {\
                        android.graphics.Matrix aliceHubMatrix =\
                                new android.graphics.Matrix();\
                        hubContainerView.transformMatrixToGlobal(aliceHubMatrix);\
                        float[] aliceHubOrigin = {0f, 0f};\
                        aliceHubMatrix.mapPoints(aliceHubOrigin);\
                        hubRect.offsetTo(\
                                Math.round(aliceHubOrigin[0]),\
                                Math.round(aliceHubOrigin[1]));\
                    }\
                    // Alice patch end 0036\
' "$path4"

# ---------- 8.2) TabGridView：横向牌堆不复用上游选中/悬停缩放动画 ----------
sed -i '/^    void scaleTabGridCardView(@AnimationStatus int status) {$/a\
        // Alice patch start 0036\
        // 横向牌堆统一控制缩放，避免首次布局后上游选中态动画覆盖牌堆缩放。\
        if (AliceTabStackHelper.isInStackLayout(this)\
                || AliceTabStackHelper.getEffectiveStyle()\
                        == AliceTabStackHelper.STYLE_HORIZONTAL) {\
            return;\
        }\
        // Alice patch end 0036\
' "$path12"

sed -i 's|^        titleParams[.]setMarginEnd(endMargin);$|        // Alice patch start 0036\n        if (AliceTabStackHelper.getEffectiveStyle()\n                        != AliceTabStackHelper.STYLE_HORIZONTAL\n                \&\& titleParams.getMarginEnd() != endMargin) {\n        // Alice patch end 0036|' "$path12"
sed -i 's|^        tabTitle[.]setLayoutParams(titleParams);$|            // Alice patch start 0036\n            titleParams.setMarginEnd(endMargin);\n            tabTitle.setLayoutParams(titleParams);\n        }\n            // Alice patch end 0036|' "$path12"

sed -i '/^    private static @Nullable WeakReference<Bitmap> sCloseButtonBitmapWeakRef;$/a\
    // Alice patch start 0036\
    private boolean mAliceSuppressThumbnailLayout;\
    // Alice patch end 0036\
' "$path12"

sed -i '/^    void setTabActionState(@TabActionState int tabActionState) {$/i\
    // Alice patch start 0036\
    void setAliceSuppressThumbnailLayout(boolean suppress) {\
        mAliceSuppressThumbnailLayout = suppress;\
    }\
\
    @Override\
    public void requestLayout() {\
        if (AliceTabStackHelper.getEffectiveStyle()\
                        == AliceTabStackHelper.STYLE_HORIZONTAL\
                \&\& (mAliceSuppressThumbnailLayout\
                        || TabListRecyclerView.isAliceLayoutInProgress())) {\
            return;\
        }\
        super.requestLayout();\
    }\
    // Alice patch end 0036\
\
' "$path12"

sed -i 's|^            if (sizeChanged) {$|            if (sizeChanged\n                    // Alice patch start 0036\n                    \&\& AliceTabStackHelper.getEffectiveStyle()\n                            != AliceTabStackHelper.STYLE_HORIZONTAL\n                    // Alice patch end 0036\n            ) {|' "$path18"

sed -i '/^    public static void bindTab(/,/^    }$/ s|^        assertNonNull(propertyKey);$|&\n        // Alice patch start 0036\n        if (propertyKey == TabProperties.TAB_ACTION_STATE\n                \&\& AliceTabStackHelper.getEffectiveStyle()\n                        != AliceTabStackHelper.STYLE_HORIZONTAL) {\n            AliceTabStackHelper.resetCardTransform(view);\n        }\n        // Alice patch end 0036|' "$path18"

# 横向普通标签卡片优先使用网页主题色；没有主题色时沿用原有默认背景。
sed -i '/^    private static void updateColor($/,/^            @Nullable @TabGroupColorId Integer colorId) {$/c\
    // Alice patch start 0036\
    private static void updateColor(\
            ViewLookupCachingFrameLayout rootView,\
            boolean isIncognito,\
            boolean isSelected,\
            @Nullable @TabGroupColorId Integer colorId,\
            @ColorInt int themeColor) {\
    // Alice patch end 0036
' "$path18"

sed -i '/^                    model\.get(TabProperties\.TAB_GROUP_CARD_COLOR));$/c\
                    // Alice patch start 0036\
                    model.get(TabProperties.TAB_GROUP_CARD_COLOR),\
                    model.get(TabProperties.THEME_COLOR)\
                    // Alice patch end 0036\
            );
' "$path18"

sed -i 's#^        } else if (TabProperties\.IS_SELECTED == propertyKey) {$#        } else if (TabProperties.IS_SELECTED == propertyKey\
                // Alice patch start 0036\
                || TabProperties.THEME_COLOR == propertyKey\
                // Alice patch end 0036\
        ) {#' "$path18"

sed -i '/^                        cardView\.getContext(), isIncognito, backgroundColor));$/c\
                        cardView.getContext(),\
                        isIncognito,\
                        // Alice patch start 0036\
                        AliceTabStackHelper.resolveHorizontalCardBackgroundColor(\
                                cardView.getContext(),\
                                isIncognito, colorId != null, themeColor, backgroundColor)\
                        // Alice patch end 0036\
                ));
' "$path18"

sed -i '/^        titleView\.setTextColor($/,/^                        titleView\.getContext(), isIncognito, isSelected, colorId));$/c\
        // Alice patch start 0036\
        @ColorInt int aliceTitleColor =\
                AliceTabStackHelper.resolveHorizontalCardForegroundColor(\
                        titleView.getContext(),\
                        isIncognito,\
                        colorId != null,\
                        themeColor,\
                        TabCardThemeUtil.getTitleTextColor(\
                                titleView.getContext(), isIncognito, isSelected, colorId));\
        titleView.setTextColor(aliceTitleColor);\
        // Alice patch end 0036
' "$path18"

sed -i '/^        alertIndicator\.setImageTintList($/,/^                        alertIndicator\.getContext(), isIncognito, isSelected));$/c\
        // Alice patch start 0036\
        alertIndicator.setImageTintList(\
                AliceTabStackHelper.resolveHorizontalCardForegroundTintList(\
                        alertIndicator.getContext(),\
                        isIncognito,\
                        colorId != null,\
                        themeColor,\
                        TabCardThemeUtil.getAlertIndicatorColorStateList(\
                                alertIndicator.getContext(), isIncognito, isSelected)));\
        // Alice patch end 0036
' "$path18"

sed -i '/^    private static void updateThumbnail($/i\
    // Alice patch start 0036\
    /**\
     * 横向普通标签有可用网页主题色时，同步缩略图占位背景和图标对比色；否则清理覆盖值。\
     */\
    private static void updateAliceThemePlaceholder(\
            TabThumbnailView thumbnail,\
            boolean isIncognito,\
            boolean isTabGroup,\
            @ColorInt int themeColor) {\
        final Context context = thumbnail.getContext();\
        if (!AliceTabStackHelper.shouldUseHorizontalWebThemeColor(\
                context, isIncognito, isTabGroup, themeColor)) {\
            thumbnail.setAliceThemePlaceholderColors(null, null);\
            return;\
        }\
        thumbnail.setAliceThemePlaceholderColors(\
                AliceTabStackHelper.resolveHorizontalCardBackgroundColor(\
                        context,\
                        isIncognito,\
                        isTabGroup,\
                        themeColor,\
                        android.graphics.Color.TRANSPARENT),\
                AliceTabStackHelper.resolveHorizontalCardForegroundColor(\
                        context,\
                        isIncognito,\
                        isTabGroup,\
                        themeColor,\
                        android.graphics.Color.TRANSPARENT));\
    }\
    // Alice patch end 0036\
\
' "$path18"

sed -i '/^        thumbnail\.updateThumbnailPlaceholder($/i\
        // Alice patch start 0036\
        updateAliceThemePlaceholder(\
                thumbnail,\
                model.get(TabProperties.IS_INCOGNITO),\
                model.get(TabProperties.TAB_GROUP_CARD_COLOR) != null,\
                model.get(TabProperties.THEME_COLOR));\
        // Alice patch end 0036\
' "$path18"

sed -i '/^        thumbnail\.updateThumbnailPlaceholder(isIncognito, isSelected, colorId);$/c\
        // Alice patch start 0036\
        updateAliceThemePlaceholder(\
                thumbnail, isIncognito, colorId != null, themeColor);\
        thumbnail.updateThumbnailPlaceholder(isIncognito, isSelected, colorId);\
        // Alice patch end 0036
' "$path18"

sed -i 's#^                || TabProperties\.TAB_GROUP_CARD_COLOR == propertyKey) {$#                || TabProperties.TAB_GROUP_CARD_COLOR == propertyKey\
                // Alice patch start 0036\
                || TabProperties.THEME_COLOR == propertyKey\
                // Alice patch end 0036\
        ) {#' "$path18"

sed -i '/^                    \.setTabActionButtonTint($/,/^                                    model\.get(TabProperties\.TAB_GROUP_CARD_COLOR)));$/c\
            // Alice patch start 0036\
                    .setTabActionButtonTint(\
                            AliceTabStackHelper.resolveHorizontalCardForegroundTintList(\
                                    view.getContext(),\
                                    isIncognito,\
                                    model.get(TabProperties.TAB_GROUP_CARD_COLOR) != null,\
                                    model.get(TabProperties.THEME_COLOR),\
                                    TabCardThemeUtil.getActionButtonTintList(\
                                            view.getContext(),\
                                            isIncognito,\
                                            isSelected,\
                                            model.get(TabProperties.TAB_GROUP_CARD_COLOR))));\
            // Alice patch end 0036
' "$path18"

sed -i '/^    public static void onViewRecycled(PropertyModel model, View view) {$/a\
        // Alice patch start 0036\
        if (AliceTabStackHelper.getEffectiveStyle()\
                != AliceTabStackHelper.STYLE_HORIZONTAL) {\
            AliceTabStackHelper.resetCardTransform(view);\
        }\
        // Alice patch end 0036\
' "$path18"

sed -i '/^    public static void onViewRecycled(/,/^    }$/ s|^            thumbnail\.setImageDrawable(null);$|            setThumbnailDrawable(tabGridView, thumbnail, null);|' "$path18"

sed -i '/^    private static void updateThumbnail(/,/^    }$/ s|^            thumbnail\.setImageDrawable(null);$|            setThumbnailDrawable(view, thumbnail, null);|' "$path18"

sed -i '/^        Callback<@Nullable Drawable> callback =$/,/^                };$/c\
        // Alice patch start 0036\
        Callback<@Nullable Drawable> callback =\
                result -> {\
                    if (model.get(TabProperties.SHOW_THUMBNAIL_SPINNER)) return;\
                    setThumbnailResult(view, thumbnail, result, thumbnailSize);\
                };\
        // Alice patch end 0036\
' "$path18"

sed -i '/^    private static void updateFavicon(/i\
    // Alice patch start 0036\
    private static void setThumbnailDrawable(\
            ViewLookupCachingFrameLayout view,\
            TabThumbnailView thumbnail,\
            @Nullable Drawable drawable) {\
        final boolean suppressLayout =\
                AliceTabStackHelper.getEffectiveStyle()\
                        == AliceTabStackHelper.STYLE_HORIZONTAL;\
        final TabGridView tabGridView = (TabGridView) view;\
        if (suppressLayout) tabGridView.setAliceSuppressThumbnailLayout(true);\
        try {\
            thumbnail.setImageDrawable(drawable);\
        } finally {\
            if (suppressLayout) tabGridView.setAliceSuppressThumbnailLayout(false);\
        }\
    }\
\
    private static void setThumbnailResult(\
            ViewLookupCachingFrameLayout view,\
            TabThumbnailView thumbnail,\
            @Nullable Drawable result,\
            Size thumbnailSize) {\
        final boolean suppressLayout =\
                AliceTabStackHelper.getEffectiveStyle()\
                        == AliceTabStackHelper.STYLE_HORIZONTAL;\
        final TabGridView tabGridView = (TabGridView) view;\
        if (suppressLayout) tabGridView.setAliceSuppressThumbnailLayout(true);\
        try {\
            if (result != null) {\
                thumbnail.setThumbnailViewState(ThumbnailViewState.THUMBNAIL_LOADED);\
                TabUtils.setDrawableAndUpdateImageMatrix(thumbnail, result, thumbnailSize);\
            } else {\
                thumbnail.setThumbnailViewState(ThumbnailViewState.PLACEHOLDER_LOADED);\
                thumbnail.setImageDrawable(null);\
            }\
        } finally {\
            if (suppressLayout) tabGridView.setAliceSuppressThumbnailLayout(false);\
        }\
    }\
    // Alice patch end 0036\
\
' "$path18"

sed -i '/^    public Rect getTabThumbnailRect(int tabId) {$/i\
    // Alice patch start 0036\
    public java.util.@Nullable List<View> getAliceRightCardViews(int tabId) {\
        int position = mTabListCoordinator.getIndexFromTabId(tabId);\
        if (position == TabModel.INVALID_TAB_INDEX) return null;\
        return mTabListCoordinator.getAliceRightCardViews(position);\
    }\
    // Alice patch end 0036\
\
' "$path13"

sed -i '/^    private TabListItemOnClickListenerProvider getTabListItemOnClickListenerProvider() {$/,/^    }$/c\
    // Alice patch start 0036\
    private TabListItemOnClickListenerProvider getTabListItemOnClickListenerProvider() {\
        return new TabListItemOnClickListenerProvider() {\
            @Override\
            public @Nullable TabActionListener onTabGroupClicked(Tab tab) {\
                return mMediator.onTabGroupClicked(tab);\
            }\
\
            @Override\
            public @Nullable TabActionListener onTabGroupClicked(String syncId) {\
                return mMediator.onTabGroupClicked(syncId);\
            }\
\
            @Override\
            public @Nullable Boolean isTabGroupSelected(Tab tab, PropertyModel model) {\
                return mMediator.isTabGroupSelected(tab, model);\
            }\
\
            @Override\
            public @Nullable TabActionButtonData getTabGroupActionButtonData(\
                    Tab tab,\
                    PropertyModel model,\
                    Supplier<TabActionListener> defaultOverflowListenerSupplier) {\
                return mMediator.getTabGroupActionButtonData(\
                        tab, model, defaultOverflowListenerSupplier);\
            }\
\
            @Override\
            public void onTabSelecting(int tabId) {\
                TabListRecyclerView recyclerView = mTabListCoordinator.getContainerView();\
                if (AliceTabStackHelper.isStackLayout(recyclerView)) {\
                    int position = mTabListCoordinator.getIndexFromTabId(tabId);\
                    if (position != TabModel.INVALID_TAB_INDEX) {\
                        if (AliceTabStackHelper.finishSwipeFillForTap(recyclerView)) {\
                            AliceTabStackHelper.animateNeighborAvoidance(\
                                    recyclerView, position);\
                            mMediator.onTabSelecting(tabId);\
                            return;\
                        }\
                        AliceTabStackHelper.animateNeighborAvoidance(\
                                recyclerView, position);\
                        mMediator.onTabSelecting(tabId);\
                        return;\
                    }\
                }\
                mMediator.onTabSelecting(tabId);\
            }\
        };\
    }\
    // Alice patch end 0036\
' "$path13"

sed -i '/^    public void setInitialScrollIndexOffset() {$/,/^    }$/c\
    // Alice patch start 0036\
    public void setInitialScrollIndexOffset() {\
        if (AliceTabStackHelper.isStackLayout(\
                mTabListCoordinator.getContainerView())) {\
            mTabListCoordinator.resetAliceStackToCurrentTab();\
            return;\
        }\
        mMediator.setInitialScrollIndexOffset();\
    }\
    // Alice patch end 0036\
' "$path13"

# ---------- 8.3) TabSwitcherPaneCoordinator：点击后跟随 Hub 动画进度 ----------
sed -i '/^    private void onVisibilityChanged(boolean visible) {$/i\
    // Alice patch start 0036\
    /** 从当前标签卡片启动离开 Hub 时的邻卡避让动画。 */\
    void triggerAliceNeighborAvoidance(@Nullable Tab tab) {\
        if (tab == null) return;\
        TabListRecyclerView recyclerView = mTabListCoordinator.getContainerView();\
        if (!AliceTabStackHelper.isStackLayout(recyclerView)) return;\
        int position = mTabListCoordinator.getIndexFromTabId(tab.getId());\
        if (position == TabModel.INVALID_TAB_INDEX) return;\
        AliceTabStackHelper.animateNeighborAvoidance(recyclerView, position);\
    }\
    // Alice patch end 0036\
\
' "$path13"

# 横向样式的预览图使用未裁剪的完整变换矩形，避免右侧卡片只取到屏幕内残片。
sed -i '/^    public boolean dispatchTouchEvent(MotionEvent e) {$/,/^    }$/c\
    // Alice patch start 0036\
    public boolean dispatchTouchEvent(MotionEvent e) {\
        final int aliceAction = e.getActionMasked();\
        if (aliceAction == MotionEvent.ACTION_DOWN) {\
            AliceTabStackHelper.stopEdgeMotionForTouchDown(this);\
        }\
        if (mBlockTouchInput) return true;\
        boolean predictiveSnap = AliceTabStackHelper.onStackPreTouch(this, e);\
        boolean handled = super.dispatchTouchEvent(e);\
        if (aliceAction == MotionEvent.ACTION_UP\
                || aliceAction == MotionEvent.ACTION_CANCEL) {\
            AliceTabStackHelper.onStackTouchFinished(this);\
        }\
        if (predictiveSnap) AliceTabStackHelper.startPredictiveSnap(this);\
        return handled || predictiveSnap;\
    }\
    // Alice patch end 0036\
' "$path14"

sed -i '/^    public void runOnNextLayoutRunnables() {$/,/^    }$/ s|^    }$|    }\
\
    // Alice patch start 0036\
    @Override\
    public @Nullable View findChildViewUnder(float x, float y) {\
        @Nullable View aliceChild =\
                AliceTabStackHelper.findStackChildUnder(this, x, y);\
        return aliceChild != null ? aliceChild : super.findChildViewUnder(x, y);\
    }\
    // Alice patch end 0036\
|' "$path14"

sed -i '/^import android.graphics.Rect;$/i\
// Alice patch start 0036\
import android.graphics.Matrix;\
import android.graphics.RectF;\
// Alice patch end 0036\
' "$path14"

sed -i '/^    Rect getRectOfTabThumbnail(int tabIndex) {$/i\
    // Alice patch start 0036\
    Rect getAliceStackTabThumbnailRect(int tabIndex) {\
        SimpleRecyclerViewAdapter.ViewHolder holder =\
                (SimpleRecyclerViewAdapter.ViewHolder)\
                        findViewHolderForAdapterPosition(tabIndex);\
        Rect rect = new Rect();\
        if (holder == null || tabIndex == TabModel.INVALID_TAB_INDEX) return rect;\
        ViewLookupCachingFrameLayout root =\
                (ViewLookupCachingFrameLayout) holder.itemView;\
        View thumbnail = root.fastFindViewById(R.id.tab_thumbnail);\
        if (thumbnail == null) return rect;\
        Matrix matrix = new Matrix();\
        thumbnail.transformMatrixToGlobal(matrix);\
        RectF transformedBounds =\
                new RectF(\
                        0f,\
                        0f,\
                        thumbnail.getWidth(),\
                        thumbnail.getHeight());\
        matrix.mapRect(transformedBounds);\
        transformedBounds.round(rect);\
        return rect;\
    }\
    // Alice patch end 0036\
' "$path14"

sed -i '/^    Rect getRectOfTabThumbnail(int tabIndex) {$/a\
        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(this)) {\
            return getAliceStackTabThumbnailRect(tabIndex);\
        }\
        // Alice patch end 0036\
' "$path14"

# 默认网格同样使用完整变换矩形，小窗中被裁切时仍能跟随卡片。
sed -i 's|^        if (v != null) v.getGlobalVisibleRect(rect);$|        // Alice patch start 0036\
        if (v != null) {\
            Matrix defaultMatrix = new Matrix();\
            v.transformMatrixToGlobal(defaultMatrix);\
            RectF defaultBounds =\
                    new RectF(0f, 0f, v.getWidth(), v.getHeight());\
            defaultMatrix.mapRect(defaultBounds);\
            defaultBounds.round(rect);\
        }\
        // Alice patch end 0036|' "$path14"

# 预览动画期间提供点击卡片右侧的卡片 View，用于在预览层挖空。
sed -i '/^    Rect getRectOfTabThumbnail(int tabIndex) {$/i\
    // Alice patch start 0036\
    public java.util.@Nullable List<View> getAliceRightCardViews(int anchorPosition) {\
        if (!AliceTabStackHelper.isStackLayout(this)\
                || anchorPosition == TabModel.INVALID_TAB_INDEX) {\
            return null;\
        }\
        ArrayList<View> cards = new ArrayList<>();\
        int itemCount = getAdapter() == null ? 0 : getAdapter().getItemCount();\
        for (int position = anchorPosition + 1; position < itemCount; position++) {\
            RecyclerView.ViewHolder holder = findViewHolderForAdapterPosition(position);\
            if (holder != null && holder.itemView.getVisibility() == View.VISIBLE) {\
                View card = holder.itemView.findViewById(R.id.card_view);\
                cards.add(card != null ? card : holder.itemView);\
            }\
        }\
        return cards;\
    }\
    // Alice patch end 0036\
\
' "$path14"

# ---------- 9) TabContentManager：仅横向样式捕获时提高倍率 ----------
sed -i '/^    private static final int WAIT_FOR_NATIVE_MAX_BACKOFF_ATTEMPTS = 2;$/a\
    // Alice patch start 0036\
    private static final String PREF_ALICE_TAB_SWITCHER_STYLE = "alice_tab_switcher_style";\
    private static final int ALICE_TAB_SWITCHER_STYLE_HORIZONTAL = 2;\
    private static final int ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER = 3;\
    // Alice patch end 0036\
' "$path5"

sed -i '/^    private final float mThumbnailScale;$/a\
    // Alice patch start 0036\
    private final float mAliceHorizontalThumbnailScale;\
    // Alice patch end 0036\
' "$path5"

sed -i '/^        mThumbnailScale = thumbnailScale;$/c\
        // Alice patch start 0036\
        // 两种样式都保留原有高清倍率，但不放大原始像素。\
        mThumbnailScale = Math.min(1f, thumbnailScale);\
        mAliceHorizontalThumbnailScale =\
                !DeviceFormFactor.isNonMultiDisplayContextOnTablet(mContext)\
                                && deviceDensity > 1.5f\
                        ? Math.min(1f, Math.max(thumbnailScale, 3.0f / deviceDensity))\
                        : mThumbnailScale;\
        // Alice patch end 0036\
' "$path5"

sed -i '/^    \/\*\* Called after native library is loaded\. \*\/$/i\
    // Alice patch start 0036\
    /** @return 当前标签切换器样式对应的缩略图捕获倍率。 */\
    private float getThumbnailScale() {\
        int style =\
                ContextUtils.getAppSharedPreferences()\
                        .getInt(\
                                PREF_ALICE_TAB_SWITCHER_STYLE,\
                                ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER);\
        return style == ALICE_TAB_SWITCHER_STYLE_HORIZONTAL\
                        || style == ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER\
                ? mAliceHorizontalThumbnailScale\
                : mThumbnailScale;\
    }\
    // Alice patch end 0036\
' "$path5"

sed -i '/^    public static @Nullable Bitmap getJpegForTab(int tabId, Size thumbnailSize) {$/a\
        // Alice patch start 0036\
        thumbnailSize = clampAliceThumbnailDecodeSize(thumbnailSize);\
        // Alice patch end 0036\
' "$path5"

sed -i '/^    @Nullable Bitmap readbackNativeView(/,/^    }$/{
    s/mThumbnailScale/scale/g
    s|^    @Nullable Bitmap readbackNativeView(|    // Alice patch start 0036\n    @Nullable Bitmap readbackNativeView(|
    s|^    }$|    // Alice patch end 0036\n    }|
}' "$path5"

sed -i '/^    private @Nullable Bitmap cacheNativeTabThumbnail(final Tab tab) {$/,/^    }$/{
    s/mThumbnailScale/thumbnailScale/g
    s|^    private @Nullable Bitmap cacheNativeTabThumbnail(final Tab tab) {$|    // Alice patch start 0036\n    private @Nullable Bitmap cacheNativeTabThumbnail(\n            final Tab tab, float thumbnailScale) {|
    s|^    }$|    // Alice patch end 0036\n    }|
}' "$path5"

sed -i '/^    private void captureThumbnail($/,/^    }$/{
    s/mThumbnailScale/thumbnailScale/g
    s|^    private void captureThumbnail($|    // Alice patch start 0036\n    private void captureThumbnail(|
    s|^            final Tab tab, boolean returnBitmap, @Nullable Callback<@Nullable Bitmap> callback) {$|            final Tab tab,\
            boolean returnBitmap,\
            boolean aliceIncludeToolbar,\
            @Nullable Callback<@Nullable Bitmap> callback) {|
    s|^        long startTime = SystemClock.elapsedRealtime();$|&\n        final float thumbnailScale = getThumbnailScale();|
    s|Bitmap bitmap = cacheNativeTabThumbnail(tab);|Bitmap bitmap = cacheNativeTabThumbnail(tab, thumbnailScale);|
    s|^    }$|    // Alice patch end 0036\n    }|
}' "$path5"

# ---------- 9.1) 缩略图预热只填后台缓存，不向前台交付位图 ----------
sed -i '/^            Callback<@Nullable Drawable> callback);$/a\
\
    // Alice patch start 0036\
    /** 低优先级预热缩略图；实现方不得为预热向卡片 UI 交付位图。 */\
    default void prefetchTabThumbnail(\
            MultiThumbnailMetadata metadata,\
            Size thumbnailSize,\
            boolean isSelected,\
            Runnable onFinished) {\
        getTabThumbnailWithCallback(\
                metadata, thumbnailSize, isSelected, ignored -> onFinished.run());\
    }\
\
    /** 强制重新捕获指定标签；实现方完成后调用 {@code onFinished}。 */\
    default void refreshTabThumbnail(Tab tab, Runnable onFinished) {\
        onFinished.run();\
    }\
    // Alice patch end 0036\
' "$path21"

sed -i '/^    private static Callback<@Nullable Bitmap> adaptCallback(/i\
    // Alice patch start 0036\
    @Override\
    public void prefetchTabThumbnail(\
            MultiThumbnailMetadata metadata,\
            Size thumbnailSize,\
            boolean isSelected,\
            Runnable onFinished) {\
        mTabContentManager.prefetchTabThumbnail(metadata.tabId, thumbnailSize, onFinished);\
    }\
\
    // Alice patch end 0036\
' "$path22"

sed -i '/^    private class MultiThumbnailFetcher {$/i\
    // Alice patch start 0036\
    @Override\
    public void prefetchTabThumbnail(\
            MultiThumbnailMetadata metadata,\
            Size thumbnailSize,\
            boolean isSelected,\
            Runnable onFinished) {\
        mTabContentManager.prefetchTabThumbnail(metadata.tabId, thumbnailSize, onFinished);\
    }\
\
    @Override\
    public void refreshTabThumbnail(Tab tab, Runnable onFinished) {\
        if (tab.isDestroyed() || tab.isClosing()) {\
            onFinished.run();\
            return;\
        }\
        mTabContentManager.captureFreshTabThumbnailWithCallback(\
                tab, ignored -> onFinished.run());\
    }\
\
    // Alice patch end 0036\
' "$path24"

sed -i '/^        mObservedTabs.put(tab.getId(), tab);$/i\
        // Alice patch start 0036\
        if (mObservedTabs.get(tab.getId()) == tab) return;\
        // Alice patch end 0036\
' "$path25"

sed -i '/^    \/\*\* Called after native library is loaded\. \*\/$/i\
    // Alice patch start 0036\
    /** 横向卡片只需要可视卡片尺寸，禁止把请求放大成整屏 JPEG。 */\
    private static Size clampAliceThumbnailDecodeSize(Size requested) {\
        int style =\
                ContextUtils.getAppSharedPreferences()\
                        .getInt(\
                                PREF_ALICE_TAB_SWITCHER_STYLE,\
                                ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER);\
        if (style != ALICE_TAB_SWITCHER_STYLE_HORIZONTAL\
                \&\& style != ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER) {\
            return requested;\
        }\
        if (requested.getWidth() <= 0 || requested.getHeight() <= 0) return requested;\
\
        int screenWidth =\
                ContextUtils.getApplicationContext()\
                        .getResources()\
                        .getDisplayMetrics()\
                        .widthPixels;\
        if (requested.getWidth() <= screenWidth * 3 / 4) return requested;\
\
        int width = Math.max(1, requested.getWidth() / 2 - 1);\
        int height =\
                Math.max(\
                        1,\
                        (int)\
                                ((long) requested.getHeight()\
                                        * width\
                                        / requested.getWidth()));\
        return new Size(width, height);\
    }\
\
    /** 仅在后台解码并填充缓存，不经过卡片回调链。 */\
    public void prefetchTabThumbnail(int tabId, Size thumbnailSize, Runnable onFinished) {\
        if (!mSnapshotsEnabled\
                || tabId == Tab.INVALID_TAB_ID\
                || mAliceCompositingTabIds.contains(tabId)) {\
            onFinished.run();\
            return;\
        }\
        @Nullable Bitmap cached = mAliceCompositedThumbnails.get(tabId);\
        if (cached != null \&\& !cached.isRecycled()) {\
            onFinished.run();\
            return;\
        }\
        cached = mAlicePrefetchedThumbnails.get(tabId);\
        if (cached != null \&\& !cached.isRecycled()) {\
            onFinished.run();\
            return;\
        }\
\
        getAliceThumbnailFromDisk(\
                tabId, thumbnailSize, ignored -> onFinished.run(), /* prefetch= */ true);\
    }\
    // Alice patch end 0036\
' "$path5"

# ---------- 10) 固定标签条：横向样式下主标签列表不是 GridLayoutManager ----------
# 原来这里直接强转，横向样式下会 ClassCastException（打开标签管理页时崩在固定标签条构造里）。
# 退化成没挂到 RecyclerView 上的 GridLayoutManager(span=1)，固定标签条查不到可见项会自动隐藏。
sed -i 's|^        GridLayoutManager tabGridListLayoutManager =$|        // Alice patch start 0036\n        RecyclerView.LayoutManager aliceTabGridListLayoutManager =\n                tabGridListRecyclerView.getLayoutManager();\n        GridLayoutManager tabGridListLayoutManager =\n                aliceTabGridListLayoutManager instanceof GridLayoutManager\n                        ? (GridLayoutManager) aliceTabGridListLayoutManager\n                        : new GridLayoutManager(activity, 1);\n        // Alice patch end 0036|' "$path7"

sed -i '/^                (GridLayoutManager) tabGridListRecyclerView.getLayoutManager();$/d' "$path7"

# ---------- 11) TabListMediator：当前标签置后，并跳过横向样式的网格逻辑 ----------
sed -i '/^    interface RecyclerViewItemAnimationToggle {$/,/^    }$/c\
    interface RecyclerViewItemAnimationToggle {\
        void setDisableItemAnimations(boolean state);\
    }\
\
    // Alice patch start 0036\
    /** Receives the restored card index after a swipe-close undo. */\
    interface AliceSwipeUndoHandler {\
        void restoreSwipeUndoPosition(int position);\
    }\
    // Alice patch end 0036\
' "$path8"

sed -i '/^    private @Nullable GridLayoutManager mGridLayoutManager;$/a\
    // Alice patch start 0036\
    /** 横向堆叠样式下没有可用的网格布局，跳过所有网格相关逻辑。 */\
    private boolean mAliceStackStyle;\
\
    /** 每次显示或隐藏都递增，用于终止过期的缩略图预取。 */\
    private int mAlicePrefetchGeneration;\
\
    /** 新建标签页并隐藏 Hub 期间保留观察者，但延后插入新卡片。 */\
    private boolean mAliceDeferNewTabModelUpdate;\
\
    /** 延后插入的标签及其原始启动类型。 */\
    private final SparseIntArray mAliceDeferredNewTabLaunchTypes = new SparseIntArray();\
\
    /** 首次建卡时只装配当前标签附近的缩略图。 */\
    private boolean mAliceDeferInitialThumbnailFetchers;\
\
    /** 横向牌堆隐藏时已解绑标签观察者，重新进入时再恢复。 */\
    private boolean mAliceTabObserversDetached;\
\
    /** 隐藏期间暂时解绑的标签；TabModel 结构观察者继续保留。 */\
    private final List<Tab> mAliceDetachedTabObservers = new ArrayList<>();\
\
    void setAliceStackStyle(boolean enabled) {\
        mAliceStackStyle = enabled;\
        if (!enabled) {\
            mAliceDeferNewTabModelUpdate = false;\
            mAliceDeferredNewTabLaunchTypes.clear();\
            prepareHiding();\
        }\
    }\
\
    /** 把真实 TabModel 中的激活标签移动到末尾。 */\
    private void moveAliceSelectedTabToLast(Tab tab) {\
        if (!mAliceStackStyle\
                || !AliceTabStackHelper.shouldReorderTabs()\
                || tab.getIsPinned()) {\
            return;\
        }\
        TabModel tabModel = getCurrentTabModelChecked();\
        int tabId = tab.getId();\
        int currentIndex = TabModelUtils.getTabIndexById(tabModel, tabId);\
        int lastIndex = tabModel.getCount() - 1;\
        if (currentIndex < 0 || currentIndex == lastIndex) return;\
        org.chromium.chrome.browser.hub.HubAnimationConstants\
                .setAlicePendingTabReorder(\
                        () -> {\
                            int pendingIndex =\
                                    TabModelUtils.getTabIndexById(tabModel, tabId);\
                            int pendingLastIndex = tabModel.getCount() - 1;\
                            if (pendingIndex >= 0\
                                    \&\& pendingIndex != pendingLastIndex) {\
                                tabModel.moveTab(tabId, pendingLastIndex);\
                            }\
                        });\
    }\
\
    /** 横向牌堆把当前标签放到最后一张，旧标签在左侧收拢。 */\
    private @Nullable List<Tab> maybeMoveAliceCurrentTabToLast(@Nullable List<Tab> tabs) {\
        if (!mAliceStackStyle\
                || !AliceTabStackHelper.shouldReorderTabs()\
                || tabs == null\
                || tabs.size() < 2) {\
            return tabs;\
        }\
        @Nullable Tab currentTab = getCurrentTabModelChecked().getCurrentTabSupplier().get();\
        if (currentTab == null) return tabs;\
        int currentIndex = -1;\
        for (int i = 0; i < tabs.size(); i++) {\
            if (tabs.get(i).getId() == currentTab.getId()) {\
                currentIndex = i;\
                break;\
            }\
        }\
        if (currentIndex < 0 || currentIndex == tabs.size() - 1) return tabs;\
        ArrayList<Tab> reordered = new ArrayList<>(tabs);\
        reordered.add(reordered.remove(currentIndex));\
        return reordered;\
    }\
\
    // Alice patch end 0036\
' "$path8"

sed -i '/^    private RecyclerViewItemAnimationToggle mRecyclerViewItemAnimationToggle;$/a\
    // Alice patch start 0036\
    private @Nullable AliceSwipeUndoHandler mAliceSwipeUndoHandler;\
    // Alice patch end 0036\
' "$path8"

sed -i '/^    void setRecyclerViewItemAnimationToggle(/,/^    }$/c\
    void setRecyclerViewItemAnimationToggle(\
            RecyclerViewItemAnimationToggle recyclerViewItemAnimationToggle) {\
        mRecyclerViewItemAnimationToggle = recyclerViewItemAnimationToggle;\
    }\
\
    // Alice patch start 0036\
    @Initializer\
    void setAliceSwipeUndoHandler(AliceSwipeUndoHandler handler) {\
        mAliceSwipeUndoHandler = handler;\
    }\
    // Alice patch end 0036\
' "$path8"

sed -i '/^                        mTabListLayoutDelegate.didSelectTab(tab, type, lastId);$/a\
                        // Alice patch start 0036\
                        moveAliceSelectedTabToLast(tab);\
                        // Alice patch end 0036\
' "$path8"

sed -i '/^                        mTabListLayoutDelegate.tabClosureUndone(tab);$/i\
                        // Alice patch start 0036\
                        final boolean aliceSwipeUndo =\
                                mAliceStackStyle\
                                        \&\& mAliceSwipeUndoHandler != null\
                                        \&\& mTabGridItemTouchHelperCallback\
                                                        .getRecentlySwipedTabIdSupplier()\
                                                        .get()\
                                                == tab.getId();\
                        if (aliceSwipeUndo) {\
                            mRecyclerViewItemAnimationToggle.setDisableItemAnimations(\
                                    true);\
                        }\
                        // Alice patch end 0036\
' "$path8"

sed -i '/^                        mTabListLayoutDelegate.tabClosureUndone(tab);$/a\
                        // Alice patch start 0036\
                        if (aliceSwipeUndo) {\
                            final int restoredPosition =\
                                    getIndexFromTabId(tab.getId());\
                            if (restoredPosition != TabModel.INVALID_TAB_INDEX) {\
                                mAliceSwipeUndoHandler.restoreSwipeUndoPosition(\
                                        restoredPosition);\
                            }\
                            new Handler()\
                                    .post(\
                                            () ->\
                                                    mRecyclerViewItemAnimationToggle\
                                                            .setDisableItemAnimations(\
                                                                    false));\
                        }\
                        // Alice patch end 0036\
' "$path8"

sed -i '/^    public void resetWithListOfTabs($/,/^    }$/ s|^        TabModel tabModel = mCurrentTabModelSupplier.get();$|&\n        // Alice patch start 0036\n        tabs = maybeMoveAliceCurrentTabToLast(tabs);\n        // Alice patch end 0036|' "$path8"

sed -i 's|^                    if (mTabListLayoutDelegate.areTabsInSameGroup(model, tab)) {$|                    // Alice patch start 0036\n                    if (!mAliceStackStyle\n                            \&\& mTabListLayoutDelegate.areTabsInSameGroup(model, tab)) {\n                    // Alice patch end 0036|' "$path8"

sed -i '/^    int getPriceWelcomeMessageInsertionIndex() {$/a\
        // Alice patch start 0036\
        // 横向堆叠样式下没有网格布局，不做消息卡片定位。\
        if (mAliceStackStyle || mGridLayoutManager == null) return TabList.INVALID_TAB_INDEX;\
        // Alice patch end 0036\
' "$path8"

sed -i '/^    void updateLayout() {$/a\
        // Alice patch start 0036\
        // 横向堆叠样式下没有网格布局，跳过网格空位整理。\
        if (mAliceStackStyle || mGridLayoutManager == null) return;\
        // Alice patch end 0036\
' "$path8"

# 横向牌堆在隐藏前主动停止滚动；保留 Hub 容器后不再依赖 detach 中止滚动。
sed -i '/^    void prepareHiding() {$/,/^    }$/ s|^        mMediator\.prepareHiding();$|        // Alice patch start 0036\
        if (AliceTabStackHelper.isStackLayout(mRecyclerView)\
                \&\& mRecyclerView.getScrollState() != RecyclerView.SCROLL_STATE_IDLE) {\
            mRecyclerView.stopScroll();\
        }\
        // Alice patch end 0036\
        mMediator.prepareHiding();|' "$path1"

sed -i '/^    void postHiding() {$/a\
        // Alice patch start 0036\
        AliceTabStackHelper.resetAfterHiding(mRecyclerView);\
        // Alice patch end 0036\
' "$path1"

# ---------- 12) TabListCoordinator：尺寸还没算出来时不要用 null 通知/取缩略图尺寸 ----------
sed -i '/^    public void addTabListItemSizeChangedObserver(TabListItemSizeChangedObserver observer) {$/,/^    }$/ s|^        Size size = mMediator.getDefaultGridCardSize();$|&\n        // Alice patch start 0036\n        // 只有横向样式允许尺寸尚未布局完成。\n        if (AliceTabStackHelper.isStackLayout(mRecyclerView) \&\& size == null) return;\n        // Alice patch end 0036|' "$path1"

sed -i '/^    Size getThumbnailSize() {$/i\
    // Alice patch start 0036\
    java.util.@Nullable List<View> getAliceRightCardViews(int anchorPosition) {\
        return mRecyclerView.getAliceRightCardViews(anchorPosition);\
    }\
    // Alice patch end 0036\
\
' "$path1"

sed -i '/^    Size getThumbnailSize() {$/,/^    }$/ s|^        Size size = mMediator.getDefaultGridCardSize();$|&\n        // Alice patch start 0036\n        if (AliceTabStackHelper.isStackLayout(mRecyclerView) \&\& size == null) {\n            updateAliceStackCardLayout(mRecyclerView.getWidth());\n            size = mMediator.getDefaultGridCardSize();\n            if (size == null) return new Size(1, 1);\n        }\n        // Alice patch end 0036|' "$path1"

# ---------- 13) SingleChildViewManager：布局过程中改子视图一律延后（修 HubContainerView null child 崩溃） ----------
sed -i '/^    private void onViewChanged(@Nullable View view) {$/,/^    }$/{
    s|^    private void onViewChanged(@Nullable View view) {$|&\n        // Alice patch start 0036\n        // 仅横向样式的 Hub 层级需要避开布局过程中增删子视图。\n        if (HubAnimationConstants.isAliceHorizontalStyle() \&\& mContainerView.isInLayout()) {\n            final @Nullable View pendingView = view;\n            mContainerView.post(() -> onViewChanged(pendingView));\n            return;\n        }\n        // Alice patch end 0036|
}' "$path9"

sed -i '/^    private int mAppHeaderHeight;$/a\
    // Alice patch start 0036\
    private boolean mAliceHubBackPressHandlerRegistered;\
    private final Runnable mAliceDelayedHubPrewarm = this::prewarmAliceHubCoordinator;\
    // Alice patch end 0036\
' "$path10"

sed -i '/^    public void setHubLayoutController(HubLayoutController hubLayoutController) {$/,/^    }$/ s|^        mHubLayoutController = hubLayoutController;$|&\
        // Alice patch start 0036\
        if (HubAnimationConstants.isAliceHorizontalStyle()\
                \&\& !org.chromium.base.SysUtils.isLowEndDevice()) {\
            mProfileProviderSupplier.runSyncOrOnAvailable(\
                    ignored ->\
                            mHubContainerView.postDelayed(\
                                    mAliceDelayedHubPrewarm, 1200L));\
        }\
        // Alice patch end 0036|' "$path10"

sed -i '/^        ensureHubCoordinatorIsInitialized();$/a\
        // Alice patch start 0036\
        registerAliceHubBackPressHandler();\
        // Alice patch end 0036\
' "$path10"

sed -i 's|^    public void onHubLayoutDoneHiding() {$|&\n        // Alice patch start 0036\n        // 仅横向样式需要在布局流程中延后删除 HubContainerView 的子视图。\n        if (HubAnimationConstants.isAliceHorizontalStyle()\n                \&\& mHubContainerView.isInLayout()) {\n            mHubContainerView.post(this::onHubLayoutDoneHiding);\n            return;\n        }\n        HubAnimationConstants.runAlicePendingTabReorder();\n        if (HubAnimationConstants.isAliceHorizontalStyle()\n                \&\& !org.chromium.base.SysUtils.isLowEndDevice()) {\n            if (mBottomBarHostManager != null\n                    \&\& BottomBarConfigUtils.shouldShowOnGts()) {\n                mBottomBarHostManager.resetOwnership();\n            }\n            mHubVisibilitySupplier.set(false);\n            unregisterAliceHubBackPressHandler();\n            return;\n        }\n        // Alice patch end 0036|' "$path10"

sed -i '/^    public void destroy() {$/a\
        // Alice patch start 0036\
        mHubContainerView.removeCallbacks(mAliceDelayedHubPrewarm);\
        // Alice patch end 0036\
' "$path10"

sed -i '/^    private void destroyHubCoordinator() {$/i\
    // Alice patch start 0036\
    /** 冷启动后提前 inflate Hub 根层级，避免第一次点击时整棵树同步膨胀。 */\
    private void prewarmAliceHubCoordinator() {\
        if (!HubAnimationConstants.isAliceHorizontalStyle()\
                || org.chromium.base.SysUtils.isLowEndDevice()\
                || mHubLayoutController == null\
                || mHubCoordinator != null) {\
            return;\
        }\
        ensureHubCoordinatorIsInitialized();\
    }\
    // Alice patch end 0036\
\
' "$path10"

sed -i 's|^        mBackPressManager.addHandler(mHubCoordinator, BackPressHandler.Type.HUB);$|        // Alice patch start 0036\
        // Hub 反压处理器只在 Hub 可见后注册，冷启动预热不拦截浏览页返回。\
        // Alice patch end 0036|' "$path10"

sed -i 's|^            mBackPressManager.removeHandler(mHubCoordinator);$|            // Alice patch start 0036\
            unregisterAliceHubBackPressHandler();\
            // Alice patch end 0036|' "$path10"

sed -i '/^    private void onFocusedPaneChanged(Pane newPane, @Nullable Pane oldPane) {$/i\
    // Alice patch start 0036\
    private void registerAliceHubBackPressHandler() {\
        if (mHubCoordinator == null || mAliceHubBackPressHandlerRegistered) return;\
        mBackPressManager.addHandler(mHubCoordinator, BackPressHandler.Type.HUB);\
        mAliceHubBackPressHandlerRegistered = true;\
    }\
\
    private void unregisterAliceHubBackPressHandler() {\
        if (!mAliceHubBackPressHandlerRegistered || mHubCoordinator == null) return;\
        mBackPressManager.removeHandler(mHubCoordinator);\
        mAliceHubBackPressHandlerRegistered = false;\
    }\
    // Alice patch end 0036\
\
' "$path10"

sed -i '/^        mHubSearchBoxBackgroundCoordinator = new HubSearchBoxBackgroundCoordinator(mContainerView);$/a\
        // Alice patch start 0036\
        mAliceDefaultPaneWarmHandler.postDelayed(mAliceDefaultPaneWarmRunnable, 250L);\
        // Alice patch end 0036\
' "$path23"

sed -i '/^    private @Nullable EdgeToEdgePadAdjuster mEdgeToEdgePadAdjuster;$/a\
    // Alice patch start 0036\
    private final Handler mAliceDefaultPaneWarmHandler = new Handler();\
    private final Runnable mAliceDefaultPaneWarmRunnable = this::prewarmAliceDefaultPane;\
    private int mAliceDefaultPaneWarmAttempts;\
    // Alice patch end 0036\
' "$path23"

sed -i '/^    public void destroy() {$/a\
        // Alice patch start 0036\
        mAliceDefaultPaneWarmHandler.removeCallbacks(mAliceDefaultPaneWarmRunnable);\
        // Alice patch end 0036\
' "$path23"

sed -i '/^    @Override$/{
    N
    /^    @Override\n    public @BackPressResult int handleBackPress() {$/i\
    // Alice patch start 0036\
    /** 等当前标签可用后再创建默认 Pane，确保卡片 ViewHolder 池已真正完成预热。 */\
    private void prewarmAliceDefaultPane() {\
        if (!HubAnimationConstants.isAliceHorizontalStyle()\
                || mContainerView.getVisibility() == View.VISIBLE) {\
            return;\
        }\
        if (mCurrentTabSupplier.get() == null \&\& mAliceDefaultPaneWarmAttempts++ < 40) {\
            mAliceDefaultPaneWarmHandler.postDelayed(\
                    mAliceDefaultPaneWarmRunnable, 100L);\
            return;\
        }\
        Pane pane = mPaneManager.getPaneForId(PaneId.TAB_SWITCHER);\
        if (pane != null) {\
            pane.notifyLoadHint(LoadHint.WARM);\
        }\
    }\
    // Alice patch end 0036
}' "$path23"

# ---------- 15) TabSwitcherPaneBase：仅横向样式调整预览图动画时长 ----------
sed -i '/^    public HubLayoutAnimatorProvider createHideHubLayoutAnimatorProvider(/,/^    }$/ s|^        @ColorInt int backgroundColor = getExpandAnimationBackgroundColor(tab);$|        // Alice patch start 0036\n        @Nullable TabSwitcherPaneCoordinator aliceCoordinator =\n                getTabSwitcherPaneCoordinator();\n        if (aliceCoordinator != null) {\n            aliceCoordinator.prepareHiding();\n            aliceCoordinator.triggerAliceNeighborAvoidance(tab);\n        }\n        // Alice patch end 0036\n\n        @ColorInt int backgroundColor = getExpandAnimationBackgroundColor(tab);|' "$path4"

sed -i '/^                                    bottomMargin));$/a\
        // Alice patch start 0036\
        {\
            @Nullable ShrinkExpandAnimationData aliceLayerAnimationData =\
                    animationDataSupplier.get();\
            if (aliceLayerAnimationData != null\
                    \&\& AliceTabStackHelper.getEffectiveStyle()\
                            == AliceTabStackHelper.STYLE_HORIZONTAL) {\
                aliceLayerAnimationData.setAliceRightCardViewsSupplier(\
                        () -> coordinator.getAliceRightCardViews(tabId));\
            }\
        }\
        // Alice patch end 0036\
' "$path4"

sed -i 's|^                HUB_LAYOUT_SHRINK_EXPAND_DURATION_MS,$|                AliceTabStackHelper.getHubAnimationDurationMs(),|' "$path4"

# ---------- 15.0) ShrinkExpandAnimationData：右侧卡片挖空区域 ----------
sed -i '/^    private final int mBottomMargin;$/a\
    // Alice patch start 0036\
    private java.util.function.@Nullable Supplier<\
                    java.util.@Nullable List<android.view.View>>\
            mAliceRightCardViewsSupplier;\
    // Alice patch end 0036\
' "$path15"

sed -i '$i\
    // Alice patch start 0036\
    public void setAliceRightCardViewsSupplier(\
            java.util.function.@Nullable Supplier<\
                            java.util.@Nullable List<android.view.View>>\
                    supplier) {\
        mAliceRightCardViewsSupplier = supplier;\
    }\
\
    public java.util.function.@Nullable Supplier<\
                    java.util.@Nullable List<android.view.View>>\
            getAliceRightCardViewsSupplier() {\
        return mAliceRightCardViewsSupplier;\
    }\
    // Alice patch end 0036\
' "$path15"

# ---------- 15.1) HubAnimationConstants：转发点击动画同步启动信号 ----------
sed -i '/^public class HubAnimationConstants {$/a\
    // Alice patch start 0036\
    public static final android.view.animation.Interpolator ALICE_STACK_INTERPOLATOR =\
            androidx.core.view.animation.PathInterpolatorCompat.create(\
                    0.14f, 0.36f, 0.88f, 1.0f);\
\
    public static final android.view.animation.Interpolator ALICE_HUB_PREVIEW_INTERPOLATOR =\
            androidx.core.view.animation.PathInterpolatorCompat.create(\
                    0.22f, 0.38f, 0.24f, 1.0f);\
\
    public static final android.view.animation.Interpolator ALICE_SCROLL_INTERPOLATOR =\
            androidx.core.view.animation.PathInterpolatorCompat.create(\
                    0.18f, 0.56f, 0.34f, 1.0f);\
\
    public static final android.view.animation.Interpolator ALICE_SWIPE_RETURN_INTERPOLATOR =\
            androidx.core.view.animation.PathInterpolatorCompat.create(\
                    0.30f, 0.10f, 0.24f, 1.0f);\
\
    private static Runnable sAliceHubTapAnimationStarter = () -> {};\
    private static Runnable sAliceHubEnterAnimationStarter = () -> {};\
    private static @Nullable Runnable sAlicePendingTabReorder;\
    private static final String ALICE_TAB_SWITCHER_STYLE_PREF =\
            "alice_tab_switcher_style";\
    private static final int ALICE_TAB_SWITCHER_STYLE_HORIZONTAL = 2;\
    private static final int ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER = 3;\
\
    public static void setAliceHubTapAnimationStarter(Runnable starter) {\
        sAliceHubTapAnimationStarter = starter;\
    }\
\
    public static void setAliceHubEnterAnimationStarter(Runnable starter) {\
        sAliceHubEnterAnimationStarter = starter;\
    }\
\
    public static void clearAliceHubAnimationStarter(Runnable starter) {\
        if (sAliceHubTapAnimationStarter == starter) sAliceHubTapAnimationStarter = () -> {};\
        if (sAliceHubEnterAnimationStarter == starter) sAliceHubEnterAnimationStarter = () -> {};\
    }\
\
    public static void setAlicePendingTabReorder(@Nullable Runnable reorder) {\
        sAlicePendingTabReorder = reorder;\
    }\
\
    public static void runAlicePendingTabReorder() {\
        @Nullable Runnable reorder = sAlicePendingTabReorder;\
        sAlicePendingTabReorder = null;\
        if (reorder != null) reorder.run();\
    }\
\
    public static boolean isAliceHorizontalStyle() {\
        int style =\
                org.chromium.base.ContextUtils.getAppSharedPreferences()\
                        .getInt(\
                                ALICE_TAB_SWITCHER_STYLE_PREF,\
                                ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER);\
        return style == ALICE_TAB_SWITCHER_STYLE_HORIZONTAL\
                || style == ALICE_TAB_SWITCHER_STYLE_HORIZONTAL_NO_REORDER;\
    }\
\
    public static void notifyAliceHubTapAnimationStart() {\
        if (isAliceHorizontalStyle()) sAliceHubTapAnimationStarter.run();\
    }\
\
    public static void notifyAliceHubEnterAnimationStart() {\
        if (isAliceHorizontalStyle()) sAliceHubEnterAnimationStarter.run();\
    }\
    // Alice patch end 0036\
' "$path16"

# ---------- 15.2) ShrinkExpandImageView：右侧卡片区域挖空 ----------
sed -i '/^import android\.graphics\.Matrix;$/a\
// Alice patch start 0036\
import android.graphics.Canvas;\
import android.graphics.RectF;\
import android.view.View;\
import java.util.List;\
import java.util.function.Supplier;\
// Alice patch end 0036\
' "$path17"

sed -i '/^    private final RunOnNextLayoutDelegate mRunOnNextLayoutDelegate;$/a\
    // Alice patch start 0036\
    private @Nullable Supplier<@Nullable List<View>> mAliceRightCardViewsSupplier;\
    // Alice patch end 0036\
' "$path17"

sed -i '/^    public void reset(@Nullable Rect layoutRect) {$/i\
    // Alice patch start 0036\
    public void setAliceRightCardViewsSupplier(\
            @Nullable Supplier<@Nullable List<View>> supplier) {\
        mAliceRightCardViewsSupplier = supplier;\
        invalidate();\
    }\
\
    @Override\
    protected void onDraw(Canvas canvas) {\
        @Nullable Supplier<@Nullable List<View>> supplier = mAliceRightCardViewsSupplier;\
        @Nullable List<View> cards = supplier == null ? null : supplier.get();\
        if (cards == null || cards.isEmpty()) {\
            super.onDraw(canvas);\
            return;\
        }\
\
        Matrix previewToGlobal = new Matrix();\
        transformMatrixToGlobal(previewToGlobal);\
        Matrix globalToPreview = new Matrix();\
        if (!previewToGlobal.invert(globalToPreview)) {\
            super.onDraw(canvas);\
            return;\
        }\
\
        int saveCount = canvas.save();\
        for (View card : cards) {\
            if (card.getWidth() <= 0 || card.getHeight() <= 0) continue;\
            Matrix cardToGlobal = new Matrix();\
            card.transformMatrixToGlobal(cardToGlobal);\
            RectF cardBounds = new RectF(0f, 0f, card.getWidth(), card.getHeight());\
            cardToGlobal.mapRect(cardBounds);\
            globalToPreview.mapRect(cardBounds);\
            canvas.clipOutRect(cardBounds);\
        }\
        super.onDraw(canvas);\
        canvas.restoreToCount(saveCount);\
    }\
    // Alice patch end 0036\
\
' "$path17"

# ---------- 15.3) ShrinkExpandHubLayoutAnimatorProvider：动画清理也延后 ----------
sed -i '/^import android\.view\.View;$/a\
// Alice patch start 0036\
import android.view.ViewGroup;\
// Alice patch end 0036\
' "$path11"

sed -i '/^    private boolean mLayoutSatisfied;$/a\
    // Alice patch start 0036\
    private static final float ALICE_PREVIEW_BRING_TO_FRONT_FRACTION = 0.75f;\
    // Alice patch end 0036\
' "$path11"

sed -i '/^                        mShrinkExpandImageView.setVisibility(View.VISIBLE);$/a\
                        // Alice patch start 0036\
                        if (isShrink) {\
                            org.chromium.chrome.browser.hub.HubAnimationConstants\
                                    .notifyAliceHubEnterAnimationStart();\
                        } else {\
                            org.chromium.chrome.browser.hub.HubAnimationConstants\
                                    .notifyAliceHubTapAnimationStart();\
                        }\
                        // Alice patch end 0036\
' "$path11"

sed -i 's|^        return Interpolators\.EMPHASIZED;$|        // Alice patch start 0036\n        if (HubAnimationConstants.isAliceHorizontalStyle()) {\n            return HubAnimationConstants.ALICE_HUB_PREVIEW_INTERPOLATOR;\n        }\n        return Interpolators.EMPHASIZED;\n        // Alice patch end 0036|' "$path11"

sed -i '/^        shrinkExpandAnimator\.setInterpolator(interpolator);$/a\
        // Alice patch start 0036\
        if (HubAnimationConstants.isAliceHorizontalStyle()) {\
            shrinkExpandAnimator.addUpdateListener(\
                    animation ->\
                            updateAlicePreviewZOrder(animation.getAnimatedFraction()));\
        }\
        // Alice patch end 0036\
' "$path11"

sed -i '/^        ShrinkExpandAnimationData animationData = mAnimationDataSupplier.get();$/a\
        // Alice patch start 0036\
        if (HubAnimationConstants.isAliceHorizontalStyle()) {\
            prepareAlicePreviewLayer(animationData);\
        }\
        // Alice patch end 0036\
' "$path11"

sed -i '/^    private void resetState() {$/i\
    // Alice patch start 0036\
    private void prepareAlicePreviewLayer(ShrinkExpandAnimationData animationData) {\
        if ((mAnimationType != HubLayoutAnimationType.EXPAND_TAB\
                        \&\& mAnimationType != HubLayoutAnimationType.SHRINK_TAB)\
                || !HubAnimationConstants.isAliceHorizontalStyle()\
                || mShrinkExpandImageView == null) {\
            return;\
        }\
        mShrinkExpandImageView.setAliceRightCardViewsSupplier(\
                animationData.getAliceRightCardViewsSupplier());\
    }\
\
    private void updateAlicePreviewZOrder(float fraction) {\
        if (mAnimationType != HubLayoutAnimationType.SHRINK_TAB\
                \&\& fraction >= ALICE_PREVIEW_BRING_TO_FRONT_FRACTION) {\
            clearAliceRightCardClip();\
        }\
    }\
\
    private void clearAliceRightCardClip() {\
        if (mShrinkExpandImageView != null) {\
            mShrinkExpandImageView.setAliceRightCardViewsSupplier(null);\
        }\
    }\
\
    private void restoreAlicePreviewLayer() {\
        clearAliceRightCardClip();\
    }\
\
    private void removeAlicePreviewView(@Nullable View view) {\
        if (view == null) return;\
        if (view.getParent() instanceof ViewGroup parent) {\
            parent.removeView(view);\
        }\
    }\
    // Alice patch end 0036\
\
' "$path11"

sed -i '/^    private void resetState() {$/a\
        // Alice patch start 0036\
        restoreAlicePreviewLayer();\
        // Alice patch end 0036\
' "$path11"

sed -i '/^    private void resetState() {$/,/^    }$/{
    s|^        mHubContainerView.removeView(mShrinkExpandImageView);$|        // Alice patch start 0036\n        // 仅横向样式在布局流程中延后删除预览层。\n        if (HubAnimationConstants.isAliceHorizontalStyle()\n                \&\& mHubContainerView.isInLayout()) {\n            final View aliceShrinkView = assumeNonNull(mShrinkExpandImageView);\n            final @Nullable View aliceFakeView = mFakeBottomControlsView;\n            mHubContainerView.post(\n                    () -> {\n                        removeAlicePreviewView(aliceShrinkView);\n                        removeAlicePreviewView(aliceFakeView);\n                    });\n            mShrinkExpandImageView.setImageBitmap(null);\n            mShrinkExpandImageView = null;\n            mFakeBottomControlsView = null;\n            return;\n        }\n        if (HubAnimationConstants.isAliceHorizontalStyle()) {\n            removeAlicePreviewView(mShrinkExpandImageView);\n        } else {\n            mHubContainerView.removeView(mShrinkExpandImageView);\n        }\n        // Alice patch end 0036|
}' "$path11"

# ---------- 16) HubLayout：返回浏览页时延后恢复真实标签，避免动画期间 WebView 抢帧 ----------
sed -i '/^public class HubLayout extends Layout implements HubLayoutController, AppHeaderObserver {$/a\
    // Alice patch start 0036\
    private final Runnable mAliceDeferredReturnTabShow = this::showAliceDeferredReturnTab;\
    private int mAliceDeferredReturnTabId = Tab.INVALID_TAB_ID;\
    // Alice patch end 0036\
' "$path26"

sed -i '/^            super\.show(time, animate);$/a\
            // Alice patch start 0036\
            mRootView.removeCallbacks(mAliceDeferredReturnTabShow);\
            mAliceDeferredReturnTabId = Tab.INVALID_TAB_ID;\
            // Alice patch end 0036\
' "$path26"

sed -i '/^    public void destroy() {$/a\
        // Alice patch start 0036\
        mRootView.removeCallbacks(mAliceDeferredReturnTabShow);\
        mAliceDeferredReturnTabId = Tab.INVALID_TAB_ID;\
        // Alice patch end 0036\
' "$path26"

sed -i '/^        if (isStartingToHide()) return;$/a\
        // Alice patch start 0036\
        mRootView.removeCallbacks(mAliceDeferredReturnTabShow);\
        mAliceDeferredReturnTabId = Tab.INVALID_TAB_ID;\
        // Alice patch end 0036\
' "$path26"

sed -i 's|^                currentTab\.show(TabSelectionType\.FROM_USER);$|                // Alice patch start 0036\n                final @LayoutType int aliceNextLayoutType =\n                        mLayoutStateProvider.getNextLayoutType();\n                if (HubAnimationConstants.isAliceHorizontalStyle()\n                        \&\& aliceNextLayoutType == LayoutType.BROWSING) {\n                    mAliceDeferredReturnTabId = currentTab.getId();\n                } else {\n                    currentTab.show(TabSelectionType.FROM_USER);\n                }\n                // Alice patch end 0036|' "$path26"

sed -i '/^            \/\/ Do this last so the Hub is ready to show again\.$/i\
            // Alice patch start 0036\
            if (mAliceDeferredReturnTabId != Tab.INVALID_TAB_ID) {\
                mRootView.removeCallbacks(mAliceDeferredReturnTabShow);\
                mRootView.post(mAliceDeferredReturnTabShow);\
            }\
            // Alice patch end 0036\
' "$path26"

sed -i 's#^            mRootView\.addView(containerView, /\* index= \*/ 0, params);$#            // Alice patch start 0036\
            // 横向退出后容器可能仍在根视图中，即使此时已切回默认样式。\
            if (containerView.getParent() != mRootView) {\
                mRootView.addView(containerView, /* index= */ 0, params);\
            } else {\
                containerView.requestLayout();\
            }\
            // Alice patch end 0036#' "$path26"

sed -i 's#^            mRootView\.removeView(containerView);$#            // Alice patch start 0036\
            // 横向样式隐藏时不 detach Hub 容器，避免下次显示重新 attach。\
            if (!HubAnimationConstants.isAliceHorizontalStyle()\
                    || org.chromium.base.SysUtils.isLowEndDevice()) {\
                mRootView.removeView(containerView);\
            }\
            // Alice patch end 0036#' "$path26"

sed -i '/^    private void hideCurrentTab() {$/i\
    // Alice patch start 0036\
    private void showAliceDeferredReturnTab() {\
        final int aliceTabId = mAliceDeferredReturnTabId;\
        mAliceDeferredReturnTabId = Tab.INVALID_TAB_ID;\
        @Nullable TabModelSelector aliceTabModelSelector = mTabModelSelector;\
        if (aliceTabId == Tab.INVALID_TAB_ID\
                || aliceTabModelSelector == null\
                || mLayoutStateProvider.getActiveLayoutType() != LayoutType.BROWSING\
                || mRootView.getVisibility() == View.VISIBLE) {\
            return;\
        }\
        if (aliceTabModelSelector.getCurrentTabId() != aliceTabId) return;\
        @Nullable Tab aliceTab = aliceTabModelSelector.getCurrentTab();\
        if (aliceTab != null \&\& aliceTab.isHidden()) {\
            aliceTab.show(TabSelectionType.FROM_USER);\
        }\
    }\
    // Alice patch end 0036\
\
' "$path26"

# ---------- 17) TabThumbnailView：横向网页主题色覆盖缩略图占位背景 ----------
sed -i '/^    private final Paint mPaint;$/a\
    // Alice patch start 0036\
    private @Nullable Integer mAliceThemePlaceholderBackgroundColor;\
    private @Nullable Integer mAliceThemePlaceholderForegroundColor;\
    // Alice patch end 0036\
' "$path29"

sed -i '/^    public void updateThumbnailPlaceholder($/i\
    // Alice patch start 0036\
    public void setAliceThemePlaceholderColors(\
            @Nullable Integer backgroundColor, @Nullable Integer foregroundColor) {\
        mAliceThemePlaceholderBackgroundColor = backgroundColor;\
        mAliceThemePlaceholderForegroundColor = foregroundColor;\
    }\
    // Alice patch end 0036\
\
' "$path29"

sed -i '/^        mBackgroundDrawable\.setColor($/,/^                        getContext(), isIncognito, isSelected \&\& !isThumbnailLoading(), colorId));$/c\
        // Alice patch start 0036\
        int placeholderColor =\
                TabCardThemeUtil.getMiniThumbnailPlaceholderColor(\
                        getContext(), isIncognito, isSelected \&\& !isThumbnailLoading(), colorId);\
        mBackgroundDrawable.setColor(\
                mAliceThemePlaceholderBackgroundColor != null\
                        ? mAliceThemePlaceholderBackgroundColor\
                        : placeholderColor);\
        // Alice patch end 0036
' "$path29"

sed -i 's|^        mIconColor = newColor;$|        // Alice patch start 0036\n        mIconColor =\n                mAliceThemePlaceholderForegroundColor != null\n                        ? mAliceThemePlaceholderForegroundColor\n                        : newColor;\n        // Alice patch end 0036|' "$path29"

# ---------- 18) 横向卡片：保存并实时更新网页主题色 ----------
sed -i '/^    public static final WritableObjectPropertyKey<String> TITLE = new WritableObjectPropertyKey<>();$/a\
    // Alice patch start 0036\
    /** Web page theme color; transparent when the page has no theme color. */\
    public static final WritableIntPropertyKey THEME_COLOR = new WritableIntPropertyKey();\
    // Alice patch end 0036\
' "$path27"

sed -i '/^    private static final PropertyKey\[\] COMMON_KEYS_TAB_AND_GROUP_GRID =$/,/^            };$/ s#^                TITLE,$#                TITLE,\
                // Alice patch start 0036\
                THEME_COLOR,\
                // Alice patch end 0036#' "$path27"

sed -i '/^        mObserverManager\.addTabObserver(tab);$/a\
        // Alice patch start 0036\
        if (!mInBatchReset) {\
            @Nullable PropertyModel model = getModelFromTabId(tab.getId());\
            if (model != null) {\
                model.set(\
                        TabProperties.THEME_COLOR,\
                        AliceTabStackHelper.getTabThemeColor(tab));\
            }\
        }\
        // Alice patch end 0036\
' "$path8"

sed -i '/^                        \.with(TabProperties\.IS_INCOGNITO, tab\.isIncognito())$/a\
                        // Alice patch start 0036\
                        .with(\
                                TabProperties.THEME_COLOR,\
                                AliceTabStackHelper.getTabThemeColor(tab))\
                        // Alice patch end 0036\
' "$path8"

sed -i '/^        model\.set(TabProperties\.IS_PINNED, tab\.getIsPinned());$/a\
        // Alice patch start 0036\
        model.set(\
                TabProperties.THEME_COLOR,\
                AliceTabStackHelper.getTabThemeColor(tab));\
        // Alice patch end 0036\
' "$path8"

sed -i '/^    public void onDidStartNavigationInPrimaryMainFrame(/,/^    }$/ s|^    }$|    }\
\
    // Alice patch start 0036\
    @Override\
    public void onDidChangeThemeColor(Tab tab, int color) {\
        if (!mMediator.isTrackingTabs()) return;\
        @Nullable PropertyModel model = getModelFromTabId(tab.getId());\
        if (model == null) return;\
        model.set(\
                TabProperties.THEME_COLOR,\
                AliceTabStackHelper.getTabThemeColor(tab));\
    }\
    // Alice patch end 0036|' "$path28"
