#!/bin/bash
# 横向样式让工具栏横滑目标页使用全彩缩略图，并在切页空闲时预热左右邻页，
# 避免起手才读盘、解码或重复抓取整页快照。
# 依赖 0036-tab-switcher-horizontal.sh。

set -e

path1="chrome/android/java/src/org/chromium/chrome/browser/compositor/layouts/ToolbarSwipeLayout.java"
path2="chrome/browser/tab_ui/android/java/src/org/chromium/chrome/browser/tab_ui/TabContentManager.java"
path3="chrome/browser/android/compositor/tab_content_manager.h"
path4="chrome/browser/android/compositor/tab_content_manager.cc"
path5="chrome/browser/thumbnail/cc/thumbnail.h"
path6="chrome/browser/thumbnail/cc/thumbnail.cc"
path7="chrome/browser/thumbnail/cc/thumbnail_cache.h"
path8="chrome/browser/thumbnail/cc/thumbnail_cache.cc"

# 检测是否已应用
if grep -q 'Alice patch start 0067' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 仅横向样式横滑时切换为全彩 JPEG 缩略图读取，避免目标页静态层使用 ETC1 造成偏色。
sed -i '/^        updateCacheVisibleIds(visibleTabs);$/c\
        // Alice patch start 0067\
        if (org.chromium.chrome.browser.hub.HubAnimationConstants.isAliceHorizontalStyle()\
                \&\& mTabContentManager != null) {\
            mTabContentManager.updateVisibleIdsForToolbarSwipe(\
                    visibleTabs, fromTabId);\
        } else {\
            updateCacheVisibleIds(visibleTabs);\
        }\
        // Alice patch end 0067' "$path1"

# 切页后延迟预热左右邻页；用户真正开始横滑时先取消待执行预热，避免抢首帧。
sed -i '/^    private int mNextTabId;$/a\
    // Alice patch start 0067\
    private static final long ALICE_TOOLBAR_SWIPE_PREFETCH_DELAY_MS = 32L;\
    private @Nullable Runnable mAliceToolbarSwipePrefetchRunnable;\
    // Alice patch end 0067\
' "$path1"

sed -i '/^    private void prepareLayoutTabForSwipe(LayoutTab layoutTab, boolean anonymizeToolbar) {$/i\
    // Alice patch start 0067\
    /** 当前标签稳定后，在后台预热左右邻页，并刷新当前页的完整预览图。 */\
    public void prefetchAliceToolbarSwipeThumbnails(Tab tab) {\
        cancelAliceToolbarSwipePrefetch();\
        if (!org.chromium.chrome.browser.hub.HubAnimationConstants.isAliceHorizontalStyle()) return;\
        final int tabId = tab.getId();\
        Runnable prefetch = () -> {\
            mAliceToolbarSwipePrefetchRunnable = null;\
            if (mTabModelSelector == null || mTabContentManager == null) return;\
            assumeNonNull(mTabModelSelector);\
            @Nullable Tab currentTab = mTabModelSelector.getCurrentTab();\
            if (currentTab == null || currentTab.getId() != tabId || currentTab.isHidden()) {\
                return;\
            }\
            @Nullable TabModel model = mTabModelSelector.getCurrentModel();\
            if (model == null) return;\
            int index = model.index();\
            if (index == TabModel.INVALID_TAB_INDEX) return;\
            List<Integer> priority = new ArrayList<>();\
            if (index + 1 < model.getCount()) {\
                priority.add(model.getTabAtChecked(index + 1).getId());\
            }\
            if (index - 1 >= 0) {\
                priority.add(model.getTabAtChecked(index - 1).getId());\
            }\
            if (!priority.isEmpty()) {\
                priority.add(tabId);\
                assumeNonNull(mTabContentManager)\
                        .updateVisibleIdsForToolbarSwipe(priority, tabId);\
            }\
            assumeNonNull(mTabContentManager)\
                    .captureFreshTabThumbnailWithCallback(currentTab, ignored -> {});\
        };\
        mAliceToolbarSwipePrefetchRunnable = prefetch;\
        mContentContainer.postOnAnimationDelayed(\
                prefetch, ALICE_TOOLBAR_SWIPE_PREFETCH_DELAY_MS);\
    }\
\
    private void cancelAliceToolbarSwipePrefetch() {\
        @Nullable Runnable prefetch = mAliceToolbarSwipePrefetchRunnable;\
        if (prefetch == null) return;\
        mAliceToolbarSwipePrefetchRunnable = null;\
        mContentContainer.removeCallbacks(prefetch);\
    }\
    // Alice patch end 0067\
\
' "$path1"

sed -i '/^        prepareSwipeTabAnimation(direction, fromIndex, toIndex);$/i\
        // Alice patch start 0067\
        if (org.chromium.chrome.browser.hub.HubAnimationConstants.isAliceHorizontalStyle()\
                \&\& mTabContentManager != null\
                \&\& currentTab != null\
                \&\& !currentTab.isHidden()) {\
            assumeNonNull(mTabContentManager)\
                    .captureFreshTabThumbnailWithCallback(currentTab, ignored -> {});\
        }\
        // Alice patch end 0067
' "$path1"

sed -i '/^        TabModelUtils\.selectTabById(mTabModelSelector, mNextTabId, TabSelectionType\.FROM_USER);$/a\
        // Alice patch start 0067\
        if (org.chromium.chrome.browser.hub.HubAnimationConstants.isAliceHorizontalStyle()) {\
            @Nullable Tab aliceSelectedTab = mTabModelSelector.getCurrentTab();\
            if (aliceSelectedTab != null) {\
                prefetchAliceToolbarSwipeThumbnails(aliceSelectedTab);\
            }\
        }\
        // Alice patch end 0067
' "$path1"

sed -i '/^        boolean dragFromLeftEdge = direction == ScrollDirection.RIGHT;$/a\
        // Alice patch start 0067\
        cancelAliceToolbarSwipePrefetch();\
        // Alice patch end 0067
' "$path1"

sed -i '/^    public void destroy() {$/a\
        // Alice patch start 0067\
        cancelAliceToolbarSwipePrefetch();\
        // Alice patch end 0067
' "$path1"

# 把横向样式的右邻标签页优先读取设置为全彩模式。
sed -i '/^    @NativeMethods$/i\
    // Alice patch start 0067\
    public void updateVisibleIdsForToolbarSwipe(List<Integer> priority, int primaryTabId) {\
        JniUniquePtr<NativeTabContentManager> nativePtr = mNativeTabContentManager;\
        if (nativePtr == null) return;\
\
        int idsSize = min(mFullResThumbnailsMaxSize, priority.size());\
        int[] priorityIds = new int[idsSize];\
        for (int i = 0; i < idsSize; i++) {\
            priorityIds[i] = priority.get(i);\
        }\
\
        TabContentManagerJni.get()\
                .updateVisibleIdsForToolbarSwipe(\
                        nativePtr, priorityIds, primaryTabId, getThumbnailScale());\
    }\
    // Alice patch end 0067\
' "$path2"

sed -i '/^        void removeTabThumbnail(JniPtr<NativeTabContentManager> self, int tabId);$/i\
        // Alice patch start 0067\
        void updateVisibleIdsForToolbarSwipe(\
                JniPtr<NativeTabContentManager> self,\
                @JniType("std::vector<int32_t>") int[] priority,\
                int primaryTabId,\
                float thumbnailScale);\
        // Alice patch end 0067\
' "$path2"

# 新增只用于横向工具栏横滑的全彩静态缩略图入口。
sed -i '/^  void UpdateVisibleIds(const std::vector<int>& priority_ids,$/,/^                        int primary_tab_id);$/ {
    /^                        int primary_tab_id);$/a\
\
  // Alice patch start 0067\
  void UpdateVisibleIdsForToolbarSwipe(const std::vector<int>& priority_ids,\
                                       int primary_tab_id,\
                                       float thumbnail_scale);\
  // Alice patch end 0067
}' "$path3"

sed -i '/^void TabContentManager::UpdateVisibleIds(const std::vector<int>& priority_ids,$/,/^}$/ {
    /^}$/a\
\
// Alice patch start 0067\
void TabContentManager::UpdateVisibleIdsForToolbarSwipe(\
    const std::vector<int>& priority_ids,\
    int primary_tab_id,\
    float thumbnail_scale) {\
  thumbnail_cache_.UpdateVisibleIdsForToolbarSwipe(\
      priority_ids, primary_tab_id, thumbnail_scale);\
  base::EraseIf(static_layer_cache_, [\&priority_ids](const auto\& pair) {\
    bool not_priority = !std::ranges::contains(priority_ids, pair.first);\
    if (not_priority \&\& pair.second) {\
      pair.second->layer()->RemoveFromParent();\
    }\
    return not_priority;\
  });\
  for (int tab_id : priority_ids) {\
    scoped_refptr<ThumbnailLayer>\& static_layer = static_layer_cache_[tab_id];\
    if (!static_layer) {\
      static_layer = ThumbnailLayer::Create();\
    }\
    thumbnail::Thumbnail* thumbnail = thumbnail_cache_.Get(tab_id, false);\
    if (thumbnail) {\
      static_layer->SetThumbnail(thumbnail);\
    }\
  }\
}\
// Alice patch end 0067
}' "$path4"

# 记录缩略图是否仍为 ETC1 压缩纹理，供横向横滑判断是否需要替换为全彩读取。
sed -i '/^  size_t size_in_bytes() const { return size_in_bytes_; }$/a\
  // Alice patch start 0067\
  bool is_compressed() const { return is_compressed_; }\
  // Alice patch end 0067
' "$path5"

sed -i '/^  bool retrieved_ = false;$/i\
  // Alice patch start 0067\
  bool is_compressed_ = false;\
  // Alice patch end 0067
' "$path5"

sed -i '/^void Thumbnail::SetBitmap(const SkBitmap& bitmap) {$/,/^}$/ {
    /^  retrieved_ = false;$/i\
  // Alice patch start 0067\
  is_compressed_ = false;\
  // Alice patch end 0067
}' "$path6"

sed -i '/^void Thumbnail::SetCompressedBitmap(sk_sp<SkPixelRef> compressed_bitmap,$/,/^}$/ {
    /^  retrieved_ = false;$/i\
  // Alice patch start 0067\
  is_compressed_ = true;\
  // Alice patch end 0067
}' "$path6"

# 缩略图缓存增加全彩读取模式，只由横向工具栏横滑触发。
sed -i '/^#include <map>$/a\
// Alice patch start 0067\
#include <optional>\
// Alice patch end 0067
' "$path7"

sed -i '/^#include "base\/containers\/flat_set.h"$/a\
// Alice patch start 0067\
#include "base\/containers\/span.h"\
// Alice patch end 0067
' "$path8"

sed -i '/^  void DecompressEtc1ThumbnailFromFile($/i\
  // Alice patch start 0067\
  void UpdateVisibleIdsForToolbarSwipe(const std::vector<TabId>\& priority,\
                                       TabId primary_tab_id,\
                                       float thumbnail_scale);\
  // Alice patch end 0067\
' "$path7"

sed -i '/^  void ReadNextThumbnail();$/i\
  // Alice patch start 0067\
  void UpdateVisibleIdsInternal(const std::vector<TabId>\& priority,\
                                TabId primary_tab_id,\
                                bool prefer_uncompressed_reads,\
                                float thumbnail_scale);\
  void OnToolbarSwipeJpegData(\
      TabId tab_id,\
      float scale,\
      std::optional<std::vector<uint8_t>> jpeg_data);\
  void FallbackToEtc1Read(TabId tab_id);\
  void PostJpegReadTask(TabId tab_id, float scale, SkBitmap bitmap);\
  // Alice patch end 0067
' "$path7"

sed -i '/^  bool read_in_progress_;$/i\
  // Alice patch start 0067\
  bool prefer_uncompressed_reads_ = false;\
  float toolbar_swipe_read_scale_ = 0.f;\
  TabId in_flight_toolbar_read_tab_id_ = -1;\
  // Alice patch end 0067
' "$path7"

sed -i '/^base::TimeDelta ComputeDelay(base::TimeDelta mean_time) {$/i\
// Alice patch start 0067\
void DecodeJpegReadTask(std::vector<uint8_t> jpeg_data,\
                        base::OnceCallback<void(SkBitmap)> post_task) {\
  std::move(post_task).Run(\
      gfx::JPEGCodec::Decode(base::span<const uint8_t>(jpeg_data)));\
}\
// Alice patch end 0067\
' "$path8"

sed -i '/^void ThumbnailCache::UpdateVisibleIds(const std::vector<TabId>& priority,$/,/^}$/c\
// Alice patch start 0067\
void ThumbnailCache::UpdateVisibleIds(const std::vector<TabId>\& priority,\
                                      TabId primary_tab_id) {\
  UpdateVisibleIdsInternal(priority, primary_tab_id,\
                           /*prefer_uncompressed_reads=*/false, 0.f);\
}\
\
void ThumbnailCache::UpdateVisibleIdsForToolbarSwipe(\
    const std::vector<TabId>\& priority,\
    TabId primary_tab_id,\
    float thumbnail_scale) {\
  UpdateVisibleIdsInternal(priority, primary_tab_id,\
                           /*prefer_uncompressed_reads=*/true,\
                           thumbnail_scale);\
}\
\
void ThumbnailCache::UpdateVisibleIdsInternal(\
    const std::vector<TabId>\& priority,\
    TabId primary_tab_id,\
    bool prefer_uncompressed_reads,\
    float thumbnail_scale) {\
  prefer_uncompressed_reads_ = prefer_uncompressed_reads;\
  toolbar_swipe_read_scale_ = thumbnail_scale;\
  bool needs_update = false;\
  if (primary_tab_id_ != primary_tab_id) {\
    // The primary screen-filling tab (if any) is not pushed onto the read\
    // queue, under the assumption that it either has a live layer or will have\
    // one very soon.\
    primary_tab_id_ = primary_tab_id;\
    needs_update = true;\
  }\
\
  size_t ids_size = std::min(priority.size(), cache_.MaximumCacheSize());\
  if (visible_ids_.size() != ids_size) {\
    needs_update = true;\
  } else {\
    // Early out if called with the same input as last time (We only care\
    // about the first mCache.MaximumCacheSize() entries).\
    auto visible_iter = visible_ids_.begin();\
    auto priority_iter = priority.begin();\
    while (visible_iter != visible_ids_.end() \&\&\
           priority_iter != priority.end()) {\
      Thumbnail* thumbnail = cache_.Get(*priority_iter);\
      if (*priority_iter != *visible_iter || !thumbnail ||\
          (prefer_uncompressed_reads \&\& thumbnail->is_compressed())) {\
        needs_update = true;\
        break;\
      }\
      visible_iter++;\
      priority_iter++;\
    }\
  }\
\
  if (!needs_update) {\
    PruneCache();\
    return;\
  }\
\
  read_queue_.clear();\
  visible_ids_.clear();\
  size_t count = 0;\
  auto iter = priority.begin();\
  while (iter != priority.end() \&\& count < ids_size) {\
    TabId tab_id = *iter;\
    visible_ids_.push_back(tab_id);\
    Thumbnail* thumbnail = cache_.Get(tab_id);\
    bool needs_uncompressed_read = prefer_uncompressed_reads \&\& thumbnail \&\&\
                                   thumbnail->is_compressed();\
    if ((!thumbnail || needs_uncompressed_read) \&\& primary_tab_id_ != tab_id \&\&\
        !std::ranges::contains(read_queue_, tab_id)) {\
      read_queue_.push_back(tab_id);\
    }\
    iter++;\
    count++;\
  }\
\
  // 目标快速切换时保留仍在解码的标签，完成后直接复用，不重复读盘。\
  if (prefer_uncompressed_reads_ \&\& read_in_progress_ \&\&\
      in_flight_toolbar_read_tab_id_ != -1 \&\&\
      std::ranges::contains(visible_ids_, in_flight_toolbar_read_tab_id_) \&\&\
      primary_tab_id_ != in_flight_toolbar_read_tab_id_ \&\&\
      !std::ranges::contains(read_queue_, in_flight_toolbar_read_tab_id_)) {\
    read_queue_.insert(read_queue_.begin(), in_flight_toolbar_read_tab_id_);\
  }\
\
  ReadNextThumbnail();\
\
  PruneCache();\
}\
// Alice patch end 0067' "$path8"

sed -i '/^void ThumbnailCache::ReadNextThumbnail() {$/,/^}$/c\
// Alice patch start 0067\
void ThumbnailCache::ReadNextThumbnail() {\
  if (read_queue_.empty() || read_in_progress_) {\
    return;\
  }\
\
  TabId tab_id = read_queue_.front();\
  read_in_progress_ = true;\
  in_flight_toolbar_read_tab_id_ =\
      prefer_uncompressed_reads_ ? tab_id : -1;\
\
  if (prefer_uncompressed_reads_) {\
    jpeg_helper_.Read(\
        tab_id,\
        base::BindOnce(\&ThumbnailCache::OnToolbarSwipeJpegData,\
                       weak_factory_.GetWeakPtr(), tab_id,\
                       toolbar_swipe_read_scale_));\
    return;\
  }\
\
  base::OnceCallback<void(sk_sp<SkPixelRef>, float, const gfx::Size\&)>\
      post_read_task = base::BindOnce(\&ThumbnailCache::PostEtc1ReadTask,\
                                      weak_factory_.GetWeakPtr(), tab_id);\
\
  etc1_helper_.Read(\
      tab_id, base::BindPostTaskToCurrentDefault(std::move(post_read_task)));\
}\
// Alice patch end 0067' "$path8"

sed -i '/^void ThumbnailCache::NotifyObserversOfThumbnailAddedToCache(TabId tab_id) {$/i\
// Alice patch start 0067\
void ThumbnailCache::OnToolbarSwipeJpegData(\
    TabId tab_id,\
    float scale,\
    std::optional<std::vector<uint8_t>> jpeg_data) {\
  if (!jpeg_data || jpeg_data->empty()) {\
    FallbackToEtc1Read(tab_id);\
    return;\
  }\
\
  base::ThreadPool::PostTask(\
      FROM_HERE,\
      {base::TaskPriority::USER_VISIBLE,\
       base::TaskShutdownBehavior::CONTINUE_ON_SHUTDOWN},\
      base::BindOnce(\
          \&DecodeJpegReadTask, std::move(*jpeg_data),\
          base::BindPostTaskToCurrentDefault(base::BindOnce(\
              \&ThumbnailCache::PostJpegReadTask,\
              weak_factory_.GetWeakPtr(), tab_id,\
              scale))));\
}\
\
void ThumbnailCache::FallbackToEtc1Read(TabId tab_id) {\
  in_flight_toolbar_read_tab_id_ = -1;\
  base::OnceCallback<void(sk_sp<SkPixelRef>, float, const gfx::Size\&)>\
      post_read_task = base::BindOnce(\&ThumbnailCache::PostEtc1ReadTask,\
                                      weak_factory_.GetWeakPtr(), tab_id);\
  etc1_helper_.Read(\
      tab_id, base::BindPostTaskToCurrentDefault(std::move(post_read_task)));\
}\
\
void ThumbnailCache::PostJpegReadTask(\
    TabId tab_id,\
    float scale,\
    SkBitmap bitmap) {\
  read_in_progress_ = false;\
  in_flight_toolbar_read_tab_id_ = -1;\
\
  auto iter = std::ranges::find(read_queue_, tab_id);\
  if (iter == read_queue_.end()) {\
    // 目标已经切走时，只要原生缓存还有空间就保留这次解码结果。\
    Thumbnail* existing = cache_.Get(tab_id);\
    bool tab_known =\
        thumbnail_meta_data_.find(tab_id) != thumbnail_meta_data_.end();\
    if ((!existing || existing->is_compressed()) \&\& !bitmap.empty() \&\&\
        tab_known \&\& (existing || cache_.size() < cache_.MaximumCacheSize())) {\
      float thumbnail_scale = scale > 0.f ? scale : 1.f;\
      if (existing \&\& existing->scale() > 0.f) {\
        thumbnail_scale = existing->scale();\
      }\
      std::unique_ptr<Thumbnail> thumbnail = Thumbnail::Create(\
          tab_id, base::Time::Now(), thumbnail_scale,\
          ui_resource_provider_, this);\
      thumbnail->SetBitmap(bitmap);\
      cache_.Put(tab_id, std::move(thumbnail));\
    }\
    ReadNextThumbnail();\
    return;\
  }\
  read_queue_.erase(iter);\
\
  Thumbnail* existing = cache_.Get(tab_id);\
  if ((!existing || existing->is_compressed()) \&\& !bitmap.empty() \&\&\
      std::ranges::contains(visible_ids_, tab_id)) {\
    if (!existing) {\
      MakeSpaceForNewItemIfNecessary(tab_id);\
    }\
    float thumbnail_scale = scale > 0.f ? scale : 1.f;\
    if (existing \&\& existing->scale() > 0.f) {\
      thumbnail_scale = existing->scale();\
    }\
    // 使用当前时间戳，避免此前排队的 ETC1 压缩任务用旧时间戳覆盖全彩位图。\
    std::unique_ptr<Thumbnail> thumbnail = Thumbnail::Create(\
        tab_id, base::Time::Now(), thumbnail_scale,\
        ui_resource_provider_, this);\
    thumbnail->SetBitmap(bitmap);\
    if (kPreferCPUMemory) {\
      thumbnail->CreateUIResource();\
    }\
\
    cache_.Put(tab_id, std::move(thumbnail));\
    NotifyObserversOfThumbnailAddedToCache(tab_id);\
    NotifyObserversOfThumbnailRead(tab_id);\
  }\
\
  ReadNextThumbnail();\
}\
// Alice patch end 0067\
' "$path8"
