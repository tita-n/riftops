#!/usr/bin/env python3
"""Verify required runtime asset paths and raw-source exclusion inside an APK.

Godot stores imported game resources in its PCK inside the Android APK.  The
check reads each ZIP member (including the PCK) and looks for the original
resource-path tokens, rather than assuming export_filter included them.
"""
from __future__ import annotations

import argparse
import json
import sys
import zipfile
from pathlib import Path

REQUIRED = {
    "kestrel_pipeline": b"kestrel_pipeline",
    "kestrel_alpha": b"kestrel_alpha",
    "kestrel_beta": b"kestrel_beta",
    "ar7_pipeline": b"ar7_pipeline",
    "ar7_definition": b"ar7_definition",
    "vx9_definition": b"vx9_definition",
    "p11_definition": b"p11_definition",
    "foundry_crate_pipeline": b"foundry_crate_pipeline",
}
FORBIDDEN = (b"art_source/", b"tools/asset_processing/", b"tools/asset_validation/")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("apk", type=Path)
    parser.add_argument("--json", default="build/logs/apk-asset-validation.json")
    args = parser.parse_args()
    report = {"result": "PASS", "apk": str(args.apk), "required": {}, "forbidden": [], "errors": []}
    if not args.apk.is_file() or args.apk.stat().st_size == 0:
        print("APK_ASSET_ERROR missing/empty APK", file=sys.stderr)
        return 2
    try:
        with zipfile.ZipFile(args.apk) as archive:
            members = [(info.filename, archive.read(info)) for info in archive.infolist() if not info.is_dir()]
    except Exception as error:
        print(f"APK_ASSET_ERROR cannot read APK: {error}", file=sys.stderr)
        return 2
    for name, token in REQUIRED.items():
        found = [member for member, payload in members if token in payload]
        report["required"][name] = found
        if not found:
            report["errors"].append(f"required asset token not packaged: {name}")
        else:
            print(f"APK_ASSET_EVIDENCE token={name} entries={','.join(found[:4])}")
    for token in FORBIDDEN:
        found = [member for member, payload in members if token in payload]
        if found:
            report["forbidden"].append({"token": token.decode(), "entries": found})
            report["errors"].append(f"forbidden raw/tool path packaged: {token.decode()}")
    report["result"] = "FAIL" if report["errors"] else "PASS"
    output = Path(args.json)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    for error in report["errors"]:
        print("APK_ASSET_ERROR", error, file=sys.stderr)
    print(f"APK_ASSET_VALIDATION_RESULT {report['result']} required={len(REQUIRED)} forbidden={len(report['forbidden'])} report={args.json}")
    return 1 if report["errors"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
