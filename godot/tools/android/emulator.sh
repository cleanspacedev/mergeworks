#!/bin/bash
# Starts a pretend phone (Linux with KVM), installs the test app and checks that it plays:
#   bash tools/android/emulator.sh MergeWorks-test.apk folder-for-pictures
# What it saw is told in words too (look.py), because the log is easier to reach than the pictures.
set -euo pipefail
apk=$1 out=$2
sdk=${ANDROID_HOME:?}
app=com.mergeworks.mergeworks.test
adb=$sdk/platform-tools/adb
image="system-images;android-${ANDROID_API:-34};google_apis;x86_64"
export ANDROID_AVD_HOME=${RUNNER_TEMP:-/tmp}/avd
mkdir -p "$out" "$ANDROID_AVD_HOME"
sudo chmod 666 /dev/kvm
tools=$(ls -d "$sdk"/cmdline-tools/*/bin | tail -1)
"$tools/sdkmanager" --install emulator "$image" < /dev/null > "$out/sdk.log" 2>&1 || { tail -20 "$out/sdk.log"; exit 1; }
echo no | "$tools/avdmanager" create avd -n phone -k "$image" -d pixel_6 --force > "$out/avd.log" 2>&1 || { cat "$out/avd.log"; exit 1; }
"$sdk/emulator/emulator" -avd phone -no-window -no-audio -no-boot-anim -no-snapshot -no-metrics -gpu swiftshader_indirect -memory 4096 -cores 4 > "$out/emulator.log" 2>&1 &
pid=$!
trap '"$adb" emu kill >/dev/null 2>&1 || true' EXIT
for i in $(seq 1 200); do
  kill -0 $pid 2>/dev/null || { echo "The pretend phone stopped:"; tail -30 "$out/emulator.log"; exit 1; }
  [ "$("$adb" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
  [ "$i" = 200 ] && { echo "The pretend phone never finished starting:"; tail -30 "$out/emulator.log"; exit 1; }
  sleep 2
done
echo "phone started after $((i * 2)) seconds"
"$adb" root > /dev/null; sleep 3; "$adb" wait-for-device
"$adb" shell settings put secure immersive_mode_confirmations confirmed   # no "you're in full screen" note over the game
"$adb" shell wm size 540x1200; "$adb" shell wm density 210                 # drawn without a graphics chip, so keep it small
"$adb" install "$apk" | tail -1
log() { "$adb" logcat -d > "$out/logcat.txt"; grep -E " godot|MWAndroid|BillingClient: [^\tjT]|E AndroidRuntime|FATAL|DEBUG  " "$out/logcat.txt" | cut -c1-240 | head -"${1:-60}"; }
pic() { "$adb" exec-out screencap -p > "$out/$1.png"; python3 tools/android/look.py "$out/$1.png"; }
save() { "$adb" shell cat "/data/data/$app/files/save.json" 2>/dev/null || true; }
number() { save | python3 -c "import json,sys; t=sys.stdin.read(); print(json.loads(t).get('$1', 'none') if t else 'no save')"; }
alive() { "$adb" shell pidof "$app" > /dev/null || { echo "The game isn't running after: $1" >&2; log 40; echo "--- why it stopped"; grep -iE "fatal signal|F DEBUG|tombstone|lowmemory|lmkd|(ActivityManager|ActivityTaskManager|WindowManager).*mergeworks|onBack|Force quit|onGodotForceQuit|OnBackInvoked" "$out/logcat.txt" | cut -c1-260 | tail -45; exit 1; }; }
open() { "$adb" shell am start -W -n "$app/com.godot.game.GodotAppLauncher" | grep -E "Status|TotalTime|Error" || true; }
"$adb" logcat -c
open
for i in $(seq 1 40); do sleep 2; alive "starting"; [ "$(number v)" = 2 ] && break; done
echo "first save after about $((i * 2)) seconds"; sleep 15
for i in $(seq 1 40); do pic 1-start > "$out/look.txt" && break; alive "waiting for the first picture"; [ "$i" = 40 ] && { cat "$out/look.txt"; echo "The screen stayed empty" >&2; log 100; exit 1; }; sleep 3; done
sleep 20; pic 1-start; alive "the first minute"
size=$("$adb" shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1); echo "screen $size, merges so far $(number merges)"
# The first table always holds a merge: make it
python3 tools/android/touch.py "$adb" "$size" "$app"
echo "merges after playing $(number merges)"; pic 2-played; alive "playing"
[ "$(number merges)" -gt 0 ] || { echo "No touch merged anything" >&2; log 60; exit 1; }
w=${size%x*} h=${size#*x}
shop() { "$adb" shell input tap $((w * 745 / 1000)) $((h - w * 75 / 1080)); sleep 12; }
# A window about something new can come up over the table first, and then the tap only closes that
open_shop() {
  for i in 1 2 3; do shop; pic "$1" | tee "$out/shop.txt"; alive "opening the shop"; grep -qE "table squares 7[0-9]%, gold 0%" "$out/shop.txt" && return; done
  echo "The shop didn't open" >&2; log 60; exit 1
}
open_shop 3-shop
"$adb" shell input keyevent BACK; sleep 8; pic 4-shop-closed; alive "Back with the shop open, which should only close the shop"
# The same again from a table where the merge finds something new, so its window comes first
"$adb" shell am force-stop "$app"; python3 tools/android/touch.py "$adb" "$size" "$app" prepare; open; sleep 25
python3 tools/android/touch.py "$adb" "$size" "$app"; pic 5-new-relic; alive "a new relic"
shop; pic 6-window-closed; open_shop 7-shop
"$adb" shell input keyevent BACK; sleep 8; pic 8-shop-closed; alive "Back in the shop after a new relic"
"$adb" shell input keyevent BACK; sleep 5
if "$adb" shell pidof "$app" > /dev/null; then echo "Back: still running"; else echo "Back: left the game"; fi
before=$(number merges); open; sleep 25; pic 9-again; alive "coming back"
[ "$(number merges)" = "$before" ] && echo "progress kept: $before merges"
"$adb" shell input keyevent HOME; sleep 4; open; sleep 6; pic 10-from-home; alive "returning from the home screen"
echo "--- Android's own backup"
{
  "$adb" shell bmgr enable true
  "$adb" shell bmgr transport com.android.localtransport/.LocalTransport
  "$adb" shell settings put secure backup_local_transport_parameters is_encrypted=true
  "$adb" shell bmgr backupnow "$app" | tail -3
  "$adb" shell pm clear "$app" > /dev/null; echo "after clearing: $(number merges)"
  "$adb" shell bmgr restore 1 "$app" | tail -2; sleep 3
  echo "after restoring: $(number merges)"
} || true
echo "--- what the game said"; log 90
if grep -E "SCRIPT ERROR|FATAL EXCEPTION|signal 11" "$out/logcat.txt"; then exit 1; fi
