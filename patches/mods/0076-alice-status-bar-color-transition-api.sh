#!/bin/bash
# 通用状态栏颜色过渡接口：Activity 级共享当前状态栏颜色与动画状态。

set -e

path1="chrome/android/java/src/org/chromium/chrome/browser/ui/system/StatusBarColorController.java"

# 检测是否已应用
if grep -q 'Alice patch start 0076' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

sed -i '$d' "$path1"
sed -e 's/^public final class/public static final class/' \
    -e '/^$/!s/^/    /' <<'ALICE_EOF' >> "$path1"
// Alice patch start 0076
@NullMarked
public final class AliceStatusBarColorTransitionController {
    /** Receives every intermediate color. */
    public interface Observer {
        void onColorChanged(@ColorInt int color);
    }

    private static final Map<Activity, WeakReference<AliceStatusBarColorTransitionController>>
            sControllers = new WeakHashMap<>();

    private final List<Observer> mObservers = new ArrayList<>();
    private @Nullable ValueAnimator mAnimator;
    private @ColorInt int mCurrentColor = Color.TRANSPARENT;
    private @ColorInt int mTargetColor = Color.TRANSPARENT;
    private int mGeneration;
    private boolean mHasColor;
    private boolean mOverrideActive;
    private boolean mTransientOverride;
    private int mCurrentToken;
    private int mNextToken;

    private AliceStatusBarColorTransitionController() {}

    /** Returns the Activity-scoped controller. */
    public static AliceStatusBarColorTransitionController forActivity(Activity activity) {
        synchronized (sControllers) {
            WeakReference<AliceStatusBarColorTransitionController> reference =
                    sControllers.get(activity);
            AliceStatusBarColorTransitionController controller =
                    reference == null ? null : reference.get();
            if (controller == null) {
                controller = new AliceStatusBarColorTransitionController();
                sControllers.put(activity, new WeakReference<>(controller));
            }
            return controller;
        }
    }

    /** Releases the controller and all observers for the Activity. */
    public static void releaseForActivity(Activity activity) {
        synchronized (sControllers) {
            WeakReference<AliceStatusBarColorTransitionController> reference =
                    sControllers.remove(activity);
            AliceStatusBarColorTransitionController controller =
                    reference == null ? null : reference.get();
            if (controller != null) controller.destroy();
        }
    }

    public void addObserver(Observer observer) {
        if (mObservers.contains(observer)) return;
        mObservers.add(observer);
        if (mHasColor) observer.onColorChanged(mCurrentColor);
    }

    public void removeObserver(Observer observer) {
        mObservers.remove(observer);
    }

    /** Animates from the current color to {@code targetColor}. */
    public int animateTo(@ColorInt int targetColor, long durationMs) {
        return animateTo(null, targetColor, durationMs, null);
    }

    /**
     * Starts a new transition from an optional explicit start color.
     *
     * <p>When {@code startColor} is null, the current rendered color is used. A new call always
     * interrupts the previous transition.
     */
    public int animateTo(
            @Nullable Integer startColor, @ColorInt int targetColor, long durationMs) {
        return animateTo(startColor, targetColor, durationMs, null);
    }

    /**
     * Starts a new transition with an optional interpolator.
     *
     * <p>When {@code interpolator} is null, the emphasized interpolator is used.
     */
    public int animateTo(
            @Nullable Integer startColor,
            @ColorInt int targetColor,
            long durationMs,
            @Nullable TimeInterpolator interpolator) {
        int token = ++mNextToken;
        mCurrentToken = token;
        mOverrideActive = true;
        mTransientOverride = durationMs <= 0;
        if (startColor != null) {
            cancelAnimator();
            mCurrentColor = startColor;
            mHasColor = true;
            notifyObservers();
        }

        if (!mHasColor) {
            mCurrentColor = targetColor;
            mTargetColor = targetColor;
            mHasColor = true;
        }

        if (durationMs <= 0 || mCurrentColor == targetColor) {
            cancelAnimator();
            mCurrentColor = targetColor;
            mTargetColor = targetColor;
            mHasColor = true;
            notifyObservers();
            return token;
        }

        cancelAnimator();
        int generation = ++mGeneration;
        int fromColor = mCurrentColor;
        mTargetColor = targetColor;
        ValueAnimator animator = ValueAnimator.ofFloat(0f, 1f);
        animator.setDuration(durationMs);
        animator.setInterpolator(
                interpolator != null ? interpolator : Interpolators.EMPHASIZED);
        animator.addUpdateListener(
                animation -> {
                    if (generation != mGeneration) return;
                    mCurrentColor =
                            ColorUtils.blendColorsOklab(
                                    fromColor,
                                    targetColor,
                                    animation.getAnimatedFraction());
                    notifyObservers();
                });
        mAnimator = animator;
        animator.start();
        return token;
    }

    /** Releases the status bar override owned by {@code token}. */
    public void clearOverride(int token) {
        if (token != mCurrentToken) return;
        cancelAnimator();
        mOverrideActive = false;
        mTransientOverride = false;
        notifyObservers();
    }

    public @ColorInt int getCurrentColor() {
        return mCurrentColor;
    }

    public boolean hasColor() {
        return mHasColor;
    }

    public boolean isOverriding() {
        return mOverrideActive;
    }

    /** Whether the current override is a transient, frame-driven color update. */
    public boolean isTransientOverride() {
        return mTransientOverride;
    }

    private void cancelAnimator() {
        mGeneration++;
        if (mAnimator != null) {
            mAnimator.cancel();
            mAnimator = null;
        }
    }

    private void notifyObservers() {
        for (Observer observer : mObservers) {
            observer.onColorChanged(mCurrentColor);
        }
    }

    private void destroy() {
        cancelAnimator();
        mObservers.clear();
        mHasColor = false;
        mOverrideActive = false;
        mTransientOverride = false;
        mCurrentToken = 0;
        mCurrentColor = Color.TRANSPARENT;
        mTargetColor = Color.TRANSPARENT;
    }
}
// Alice patch end 0076
ALICE_EOF
printf '}\n' >> "$path1"

sed -i '/^import android.animation.ValueAnimator;$/i\
// Alice patch start 0076\
import android.animation.TimeInterpolator;\
// Alice patch end 0076' "$path1"

sed -i '/^import java.util.Map;$/i\
// Alice patch start 0076\
import java.lang.ref.WeakReference;\
import java.util.ArrayList;\
import java.util.List;\
// Alice patch end 0076' "$path1"
