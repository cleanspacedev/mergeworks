#!/usr/bin/env python3
"""Look at a finished .apk or .aab and stop if something Google Play or the game needs is missing.

    python3 tools/android/check.py build/android/MergeWorks.aab $ANDROID_HOME
"""
import os
import re
import struct
import subprocess
import sys
import zipfile
from pathlib import Path

file, sdk = Path(sys.argv[1]), Path(sys.argv[2])
java = Path(os.environ["JAVA_HOME"]) / "bin"
bad = []
z = zipfile.ZipFile(file)
names = z.namelist()
bundle = file.suffix == ".aab"


def need(ok, what):
    print(("  ok      " if ok else "  MISSING ") + what)
    if not ok:
        bad.append(what)


def page(data):
    """The smallest alignment of the parts a library loads into memory."""
    big = data[4] == 2
    at, size, n = (struct.unpack_from("<Q", data, 32)[0], *struct.unpack_from("<HH", data, 54)) if big else (struct.unpack_from("<I", data, 28)[0], *struct.unpack_from("<HH", data, 42))
    return min(struct.unpack_from("<Q", data, at + i * size + 48)[0] if big else struct.unpack_from("<I", data, at + i * size + 28)[0] for i in range(n) if struct.unpack_from("<I", data, at + i * size)[0] == 1)


print(f"{file.name}, {file.stat().st_size / 1e6:.0f} MB")
libs = [n for n in names if n.endswith(".so")]
for abi in ("arm64-v8a", "armeabi-v7a", "x86_64"):
    need(any(f"lib/{abi}/libgodot_android.so" in n for n in libs), f"engine for {abi}")
need(all(page(z.read(n)) >= 16384 for n in libs if "64" in n.split("/")[-2]), "64-bit libraries fit phones with 16 KB memory pages")
dex = b"".join(z.read(n) for n in names if n.endswith(".dex"))
need(b"Lcom/mergeworks/android/MWAndroid;" in dex, "the game's Google Play part")
need(b"Lcom/android/billingclient/api/BillingClient;" in dex, "Google's buying library")
need(any(n.endswith(("assets.sparsepck", "project.binary")) or "assets/.godot/" in n for n in names), "the game's own files")

if bundle:
    r = subprocess.run([java / "jarsigner", "-verify", file], capture_output=True, text=True)
    need("jar verified" in r.stdout, "signature")
    print(re.sub(r"(?m)^", "  ", "\n".join(x for x in subprocess.run([java / "keytool", "-printcert", "-jarfile", file], capture_output=True, text=True).stdout.splitlines() if re.search(r"Owner|SHA1:|until", x))))
else:
    tools = sorted((sdk / "build-tools").iterdir(), key=lambda p: [int(x) if x.isdigit() else 0 for x in re.split(r"[.-]", p.name)])[-1]
    d = subprocess.run([tools / "aapt2", "dump", "badging", file], capture_output=True, text=True).stdout
    print("  " + "\n  ".join(x for x in d.splitlines() if re.match(r"package|minSdk|targetSdk|uses-permission|application-label:|launchable|native", x)))
    need("targetSdkVersion:'36'" in d, "made for Android 16")
    need("com.android.vending.BILLING" in d, "permission to sell")
    allowed = {"com.android.vending.BILLING", "android.permission.INTERNET", "android.permission.ACCESS_NETWORK_STATE"}
    extra = [x for x in re.findall(r"uses-permission: name='([^']+)'", d) if x not in allowed and "DYNAMIC_RECEIVER" not in x]
    need(not extra, "no permission the game doesn't use" + (f": {extra}" if extra else ""))
    r = subprocess.run([tools / "apksigner", "verify", file], capture_output=True, text=True)
    need(r.returncode == 0, "signature")
if bad:
    sys.exit("Not right: " + "; ".join(bad))
