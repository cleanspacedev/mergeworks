#!/usr/bin/env python3
"""Get the App Store profile for the iPhone build (runs on Codemagic).

Codemagic installs the distribution certificate. This finds that certificate in the Apple
account, then reuses or makes an App Store profile for it and this app. It only adds a profile:
it never registers, changes or deletes anything else.
"""
import base64
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def preset_value(key):
    text = (ROOT / "export_presets.cfg").read_text()
    m = re.search(rf'^{re.escape(key)}="(.*)"$', text, re.M)
    if not m or not m[1]:
        sys.exit(f"{key} is missing in export_presets.cfg")
    return m[1]


def identities():
    """{SHA-1: name} of the distribution certificates on this machine that have their key."""
    out = subprocess.run(["security", "find-identity", "-v", "-p", "codesigning"],
                         capture_output=True, text=True, check=True).stdout
    return {sha.upper(): name for sha, name in re.findall(r'\b([0-9A-Fa-f]{40})\b "(.*Distribution.*)"', out)}


def asc(*args):
    cmd = ["app-store-connect", *args, "--json"]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode:
        sys.stderr.write(r.stderr)
        sys.exit(f"Apple refused: {' '.join(cmd)}")
    return json.loads(r.stdout) if r.stdout.strip() else []


def main():
    team, bundle = preset_value("application/app_store_team_id"), preset_value("application/bundle_identifier")

    here = identities()
    if not here:
        sys.exit("No distribution certificate on this machine. Check the certificate Main in Codemagic: "
                 "Settings > codemagic.yaml settings > Code signing identities > iOS certificates.")
    mine = {sha: name for sha, name in here.items() if name.endswith(f"({team})")}
    if not mine:
        sys.exit(f"The certificate is for another Apple team: {', '.join(here.values())}. This app needs team {team}.")

    cert = None
    for c in asc("certificates", "list", "--type", "DISTRIBUTION", "IOS_DISTRIBUTION"):
        sha = hashlib.sha1(base64.b64decode(c["attributes"]["certificateContent"])).hexdigest().upper()
        if sha in mine:
            cert = c["id"]
            print(f"Certificate: {mine[sha]}, valid until {c['attributes'].get('expirationDate')}")
            break
    if not cert:
        sys.exit("The certificate isn't in the Apple account that the Company key opens. It may have been revoked, "
                 "or the key and the certificate belong to different teams.")

    found = asc("bundle-ids", "list", "--bundle-id-identifier", bundle, "--strict-match-identifier")
    if not found:
        sys.exit(f"{bundle} isn't in the Apple account that the Company key opens. The released app is, "
                 "so the key probably belongs to another team.")
    app_id = found[0]["id"]

    # The certificate is part of the name, so a renewed certificate gets a new profile.
    name = f"MergeWorks Codemagic {cert}"
    existing = asc("bundle-ids", "profiles", "--bundle-ids", app_id, "--type", "IOS_APP_STORE",
                   "--state", "ACTIVE", "--name", name, "--save")
    if existing:
        print(f"Using the profile {name}")
    else:
        asc("profiles", "create", app_id, "--certificate-ids", cert, "--type", "IOS_APP_STORE", "--name", name, "--save")
        print(f"Made the profile {name}")


if __name__ == "__main__":
    main()
