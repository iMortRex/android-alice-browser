#!/bin/bash
set -e

# ---------- 音效 ----------
play_sound() {
    if [ -z "${PULSE_SERVER:-}" ] && [ -S /mnt/wslg/PulseServer ]; then
        export PULSE_SERVER=unix:/mnt/wslg/PulseServer
    fi
    pactl set-sink-volume @DEFAULT_SINK@ 200% 2>/dev/null || true
    if paplay "$1" 2>/dev/null; then
        pactl set-sink-volume @DEFAULT_SINK@ 100% 2>/dev/null || true
        return 0
    fi
    pactl set-sink-volume @DEFAULT_SINK@ 100% 2>/dev/null || true

    local windows_sound
    if command -v powershell.exe >/dev/null 2>&1 && command -v wslpath >/dev/null 2>&1; then
        windows_sound=$(wslpath -w "$1" 2>/dev/null) || windows_sound=""
        if [ -n "$windows_sound" ] && ALICE_SOUND_FILE="$windows_sound" \
            powershell.exe -NoProfile -NonInteractive -Command \
            '$player = New-Object System.Media.SoundPlayer $env:ALICE_SOUND_FILE; $player.PlaySync()'; then
            return 0
        fi
    fi
}

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CHROMIUM="$SCRIPT_DIR/chromium/src"

# 确保 depot_tools 在 PATH
export PATH="$SCRIPT_DIR/depot_tools:$PATH"

# 进入 Chromium 源码
cd "$CHROMIUM"

# 清理异常退出后遗留的 Git 索引锁。
ALICE_GIT_INDEX_LOCK="$CHROMIUM/.git/index.lock"
if [[ -e "$ALICE_GIT_INDEX_LOCK" ]]; then
    if command -v lsof >/dev/null 2>&1; then
        ALICE_GIT_LOCK_IN_USE=0
        lsof -- "$ALICE_GIT_INDEX_LOCK" >/dev/null 2>&1 && ALICE_GIT_LOCK_IN_USE=1
    else
        ALICE_GIT_LOCK_IN_USE=0
        pgrep -x git >/dev/null 2>&1 && ALICE_GIT_LOCK_IN_USE=1
    fi
    if [[ "$ALICE_GIT_LOCK_IN_USE" -eq 0 ]]; then
        echo "=== 清理残留 Git 索引锁 ==="
        rm -f -- "$ALICE_GIT_INDEX_LOCK"
    fi
fi

# 恢复干净（撤销上次所有 patch 和 mod 的修改）
echo "=== 恢复工作区 ==="
"$SCRIPT_DIR/restore-paths.sh" --all alice-state-00

source "$CHROMIUM/chrome/VERSION"
export VERSION="$MAJOR.$MINOR.$BUILD.$PATCH"
# 应用 patch.sh
# if [ -f "$SCRIPT_DIR/common.sh" ]; then
#     echo "=== 应用 common.sh ==="
#     source "$SCRIPT_DIR/common.sh" || exit 1
# fi
# if [ -f "$SCRIPT_DIR/patch.sh" ]; then
#     echo "=== 应用 patch.sh ==="
#     source "$SCRIPT_DIR/patch.sh" || exit 1
# fi
source "$SCRIPT_DIR/alice-patch.sh" || exit 1

# GN 构建兜底
mkdir -p out/Default out/tmp out/Release
GEN_REQUIRED=0
if [ ! -f out/Default/args.gn ] || [ ! -f out/Default/build.ninja ]; then
    GEN_REQUIRED=1
fi

if [ "$GEN_REQUIRED" -eq 1 ]; then
    echo "=== 初始化 GN 构建目录 ==="
    cp "$SCRIPT_DIR/args.gn" out/Default/args.gn
    sed -i 's/target_cpu = "arm"/target_cpu = "arm64"/' out/Default/args.gn
    printf '\ntreat_warnings_as_errors = false\n' >> out/Default/args.gn
    gn gen out/Default || {
        echo "错误：gn gen 失败"
        exit 1
    }
fi

# 增量编译
echo "=== 增量编译 ==="
ARGS_GN="out/Default/args.gn"
if ! grep -q '^target_cpu = "arm64"$' "$ARGS_GN"; then
    if grep -q '^target_cpu =' "$ARGS_GN"; then
        sed -i 's/^target_cpu = .*/target_cpu = "arm64"/' "$ARGS_GN"
    else
        printf 'target_cpu = "arm64"\n' >> "$ARGS_GN"
    fi
fi
PKG='chrome_public_manifest_package = "io.github.imortrex.alice.browser"'
if ! grep -qFx "$PKG" "$ARGS_GN"; then
    sed -i "s|^chrome_public_manifest_package = .*|$PKG|" "$ARGS_GN"
fi
if ! autoninja -C out/Default chrome_public_apk; then
    play_sound "/mnt/c/Windows/Media/Windows Critical Stop.wav"
    exit 1
fi

# ========== 签名 ==========
echo "=== 签名 ==="
source "$SCRIPT_DIR/common.sh"
APK="$CHROMIUM/out/Default/apks/ChromePublic.apk"

# 确保 keys 存在
if [ ! -f "$SCRIPT_DIR/keys/test.jks" ] || [ ! -f "$SCRIPT_DIR/keys/local.properties" ]; then
    echo "keys 不存在，从备份恢复..."
    mkdir -p "$SCRIPT_DIR/keys"
    cp ~/keys/test.jks "$SCRIPT_DIR/keys/" 2>/dev/null || {
        echo "错误：找不到 ~/keys/test.jks"
        exit 1
    }
    cp ~/keys/local.properties "$SCRIPT_DIR/keys/" 2>/dev/null || {
        echo "错误：找不到 ~/keys/local.properties"
        exit 1
    }
fi

# 设置签名环境
export PATH=$CHROMIUM/third_party/jdk/current/bin/:$PATH
export ANDROID_HOME=$CHROMIUM/third_party/android_sdk/public

mkdir -p out/Release
SIGNED_APK="out/Release/$VERSION-arm64-v8a.apk"
sign_apk "$APK" "$SIGNED_APK"
echo "已签名: $SIGNED_APK"

# 找 APK
APK="$CHROMIUM/$SIGNED_APK"
if [ -f "$APK" ]; then
    echo ""
    echo "=== 编译成功 ==="
    echo $(date +"%Y-%m-%d %H:%M:%S")
    echo "手动安装指令:"
    echo "adb.exe -d install -r $APK"
    echo "正在安装"
    adb.exe -d install -r "$APK"
    echo "安装完成"
    play_sound "/mnt/c/Windows/Media/Windows Unlock.wav"
else
    echo "编译失败：找不到 APK"
    play_sound "/mnt/c/Windows/Media/Windows Critical Stop.wav"
    exit 1
fi
