#!/bin/bash
# 外观设置中启用悬浮窗时，前台网页视频直接缩放 0113 的实时 TextureView。
# 后台自动画中画保留原生路径；前台缺少悬浮窗权限时提供系统设置入口。

set -e

# 目标文件路径
path1="chrome/android/java/src/org/chromium/chrome/browser/media/PictureInPictureActivity.java"
path2="chrome/android/java/src/org/chromium/chrome/browser/media/VideoOverlayActivity.java"
path3="chrome/android/java/AndroidManifest.xml"
path4="content/public/browser/overlay_window.h"
path5="content/browser/picture_in_picture/video_picture_in_picture_window_controller_impl.h"
path6="content/browser/picture_in_picture/picture_in_picture_service_impl.cc"
path7="chrome/browser/ui/android/overlay/overlay_window_android.h"
path8="chrome/browser/ui/android/overlay/picture_in_picture_overlay_window_android.cc"
path9="chrome/browser/ui/android/overlay/overlay_window_android.cc"
path10="chrome/android/java/res/xml/appearance_preferences.xml"
path11="chrome/android/java/src/org/chromium/chrome/browser/appearance/settings/AppearanceSettingsFragment.java"
path12="third_party/blink/renderer/core/html/media/picture_in_picture_interstitial.cc"
path13="content/browser/picture_in_picture/picture_in_picture_session.h"
path14="content/browser/picture_in_picture/picture_in_picture_session.cc"
path15="content/public/browser/video_picture_in_picture_window_controller.h"
path16="content/browser/picture_in_picture/video_picture_in_picture_window_controller_impl.cc"
path17="chrome/android/java/src/org/chromium/chrome/browser/app/ChromeActivity.java"

# 检测是否已应用
if grep -q 'Alice patch start 0114' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 接在 0082 后面，主页和标签页位置顺延，保留其余条目的相对顺序。
sed -i '/^    <!-- Alice patch end 0039 -->$/,/^<\/PreferenceScreen>$/ {
/^    <!-- Alice patch end 0039 -->$/a\
\
    <!-- Alice patch start 0114 -->\
    <org.chromium.components.browser_ui.settings.ChromeSwitchPreference\
        android:key="alice_floating_pip_switch"\
        android:order="6"\
        android:persistent="false"\
        android:title="Floating picture-in-picture" />
s|^        android:order="7"$|        android:order="8"|
s|^        android:order="6"$|        android:order="7"|
/^<\/PreferenceScreen>$/i\
    <!-- Alice patch end 0114 -->
}' "$path10"

sed -i '/^        initTabPositionPref();$/a\
        // Alice patch start 0114\
        ChromeSwitchPreference pip = findPreference("alice_floating_pip_switch");\
        if ("zh".equals(getResources().getConfiguration().getLocales().get(0).getLanguage())) {\
            pip.setTitle("悬浮窗画中画");\
        }\
        pip.setChecked(ChromeSharedPreferences.getInstance().readBoolean("alice_floating_pip", true));\
        pip.setOnPreferenceChangeListener((preference, value) -> {\
            ChromeSharedPreferences.getInstance().writeBoolean("alice_floating_pip", (boolean) value);\
            return true;\
        });\
        // Alice patch end 0114
' "$path11"

# 返回时由 Blink 原有的 OnStopped 恢复播放器和 FrameSink，首帧无需等遮罩淡出。
sed -i '/^#include "cc\/layers\/layer\.h"$/i\
// Alice patch start 0114\
#include "build/build_config.h"\
// Alice patch end 0114
' "$path12"

sed -i '/^  SetInlineStyleProperty(CSSPropertyID::kOpacity, 0,$/,/^                                   FROM_HERE);$/c\
  // Alice patch start 0114\
  if constexpr (BUILDFLAG(IS_ANDROID)) {\
    SetInlineStyleProperty(CSSPropertyID::kDisplay, CSSValueID::kNone);\
    RemoveInlineStyleProperty(CSSPropertyID::kOpacity);\
  } else {\
    SetInlineStyleProperty(CSSPropertyID::kOpacity, 0,\
                           CSSPrimitiveValue::UnitType::kNumber);\
    interstitial_timer_.StartOneShot(kPictureInPictureHiddenAnimationSeconds,\
                                     FROM_HERE);\
  }\
  // Alice patch end 0114
' "$path12"

sed -i '/^#include "base\/memory\/raw_ptr\.h"$/i\
// Alice patch start 0114\
#include <cstdint>\
#include "base/functional/callback_forward.h"\
#include "build/build_config.h"\
// Alice patch end 0114
' "$path13"

sed -i '/^  void NotifyWindowResized(const gfx::Size& size);$/a\
  // Alice patch start 0114\
#if BUILDFLAG(IS_ANDROID)\
  void BeginAliceReturn(base::OnceCallback<void(uint32_t)> acknowledged);\
#endif\
  // Alice patch end 0114
' "$path13"

sed -i '/^  bool is_stopping_ = false;$/a\
  // Alice patch start 0114\
  bool observer_stopped_ = false;\
  // Alice patch end 0114
' "$path13"

# 先通知网页退出，保留浏览器侧会话直到浮窗交接完成。关闭或换会话时不重复通知。
sed -i '/^  observer_->OnStopped();$/c\
  // Alice patch start 0114\
  if (!observer_stopped_) {\
    observer_->OnStopped();\
  }\
  // Alice patch end 0114
' "$path14"

sed -i '/^  if (callback)$/,/^    observer_->OnStopped();$/c\
  // Alice patch start 0114\
  if (callback) {\
    std::move(callback).Run();\
  } else if (!observer_stopped_) {\
    observer_->OnStopped();\
  }\
  // Alice patch end 0114
' "$path14"

sed -i '/^void PictureInPictureSession::NotifyWindowResized(const gfx::Size& size) {$/i\
// Alice patch start 0114\
#if BUILDFLAG(IS_ANDROID)\
void PictureInPictureSession::BeginAliceReturn(\
    base::OnceCallback<void(uint32_t)> acknowledged) {\
  if (is_stopping_ || !observer_.is_bound()) {\
    return;\
  }\
  if (!observer_stopped_) {\
    observer_stopped_ = true;\
    observer_->OnStopped();\
  }\
  // A round trip on the same pipe orders the visual state request after OnStopped.\
  observer_.QueryVersion(std::move(acknowledged));\
}\
#endif\
// Alice patch end 0114
' "$path14"

sed -i '/^#include "base\/functional\/callback_forward\.h"$/a\
// Alice patch start 0114\
#include "base/functional/callback.h"\
// Alice patch end 0114
' "$path15"

sed -i '/^  virtual void UpdateLayerBounds() = 0;$/a\
  // Alice patch start 0114\
#if BUILDFLAG(IS_ANDROID)\
  using AlicePlayerCallback = base::OnceCallback<void(float, float, float, float)>;\
  virtual void PrepareAlicePlayer(bool reveal, int world_id, AlicePlayerCallback callback) {}\
#endif\
  // Alice patch end 0114
' "$path15"

sed -i '/^#include <set>$/a\
// Alice patch start 0114\
#include "base/functional/bind.h"\
#include "base/values.h"\
// Alice patch end 0114
' "$path16"

# 在发起 PiP 的框架内读取四角；仅返回四个比例，不改动网页。
sed -i '/^void VideoPictureInPictureWindowControllerImpl::Show() {$/i\
// Alice patch start 0114\
#if BUILDFLAG(IS_ANDROID)\
void VideoPictureInPictureWindowControllerImpl::PrepareAlicePlayer(\
    bool reveal, int world_id, AlicePlayerCallback callback) {\
  if (!active_session_ || !active_session_->player_id()) {\
    return;\
  }\
  const auto frame_id = active_session_->player_id()->frame_routing_id;\
  if (reveal) {\
    active_session_->BeginAliceReturn(base::BindOnce(\
        [](GlobalRenderFrameHostId id, AlicePlayerCallback ready, uint32_t) {\
          auto* host = RenderFrameHost::FromID(id);\
          if (!host || !host->IsActive() || !host->IsRenderFrameLive()) {\
            return;\
          }\
          host->InsertVisualStateCallback(base::BindOnce(\
              [](AlicePlayerCallback done, bool ok) {\
                if (ok) {\
                  std::move(done).Run(0.f, 0.f, 0.f, 0.f);\
                }\
              }, std::move(ready)));\
        }, frame_id, std::move(callback)));\
    return;\
  }\
  auto* frame = RenderFrameHost::FromID(frame_id);\
  if (!frame || !frame->IsActive() || !frame->IsRenderFrameLive()) {\
    return;\
  }\
  frame->ExecuteJavaScriptInIsolatedWorld(uR"JS((() => {\
    let video = document.pictureInPictureElement;\
    while (video?.shadowRoot?.pictureInPictureElement) {\
      video = video.shadowRoot.pictureInPictureElement;\
    }\
    if (!video) return null;\
    const bounds = video.getBoundingClientRect();\
    if (!bounds.width || !bounds.height) return null;\
    const px = (s, n) => parseFloat(s) * (s.endsWith("%") ? n / 100 : 1) || 0;\
    const readCorners = el => {\
      const style = getComputedStyle(el);\
      const r = el.getBoundingClientRect();\
      const tolerance = Math.max(3, Math.min(bounds.width, bounds.height) * 0.025);\
      if (["left", "top", "right", "bottom"].some(k => Math.abs(bounds[k] - r[k]) > tolerance)) return null;\
      const corners = ["TopLeft", "TopRight", "BottomRight", "BottomLeft"].map(k => {\
        const [x, y = x] = style["border" + k + "Radius"].split(" ");\
        return Math.min(px(x, r.width), px(y, r.height)) / bounds.width;\
      });\
      return corners.some(v => v > 0) ? corners : null;\
    };\
    for (let el = video; el; el = el.parentElement || el.getRootNode().host) {\
      const corners = readCorners(el);\
      if (corners) return corners;\
    }\
    // Some players round the controls overlay instead of the video or its parent.\
    const root = video.getRootNode();\
    const layers = root.elementsFromPoint?.(bounds.left + bounds.width / 2,\
                                           bounds.top + bounds.height / 2) || [];\
    for (const layer of layers) {\
      const corners = readCorners(layer);\
      if (corners) return corners;\
    }\
    return null;\
  })())JS", base::BindOnce([](AlicePlayerCallback ready, base::Value value) {\
    const auto* list = value.GetIfList();\
    if (list && list->size() == 4) {\
      auto radius = [list](size_t i) {\
        return static_cast<float>((*list)[i].GetIfDouble().value_or(0));\
      };\
      std::move(ready).Run(radius(0), radius(1), radius(2), radius(3));\
    }\
  }, std::move(callback)), world_id);\
}\
#endif\
// Alice patch end 0114
' "$path16"

# 等到悬浮窗的纹理实际更新后再把成功结果交给 Blink。
# Blink 收到结果才会隐藏网页视频并解除原有 FrameSink 关联。
sed -i '/^#include <memory>$/a\
// Alice patch start 0114\
#include "base/functional/callback_forward.h"\
// Alice patch end 0114
' "$path4"

sed -i '/^  virtual ~VideoOverlayWindow() = default;$/a\
  // Alice patch start 0114\
#if BUILDFLAG(IS_ANDROID)\
  // Move from ready only if the window will run it on the first frame.\
  virtual void MaybeDeferVideoReady(base::OnceClosure& ready) {}\
#endif\
  // Alice patch end 0114
' "$path4"

sed -i '/^#include <set>$/a\
// Alice patch start 0114\
#include <utility>\
#include "build/build_config.h"\
#if BUILDFLAG(IS_ANDROID)\
#include "base/functional/callback.h"\
#include "content/public/browser/overlay_window.h"\
#endif\
// Alice patch end 0114
' "$path5"

sed -i '/^  void UpdateLayerBounds() override;$/a\
  // Alice patch start 0114\
#if BUILDFLAG(IS_ANDROID)\
  void PrepareAlicePlayer(bool reveal, int world_id, AlicePlayerCallback callback) override;\
  void RunWhenVideoReady(base::OnceClosure ready) {\
    if (!window_) {\
      return;\
    }\
    window_->MaybeDeferVideoReady(ready);\
    if (ready) {\
      std::move(ready).Run();\
    }\
  }\
#endif\
  // Alice patch end 0114
' "$path5"

sed -i '/^            blink::scheduler::WebSchedulerTrackedFeature::kPictureInPicture);$/a\
    // Alice patch start 0114\
#if BUILDFLAG(IS_ANDROID)\
    // The wrapped callback replies with a null session if the window is\
    // destroyed before presentation. Do not retain the service or frame.\
    GetController().RunWhenVideoReady(base::BindOnce(\
        std::move(pending_session->callback), std::move(session_remote),\
        window_size));\
    return;\
#endif\
    // Alice patch end 0114
' "$path6"

sed -i '/^#include "base\/timer\/timer\.h"$/i\
// Alice patch start 0114\
#include "base/functional/callback.h"\
// Alice patch end 0114
' "$path7"

sed -i '/^  void OnBackToTab(JNIEnv\* env);$/i\
  // Alice patch start 0114\
  void MaybeDeferVideoReady(base::OnceClosure& ready) override;\
  void OnAliceFrameReady(JNIEnv* env);\
  void PrepareAlicePlayer(JNIEnv* env, bool reveal);\
  // Alice patch end 0114
' "$path7"

sed -i '/^  JavaObjectWeakGlobalRef java_ref_;$/i\
  // Alice patch start 0114\
  void AliceFrameTimeout();\
  bool alice_wait_for_frame_ = false;\
  bool alice_floating_ = false;\
  base::OnceClosure alice_ready_;\
  base::OneShotTimer alice_first_frame_;\
  // Alice patch end 0114
' "$path7"

sed -i '/^    Java_PictureInPictureActivity_createActivity($/,/^        source_bounds\.height());$/ {
/^    Java_PictureInPictureActivity_createActivity($/i\
    // Alice patch start 0114
s/^    Java_PictureInPictureActivity_createActivity(/    alice_wait_for_frame_ = Java_PictureInPictureActivity_createActivity(/
/^        source_bounds\.height());$/a\
    // Alice patch end 0114
}' "$path8"

# 悬浮窗的播放按钮在初始化及可用性变化时立即更新，不等原生 PiP 的一秒合并定时器。
sed -i '/^  java_ref_ = JavaObjectWeakGlobalRef(env, self);$/a\
  // Alice patch start 0114\
  alice_floating_ = Java_VideoOverlayActivity_usesAliceOverlay(env, self);\
  if (alice_floating_) {\
    update_action_timer_->Stop();\
  }\
  // Alice patch end 0114
' "$path9"

sed -i '/^    visible_actions_\.erase(action_code);$/,/^  if (!update_action_timer_->IsRunning()) {$/ {
/^  if (!update_action_timer_->IsRunning()) {$/i\
  // Alice patch start 0114\
  if (alice_floating_) {\
    MaybeNotifyVisibleActionsChanged();\
    return;\
  }\
  // Alice patch end 0114
}' "$path9"

sed -i '/^#include "base\/android\/jni_android\.h"$/i\
// Alice patch start 0114\
#include <utility>\
#include "base/functional/bind.h"\
#include "base/location.h"\
#include "base/time/time.h"\
#include "chrome/common/chrome_isolated_world_ids.h"\
// Alice patch end 0114
' "$path9"

sed -i '/^void OverlayWindowAndroid::OnBackToTab(JNIEnv\* env) {$/i\
// Alice patch start 0114\
void OverlayWindowAndroid::MaybeDeferVideoReady(base::OnceClosure& ready) {\
  if (!alice_wait_for_frame_) {\
    return;\
  }\
  alice_ready_ = std::move(ready);\
  alice_first_frame_.Start(FROM_HERE, base::Seconds(3), this,\
                           &OverlayWindowAndroid::AliceFrameTimeout);\
}\
\
void OverlayWindowAndroid::OnAliceFrameReady(JNIEnv* env) {\
  alice_wait_for_frame_ = false;\
  alice_first_frame_.Stop();\
  if (alice_ready_) {\
    std::move(alice_ready_).Run();\
  }\
}\
\
void OverlayWindowAndroid::AliceFrameTimeout() {\
  // Hide releases the wrapped reply without pausing playback and may delete this.\
  Hide();\
}\
\
void OverlayWindowAndroid::PrepareAlicePlayer(JNIEnv* env, bool reveal) {\
  controller_->PrepareAlicePlayer(reveal, ISOLATED_WORLD_ID_CHROME_INTERNAL, base::BindOnce(\
      [](base::UnguessableToken token, bool restored, float tl, float tr, float br, float bl) {\
        auto* window = OverlayWindowAndroid::FromToken(token);\
        if (!window || window->java_ref_.is_uninitialized()) {\
          return;\
        }\
        JNIEnv* jni = base::android::AttachCurrentThread();\
        auto activity = window->java_ref_.get(jni);\
        if (!activity.is_null()) {\
          Java_VideoOverlayActivity_onAlicePlayerReady(jni, activity, restored, tl, tr, br, bl);\
        }\
      }, token_, reveal));\
}\
// Alice patch end 0114
' "$path9"

# 宿主单独占用一个隐藏任务，避免再次启动 singleTask 浏览器时清掉悬浮窗。
sed -i '/^    <uses-permission android:name="android\.permission\.FOREGROUND_SERVICE" \/>$/i\
    <!-- Alice patch start 0114 -->\
    <uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW" />\
    <!-- Alice patch end 0114 -->
' "$path3"

sed -i '/^        <activity android:name="org\.chromium\.chrome\.browser\.media\.PictureInPictureActivity"$/i\
        <!-- Alice patch start 0114 -->\
        <activity android:name="org.chromium.chrome.browser.media.PictureInPictureActivity$AliceFloatingActivity"\
            android:exported="false"\
            android:taskAffinity=""\
            android:theme="@style/Theme.Chromium.Activity.FakeTranslucent"\
            android:excludeFromRecents="true"\
            android:configChanges="screenSize|smallestScreenSize|screenLayout|orientation|density|uiMode" />\
        <!-- Alice patch end 0114 -->
' "$path3"

# 透明宿主在前台时，下层浏览器仍有输入焦点，但生命周期可能停在 PAUSED。
sed -i '/^        boolean inMultiWindow = MultiWindowUtils\.getInstance()\.isInMultiWindowMode(this);$/i\
        // Alice patch start 0114\
        if (state == ActivityState.PAUSED && hasWindowFocus()\
                && org.chromium.chrome.browser.media.PictureInPictureActivity.hasAliceOverlayFor(this)) {\
            return true;\
        }\
        // Alice patch end 0114
' "$path17"

# 复用基类管理的标签页；原有 finishOverlay 会清空该引用。
sed -i '/^    protected boolean isInitiatorTabDestroyed() {$/i\
    // Alice patch start 0114\
    protected @Nullable Tab getInitiatorTab() {\
        return mInitiatorTab;\
    }\
\
    protected void notifyAliceFrameReady() {\
        if (mNativeOverlayWindowAndroid != null) {\
            VideoOverlayActivityJni.get().onAliceFrameReady(mNativeOverlayWindowAndroid);\
        }\
    }\
\
    protected void prepareAlicePlayer(boolean reveal) {\
        if (mNativeOverlayWindowAndroid != null) {\
            VideoOverlayActivityJni.get().prepareAlicePlayer(mNativeOverlayWindowAndroid, reveal);\
        }\
    }\
\
    @CalledByNative\
    protected boolean usesAliceOverlay() { return false; }\
\
    @CalledByNative\
    protected void onAlicePlayerReady(boolean restored, float tl, float tr, float br, float bl) {}\
    // Alice patch end 0114
' "$path2"

sed -i '/^        void onBackToTab(JniPtr<NativeOverlayWindowAndroid> self);$/i\
        // Alice patch start 0114\
        void onAliceFrameReady(JniPtr<NativeOverlayWindowAndroid> self);\
        void prepareAlicePlayer(JniPtr<NativeOverlayWindowAndroid> self, boolean reveal);\
        // Alice patch end 0114
' "$path2"

sed -i '/^import android\.view\.WindowManager;$/a\
// Alice patch start 0114\
import android.animation.Animator;\
import android.animation.AnimatorListenerAdapter;\
import android.animation.ValueAnimator;\
import android.app.AppOpsManager;\
import android.graphics.Canvas;\
import android.graphics.Outline;\
import android.graphics.Paint;\
import android.graphics.PixelFormat;\
import android.graphics.RectF;\
import android.graphics.SurfaceTexture;\
import android.hardware.display.DisplayManager;\
import android.provider.Settings;\
import android.view.Gravity;\
import android.view.MotionEvent;\
import android.view.TextureView;\
import android.view.ViewConfiguration;\
import android.view.ViewOutlineProvider;\
import android.view.animation.PathInterpolator;\
import android.widget.FrameLayout;\
import android.widget.ImageButton;\
import android.widget.ProgressBar;\
import androidx.appcompat.app.AlertDialog;\
import org.chromium.base.ActivityState;\
import org.chromium.base.ApplicationStatus;\
import org.chromium.chrome.browser.IntentHandler;\
import org.chromium.chrome.browser.app.ChromeActivity;\
import org.chromium.chrome.browser.layouts.LayoutType;\
import org.chromium.chrome.browser.preferences.ChromeSharedPreferences;\
import org.chromium.chrome.browser.tab.TabSelectionType;\
import org.chromium.chrome.browser.tab.TabUtils;\
import org.chromium.chrome.browser.tabmodel.TabModelUtils;\
import org.chromium.chrome.browser.util.AndroidTaskUtils;\
import org.chromium.content_public.browser.RenderCoordinates;\
import org.chromium.content_public.browser.WebContents;\
import org.chromium.ui.base.ActivityWindowAndroid;\
import org.chromium.ui.widget.Toast;\
// Alice patch end 0114
' "$path1"

# 在 makeLaunchIntoPip 和比例裁剪之前分流。视频矩形只决定动画起点，不决定窗口类型。
sed -i '/^    public static void createActivity($/c\
    // Alice patch start 0114\
    public static boolean createActivity(\
    // Alice patch end 0114
' "$path1"

sed -i '/^        context\.startActivity(intent, optionsBundle);$/a\
        // Alice patch start 0114\
        return false;\
        // Alice patch end 0114
' "$path1"

sed -i '/^        Bundle optionsBundle = null;$/i\
        // Alice patch start 0114\
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O\
                && ChromeSharedPreferences.getInstance().readBoolean("alice_floating_pip", true)\
                && activityContext instanceof Activity activity\
                && !activity.isInPictureInPictureMode() && !((Tab) initiatorTab).isHidden()\
                && activity.getWindow().getDecorView().getWindowVisibility() == View.VISIBLE) {\
            intent.setClass(activity, AliceFloatingActivity.class);\
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_MULTIPLE_TASK\
                    | Intent.FLAG_ACTIVITY_NO_ANIMATION | Intent.FLAG_ACTIVITY_NO_USER_ACTION);\
            if (sourceWidth > 0 && sourceHeight > 0) {\
                intent.putExtra(SOURCE_WIDTH_KEY, sourceWidth);\
                intent.putExtra(SOURCE_HEIGHT_KEY, sourceHeight);\
                if (sourceX >= 0 && sourceY >= 0) {\
                    intent.putExtra(ALICE_VIDEO_RECT, new Rect(sourceX, sourceY,\
                            sourceX + sourceWidth, sourceY + sourceHeight));\
                }\
            }\
            activity.startActivity(intent);\
            return Settings.canDrawOverlays(activity);\
        }\
        // Alice patch end 0114
' "$path1"

# 0001 在创建和配置变化时会重设窗口背景。仅在视频 PiP 子类中清除它。
sed -i '/^    private @Nullable Rational mAspectRatio;$/a\
\
    // Alice patch start 0114\
    private static final String ALICE_VIDEO_RECT = "alice.pip.videoRect";\
    public static final class AliceFloatingActivity extends PictureInPictureActivity {}\
    private final Rect mAliceSource = new Rect();\
    private float mAliceVideoRatio;\
    private final Rect mAliceBounds = new Rect();\
    private final Rect mAliceSafe = new Rect();\
    private final Rect mAliceScreen = new Rect();\
    private final Rect mAlicePageBounds = new Rect();\
    private int mAliceScrollX;\
    private int mAliceScrollY;\
    private float mAlicePageScale;\
    private boolean mAliceStarted;\
    private @Nullable AliceVideoCard mAliceCard;\
    private @Nullable ValueAnimator mAliceMotion;\
    private boolean mAliceReturning;\
    private final Rect mAliceBeforeReturn = new Rect();\
    private final Handler mAliceUi = new Handler(Looper.getMainLooper());\
    private final Runnable mAliceCheckPlayer = this::checkAlicePlayer;\
    private int mAliceFrameRequest;\
    private long mAliceReturnStarted;\
    private long mAliceVisibleSince;\
    private long mAliceRestoreTime;\
    private boolean mAliceRestoreRequested;\
    private boolean mAlicePlayerSubmitted;\
    private boolean mAliceSelectionRequested;\
    private boolean mAliceResumed;\
    private boolean mAliceRequestedPermission;\
    private @Nullable AlertDialog mAliceDialog;\
    private @Nullable WindowManager mAliceOverlay;\
    private @Nullable AppOpsManager mAliceOps;\
    private final AppOpsManager.OnOpChangedListener mAlicePermission = (op, pkg) ->\
            runOnUiThread(() -> {\
                if (mAliceOverlay != null && !Settings.canDrawOverlays(this)) {\
                    dismissAliceWindow();\
                }\
            });\
    private final Runnable mAliceStart = this::startAliceMotion;\
    private long mAliceDurationMs;\
    private long mAlicePositionMs;\
    private long mAlicePositionTime;\
    private double mAliceRate;\
    private boolean mAlicePlaying;\
\
    private String aliceText(String zh, String en) {\
        return "zh".equals(getResources().getConfiguration().getLocales().get(0).getLanguage())\
                ? zh : en;\
    }\
\
    @Override\
    public void setMediaPosition(long durationMs, long positionMs, double playbackRate) {\
        if (!usesAliceOverlay()) return;\
        mAliceDurationMs = durationMs;\
        mAlicePositionMs = positionMs;\
        mAlicePositionTime = android.os.SystemClock.elapsedRealtime();\
        mAliceRate = playbackRate;\
        if (mAliceCard != null) mAliceCard.updateSeekControls();\
    }\
\
    private boolean canAliceSeek() {\
        return mAliceDurationMs > 0 && mAliceDurationMs < Long.MAX_VALUE / 1000;\
    }\
\
    private long alicePositionMs() {\
        long elapsed = mAlicePlaying ? android.os.SystemClock.elapsedRealtime() - mAlicePositionTime : 0;\
        return Math.max(0L, Math.min(mAliceDurationMs, Math.round(mAlicePositionMs + elapsed * mAliceRate)));\
    }\
\
    private void seekAliceTo(long positionMs) {\
        if (!canAliceSeek() || mAliceReturning || !isNativeHandleInitialized()) return;\
        mAlicePositionMs = Math.max(0L, Math.min(mAliceDurationMs, positionMs));\
        mAlicePositionTime = android.os.SystemClock.elapsedRealtime();\
        seekTo(mAlicePositionMs);\
        if (mAliceCard != null) mAliceCard.updateProgress();\
    }\
\
    @Override\
    protected boolean usesAliceOverlay() {\
        return this instanceof AliceFloatingActivity;\
    }\
\
    @Override\
    protected void onPostCreate() {\
        super.onPostCreate();\
        if (!usesAliceOverlay()) return;\
        getWindow().setBackgroundDrawableResource(android.R.color.transparent);\
        getWindow().clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND);\
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE\
                | WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE);\
        getWindow().setLayout(1, 1);\
        getWindow().setWindowAnimations(0);\
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {\
            overrideActivityTransition(OVERRIDE_TRANSITION_OPEN, 0, 0);\
            overrideActivityTransition(OVERRIDE_TRANSITION_CLOSE, 0, 0);\
        }\
    }\
\
    @Override\
    @SuppressWarnings("deprecation")\
    public void finish() {\
        super.finish();\
        if (usesAliceOverlay()) overridePendingTransition(0, 0);\
    }\
\
    // Keep the native session while Settings is open or the independent window is visible.\
    @Override\
    protected ActivityWindowAndroid createWindowAndroid() {\
        if (!usesAliceOverlay()) return super.createWindowAndroid();\
        return new ActivityWindowAndroid(this, true, getIntentRequestTracker(),\
                getInsetObserver(), false) {\
            @Override\
            protected void onActivityStopped() {\
                if (mAliceOverlay == null && !mAliceRequestedPermission) super.onActivityStopped();\
            }\
        };\
    }\
\
    @Override\
    protected void onDestroy() {\
        if (usesAliceOverlay()) {\
            if (mAliceOverlay != null || isNativeHandleInitialized() || getCompositorView() != null) {\
                finishOverlay(/* closeByNative= */ false);\
            } else {\
                removeAliceOverlay();\
            }\
        }\
        super.onDestroy();\
    }\
\
    @Override\
    public void onResume() {\
        super.onResume();\
        mAliceResumed = true;\
        maybeShowAliceWindow();\
    }\
\
    @Override\
    public void onPause() {\
        mAliceResumed = false;\
        super.onPause();\
    }\
\
    @Override\
    protected void onAlicePlayerReady(boolean restored, float tl, float tr, float br, float bl) {\
        AliceVideoCard card = mAliceCard;\
        if (card == null || mAliceOverlay == null) return;\
        if (!restored) {\
            card.setPlayerCorners(tl, tr, br, bl);\
            return;\
        }\
        if (!mAliceReturning || !mAliceRestoreRequested) return;\
        // Blink has submitted the restored player. Wait for the browser Surface too.\
        requestAliceBrowserFrame(TabUtils.getActivity(getInitiatorTab()));\
    }\
\
    private void requestAliceBrowserFrame(@Nullable Activity activity) {\
        int request = ++mAliceFrameRequest;\
        var owner = new java.lang.ref.WeakReference<>(this);\
        Runnable presented = () -> {\
            PictureInPictureActivity pip = owner.get();\
            if (pip == null || pip.mAliceFrameRequest != request || pip.mAliceOverlay == null) return;\
            pip.mAlicePlayerSubmitted = true;\
        };\
        if (activity instanceof ChromeActivity chrome) {\
            var holder = chrome.getCompositorViewHolderSupplier().get();\
            if (holder != null) {\
                holder.requestRender(presented);\
                return;\
            }\
        }\
        if (activity == null || activity.isDestroyed()) return;\
        View host = activity.getWindow().getDecorView();\
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && host.isHardwareAccelerated()) {\
            host.getViewTreeObserver().registerFrameCommitCallback(() -> host.post(presented));\
            host.invalidate();\
        } else {\
            host.postOnAnimation(() -> host.postOnAnimation(presented));\
        }\
    }\
\
    private void restoreAlicePlayer() {\
        if (mAliceRestoreRequested) return;\
        mAliceRestoreRequested = true;\
        mAliceRestoreTime = android.os.SystemClock.uptimeMillis();\
        prepareAlicePlayer(true);\
    }\
\
    private void maybeShowAliceWindow() {\
        AliceVideoCard card = mAliceCard;\
        if (!usesAliceOverlay() || !mAliceResumed || mAliceReturning || isFinishing()\
                || !isNativeHandleInitialized() || card == null || mAliceOverlay != null\
                || mAliceDialog != null) return;\
        if (!Settings.canDrawOverlays(this)) {\
            if (mAliceRequestedPermission) {\
                dismissAliceWindow();\
                return;\
            }\
            mAliceDialog = new AlertDialog.Builder(this, R.style.ThemeOverlay_BrowserUI_AlertDialog)\
                    .setTitle(aliceText("开启视频悬浮窗", "Enable floating video"))\
                    .setMessage(aliceText("要在其他应用上方继续播放视频，请在系统设置中允许 Alice 显示在其他应用上层。",\
                            "Allow Alice to display over other apps in system settings."))\
                    .setPositiveButton(aliceText("去设置", "Open settings"), (dialog, which) -> openAliceSettings())\
                    .setNegativeButton(android.R.string.cancel, (dialog, which) -> dismissAliceWindow())\
                    .setOnCancelListener(dialog -> dismissAliceWindow())\
                    .show();\
            return;\
        }\
        mAliceRequestedPermission = false;\
        Activity host = TabUtils.getActivity(getInitiatorTab());\
        if (host == null || !showAliceOverlay(card, host.getWindow().getDecorView())) {\
            Toast.makeText(this, aliceText("无法创建视频悬浮窗，请检查系统悬浮窗权限",\
                    "Check the display over other apps permission for Alice."), Toast.LENGTH_LONG).show();\
            dismissAliceWindow();\
            return;\
        }\
        CompositorView compositor = getCompositorView();\
        if (compositor != null) compositor.requestRender();\
    }\
\
    private void restoreAliceBrowserTask() {\
        // Keep Recents and input on the real browser, without relaunching its Activity.\
        Activity browser = TabUtils.getActivity(getInitiatorTab());\
        if (!mAliceResumed || mAliceReturning || mAliceOverlay == null || browser == null\
                || browser.isFinishing() || browser.isDestroyed() || browser.getTaskId() == getTaskId()\
                || browser.getWindow().getDecorView().getWindowVisibility() != View.VISIBLE\
                || ApplicationStatus.getStateForActivity(browser) != ActivityState.PAUSED) return;\
        moveAliceBrowserTaskToFront(browser);\
    }\
\
    @SuppressWarnings("deprecation")\
    private boolean moveAliceBrowserTaskToFront(@Nullable Activity browser) {\
        if (browser == null || browser.isFinishing() || browser.isDestroyed()\
                || browser.getTaskId() == getTaskId()) return false;\
        try {\
            var manager = browser.getSystemService(android.app.ActivityManager.class);\
            if (manager == null) return false;\
            for (var task : manager.getAppTasks()) {\
                var info = AndroidTaskUtils.getTaskInfoFromTask(task);\
                if (info == null) continue;\
                int id = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q ? info.taskId : info.id;\
                if (id == browser.getTaskId()) {\
                    task.moveToFront();\
                    return true;\
                }\
            }\
        } catch (IllegalArgumentException | SecurityException e) {\
            Log.w(TAG, "Cannot restore browser task", e);\
        }\
        return false;\
    }\
\
    public static boolean hasAliceOverlayFor(Activity browser) {\
        for (Activity activity : ApplicationStatus.getRunningActivities()) {\
            if (activity instanceof PictureInPictureActivity pip && pip.mAliceResumed\
                    && pip.mAliceOverlay != null && !pip.isFinishing()\
                    && TabUtils.getActivity(pip.getInitiatorTab()) == browser) return true;\
        }\
        return false;\
    }\
\
    private void openAliceSettings() {\
        mAliceDialog = null;\
        mAliceRequestedPermission = true;\
        Intent settings = new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,\
                android.net.Uri.fromParts("package", getPackageName(), null));\
        try {\
            startActivity(settings);\
        } catch (android.content.ActivityNotFoundException | SecurityException e) {\
            Toast.makeText(this, aliceText("请在系统设置中手动开启 Alice 的悬浮窗权限",\
                    "Allow Alice to display over other apps in system settings."), Toast.LENGTH_LONG).show();\
            dismissAliceWindow();\
        }\
    }\
\
    private void dismissAliceWindow() {\
        if (mAliceReturning) return;\
        mAliceReturning = true;\
        removeAliceOverlay();\
        if (isNativeHandleInitialized()) hide();\
        if (!isFinishing()) finishOverlay(/* closeByNative= */ false);\
    }\
\
    @SuppressWarnings("deprecation")\
    private boolean showAliceOverlay(AliceVideoCard card, View host) {\
        android.view.Display display = host.getDisplay();\
        if (display == null) return false;\
        int type = WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY;\
        Context context = getApplicationContext().createDisplayContext(display);\
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {\
            context = context.createWindowContext(type, null);\
        }\
        WindowManager manager = context.getSystemService(WindowManager.class);\
        if (manager == null) return false;\
        updateAliceDisplay(manager);\
        Rect source = IntentUtils.safeGetParcelableExtra(getIntent(), ALICE_VIDEO_RECT);\
        // A video can be flush with the screen edges. Only the destination needs margins.\
        Rect screen = mAliceScreen;\
        if (source != null && !source.isEmpty() && screen.contains(source)\
                && (source.width() < screen.width() * 0.95f\
                        || source.height() < screen.height() * 0.95f)) {\
            mAliceSource.set(source);\
            rememberAlicePage(host);\
            mAliceBounds.set(source);\
            card.prepareOpening(aliceInitialBounds());\
        } else {\
            mAliceSource.set(0, 0, getIntent().getIntExtra(SOURCE_WIDTH_KEY, 16),\
                    getIntent().getIntExtra(SOURCE_HEIGHT_KEY, 9));\
            mAliceBounds.set(aliceInitialBounds());\
        }\
        Rect frame = card.isOpening() ? card.mOpeningFrame : mAliceBounds;\
        WindowManager.LayoutParams p = new WindowManager.LayoutParams(\
                frame.width(), frame.height(), type,\
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE\
                        | WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL\
                        | WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN\
                        | WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,\
                PixelFormat.TRANSLUCENT);\
        // Only the shadow is a non-touchable overlay. Keep video pixels fully opaque.\
        p.alpha = 1f;\
        p.gravity = Gravity.TOP | Gravity.LEFT;\
        p.windowAnimations = 0;\
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {\
            // A separate system move animation makes the right edge lag behind width changes.\
            p.setCanPlayMoveAnimation(false);\
        }\
        card.mFrame.addView(card, ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT);\
        p.x = frame.left;\
        p.y = frame.top;\
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {\
            p.setFitInsetsTypes(0);\
            p.layoutInDisplayCutoutMode =\
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS;\
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {\
            p.layoutInDisplayCutoutMode =\
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;\
        }\
        watchAliceTexture(card);\
        card.addShadow(manager, p);\
        try {\
            manager.addView(card.mFrame, p);\
        } catch (WindowManager.BadTokenException | WindowManager.InvalidDisplayException\
                | SecurityException e) {\
            card.removeShadow(manager);\
            Log.e(TAG, "Cannot open floating video window", e);\
            return false;\
        }\
        mAliceOverlay = manager;\
        DisplayManager displays = getSystemService(DisplayManager.class);\
        if (displays != null) displays.registerDisplayListener(card, mAliceUi);\
        card.setKeepScreenOn(mMediaActionsButtonsManager.mPlaybackState == PlaybackState.PLAYING);\
        AppOpsManager ops = getSystemService(AppOpsManager.class);\
        if (ops != null) {\
            mAliceOps = ops;\
            ops.startWatchingMode(AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW, getPackageName(),\
                    mAlicePermission);\
        }\
        return true;\
    }\
\
    @SuppressWarnings("deprecation")\
    private void updateAliceDisplay(WindowManager manager) {\
        android.view.Display display = manager.getDefaultDisplay();\
        DisplayManager displays = getApplicationContext().getSystemService(DisplayManager.class);\
        android.view.Display currentDisplay = displays == null ? null\
                : displays.getDisplay(display.getDisplayId());\
        if (currentDisplay != null) display = currentDisplay;\
        android.graphics.Point size = new android.graphics.Point();\
        display.getRealSize(size);\
        int rotation = display.getRotation();\
        boolean landscape = size.x > size.y;\
        mAliceScreen.set(0, 0, size.x, size.y);\
        mAliceSafe.set(mAliceScreen);\
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {\
            android.view.WindowMetrics metrics = manager.getMaximumWindowMetrics();\
            if (manager.getDefaultDisplay().getRotation() != rotation\
                    || metrics.getBounds().width() != size.x || metrics.getBounds().height() != size.y) {\
                Context current = getApplicationContext().createDisplayContext(display)\
                        .createWindowContext(WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, null);\
                WindowManager fresh = current.getSystemService(WindowManager.class);\
                if (fresh != null) metrics = fresh.getMaximumWindowMetrics();\
            }\
            if (metrics.getBounds().width() == size.x && metrics.getBounds().height() == size.y) {\
                android.view.WindowInsets insets = metrics.getWindowInsets();\
                // Landscape uses the full display except for navigation controls.\
                int types = android.view.WindowInsets.Type.navigationBars();\
                if (!landscape) {\
                    types |= android.view.WindowInsets.Type.statusBars()\
                            | android.view.WindowInsets.Type.displayCutout();\
                }\
                android.graphics.Insets bars = insets.getInsetsIgnoringVisibility(types);\
                mAliceSafe.inset(bars.left, bars.top, bars.right, bars.bottom);\
            }\
        } else {\
            Activity host = TabUtils.getActivity(getInitiatorTab());\
            android.view.WindowInsets insets = host == null ? null\
                    : host.getWindow().getDecorView().getRootWindowInsets();\
            if (insets != null) {\
                mAliceSafe.set(insets.getStableInsetLeft(), landscape ? 0 : insets.getStableInsetTop(),\
                        size.x - insets.getStableInsetRight(), size.y - insets.getStableInsetBottom());\
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {\
                    android.view.DisplayCutout cutout = insets.getDisplayCutout();\
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {\
                        android.view.DisplayCutout live = display.getCutout();\
                        if (live != null) cutout = live;\
                    }\
                    if (cutout != null && landscape) {\
                        // Older stable insets merge the cutout and navigation bar.\
                        if (mAliceSafe.left <= cutout.getSafeInsetLeft()) mAliceSafe.left = 0;\
                        if (size.x - mAliceSafe.right <= cutout.getSafeInsetRight()) {\
                            mAliceSafe.right = size.x;\
                        }\
                    } else if (cutout != null) {\
                        mAliceSafe.top = Math.max(mAliceSafe.top, cutout.getSafeInsetTop());\
                        mAliceSafe.bottom = Math.min(mAliceSafe.bottom, size.y - cutout.getSafeInsetBottom());\
                    }\
                }\
            }\
        }\
        if (mAliceSafe.isEmpty()) mAliceSafe.set(mAliceScreen);\
    }\
\
    private void removeAliceOverlay() {\
        ++mAliceFrameRequest;\
        mAliceUi.removeCallbacksAndMessages(null);\
        cancelAliceMotion();\
        mAliceRequestedPermission = false;\
        AlertDialog dialog = mAliceDialog;\
        mAliceDialog = null;\
        if (dialog != null) dialog.dismiss();\
        AppOpsManager ops = mAliceOps;\
        mAliceOps = null;\
        if (ops != null) ops.stopWatchingMode(mAlicePermission);\
        WindowManager manager = mAliceOverlay;\
        mAliceOverlay = null;\
        AliceVideoCard card = mAliceCard;\
        if (card != null) {\
            DisplayManager displays = getSystemService(DisplayManager.class);\
            if (displays != null) displays.unregisterDisplayListener(card);\
            card.removeCallbacks(mAliceCheckPlayer);\
            card.removeCallbacks(card.mRefreshDisplay);\
            card.removeCallbacks(card.mVerifyDisplay);\
            card.hideControls();\
            card.clearReveal();\
            card.setVisibility(View.GONE);\
            if (manager != null) {\
                card.removeShadow(manager);\
                if (card.mFrame.getParent() != null) manager.removeViewImmediate(card.mFrame);\
            }\
        }\
    }\
\
    @Override\
    public void performOnConfigurationChanged(Configuration config) {\
        super.performOnConfigurationChanged(config);\
        if (usesAliceOverlay()) getWindow().setBackgroundDrawableResource(android.R.color.transparent);\
        if (mAliceCard != null) mAliceCard.scheduleDisplayRefresh();\
    }\
\
    private int aliceDp(int dp) {\
        return Math.round(dp * getResources().getDisplayMetrics().density);\
    }\
\
    private void setAliceBounds(Rect bounds) {\
        WindowManager manager = mAliceOverlay;\
        AliceVideoCard card = mAliceCard;\
        if (bounds.isEmpty() || manager == null || card == null) return;\
        mAliceBounds.set(bounds);\
        WindowManager.LayoutParams p = (WindowManager.LayoutParams) card.mFrame.getLayoutParams();\
        p.x = bounds.left;\
        p.y = bounds.top;\
        p.width = bounds.width();\
        p.height = bounds.height();\
        try {\
            manager.updateViewLayout(card.mFrame, p);\
            card.updateShadow(manager);\
        } catch (IllegalArgumentException | SecurityException e) {\
            if (mAliceReturning) finishAliceReturn();\
            else dismissAliceWindow();\
        }\
    }\
\
    private float aliceVideoRatio() {\
        return mAliceVideoRatio > 0f ? mAliceVideoRatio\
                : (float) mAliceSource.width() / mAliceSource.height();\
    }\
\
    private Rect aliceInitialBounds() {\
        float width = Math.min(mAliceSafe.width() * 0.6f, aliceDp(320));\
        float ratio = aliceVideoRatio();\
        if (ratio < 1f) {\
            // Keep the initial area comparable to a square, even for tall videos.\
            width = Math.min(width * (float) Math.sqrt(ratio), mAliceSafe.height() * 0.6f * ratio);\
        }\
        return aliceFloatingBounds(mAliceSafe.right, mAliceSafe.top, width);\
    }\
\
    private float aliceFloatingWidth(float requestedWidth) {\
        float ratio = aliceVideoRatio();\
        int available = mAliceSafe.width() - 2 * aliceDp(6);\
        int max = Math.max(1, Math.min(available, Math.round(mAliceSafe.height() * ratio)));\
        int min = aliceDp(ratio < 1f ? 120 : 156);\
        return Math.min(max, Math.max(min, requestedWidth));\
    }\
\
    private void placeAliceWindow(Rect out, float x, float y, float anchorX, float anchorY, float width) {\
        int w = Math.round(width);\
        int h = Math.max(1, Math.min(mAliceSafe.height(), Math.round(w / aliceVideoRatio())));\
        int inset = Math.min(aliceDp(6), (mAliceSafe.width() - w) / 2);\
        int left = Math.max(mAliceSafe.left + inset,\
                Math.min(mAliceSafe.right - inset - w, Math.round(x - anchorX * w)));\
        int top = Math.max(mAliceSafe.top, Math.min(mAliceSafe.bottom - h, Math.round(y - anchorY * h)));\
        out.set(left, top, left + w, top + h);\
    }\
\
    private Rect aliceFloatingBounds(float cx, float cy, float requestedWidth) {\
        Rect bounds = new Rect();\
        placeAliceWindow(bounds, cx, cy, 0.5f, 0.5f, aliceFloatingWidth(requestedWidth));\
        return bounds;\
    }\
\
    private void watchAliceTexture(AliceVideoCard card) {\
        if (!(card.mVideo instanceof TextureView texture)) return;\
        TextureView.SurfaceTextureListener delegate = texture.getSurfaceTextureListener();\
        if (delegate == null) return;\
        texture.setOpaque(true);\
        texture.setSurfaceTextureListener(new TextureView.SurfaceTextureListener() {\
            @Override\
            public void onSurfaceTextureAvailable(SurfaceTexture surface, int w, int h) {\
                delegate.onSurfaceTextureAvailable(surface, w, h);\
            }\
\
            @Override\
            public void onSurfaceTextureSizeChanged(SurfaceTexture surface, int w, int h) {\
                delegate.onSurfaceTextureSizeChanged(surface, w, h);\
            }\
\
            @Override\
            public boolean onSurfaceTextureDestroyed(SurfaceTexture surface) {\
                return delegate.onSurfaceTextureDestroyed(surface);\
            }\
\
            @Override\
            public void onSurfaceTextureUpdated(SurfaceTexture surface) {\
                delegate.onSurfaceTextureUpdated(surface);\
                texture.setSurfaceTextureListener(delegate);\
                if (mAliceCard == card && !mAliceStarted) card.postOnAnimation(mAliceStart);\
            }\
        });\
    }\
\
    private void startAliceMotion() {\
        if (mAliceOverlay == null || mAliceStarted || mAliceReturning || !isNativeHandleInitialized()) return;\
        AliceVideoCard card = mAliceCard;\
        if (card == null) return;\
        mAliceStarted = true;\
        cancelAliceMotion();\
        notifyAliceFrameReady();\
        if (mAliceCard != card || mAliceReturning || mAliceOverlay == null) return;\
        // The first video frame is live and the native session has been handed off.\
        restoreAliceBrowserTask();\
        card.postOnAnimation(() -> {\
            if (mAliceCard == card && !mAliceReturning) prepareAlicePlayer(false);\
        });\
        card.startOpening(aliceInitialBounds());\
    }\
\
    private void cancelAliceMotion() {\
        if (mAliceCard != null) {\
            mAliceCard.removeCallbacks(mAliceStart);\
        }\
        ValueAnimator motion = mAliceMotion;\
        mAliceMotion = null;\
        if (motion != null) motion.cancel();\
    }\
\
    private void animateAlice(long duration, ValueAnimator.AnimatorUpdateListener update,\
            @Nullable Runnable finished) {\
        cancelAliceMotion();\
        ValueAnimator motion = ValueAnimator.ofFloat(0f, 1f);\
        mAliceMotion = motion;\
        motion.setDuration(duration);\
        motion.setInterpolator(new PathInterpolator(0.25f, 0f, 0.2f, 1f));\
        motion.addUpdateListener(update);\
        motion.addListener(new AnimatorListenerAdapter() {\
            @Override\
            public void onAnimationEnd(Animator animation) {\
                if (mAliceMotion != animation) return;\
                mAliceMotion = null;\
                if (finished != null) finished.run();\
            }\
        });\
        motion.start();\
    }\
    // Alice patch end 0114
' "$path1"

sed -i '/^        constraints\.supportsOpacity = true;$/a\
        // Alice patch start 0114\
        if (usesAliceOverlay()) constraints.backgroundColor = Color.BLACK;\
        // Alice patch end 0114
' "$path1"

sed -i '/^        addContentView($/,/^                        ViewGroup\.LayoutParams\.MATCH_PARENT, ViewGroup\.LayoutParams\.MATCH_PARENT));$/c\
        // Alice patch start 0114\
        if (usesAliceOverlay()) {\
            mAliceCard = new AliceVideoCard(compositorView.getView());\
        } else {\
            addContentView(compositorView.getView(), new ViewGroup.LayoutParams(\
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));\
        }\
        // Alice patch end 0114
' "$path1"

# 回到浏览器时保留同一会话，避免再次注册广播、原生指针和窗口观察者。
sed -i '/^        finishInitialize(getIntent());$/i\
        // Alice patch start 0114\
        if (usesAliceOverlay() && (isNativeHandleInitialized() || isFinishing())) return;\
        // Alice patch end 0114
' "$path1"

# 原生初始化与 onResume 的先后顺序不固定，二者都完成后才挂载视频。
sed -i '/^        setCompositorView(compositorView);$/a\
        // Alice patch start 0114\
        maybeShowAliceWindow();\
        // Alice patch end 0114
' "$path1"

sed -i '/^            enterPictureInPictureMode(getPictureInPictureParams());$/c\
            // Alice patch start 0114\
            if (!usesAliceOverlay()) {\
                enterPictureInPictureMode(getPictureInPictureParams());\
            }\
            // Alice patch end 0114
' "$path1"

# 悬浮窗不注册原生画中画参数，切应用时也不再请求系统接手。
sed -i '/^    public void updateVideoSize(int width, int height) {$/a\
        // Alice patch start 0114\
        if (usesAliceOverlay()) {\
            if (width > 0 && height > 0) {\
                mAliceVideoRatio = (float) width / height;\
                if (mAliceCard != null) mAliceCard.requestLayout();\
            }\
            return;\
        }\
        // Alice patch end 0114
' "$path1"

sed -i '/^    private void updatePictureInPictureParams() {$/a\
        // Alice patch start 0114\
        if (usesAliceOverlay()) return;\
        // Alice patch end 0114
' "$path1"

sed -i '/^        super\.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig);$/a\
        // Alice patch start 0114\
        if (usesAliceOverlay()) return;\
        // Alice patch end 0114
' "$path1"

sed -i '/^        mMediaActionsButtonsManager\.updatePlaybackState(playbackState);$/a\
        // Alice patch start 0114\
        if (usesAliceOverlay()) {\
            // Freeze the old clock before changing state, even if the position arrives later.\
            mAlicePositionMs = alicePositionMs();\
            mAlicePositionTime = android.os.SystemClock.elapsedRealtime();\
            mAlicePlaying = playbackState == PlaybackState.PLAYING;\
            if (mAliceCard != null) {\
                mAliceCard.updatePlayButton();\
                mAliceCard.updateProgress();\
                mAliceCard.setKeepScreenOn(mAlicePlaying);\
            }\
            return;\
        }\
        // Alice patch end 0114
' "$path1"

sed -i '/^        mMediaActionsButtonsManager\.updateVisibleActions(visibleActions);$/a\
        // Alice patch start 0114\
        if (mAliceCard != null) mAliceCard.updatePlayButton();\
        // Alice patch end 0114
' "$path1"

sed -i '/^    protected void cleanup() {$/a\
        // Alice patch start 0114\
        if (usesAliceOverlay()) {\
            mAliceReturning = true;\
            removeAliceOverlay();\
            mAliceCard = null;\
        }\
        // Alice patch end 0114
' "$path1"

# 关闭只收起小窗；只有全屏按钮可以切回视频标签页。
sed -i '/^    private boolean mHideButtonClicked;$/a\
    // Alice patch start 0114\
    private Rect aliceHostBounds(View host) {\
        int[] xy = new int[2];\
        host.getLocationOnScreen(xy);\
        return new Rect(xy[0], xy[1], xy[0] + host.getWidth(), xy[1] + host.getHeight());\
    }\
\
    private void rememberAlicePage(View host) {\
        Tab tab = getInitiatorTab();\
        WebContents contents = tab == null ? null : tab.getWebContents();\
        if (contents == null || contents.isDestroyed()) return;\
        RenderCoordinates coords = RenderCoordinates.fromWebContents(contents);\
        mAlicePageBounds.set(aliceHostBounds(host));\
        mAliceScrollX = coords.getScrollXPixInt();\
        mAliceScrollY = coords.getScrollYPixInt() - coords.getContentOffsetYPixInt();\
        mAlicePageScale = coords.getPageScaleFactor();\
    }\
\
    private @Nullable Rect aliceVideoTarget(Tab tab, View host) {\
        if (mAlicePageBounds.isEmpty() || !host.isAttachedToWindow()\
                || !mAlicePageBounds.equals(aliceHostBounds(host))) return null;\
        WebContents contents = tab.getWebContents();\
        if (contents == null || contents.isDestroyed()) return null;\
        RenderCoordinates coords = RenderCoordinates.fromWebContents(contents);\
        if (mAlicePageScale != coords.getPageScaleFactor()) return null;\
        Rect target = new Rect(mAliceSource);\
        target.offset(mAliceScrollX - coords.getScrollXPixInt(),\
                mAliceScrollY - coords.getScrollYPixInt() + coords.getContentOffsetYPixInt());\
        return mAlicePageBounds.contains(target) ? target : null;\
    }\
\
    private void returnFromAlicePip(boolean focusTab) {\
        AliceVideoCard card = mAliceCard;\
        if (card == null || mAliceOverlay == null || mAliceReturning || !isNativeHandleInitialized()) return;\
        mAliceReturning = true;\
        cancelAliceMotion();\
        card.hideControls();\
        if (!focusTab) {\
            animateAliceDismiss(card, false);\
            return;\
        }\
        mAliceSelectionRequested = false;\
        mAliceReturnStarted = android.os.SystemClock.uptimeMillis();\
        // Choose the transition on tap, before a launch can change browser visibility.\
        Activity activity = TabUtils.getActivity(getInitiatorTab());\
        if (activity == null || activity.isDestroyed() || activity.isFinishing()\
                || !aliceBrowserFocused(activity)) {\
            // Start the task switch on tap. Neither the launch nor its retry waits for the fade.\
            boolean movedTask = moveAliceBrowserTaskToFront(activity);\
            if (!movedTask) launchAliceTab();\
            if (mAliceCard != card || mAliceOverlay == null || isFinishing()\
                    || !isNativeHandleInitialized()) return;\
            mAliceUi.postDelayed(() -> checkAliceLaunch(card, movedTask), 32);\
            animateAliceDismiss(card, true);\
            return;\
        }\
        mAliceRestoreRequested = false;\
        mAlicePlayerSubmitted = false;\
        mAliceVisibleSince = 0;\
        mAliceBeforeReturn.set(aliceHostBounds(card));\
        if (mAliceBeforeReturn.isEmpty()) mAliceBeforeReturn.set(mAliceBounds);\
        mAliceBounds.set(mAliceBeforeReturn);\
        card.postOnAnimation(mAliceCheckPlayer);\
    }\
\
    private void animateAliceDismiss(AliceVideoCard card, boolean focusTab) {\
        animateAlice(170, a -> {\
            float t = a.getAnimatedFraction();\
            float scale = 1f - 0.38f * t;\
            card.setScaleX(scale);\
            card.setScaleY(scale);\
            card.setAlpha(1f - t);\
            card.mShadowView.invalidate();\
        }, focusTab ? null : () -> {\
            if (mAliceCard != card || isFinishing() || !isNativeHandleInitialized()) return;\
            finishOverlay(/* closeByNative= */ false);\
        });\
    }\
\
    private void launchAliceTab() {\
        Tab tab = getInitiatorTab();\
        if (tab == null || tab.isDestroyed()) return;\
        // Target the existing browser task, not the independent overlay or the launcher.\
        var window = tab.getWindowAndroid();\
        Activity browser = window == null ? null : window.getActivity().get();\
        if (browser != null && !browser.isFinishing() && !browser.isDestroyed()) {\
            try {\
                MediaCaptureUtils.bringTabToFront(this, tab);\
                return;\
            } catch (SecurityException | IllegalArgumentException e) {\
                Log.w(TAG, "Cannot bring video task to front", e);\
            }\
        }\
        Intent intent = IntentHandler.createTrustedBringTabToFrontIntent(\
                tab.getId(), IntentHandler.BringToFrontSource.ACTIVATE_TAB);\
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);\
        try {\
            IntentUtils.safeStartActivity(getApplicationContext(), intent);\
        } catch (SecurityException | IllegalArgumentException e) {\
            Log.w(TAG, "Cannot launch video tab", e);\
        }\
    }\
\
    private void checkAliceLaunch(AliceVideoCard card, boolean allowFallback) {\
        if (mAliceCard != card || mAliceOverlay == null || !mAliceReturning\
                || isFinishing() || !isNativeHandleInitialized()) return;\
        Tab tab = getInitiatorTab();\
        if (tab == null || tab.isDestroyed()) {\
            finishAliceReturn();\
            return;\
        }\
        // Use the owning tab window even while its WebContents is detached.\
        var window = tab.getWindowAndroid();\
        Activity browser = window == null ? null : window.getActivity().get();\
        long elapsed = android.os.SystemClock.uptimeMillis() - mAliceReturnStarted;\
        if (browser != null && !browser.isFinishing() && !browser.isDestroyed()\
                && aliceBrowserFocused(browser)) {\
            if (ensureAliceTabSelected(browser, tab) && mAliceMotion == null) {\
                finishAliceReturn();\
                return;\
            }\
        } else if (allowFallback && elapsed < 1000) {\
            int state = ApplicationStatus.getStateForActivity(browser);\
            if (state != ActivityState.STARTED && state != ActivityState.RESUMED) {\
                // No sign of a task transition yet. Use the tab intent during the fade.\
                launchAliceTab();\
            }\
        }\
        if (mAliceOverlay == null || mAliceCard != card) return;\
        if (mAliceMotion != null) {\
            mAliceUi.postDelayed(() -> checkAliceLaunch(card, false), 16);\
            return;\
        }\
        var params = (WindowManager.LayoutParams) card.mFrame.getLayoutParams();\
        if (elapsed >= 1000) {\
            // Keep the live video usable if Android did not bring the browser forward.\
            mAliceReturning = false;\
            card.setScaleX(1f);\
            card.setScaleY(1f);\
            card.setAlpha(1f);\
            params.alpha = 1f;\
            params.flags &= ~WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE;\
            setAliceBounds(mAliceBounds);\
            card.scheduleDisplayRefresh();\
            return;\
        }\
        if (params.alpha != 0f) {\
            // The faded window must not intercept touches while the task is starting.\
            params.alpha = 0f;\
            params.flags |= WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE;\
            setAliceBounds(mAliceBounds);\
            if (mAliceOverlay == null) return;\
        }\
        mAliceUi.postDelayed(() -> checkAliceLaunch(card, false), 32);\
    }\
\
    private boolean ensureAliceTabSelected(Activity activity, Tab tab) {\
        if (!(activity instanceof ChromeActivity chrome)) return !tab.isHidden();\
        var selector = chrome.getTabModelSelectorSupplier().get();\
        if (selector == null || selector.getTabById(tab.getId()) != tab) {\
            return chrome.getActivityTabProvider().get() == tab && !chrome.isInOverviewMode();\
        }\
        // Select only once while the tab switcher is closing.\
        if (!mAliceSelectionRequested) {\
            var layouts = chrome.getLayoutManagerSupplier().get();\
            if (chrome.isInOverviewMode() && layouts == null) return false;\
            mAliceSelectionRequested = true;\
            if (selector.getCurrentTab() != tab) {\
                if (selector.isIncognitoSelected() != tab.isIncognito()) {\
                    selector.selectModel(tab.isIncognito());\
                }\
                TabModelUtils.selectTabById(selector, tab.getId(), TabSelectionType.FROM_USER);\
            }\
            if (layouts != null && chrome.isInOverviewMode()) {\
                layouts.showLayout(LayoutType.BROWSING, false);\
            }\
        }\
        return selector.getCurrentTab() == tab && !chrome.isInOverviewMode();\
    }\
\
    private boolean aliceBrowserFocused(Activity activity) {\
        View host = activity.getWindow().getDecorView();\
        // The overlay is non-focusable. Only the browser window can confirm it is in front.\
        if (!host.hasWindowFocus() || !host.isAttachedToWindow()\
                || host.getWindowVisibility() != View.VISIBLE || !host.isShown()) return false;\
        int state = ApplicationStatus.getStateForActivity(activity);\
        return state == ActivityState.RESUMED || state == ActivityState.PAUSED;\
    }\
\
    private void checkAlicePlayer() {\
        if (!mAliceReturning || mAliceOverlay == null || !isNativeHandleInitialized()) return;\
        AliceVideoCard card = mAliceCard;\
        if (card == null) return;\
        Tab tab = getInitiatorTab();\
        Activity activity = TabUtils.getActivity(tab);\
        long now = android.os.SystemClock.uptimeMillis();\
        if (tab == null || activity == null || activity.isDestroyed() || activity.isFinishing()) {\
            finishAliceReturn();\
            return;\
        }\
        View host = activity.getWindow().getDecorView();\
        if (mAliceVisibleSince != 0 || ensureAliceTabSelected(activity, tab)) {\
            if (mAliceOverlay == null || !isNativeHandleInitialized()) return;\
            if (mAliceVisibleSince == 0) {\
                mAliceVisibleSince = now;\
                prepareAlicePlayer(false);\
                Rect target = aliceVideoTarget(tab, host);\
                if (target != null && !target.isEmpty()) card.returnVideo(target);\
            }\
            if (mAliceOverlay == null || !isNativeHandleInitialized()) return;\
            if (!card.mRevealing) {\
                // No matching destination: remove the overlay before the page takes over.\
                finishAliceReturn();\
                return;\
            }\
            if (card.mWaitingForLayout) {\
                card.startReveal(now - mAliceVisibleSince);\
                if (!card.mWaitingForLayout) return; // Resumed by the animation end callback.\
            } else {\
                restoreAlicePlayer();\
                if (mAlicePlayerSubmitted || now - mAliceRestoreTime >= 750) {\
                    finishAliceReturn();\
                    return;\
                }\
            }\
        } else if (now - mAliceReturnStarted >= 2000) {\
            onBackToTab();\
            return;\
        }\
        AliceVideoCard next = mAliceCard;\
        if (mAliceReturning && next != null && mAliceOverlay != null) {\
            next.postOnAnimation(mAliceCheckPlayer);\
        }\
    }\
\
    private void finishAliceReturn() {\
        cancelAliceMotion();\
        if (!isNativeHandleInitialized() || mAliceOverlay == null) return;\
        // Do not pause playback or issue a second tab activation.\
        hide();\
        if (isNativeHandleInitialized()) finishOverlay(/* closeByNative= */ false);\
    }\
\
    private final class AliceVideoCard extends FrameLayout implements DisplayManager.DisplayListener {\
        private final FrameLayout mFrame = new FrameLayout(PictureInPictureActivity.this);\
        private final WindowManager.LayoutParams mShadowParams = new WindowManager.LayoutParams();\
        private final View mShadowView = new View(PictureInPictureActivity.this) {\
            @Override\
            protected void onDraw(Canvas canvas) {\
                AliceVideoCard.this.drawAliceShadow(canvas);\
            }\
        };\
        private static final float SHADOW_SCALE = 0.25f;\
        private static final int HANDLE_HEIGHT_DP = 82;\
        private static final int[] SHADOW_DITHER = {\
            0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5\
        };\
        private final Paint mShadowPaint = new Paint(Paint.FILTER_BITMAP_FLAG);\
        private final RectF mShadowBounds = new RectF();\
        private final android.graphics.Path mShadowClip = new android.graphics.Path();\
        private final Rect mShadowSource = new Rect();\
        private final float[] mShadowX = new float[4];\
        private final float[] mShadowY = new float[4];\
        private final Rect mCardOutline = new Rect();\
        private @Nullable Bitmap mShadowBitmap;\
        private int mShadowDensity;\
        private boolean mShadowNight;\
        private int mShadowBorder;\
        private int mShadowCorner;\
        private final View mVideo;\
        private final FrameLayout mControls;\
        private final ImageButton mPlay;\
        private final View mBackTen;\
        private final View mForwardTen;\
        private final ProgressBar mProgress;\
        private final Runnable mTickProgress = this::updateProgress;\
        private final View mArrow;\
        // Full video in screen coordinates, including the part dragged past the edge.\
        private final Rect mSlideBounds = new Rect();\
        private final Rect mVisibleBounds = new Rect();\
        private final Rect mDragBounds = new Rect();\
        private int mEdge;\
        private float mFold;\
        private float mDownFold;\
        private int mDownSide;\
        private boolean mStashed;\
        private boolean mInterrupted;\
        private int mBlur;\
        private final Runnable mHideControls = this::hideControls;\
        private boolean mCornerResize;\
        private float mPinchSpan;\
        private float mResizeWidth;\
        private float mAnchorX;\
        private float mAnchorY;\
        private final Rect mDownBounds = new Rect();\
        private float mDownX;\
        private float mDownY;\
        private boolean mMoved;\
        private boolean mPinched;\
        private final Runnable mRefreshDisplay = this::refreshDisplay;\
        private final Runnable mVerifyDisplay = this::refreshDisplay;\
\
        private final float[] mPlayerCorners = new float[4];\
        private boolean mHasPlayerCorners;\
        private final float[] mVideoRadii = new float[8];\
        private final Rect mOpeningFrame = new Rect();\
        private boolean mPassingTouches;\
        private final RectF mRevealVideo = new RectF();\
        private final Rect mRevealTarget = new Rect();\
        private final android.graphics.Path mRevealPath = new android.graphics.Path();\
        private final int[] mWindowOrigin = new int[2];\
        private boolean mRevealFromRight;\
        private boolean mRevealing;\
        private boolean mWaitingForLayout;\
        private float mRevealProgress;\
\
        // Keep all blur padding outside the input window, including on older releases.\
        private void addShadow(WindowManager manager, WindowManager.LayoutParams video) {\
            mShadowParams.copyFrom(video);\
            mShadowParams.flags |= WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE;\
            // Android S checks window opacity even for a fully transparent pixel.\
            mShadowParams.alpha = 0.5f;\
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {\
                var input = getContext().getSystemService(android.hardware.input.InputManager.class);\
                if (input == null) return;\
                mShadowParams.alpha = Math.min(mShadowParams.alpha,\
                        input.getMaximumObscuringOpacityForTouch());\
                if (mShadowParams.alpha <= 0f) return;\
            }\
            layoutShadow();\
            try {\
                manager.addView(mShadowView, mShadowParams);\
                refreshShadow();\
            } catch (WindowManager.BadTokenException | WindowManager.InvalidDisplayException\
                    | SecurityException e) {\
                Log.w(TAG, "Cannot open floating video shadow", e);\
            }\
        }\
\
        private void removeShadow(WindowManager manager) {\
            if (mShadowView.getParent() != null) manager.removeViewImmediate(mShadowView);\
        }\
\
        private void updateShadow(WindowManager manager) {\
            if (mShadowView.getParent() == null) return;\
            if (mRevealing) {\
                removeShadow(manager);\
                return;\
            }\
            try {\
                if (layoutShadow()) manager.updateViewLayout(mShadowView, mShadowParams);\
                mShadowView.invalidate();\
            } catch (IllegalArgumentException | SecurityException e) {\
                removeShadow(manager);\
            }\
        }\
\
        private int shadowMargin() {\
            return aliceDp(Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU ? 96 : 12);\
        }\
\
        // Cache just the soft gradient. The live outline cuts the hole on each frame.\
        private void refreshShadow() {\
            if (mAliceReturning || mShadowView.getParent() == null) return;\
            Configuration config = getResources().getConfiguration();\
            boolean night = (config.uiMode & Configuration.UI_MODE_NIGHT_MASK)\
                    == Configuration.UI_MODE_NIGHT_YES;\
            if (mShadowBitmap != null && mShadowDensity == config.densityDpi && mShadowNight == night) return;\
            int blur = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU ? 54 : 12;\
            mShadowBorder = Math.round(shadowMargin() * SHADOW_SCALE);\
            mShadowCorner = Math.round(aliceDp(blur + 14) * SHADOW_SCALE);\
            int size = 2 * (mShadowBorder + mShadowCorner) + 1;\
            Bitmap bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888);\
            Canvas canvas = new Canvas(bitmap);\
            Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);\
            paint.setDither(true);\
            paint.setMaskFilter(new android.graphics.BlurMaskFilter(\
                    aliceDp(blur) * SHADOW_SCALE, android.graphics.BlurMaskFilter.Blur.NORMAL));\
            float r = aliceDp(14) * SHADOW_SCALE;\
            float inset = mShadowBorder;\
            canvas.drawRoundRect(inset, inset, size - inset, size - inset, r, r, paint);\
            // Compensate for the window opacity so the composited blur is 20% / 30%.\
            float strength = night ? 0.30f : 0.20f;\
            float scale = Math.min(1f, strength / mShadowParams.alpha);\
            int[] pixels = new int[size * size];\
            bitmap.getPixels(pixels, 0, size, 0, 0, size, size);\
            for (int y = 0; y < size; ++y) {\
                for (int x = 0; x < size; ++x) {\
                    int index = y * size + x;\
                    float alpha = (pixels[index] >>> 24) * scale;\
                    int dither = SHADOW_DITHER[(y & 3) * 4 + (x & 3)];\
                    pixels[index] = Math.round(alpha + dither / 16f - 0.46875f) << 24;\
                }\
            }\
            bitmap.setPixels(pixels, 0, size, 0, 0, size, size);\
            mShadowDensity = config.densityDpi;\
            mShadowNight = night;\
            mShadowBitmap = bitmap;\
            mShadowView.invalidate();\
        }\
\
        // Slide the original corners past the viewport instead of squaring them on contact.\
        private int cardOutline(int width, int height) {\
            int hidden = mEdge == 0 ? 0 : Math.max(0, mSlideBounds.width() - width);\
            mCardOutline.set(mEdge < 0 ? -hidden : 0, 0, width + (mEdge > 0 ? hidden : 0), height);\
            return Math.min(aliceDp(14), Math.min(mCardOutline.width(), height) / 2);\
        }\
\
        private void shadowAxis(float[] cuts, int start, int end) {\
            float corner = Math.min(mShadowCorner / SHADOW_SCALE, (end - start) * 0.5f);\
            cuts[0] = start - mShadowBorder / SHADOW_SCALE;\
            cuts[1] = start + corner;\
            cuts[2] = end - corner;\
            cuts[3] = end + mShadowBorder / SHADOW_SCALE;\
        }\
\
        private void drawAliceShadow(Canvas canvas) {\
            Bitmap bitmap = mShadowBitmap;\
            if (bitmap == null || mRevealing || getVisibility() != VISIBLE || getAlpha() <= 0f\
                    || mAliceBounds.isEmpty()) return;\
            int save = canvas.save();\
            canvas.translate(mAliceBounds.left - mShadowParams.x, mAliceBounds.top - mShadowParams.y);\
            canvas.concat(getMatrix());\
            float radius = cardOutline(mAliceBounds.width(), mAliceBounds.height());\
            mShadowClip.rewind();\
            mShadowClip.addRoundRect(mCardOutline.left, 0f, mCardOutline.right,\
                    mCardOutline.bottom, radius, radius, android.graphics.Path.Direction.CW);\
            canvas.clipOutPath(mShadowClip);\
            // The center pixel stretches along each edge, never across a corner.\
            shadowAxis(mShadowX, mCardOutline.left, mCardOutline.right);\
            shadowAxis(mShadowY, 0, mCardOutline.bottom);\
            mShadowPaint.setAlpha(Math.round(255f * getAlpha()));\
            int mid = bitmap.getWidth() / 2;\
            for (int y = 0; y < 3; ++y) {\
                if (mShadowY[y] >= mShadowY[y + 1]) continue;\
                for (int x = 0; x < 3; ++x) {\
                    if ((x == 1 && y == 1) || mShadowX[x] >= mShadowX[x + 1]) continue;\
                    mShadowSource.set(x == 0 ? 0 : mid + x - 1, y == 0 ? 0 : mid + y - 1,\
                            x == 2 ? bitmap.getWidth() : mid + x, y == 2 ? bitmap.getHeight() : mid + y);\
                    mShadowBounds.set(mShadowX[x], mShadowY[y], mShadowX[x + 1], mShadowY[y + 1]);\
                    canvas.drawBitmap(bitmap, mShadowSource, mShadowBounds, mShadowPaint);\
                }\
            }\
            canvas.restoreToCount(save);\
        }\
\
        // Keep the non-touchable surface stationary while the card folds inside it.\
        private boolean layoutShadow() {\
            WindowManager.LayoutParams p = mShadowParams;\
            Rect full = isOpening() ? mOpeningFrame : videoBounds();\
            int pad = shadowMargin();\
            int w = Math.min(mAliceScreen.width(), full.width() + 2 * pad);\
            int h = Math.min(mAliceScreen.height(), full.height() + 2 * pad);\
            int x = full.left - pad;\
            int y = full.top - pad;\
            if (isResizing()) {\
                // Reuse the shadow surface for small changes; only the video needs exact bounds.\
                if (p.x <= Math.max(mAliceScreen.left, x) && p.y <= Math.max(mAliceScreen.top, y)\
                        && p.x + p.width >= Math.min(mAliceScreen.right, full.right + pad)\
                        && p.y + p.height >= Math.min(mAliceScreen.bottom, full.bottom + pad)) {\
                    return false;\
                }\
                int slack = aliceDp(32);\
                w = Math.min(mAliceScreen.width(), Math.max(p.width, w + 2 * slack));\
                h = Math.min(mAliceScreen.height(), Math.max(p.height, h + 2 * slack));\
                x = full.centerX() - w / 2;\
                y = full.centerY() - h / 2;\
            }\
            x = Math.max(mAliceScreen.left, Math.min(mAliceScreen.right - w, x));\
            y = Math.max(mAliceScreen.top, Math.min(mAliceScreen.bottom - h, y));\
            if (p.x == x && p.y == y && p.width == w && p.height == h) return false;\
            p.x = x;\
            p.y = y;\
            p.width = w;\
            p.height = h;\
            return true;\
        }\
\
        void setPlayerCorners(float tl, float tr, float br, float bl) {\
            if (!(tl > 0 || tr > 0 || br > 0 || bl > 0)) return;\
            mHasPlayerCorners = true;\
            mPlayerCorners[0] = tl;\
            mPlayerCorners[1] = tr;\
            mPlayerCorners[2] = br;\
            mPlayerCorners[3] = bl;\
            invalidate();\
        }\
\
        private boolean isOpening() {\
            return !mOpeningFrame.isEmpty();\
        }\
\
        private void prepareOpening(Rect target) {\
            if (mAliceSource.equals(target)) return;\
            // One fixed surface covers the entire path. Only the live texture moves inside it.\
            mOpeningFrame.set(mAliceSource);\
            mOpeningFrame.union(target);\
            mRevealVideo.set(mAliceSource);\
            setClipToOutline(false);\
        }\
\
        private void startOpening(Rect target) {\
            if (!isOpening() || !mOpeningFrame.contains(target) || mAliceSource.equals(target)) {\
                finishOpening(target);\
                return;\
            }\
            animateAlice(240, a -> {\
                float t = a.getAnimatedFraction();\
                mRevealVideo.set(\
                        mAliceSource.left + (target.left - mAliceSource.left) * t,\
                        mAliceSource.top + (target.top - mAliceSource.top) * t,\
                        mAliceSource.right + (target.right - mAliceSource.right) * t,\
                        mAliceSource.bottom + (target.bottom - mAliceSource.bottom) * t);\
                mRevealVideo.round(mAliceBounds);\
                invalidate();\
                mShadowView.invalidate();\
            }, () -> finishOpening(target));\
        }\
\
        private void finishOpening(Rect target) {\
            if (!isOpening() && target.equals(mAliceBounds)) return;\
            mOpeningFrame.setEmpty();\
            setClipToOutline(true);\
            invalidateOutline();\
            setAliceBounds(target);\
            requestLayout();\
            invalidate();\
        }\
\
        void returnVideo(Rect target) {\
            mRevealing = true;\
            mWaitingForLayout = true;\
            mRevealProgress = 0f;\
            mRevealFromRight = mAliceBeforeReturn.centerX() >= mAliceScreen.centerX();\
            mRevealTarget.set(target);\
            mRevealVideo.set(mAliceBeforeReturn);\
            // Resize once. The old and new windows both draw frame zero at the same screen origin.\
            setClipToOutline(false);\
            setAliceBounds(mAliceScreen);\
            requestLayout();\
        }\
\
        private void interpolate(RectF out, Rect end, float t) {\
            Rect start = mAliceBeforeReturn;\
            float width = start.width() + (end.width() - start.width()) * t;\
            float height = start.height() + (end.height() - start.height()) * t;\
            // Grow inward from the docked side before settling the last inset at the destination.\
            float x = mRevealFromRight\
                    ? start.right + (end.right - start.right) * t * t - width\
                    : start.left + (end.left - start.left) * t * t;\
            float cy = start.exactCenterY() + (end.exactCenterY() - start.exactCenterY()) * t;\
            out.set(x, cy - height / 2f, x + width, cy + height / 2f);\
        }\
\
        private void startReveal(long visibleMs) {\
            // Some window managers reserve system bar space even for an overlay.\
            // dispatchDraw accounts for the real origin, so a smaller window is valid.\
            if (visibleMs < 220 && (isLayoutRequested() || getWidth() < mRevealTarget.width()\
                    || getHeight() < mRevealTarget.height())) return;\
            mWaitingForLayout = false;\
            // Let the final overlay frame draw before telling Blink to exit PiP.\
            animateAlice(240, a -> {\
                float t = a.getAnimatedFraction();\
                interpolate(mRevealVideo, mRevealTarget, t);\
                mRevealProgress = t;\
                invalidate();\
            }, () -> postOnAnimation(mAliceCheckPlayer));\
        }\
\
        void clearReveal() {\
            if (!mRevealing) return;\
            mRevealing = false;\
            mWaitingForLayout = false;\
            setClipToOutline(true);\
            invalidateOutline();\
            requestLayout();\
            invalidate();\
        }\
\
        @Override\
        protected void dispatchDraw(Canvas canvas) {\
            if (!mRevealing && !isOpening()) {\
                if (isResizing()) {\
                    int save = canvas.save();\
                    drawScaledVideo(canvas, getWidth() * 0.5f, getHeight() * 0.5f, getWidth(), getHeight());\
                    canvas.restoreToCount(save);\
                    return;\
                }\
                if (mEdge != 0 && Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {\
                    // Blend four shifted samples over the live frame on older releases.\
                    drawChild(canvas, mVideo, getDrawingTime());\
                    float offset = aliceDp(4) * mFold;\
                    for (int i = 0; i < 4; ++i) {\
                        int layer = canvas.saveLayerAlpha(null, 255 / (i + 2));\
                        canvas.translate((i & 1) == 0 ? -offset : offset, i < 2 ? -offset : offset);\
                        drawChild(canvas, mVideo, getDrawingTime());\
                        canvas.restoreToCount(layer);\
                    }\
                    drawChild(canvas, mArrow, getDrawingTime());\
                    return;\
                }\
                super.dispatchDraw(canvas);\
                return;\
            }\
            int save = canvas.save();\
            getLocationOnScreen(mWindowOrigin);\
            canvas.translate(-mWindowOrigin[0], -mWindowOrigin[1]);\
            mRevealPath.rewind();\
            float radius = aliceDp(14);\
            float limit = Math.min(mRevealVideo.width(), mRevealVideo.height()) / 2f;\
            for (int i = 0; i < 4; i++) {\
                float corner = mHasPlayerCorners ? mPlayerCorners[i] * mRevealVideo.width() : radius;\
                if (!Float.isFinite(corner)) corner = radius;\
                float end = Math.max(0f, Math.min(limit, corner));\
                mVideoRadii[i * 2] = mVideoRadii[i * 2 + 1] = radius + (end - radius) * mRevealProgress;\
            }\
            mRevealPath.addRoundRect(mRevealVideo, mVideoRadii, android.graphics.Path.Direction.CW);\
            canvas.clipPath(mRevealPath);\
            drawScaledVideo(canvas, mRevealVideo.centerX(), mRevealVideo.centerY(),\
                    mRevealVideo.width(), mRevealVideo.height());\
            canvas.restoreToCount(save);\
        }\
\
        private void drawScaledVideo(Canvas canvas, float cx, float cy, float width, float height) {\
            canvas.translate(cx, cy);\
            float videoScale = Math.min(width / Math.max(1, mVideo.getWidth()),\
                    height / Math.max(1, mVideo.getHeight()));\
            canvas.scale(videoScale, videoScale);\
            canvas.translate(-mVideo.getLeft() - mVideo.getWidth() / 2f,\
                    -mVideo.getTop() - mVideo.getHeight() / 2f);\
            drawChild(canvas, mVideo, getDrawingTime());\
        }\
\
        // Fit the video inside the overlay if the stream changes aspect ratio.\
        @Override\
        protected void onMeasure(int widthSpec, int heightSpec) {\
            if (mRevealing || isResizing()) {\
                // Scale the live layer without resizing its Surface on every gesture sample.\
                setMeasuredDimension(MeasureSpec.getSize(widthSpec), MeasureSpec.getSize(heightSpec));\
                return;\
            }\
            if (mEdge != 0) {\
                // The window is only a viewport. Never resize the texture to the handle.\
                setMeasuredDimension(MeasureSpec.getSize(widthSpec), MeasureSpec.getSize(heightSpec));\
                mArrow.measure(widthSpec, heightSpec);\
            } else {\
                super.onMeasure(widthSpec, heightSpec);\
            }\
            int w = mEdge == 0 ? getMeasuredWidth() : mSlideBounds.width();\
            int h = mEdge == 0 ? getMeasuredHeight() : mSlideBounds.height();\
            if (isOpening()) {\
                w = mAliceSource.width();\
                h = mAliceSource.height();\
            }\
            if (w <= 0 || h <= 0) return;\
            float ratio = aliceVideoRatio();\
            int width = Math.min(w, Math.max(1, Math.round(h * ratio)));\
            int height = Math.min(h, Math.max(1, Math.round(w / ratio)));\
            if (mEdge == 0 && !isOpening() && width == w && height == h) return;\
            mVideo.measure(MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY),\
                    MeasureSpec.makeMeasureSpec(height, MeasureSpec.EXACTLY));\
        }\
\
        @Override\
        protected void onLayout(boolean changed, int left, int top, int right, int bottom) {\
            super.onLayout(changed, left, top, right, bottom);\
            // Only the animated viewport extends outside the video. Restore input on landing.\
            boolean passTouches = isOpening() || mRevealing;\
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && mPassingTouches != passTouches) {\
                var root = getRootSurfaceControl();\
                if (root != null) {\
                    root.setTouchableRegion(passTouches ? new android.graphics.Region() : null);\
                    mPassingTouches = passTouches;\
                }\
            }\
            if ((changed || passTouches) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {\
                // The handle lies entirely in the back gesture strip on many phones.\
                setSystemGestureExclusionRects(passTouches ? java.util.Collections.emptyList()\
                        : java.util.Collections.singletonList(new Rect(0, 0, getWidth(), getHeight())));\
            }\
            // Keep the trailing edge visible while the leading edge slides off screen.\
            mVideo.setTranslationX(mEdge == 0 ? 0f : (mEdge < 0\
                    ? getWidth() - mVideo.getRight() : -mVideo.getLeft()));\
        }\
\
        @Override\
        protected void onConfigurationChanged(Configuration config) {\
            super.onConfigurationChanged(config);\
            refreshShadow();\
            scheduleDisplayRefresh();\
        }\
\
        @Override\
        public void onDisplayAdded(int displayId) {}\
\
        @Override\
        public void onDisplayRemoved(int displayId) {}\
\
        @Override\
        public void onDisplayChanged(int displayId) {\
            scheduleDisplayRefresh();\
        }\
\
        void scheduleDisplayRefresh() {\
            removeCallbacks(mRefreshDisplay);\
            removeCallbacks(mVerifyDisplay);\
            postOnAnimation(mRefreshDisplay);\
            postDelayed(mVerifyDisplay, 160);\
        }\
\
        private void refreshDisplay() {\
            WindowManager manager = mAliceOverlay;\
            if (manager == null || mAliceReturning) return;\
            Rect old = new Rect(mAliceSafe);\
            updateAliceDisplay(manager);\
            if (!mAliceStarted || old.equals(mAliceSafe)) return;\
            if (isOpening()) {\
                cancelAliceMotion();\
                finishOpening(aliceInitialBounds());\
                return;\
            }\
            endResize();\
            float fraction = (mAliceBounds.exactCenterY() - old.top) / Math.max(1, old.height());\
            float cy = mAliceSafe.top + fraction * mAliceSafe.height();\
            int edge = mEdge != 0 ? mEdge : (mAliceBounds.centerX() < old.centerX() ? -1 : 1);\
            cancelAliceMotion();\
            Rect full = docked(edge, cy, videoBounds().width());\
            if (mStashed) moveBehindEdge(full, edge, cy);\
            slideTo(full);\
        }\
\
        private Rect docked(int edge, float cy, int width) {\
            return aliceFloatingBounds(edge < 0 ? mAliceSafe.left : mAliceSafe.right, cy, width);\
        }\
\
        AliceVideoCard(View video) {\
            super(PictureInPictureActivity.this);\
            mVideo = video;\
            addView(video, new LayoutParams(LayoutParams.MATCH_PARENT,\
                    LayoutParams.MATCH_PARENT, Gravity.CENTER));\
            setOutlineProvider(new ViewOutlineProvider() {\
                @Override\
                public void getOutline(View view, Outline outline) {\
                    int radius = cardOutline(view.getWidth(), view.getHeight());\
                    outline.setRoundRect(mCardOutline, radius);\
                }\
            });\
            setClipToOutline(true);\
            mControls = new FrameLayout(getContext()) {\
                @Override\
                protected void onMeasure(int widthSpec, int heightSpec) {\
                    // Keep both button rows clear of the progress indicator on small videos.\
                    int height = MeasureSpec.getSize(heightSpec);\
                    int barHeight = Math.min(aliceDp(26), height / 4);\
                    int buttonSize = Math.min(aliceDp(44), (height - barHeight) / 2);\
                    buttonSize = Math.min(buttonSize, MeasureSpec.getSize(widthSpec) * 3 / 10);\
                    for (int i = 0; i < getChildCount(); ++i) {\
                        View child = getChildAt(i);\
                        ViewGroup.LayoutParams params = child.getLayoutParams();\
                        if (child instanceof ProgressBar) {\
                            params.height = barHeight;\
                        } else {\
                            params.width = params.height = buttonSize;\
                        }\
                    }\
                    super.onMeasure(widthSpec, heightSpec);\
                }\
            };\
            mControls.setBackgroundColor(0x55000000);\
            mControls.setVisibility(GONE);\
            addView(mControls, LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT);\
            button(Gravity.TOP | Gravity.START, R.drawable.ic_fullscreen_enter,\
                    R.string.custom_tab_side_sheet_maximize, () -> returnFromAlicePip(true));\
            button(Gravity.TOP | Gravity.END, R.drawable.btn_close,\
                    R.string.close, () -> returnFromAlicePip(false));\
            mPlay = button(Gravity.CENTER, R.drawable.ic_play_arrow_white_24dp,\
                    R.string.accessibility_play, () -> togglePlayPause(\
                            mMediaActionsButtonsManager.mPlaybackState != PlaybackState.PLAYING));\
            mBackTen = seekButton(-1, aliceText("后退 10 秒", "Rewind 10 seconds"));\
            mForwardTen = seekButton(1, aliceText("前进 10 秒", "Forward 10 seconds"));\
            mProgress = createProgressBar();\
            updateSeekControls();\
            mControls.addOnLayoutChangeListener((v, l, t, r, b, ol, ot, or, ob) -> {\
                float spacing = Math.min(aliceDp(62), (r - l) * 0.30f);\
                mBackTen.setTranslationX(-spacing);\
                mForwardTen.setTranslationX(spacing);\
                float offset = Math.min(aliceDp(10), (b - t) * 0.5f\
                        - mProgress.getLayoutParams().height - mPlay.getLayoutParams().height * 0.5f);\
                mPlay.setTranslationY(offset);\
                mBackTen.setTranslationY(offset);\
                mForwardTen.setTranslationY(offset);\
            });\
            mArrow = new View(getContext()) {\
                private final Paint mStroke = new Paint(Paint.ANTI_ALIAS_FLAG);\
                private final android.graphics.Path mChevron = new android.graphics.Path();\
\
                @Override\
                protected void onDraw(Canvas canvas) {\
                    canvas.drawColor(0x66000000);\
                    float cx = getWidth() * 0.5f;\
                    float cy = getHeight() * 0.5f;\
                    float dx = mEdge * aliceDp(3);\
                    mStroke.setStyle(Paint.Style.STROKE);\
                    mStroke.setStrokeWidth(aliceDp(3));\
                    mStroke.setStrokeJoin(Paint.Join.ROUND);\
                    mStroke.setStrokeCap(Paint.Cap.ROUND);\
                    mStroke.setColor(0x99FFFFFF);\
                    mChevron.rewind();\
                    mChevron.moveTo(cx + dx, cy - aliceDp(8));\
                    mChevron.lineTo(cx - dx, cy);\
                    mChevron.lineTo(cx + dx, cy + aliceDp(8));\
                    canvas.drawPath(mChevron, mStroke);\
                }\
            };\
            mArrow.setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);\
            mArrow.setVisibility(GONE);\
            addView(mArrow, LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT);\
            setOnClickListener(v -> {\
                if (mEdge != 0) {\
                    settle(false);\
                } else if (mControls.getVisibility() == VISIBLE) {\
                    hideControls();\
                } else if (mAliceOverlay != null && !mAliceReturning && isNativeHandleInitialized()) {\
                    updatePlayButton();\
                    mControls.setVisibility(VISIBLE);\
                    updateProgress();\
                    postDelayed(mHideControls, 3000);\
                }\
            });\
        }\
\
        private Rect videoBounds() {\
            return mEdge == 0 ? mAliceBounds : mSlideBounds;\
        }\
\
        private void moveBehindEdge(Rect full, int side, float cy) {\
            int w = Math.min(aliceDp(23), full.width());\
            int h = Math.min(aliceDp(HANDLE_HEIGHT_DP), full.height());\
            int y = Math.max(mAliceSafe.top, Math.min(mAliceSafe.bottom - h, Math.round(cy - h / 2f)));\
            int x = side < 0 ? mAliceSafe.left : mAliceSafe.right - w;\
            full.offsetTo(side < 0 ? x + w - full.width() : x, y - (full.height() - h) / 2);\
        }\
\
        private void slideTo(Rect full) {\
            int w = full.width();\
            int h = full.height();\
            int limit = Math.max(0, w - aliceDp(23));\
            int left = mAliceSafe.left;\
            int right = mAliceSafe.right;\
            int x = Math.max(left - limit, Math.min(right - w + limit, full.left));\
            int hidden = Math.max(0, Math.max(left - x, x + w - right));\
            int side = hidden == 0 ? 0 : (x < left ? -1 : 1);\
            float fold = (float) hidden / Math.max(1, limit);\
            int visibleHeight = h - Math.round(fold * Math.max(0, h - aliceDp(HANDLE_HEIGHT_DP)));\
            int trim = (h - visibleHeight) / 2;\
            int y = Math.max(mAliceSafe.top, Math.min(mAliceSafe.bottom - visibleHeight, full.top + trim));\
            mSlideBounds.set(x, y - trim, x + w, y - trim + h);\
            int width = Math.min(w - hidden, right - left);\
            int visibleX = Math.max(left, Math.min(right - width, x));\
            if (side != mEdge) {\
                mEdge = side;\
                mArrow.setVisibility(side == 0 ? GONE : VISIBLE);\
                mArrow.invalidate();\
                setContentDescription(side == 0 ? null : aliceText("展开视频悬浮窗", "Expand floating video"));\
                requestLayout();\
            }\
            mFold = fold;\
            mArrow.setAlpha(fold);\
            int blur = aliceDp(2 * Math.round(fold * 6f));\
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && blur != mBlur) {\
                mBlur = blur;\
                mVideo.setRenderEffect(blur == 0 ? null : android.graphics.RenderEffect.createBlurEffect(\
                        blur, blur, android.graphics.Shader.TileMode.CLAMP));\
            }\
            invalidateOutline();\
            invalidate();\
            mVisibleBounds.set(visibleX, y, visibleX + width, y + visibleHeight);\
            if (!mVisibleBounds.equals(mAliceBounds)) setAliceBounds(mVisibleBounds);\
        }\
\
        private void settle(boolean fold) {\
            mStashed = fold;\
            Rect start = new Rect(videoBounds());\
            int side = mEdge != 0 ? mEdge : (start.centerX() < mAliceSafe.centerX() ? -1 : 1);\
            float cy = mAliceBounds.exactCenterY();\
            Rect end = docked(side, cy, start.width());\
            if (fold) moveBehindEdge(end, side, cy);\
            if (start.equals(end)) return;\
            android.animation.RectEvaluator path = new android.animation.RectEvaluator(new Rect());\
            animateAlice(190, a -> slideTo(path.evaluate(a.getAnimatedFraction(), start, end)), null);\
        }\
\
        private View seekButton(int direction, String title) {\
            View button = new View(getContext()) {\
                private final Paint mInk = new Paint(Paint.ANTI_ALIAS_FLAG);\
\
                @Override\
                protected void onDraw(Canvas canvas) {\
                    float unit = getWidth() / 44f;\
                    int save = canvas.save();\
                    canvas.translate(getWidth() / 2f, getHeight() / 2f);\
                    canvas.scale(unit * direction, unit);\
                    mInk.setColor(Color.WHITE);\
                    mInk.setStyle(Paint.Style.STROKE);\
                    mInk.setStrokeWidth(2f);\
                    mInk.setStrokeCap(Paint.Cap.ROUND);\
                    canvas.drawArc(-10, -9, 10, 11, -38, 308, false, mInk);\
                    canvas.drawLine(0, -9, -3, -12, mInk);\
                    canvas.drawLine(0, -9, -3, -6, mInk);\
                    canvas.scale(direction, 1f);\
                    mInk.setTextAlign(Paint.Align.CENTER);\
                    mInk.setStyle(Paint.Style.FILL);\
                    mInk.setTextSize(10f);\
                    mInk.setFakeBoldText(true);\
                    canvas.drawText("10", 0, 5, mInk);\
                    canvas.restoreToCount(save);\
                }\
            };\
            button.setContentDescription(title);\
            button.setOnClickListener(v -> {\
                seekAliceTo(alicePositionMs() + direction * 10000L);\
                removeCallbacks(mHideControls);\
                postDelayed(mHideControls, 3000);\
            });\
            mControls.addView(button, new LayoutParams(aliceDp(44), aliceDp(44), Gravity.CENTER));\
            return button;\
        }\
\
        private ProgressBar createProgressBar() {\
            ProgressBar bar = new ProgressBar(getContext(), null, android.R.attr.progressBarStyleHorizontal) {\
                private final Paint mTrackPaint = new Paint(Paint.ANTI_ALIAS_FLAG);\
\
                @Override\
                protected void onDraw(Canvas canvas) {\
                    float left = getPaddingLeft();\
                    float right = getWidth() - getPaddingRight();\
                    float height = Math.min(aliceDp(4), Math.min(getHeight(), right - left));\
                    if (height <= 0f) return;\
                    float radius = height / 2f;\
                    float top = (getHeight() - height) / 2f;\
                    mTrackPaint.setColor(0x66FFFFFF);\
                    canvas.drawRoundRect(left, top, right, top + height, radius, radius, mTrackPaint);\
                    if (getProgress() == 0) return;\
                    // Draw the fill at its actual length so its moving end stays round.\
                    float width = Math.max(height, (right - left) * getProgress() / getMax());\
                    float start = getLayoutDirection() == LAYOUT_DIRECTION_RTL ? right - width : left;\
                    mTrackPaint.setColor(Color.WHITE);\
                    canvas.drawRoundRect(start, top, start + width, top + height, radius, radius, mTrackPaint);\
                }\
            };\
            bar.setContentDescription(aliceText("播放进度", "Playback position"));\
            bar.setIndeterminate(false);\
            bar.setMax(10000);\
            bar.setPadding(aliceDp(14), 0, aliceDp(14), 0);\
            bar.setBackground(null);\
            mControls.addView(bar, new LayoutParams(LayoutParams.MATCH_PARENT, aliceDp(26), Gravity.BOTTOM));\
            return bar;\
        }\
\
        void updateSeekControls() {\
            int visibility = canAliceSeek() ? VISIBLE : GONE;\
            mBackTen.setVisibility(visibility);\
            mForwardTen.setVisibility(visibility);\
            mProgress.setVisibility(visibility);\
            updateProgress();\
        }\
\
        private void updateProgress() {\
            removeCallbacks(mTickProgress);\
            if (mAliceReturning || mControls.getVisibility() != VISIBLE || !canAliceSeek()) return;\
            long position = alicePositionMs();\
            mProgress.setProgress((int) Math.round((double) position * mProgress.getMax() / mAliceDurationMs));\
            mProgress.invalidate();\
            if (mAlicePlaying && mAliceRate != 0 && position < mAliceDurationMs) {\
                postDelayed(mTickProgress, 150);\
            }\
        }\
\
        private ImageButton button(int gravity, int icon, int title, Runnable action) {\
            ImageButton button = new ImageButton(getContext());\
            button.setBackgroundColor(Color.TRANSPARENT);\
            button.setImageResource(icon);\
            button.setColorFilter(Color.WHITE);\
            button.setContentDescription(getString(title));\
            button.setOnClickListener(v -> action.run());\
            mControls.addView(button, new LayoutParams(aliceDp(44), aliceDp(44), gravity));\
            return button;\
        }\
\
        void hideControls() {\
            removeCallbacks(mHideControls);\
            removeCallbacks(mTickProgress);\
            mControls.setVisibility(GONE);\
        }\
\
        void updatePlayButton() {\
            boolean playing = mMediaActionsButtonsManager.mPlaybackState == PlaybackState.PLAYING;\
            mPlay.setImageResource(playing ? R.drawable.ic_pause_white_24dp\
                    : R.drawable.ic_play_arrow_white_24dp);\
            mPlay.setContentDescription(getString(playing ? R.string.accessibility_pause\
                    : R.string.accessibility_play));\
            mPlay.setVisibility(mMediaActionsButtonsManager.mVisibleActions.contains(\
                    MediaSessionAction.PLAY) ? VISIBLE : GONE);\
        }\
\
        private void startDrag(MotionEvent event, int index) {\
            // Raw coordinates for any pointer, including on Android versions before Q.\
            mDownX = event.getRawX() + (event.getX(index) - event.getX());\
            mDownY = event.getRawY() + (event.getY(index) - event.getY());\
            mDownBounds.set(videoBounds());\
            mDownFold = mFold;\
            mDownSide = mEdge;\
            mMoved = false;\
            int corner = Math.min(aliceDp(24), Math.min(getWidth(), getHeight()) / 3);\
            float x = event.getX(index);\
            float y = event.getY(index);\
            mCornerResize = mEdge == 0 && !mPinched\
                    && Math.min(x, getWidth() - x) < corner\
                    && Math.min(y, getHeight() - y) < corner;\
            if (mCornerResize) {\
                // Anchor the opposite corner. A tap still belongs to the button under it.\
                mAnchorX = x < getWidth() / 2f ? 1f : 0f;\
                mAnchorY = y < getHeight() / 2f ? 1f : 0f;\
                mResizeWidth = mDownBounds.width();\
            }\
        }\
\
        private boolean isResizing() {\
            return mPinchSpan > 0f || (mCornerResize && mMoved);\
        }\
\
        private void resize(float x, float y, float width) {\
            mResizeWidth = aliceFloatingWidth(width);\
            placeAliceWindow(mVisibleBounds, x, y, mAnchorX, mAnchorY, mResizeWidth);\
            if (!mVisibleBounds.equals(mAliceBounds)) setAliceBounds(mVisibleBounds);\
        }\
\
        private void resizeCorner(float dx, float dy) {\
            // Project each screen-space delta onto the video diagonal.\
            float ratio = aliceVideoRatio();\
            float outwardX = mAnchorX == 0f ? dx : -dx;\
            float outwardY = mAnchorY == 0f ? dy : -dy;\
            float dw = (outwardX * ratio + outwardY) * ratio / (ratio * ratio + 1f);\
            resize(mAnchorX == 0f ? mDownBounds.left : mDownBounds.right,\
                    mAnchorY == 0f ? mDownBounds.top : mDownBounds.bottom, mResizeWidth + dw);\
        }\
\
        private void pinch(MotionEvent event, int lifted) {\
            if (event.getPointerCount() - (lifted >= 0 ? 1 : 0) != 2) return;\
            if (!mPinched) {\
                mPinched = true;\
                mCornerResize = false;\
                hideControls();\
            }\
            if (mEdge != 0) return;\
            // The window moves under the fingers. Keep the midpoint in screen coordinates.\
            int a = lifted == 0 ? 1 : 0;\
            int b = lifted == 0 || lifted == 1 ? 2 : 1;\
            float dx = event.getX(b) - event.getX(a);\
            float dy = event.getY(b) - event.getY(a);\
            float x = event.getRawX() + (event.getX(a) - event.getX()) + dx * 0.5f;\
            float y = event.getRawY() + (event.getY(a) - event.getY()) + dy * 0.5f;\
            float span = Math.max(aliceDp(8), (float) Math.hypot(dx, dy));\
            if (mPinchSpan == 0f || event.getActionMasked() != MotionEvent.ACTION_MOVE) {\
                mPinchSpan = span;\
                mResizeWidth = mAliceBounds.width();\
                mAnchorX = (x - mAliceBounds.left) / mResizeWidth;\
                mAnchorY = (y - mAliceBounds.top) / mAliceBounds.height();\
                return;\
            }\
            // Retain subpixel motion and reverse immediately at either size limit.\
            resize(x, y, mResizeWidth * span / mPinchSpan);\
            mPinchSpan = span;\
        }\
\
        private void endResize() {\
            boolean resizing = isResizing();\
            mCornerResize = false;\
            mPinchSpan = 0f;\
            if (!resizing) return;\
            WindowManager manager = mAliceOverlay;\
            if (manager != null) updateShadow(manager);\
            requestLayout();\
            invalidate();\
        }\
\
        @Override\
        public boolean onInterceptTouchEvent(MotionEvent event) {\
            if (mAliceOverlay == null || !mAliceStarted || isOpening() || mAliceReturning) return true;\
            int action = event.getActionMasked();\
            if (action == MotionEvent.ACTION_DOWN) {\
                endResize();\
                refreshDisplay();\
                mInterrupted = mAliceMotion != null;\
                cancelAliceMotion();\
                mPinched = false;\
                startDrag(event, 0);\
                return mInterrupted || mEdge != 0 || mControls.getVisibility() != VISIBLE;\
            }\
            // A gesture can start on a button. Take over on the first drag frame.\
            if (action == MotionEvent.ACTION_MOVE) {\
                drag(event);\
                return mMoved;\
            }\
            if (action == MotionEvent.ACTION_POINTER_DOWN) {\
                pinch(event, -1);\
                return true;\
            }\
            return false;\
        }\
\
        private void drag(MotionEvent event) {\
            float dx = event.getRawX() - mDownX;\
            float dy = event.getRawY() - mDownY;\
            int slop = mInterrupted ? 1 : (mDownSide != 0 ? aliceDp(3)\
                    : ViewConfiguration.get(getContext()).getScaledTouchSlop());\
            if (!mMoved && Math.hypot(dx, dy) < slop) return;\
            if (!mMoved) hideControls();\
            mMoved = true;\
            if (mCornerResize) {\
                mDownX = event.getRawX();\
                mDownY = event.getRawY();\
                resizeCorner(dx, dy);\
                return;\
            }\
            // Uncover the hidden width over a short inward pull. After that the whole\
            // window follows the finger 1:1. Reversing follows exactly the same path.\
            float inward = -mDownSide * dx;\
            if (inward > 0f) {\
                float hidden = mDownFold * Math.max(0, mDownBounds.width() - aliceDp(23));\
                float pull = aliceDp(56);\
                dx -= mDownSide * Math.max(0f, hidden - pull) * Math.min(1f, inward / pull);\
            }\
            mDragBounds.set(mDownBounds);\
            mDragBounds.offset(Math.round(dx), Math.round(dy));\
            slideTo(mDragBounds);\
        }\
\
        private boolean shouldStash(MotionEvent event) {\
            if (mPinched || mEdge == 0) return false;\
            // Preserve a stashed handle during vertical drags, but let a short inward pull open it.\
            if (mStashed && mDownSide == mEdge) return mFold >= 0.8f;\
            float x = event.getRawX();\
            float gap = mEdge < 0 ? x - mAliceSafe.left : mAliceSafe.right - x;\
            float outward = (x - mDownX) * mEdge;\
            float vertical = Math.abs(event.getRawY() - mDownY);\
            return mFold >= 0.55f && gap <= aliceDp(52)\
                    && outward >= Math.max(aliceDp(44), vertical * 0.65f);\
        }\
\
        @Override\
        public boolean onTouchEvent(MotionEvent event) {\
            if (mAliceOverlay == null || !mAliceStarted || isOpening() || mAliceReturning) return false;\
            switch (event.getActionMasked()) {\
                case MotionEvent.ACTION_POINTER_DOWN:\
                    pinch(event, -1);\
                    break;\
                case MotionEvent.ACTION_POINTER_UP:\
                    if (event.getPointerCount() == 2) {\
                        endResize();\
                        mInterrupted = false;\
                        startDrag(event, 1 - event.getActionIndex());\
                    } else {\
                        // Re-anchor if a third finger leaves a different pair on screen.\
                        pinch(event, event.getActionIndex());\
                    }\
                    break;\
                case MotionEvent.ACTION_MOVE:\
                    if (event.getPointerCount() > 1) pinch(event, -1);\
                    else drag(event);\
                    break;\
                case MotionEvent.ACTION_CANCEL:\
                    endResize();\
                    settle(mStashed && mDownSide == mEdge);\
                    break;\
                case MotionEvent.ACTION_UP:\
                    if (!mPinched || mMoved) drag(event);\
                    endResize();\
                    if (!mMoved && !mPinched) {\
                        boolean handle = mEdge != 0;\
                        performClick();\
                        if (!handle) settle(false);\
                        break;\
                    }\
                    settle(shouldStash(event));\
                    break;\
                default:\
                    break;\
            }\
            return true;\
        }\
    }\
    // Alice patch end 0114
' "$path1"
