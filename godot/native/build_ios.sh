#!/bin/bash
# Builds the add-on for iPhone (runs on a Mac with Xcode) and switches it on in the project.
set -euo pipefail
cd "$(dirname "$0")"
min=${1:-17.0}
out=../addons/apple
rm -rf build && mkdir -p build "$out"
for kind in "iphoneos arm64 -miphoneos-version-min=$min device" "iphonesimulator arm64 -mios-simulator-version-min=$min simulator"; do
  set -- $kind
  mkdir -p "build/$4"
  flags=(-isysroot "$(xcrun --sdk "$1" --show-sdk-path)" -arch "$2" "$3" -std=c++17 -O2 -fvisibility=hidden -I.)
  xcrun --sdk "$1" clang++ "${flags[@]}" -c bridge.cpp -o "build/$4/bridge.o"
  xcrun --sdk "$1" clang++ "${flags[@]}" -fobjc-arc -fmodules -c apple.mm -o "build/$4/apple.o"
  xcrun libtool -static -o "build/$4/libmergeworks_apple.a" "build/$4/bridge.o" "build/$4/apple.o"
done
rm -rf "$out/mergeworks_apple.xcframework"
xcodebuild -create-xcframework -library build/device/libmergeworks_apple.a -library build/simulator/libmergeworks_apple.a -output "$out/mergeworks_apple.xcframework"
cp mergeworks_apple.gdextension "$out/"
echo "Add-on ready in $out"
