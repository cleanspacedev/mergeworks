#!/bin/bash
# Builds MergeWorks for Android, on a Mac (Codemagic) or on Linux.
#
#   bash tools/android/build.sh test    build/android/MergeWorks-test.apk, to install on a phone by hand
#   bash tools/android/build.sh play    build/android/MergeWorks.aab, for Google Play
#
# "play" signs with the upload key that Codemagic hands over (CM_KEYSTORE_PATH, CM_KEYSTORE_PASSWORD,
# CM_KEY_ALIAS, CM_KEY_PASSWORD). "test" makes a key for that one build and throws it away.
# Needs a Java 17 JDK (JAVA_HOME) and the Android SDK (ANDROID_HOME).
set -euo pipefail
kind=${1:?test or play}
cd "$(dirname "$0")/../.."
version=4.8
full=$version-stable
url=https://github.com/godotengine/godot-builds/releases/download/$full
sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:?the Android SDK is missing}}
cache=${GODOT_CACHE:-$HOME/godot-ci/$full}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$cache" build/android

if [ "$(uname)" = Darwin ]; then
  file=Godot_v${full}_macos.arm64.zip
  sum=3df1db4f3b3ecfaf9d759166e3129881a3cf88e3c2ad9190cbd6d7831c42826aa13aa468e71d83c27368c6fabd0f5689b6902ce3ce350e60a04ac081ae8991b5
  godot=$cache/Godot.app/Contents/MacOS/Godot
  data="$HOME/Library/Application Support/Godot"
  settings=$data
else
  file=Godot_v${full}_linux.x86_64.zip
  sum=3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b
  godot=$cache/Godot_v${full}_linux.x86_64
  data=$HOME/.local/share/godot
  settings=$HOME/.config/godot
fi
check() { echo "$1  $2" | shasum -a 512 -c - >/dev/null || { echo "$2 isn't the file it should be" >&2; exit 1; }; }
if [ ! -f "$godot" ]; then
  curl -fsSL --retry 5 -o "$work/godot.zip" "$url/$file"
  check "$sum" "$work/godot.zip"
  if [ "$(uname)" = Darwin ]; then ditto -x -k "$work/godot.zip" "$cache"; else unzip -q "$work/godot.zip" -d "$cache"; fi
fi
if [ ! -f "$cache/android_source.zip" ]; then
  curl -fsSL --retry 5 -o "$work/templates.tpz" "$url/Godot_v${full}_export_templates.tpz"
  check 1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307 "$work/templates.tpz"
  unzip -qoj "$work/templates.tpz" templates/android_source.zip -d "$cache"
fi
"$godot" --version

# The parts of the Android SDK this Godot builds with, when the machine doesn't have them yet
if [ ! -d "$sdk/platforms/android-36" ] || [ ! -d "$sdk/build-tools/36.1.0" ]; then
  manager=$(ls -d "$sdk"/cmdline-tools/*/bin/sdkmanager 2>/dev/null | tail -1)
  "${manager:-sdkmanager}" --sdk_root="$sdk" --install "platforms;android-36" "build-tools;36.1.0" < /dev/null > "$work/sdk.log" 2>&1 || true
  [ -d "$sdk/platforms/android-36" ] || { tr '\r' '\n' < "$work/sdk.log" | tail -20; echo "Android's own building parts are missing" >&2; exit 1; }
fi

# Godot looks for these two in its editor settings
mkdir -p "$settings" "$data/export_templates/$version.stable"
printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/java_sdk_path = "%s"\nexport/android/android_sdk_path = "%s"\n' "$JAVA_HOME" "$sdk" > "$settings/editor_settings-$version.tres"
cp "$cache/android_source.zip" "$data/export_templates/$version.stable/"
printf '%s' "$version.stable" > "$data/export_templates/$version.stable/version.txt"

if [ "$kind" = play ]; then
  [ -f "${CM_KEYSTORE_PATH:-}" ] || { echo "There is no upload key. Add it in Codemagic: codemagic.yaml settings > Code signing identities > Android keystores, with the reference name mergeworks_upload." >&2; exit 1; }
  [ "$CM_KEYSTORE_PASSWORD" = "$CM_KEY_PASSWORD" ] || { echo "Godot needs the keystore and its key to have the same password." >&2; exit 1; }
  preset=Android out=build/android/MergeWorks.aab
else
  export CM_KEYSTORE_PATH=$work/test.keystore CM_KEYSTORE_PASSWORD=throwaway CM_KEY_ALIAS=test
  "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$CM_KEYSTORE_PATH" -storepass throwaway -alias test -keyalg RSA -keysize 2048 -validity 3650 -dname "CN=MergeWorks test" 2>/dev/null
  preset="Android test" out=build/android/MergeWorks-test.apk
fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$CM_KEYSTORE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER=$CM_KEY_ALIAS GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$CM_KEYSTORE_PASSWORD

# Google Play wants a higher number every time: ten-minute steps since Dec 29, 2026
code=${VERSION_CODE:-$(( 20 + ($(date +%s) - 1798502400) / 600 ))}
python3 - "$code" <<'P'
import re, sys
s = open("export_presets.cfg").read()
s, n = re.subn(r"(?m)^version/code=\d+$", "version/code=" + sys.argv[1], s)
assert n == 2, "the two Android presets should each have a version/code"
open("export_presets.cfg", "w").write(s)
P
echo "Version code $code"

python3 tools/android/prepare.py --template "$cache/android_source.zip" --version "$version.stable"
"$godot" --headless --path . --import > "$work/import.log" 2>&1 || { tail -60 "$work/import.log"; exit 1; }
if grep -E "SCRIPT ERROR|Parse Error|Failed to load script" "$work/import.log"; then
  echo "A game script is broken (above), so the build stops here." >&2
  exit 1
fi
rm -f "$out"
"$godot" --headless --path . --export-release "$preset" "$out" > build/android/export.log 2>&1 || true
grep -vE "^(READ|ADDING|Creating)|^\s*$" build/android/export.log | tail -80
[ -s "$out" ] || { echo "Godot made no $out" >&2; exit 1; }
python3 tools/android/check.py "$out" "$sdk"
