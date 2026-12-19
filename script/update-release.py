#!/usr/bin/env python3
"""Resolve the latest stable T3 release using GitHub's published asset digests."""
import base64
import json
import re
import subprocess
from pathlib import Path

repo = "pingdotgg/t3code"
release = json.loads(subprocess.check_output(["gh", "api", f"repos/{repo}/releases/latest"]))
assert not release["draft"] and not release["prerelease"]
tag = release["tag_name"]
assert re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag), tag
version = tag[1:]
assets = {asset["name"]: asset for asset in release["assets"]}

def source(name):
    asset = assets[name]
    url = f"https://github.com/{repo}/releases/download/{tag}/{name}"
    assert asset["browser_download_url"] == url
    digest = asset.get("digest") or ""
    assert re.fullmatch(r"sha256:[0-9a-f]{64}", digest), name
    return {"url": url, "hash": "sha256-" + base64.b64encode(bytes.fromhex(digest[7:])).decode()}

output = {
    "version": version,
    "desktop": source("T3-Code-x86_64.AppImage"),
    "cli": source(f"t3-{version}-linux-x64.tar.gz"),
}
(Path(__file__).resolve().parent.parent / "release.json").write_text(json.dumps(output, indent=2) + "\n")
