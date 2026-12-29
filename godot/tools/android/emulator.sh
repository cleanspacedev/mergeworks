#!/bin/bash
# Starts a pretend phone (Linux with KVM), installs the test app and checks that it plays:
#   bash tools/android/emulator.sh MergeWorks-test.apk folder-for-pictures
set -euo pipefail
apk=$1 out=$2
sdk=${ANDROID_HOME:?}
app=com.mergeworks.mergeworks.test
adb=$sdk/platform-tools/adb
image="system-images;android-34;google_apis;x86_64"
mkdir -p "$out"
sudo chmod 666 /dev/kvm
tools=$(ls -d "$sdk"/cmdline-tools/*/bin | tail -1)
"$tools/sdkmanager" --install emulator "$image" < /dev/null > "$out/sdk.log" 2>&1 || { tail -20 "$out/sdk.log"; exit 1; }
echo no | "$tools/avdmanager" create avd -n phone -k "$image" -d pixel_6 --force > /dev/null
"$sdk/emulator/emulator" -avd phone -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -memory 4096 -cores 4 > "$out/emulator.log" 2>&1 &
trap '"$adb" emu kill >/dev/null 2>&1 || true' EXIT
timeout 300 "$adb" wait-for-device shell 'while [ -z "$(getprop sys.boot_completed)" ]; do sleep 1; done'
"$adb" shell settings put global window_animation_scale 0
"$adb" install "$apk"
pic() { "$adb" exec-out screencap -p > "$out/$1.png"; echo "picture $1"; }
alive() { "$adb" shell pidof "$app" > /dev/null || { echo "The game isn't running after: $1" >&2; "$adb" logcat -d > "$out/logcat.txt"; grep -E "godot|AndroidRuntime|DEBUG  |libc  " "$out/logcat.txt" | tail -80; exit 1; }; }
"$adb" logcat -c
"$adb" shell am start -W -n "$app/com.godot.game.GodotAppLauncher"
for i in $(seq 1 30); do sleep 3; alive "starting"; "$adb" shell run-as "$app" ls files 2>/dev/null | grep -q save.json && break; "$adb" logcat -d | grep -q "godot.*OpenGL API\|godot.*Vulkan" && [ "$i" -gt 12 ] && break; done
sleep 15; pic 1-start; alive "the first minute"
size=$("$adb" shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1); w=${size%x*} h=${size#*x}; echo "screen $size"
"$adb" shell input swipe $((w / 2)) $((h * 45 / 100)) $((w * 7 / 10)) $((h * 45 / 100)) 900; sleep 6; pic 2-drag; alive "a drag across the table"
"$adb" shell input keyevent BACK; sleep 5
if "$adb" shell pidof "$app" > /dev/null; then echo "Back didn't leave the game"; else echo "Back left the game, as it should"; fi
"$adb" shell am start -W -n "$app/com.godot.game.GodotAppLauncher"; sleep 30; pic 3-again; alive "coming back"
"$adb" shell input keyevent HOME; sleep 4; "$adb" shell am start -W -n "$app/com.godot.game.GodotAppLauncher"; sleep 8; pic 4-from-home; alive "returning from the home screen"
"$adb" logcat -d > "$out/logcat.txt"
echo "--- what the game said"
grep -E " godot|MWAndroid|BillingClient|AndroidRuntime|FATAL" "$out/logcat.txt" | cut -c1-220 | head -120
if grep -E "SCRIPT ERROR|FATAL EXCEPTION|signal 11" "$out/logcat.txt"; then exit 1; fi
