#!/usr/bin/env python3
"""Lay out the Android project that Godot builds the game with, and add the game's own part to it.

    python3 tools/android/prepare.py --template .../export_templates/4.8.stable/android_source.zip --version 4.8.stable

Makes android/build (never committed) from Godot's own template, then adds:
- Google Play buying (native/android/MWAndroid.java) and the library it needs.
- What Android's own backup keeps: the save and the settings, and nothing else, so it stays small.
Stops when the template no longer looks the way it expects.
"""
import argparse
import re
import shutil
import zipfile
from pathlib import Path

BILLING = "com.android.billingclient:billing:9.2.1"
PLUGIN = "com.mergeworks.android.MWAndroid"
KEPT = ("save.json", "save.json.bak", "settings.json")

p = argparse.ArgumentParser()
p.add_argument("--template", type=Path, required=True)
p.add_argument("--version", required=True)
a = p.parse_args()

root = Path(__file__).resolve().parents[2]
home = root / "android"
build = home / "build"
if build.exists():
    shutil.rmtree(build)
build.mkdir(parents=True)
with zipfile.ZipFile(a.template) as z:
    z.extractall(build)
(home / ".build_version").write_text(a.version)
(build / ".gdignore").write_text("")
(build / "gradlew").chmod(0o755)


def change(path, pattern, new):
    text, n = re.subn(pattern, lambda m: new.replace("\\0", m.group(0)), path.read_text(), count=1)
    if n != 1:
        raise SystemExit(f"{path.relative_to(root)} isn't what this script expects (looked for {pattern!r})")
    path.write_text(text)


change(build / "build.gradle", r'    implementation "androidx\.fragment:fragment:[^\n]+\n', f'\\0    implementation "{BILLING}"\n')
java = build / "src/main/java" / Path(*PLUGIN.split(".")).parent
java.mkdir(parents=True)
shutil.copy(root / "native/android/MWAndroid.java", java)

manifest = build / "src/main/AndroidManifest.xml"
change(manifest, r"<application\n", '\\0        android:dataExtractionRules="@xml/mw_backup"\n        android:fullBackupContent="@xml/mw_backup_old"\n')
change(manifest, r"\n    </application>", f'\n        <meta-data\n            android:name="org.godotengine.plugin.v2.MWAndroid"\n            android:value="{PLUGIN}" />\\0')

xml = build / "src/main/res/xml"
xml.mkdir(parents=True)
rows = "".join(f'<include domain="file" path="{k}"/>' for k in KEPT)
head = '<?xml version="1.0" encoding="utf-8"?>\n'
(xml / "mw_backup.xml").write_text(f"{head}<data-extraction-rules><cloud-backup>{rows}</cloud-backup><device-transfer>{rows}</device-transfer></data-extraction-rules>\n")
(xml / "mw_backup_old.xml").write_text(f"{head}<full-backup-content>{rows}</full-backup-content>\n")
print(f"Android project ready in {build.relative_to(root)}, with {BILLING}")
