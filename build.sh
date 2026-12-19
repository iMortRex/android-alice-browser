#!/bin/bash
source common.sh
set_keys
install_deps
sudo dpkg --add-architecture i386; sudo apt-get update; sudo apt-get install -y libgcc-s1:i386

fetch_chromium
sync_chromium
python3 "$SCRIPT_DIR/vanadium/tools/common/apply_subprojects_patches.py" \
    --base_patch_dir "$SCRIPT_DIR/vanadium/subprojects_patches" \
    --src_dir "$SCRIPT_DIR/chromium/src" || exit 1
./build/install-build-deps.sh --no-prompt

"$SCRIPT_DIR/alice-snapshot.sh" -td alice-state-00
source $SCRIPT_DIR/patch.sh
cp $SCRIPT_DIR/args.gn out/Default/args.gn
sed -i 's/target_cpu = "arm"/target_cpu = "arm64"/' out/Default/args.gn
gn gen out/Default # gn args out/Default; echo 'treat_warnings_as_errors = false' >> out/Default/args.gn
mkdir -p out/tmp out/Release

# autoninja -C out/Default chrome_public_apk
# mv $(find out/Default/apks -name 'Chrome*.apk') out/tmp/$VERSION-armeabi-v7a.apk
autoninja -C out/Default chrome_public_apk chrome_public_bundle
mv $(find out/Default/apks -name 'Chrome*.apk') out/tmp/$VERSION-arm64-v8a.apk
mv $(find out/Default/apks -name 'Chrome*.aab') out/tmp/$VERSION-arm64-v8a.aab

export PATH=$PWD/third_party/jdk/current/bin/:$PATH
export ANDROID_HOME=$PWD/third_party/android_sdk/public
# sign_apk out/tmp/$VERSION-armeabi-v7a.apk out/Release/$VERSION-armeabi-v7a.apk
sign_apk out/tmp/$VERSION-arm64-v8a.apk out/Release/$VERSION-arm64-v8a.apk
sign_aab out/tmp/$VERSION-arm64-v8a.aab out/Release/$VERSION-arm64-v8a.aab
# rm -rf $SCRIPT_DIR/keys
