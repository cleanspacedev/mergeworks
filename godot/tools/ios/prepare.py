#!/usr/bin/env python3
"""Fix up the Xcode project that Godot exports, so App Store Connect takes it as an update.

    python3 tools/ios/prepare.py build/ios --build-number 21

- Required device features: Godot asks for an A12 chip or newer. The released 1.01 didn't, and
  Apple refuses an update that asks for more than the version before it. The minimum iOS version
  (export_presets.cfg) keeps the older iPhones out instead, which Apple allows.
- Camera and photo texts: Godot leaves them in empty. The game uses neither.
- The add-on (native/): the Apple parts it needs, and a stop if Godot left it out.
- Build number: the same one everywhere in the project.
"""
import argparse
import plistlib
import re
from pathlib import Path

NAME = "MergeWorks"

p = argparse.ArgumentParser()
p.add_argument("folder", type=Path)
p.add_argument("--build-number", type=int, required=True)
a = p.parse_args()

info = a.folder / NAME / f"{NAME}-Info.plist"
d = plistlib.loads(info.read_bytes())
d["UIRequiredDeviceCapabilities"] = ["arm64"]
for key in ("NSCameraUsageDescription", "NSPhotoLibraryUsageDescription"):
    if not d.get(key, "").strip():
        d.pop(key, None)
empty = [k for k, v in d.items() if k.endswith("UsageDescription") and not str(v).strip()]
if empty:
    raise SystemExit(f"Empty permission text, which Apple refuses: {', '.join(empty)}")
info.write_bytes(plistlib.dumps(d, sort_keys=False))

project = a.folder / f"{NAME}.xcodeproj" / "project.pbxproj"
text, n = re.subn(r"CURRENT_PROJECT_VERSION = [^;]+;", f"CURRENT_PROJECT_VERSION = {a.build_number};", project.read_text())
if not n:
    raise SystemExit("No build number found in the Xcode project")
if "mergeworks_apple.xcframework" not in text:
    raise SystemExit("The iPhone add-on isn't in the Xcode project, so purchases and old progress would not work. Run native/build_ios.sh before the import.")
text, n = re.subn(r'(OTHER_LDFLAGS = ")', r'\1-framework StoreKit -framework GameKit -framework Security ', text)
if not n:
    raise SystemExit("No linker settings found in the Xcode project")
project.write_text(text)


def setting(key):
    return ", ".join(sorted(set(re.findall(rf"\b{key} = ([^;]+);", text))))


print(f"{setting('PRODUCT_BUNDLE_IDENTIFIER')} version {setting('MARKETING_VERSION')} build {a.build_number}, "
      f"team {setting('DEVELOPMENT_TEAM')}, iOS {setting('IPHONEOS_DEPLOYMENT_TARGET')} or newer, "
      f"devices {setting('TARGETED_DEVICE_FAMILY')}, game data {(a.folder / f'{NAME}.pck').stat().st_size / 1e6:.0f} MB")
