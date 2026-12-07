#!/usr/bin/env python3
"""Repository hygiene & configuration sanity checks for Echoes of the Void."""

import configparser
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KNOWN_EXTENSIONS = (".gd", ".tscn", ".tres", ".gdshader", ".png", ".json", ".txt")


def res_to_path(res_uri: str) -> str:
    return os.path.join(ROOT, res_uri.replace("res://", "").replace("/", os.sep))


def check_temp_files() -> list[str]:
    errors = []
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in {".git", ".godot", "export"}]
        for name in filenames:
            if name.startswith("~$") or name.endswith(".tmp"):
                errors.append(f"temporary file tracked/present: {os.path.relpath(os.path.join(dirpath, name), ROOT)}")
    return errors


def check_project_godot() -> list[str]:
    errors = []
    cfg_path = os.path.join(ROOT, "project.godot")
    if not os.path.isfile(cfg_path):
        return ["missing project.godot"]

    text = open(cfg_path, "r", encoding="utf-8").read()
    for key in ('run/main_scene="', 'config/icon="'):
        for line in text.splitlines():
            if line.startswith(key):
                uri = line.split("=", 1)[1].strip().strip('"')
                if not os.path.isfile(res_to_path(uri)):
                    errors.append(f"project.godot reference missing on disk: {uri}")
    return errors


def check_export_presets() -> list[str]:
    errors = []
    preset_path = os.path.join(ROOT, "export_presets.cfg")
    if not os.path.isfile(preset_path):
        return ["missing export_presets.cfg"]

    cp = configparser.ConfigParser()
    cp.read(preset_path, encoding="utf-8")
    if not cp.has_section("preset.0"):
        return ["export_presets.cfg missing [preset.0]"]

    name = cp.get("preset.0", "name", fallback="").strip('"')
    export_path = cp.get("preset.0", "export_path", fallback="").strip('"')
    if name != "Windows Desktop":
        errors.append(f"unexpected preset.0 name: {name!r}")
    if not export_path.endswith(".exe"):
        errors.append(f"preset.0 export_path should end with .exe, got {export_path!r}")
    return errors


def check_campaign_json() -> list[str]:
    errors = []
    files = sorted(glob.glob(os.path.join(ROOT, "levels", "campaign", "*.json")))
    if len(files) < 7:
        errors.append(f"expected at least 7 campaign levels, found {len(files)}")
    for path in files:
        rel = os.path.relpath(path, ROOT)
        try:
            with open(path, "r", encoding="utf-8") as f:
                data = json.load(f)
            layout = data.get("layout", [])
            if not layout or len({len(r) for r in layout}) != 1:
                errors.append(f"{rel}: non-rectangular or empty layout")
        except Exception as exc:
            errors.append(f"{rel}: invalid JSON ({exc})")
    return errors


def check_audio_bus() -> list[str]:
    bus_path = os.path.join(ROOT, "default_bus_layout.tres")
    if not os.path.isfile(bus_path):
        return ["missing default_bus_layout.tres"]
    content = open(bus_path, "r", encoding="utf-8").read()
    errors = []
    for bus in ("SFX", "Ambience", "AlarmSiren"):
        if f'&"{bus}"' not in content:
            errors.append(f"default_bus_layout.tres missing audio bus '{bus}'")
    return errors


def check_solutions() -> list[str]:
    errors = []
    for idx in range(1, 8):
        sol_path = os.path.join(ROOT, "tests", "solutions", f"level_{idx}.txt")
        if not os.path.isfile(sol_path):
            errors.append(f"missing solution file: tests/solutions/level_{idx}.txt")
        elif not open(sol_path, "r", encoding="utf-8").read().strip():
            errors.append(f"empty solution file: tests/solutions/level_{idx}.txt")
    return errors


def check_resource_references() -> list[str]:
    errors = []
    seen = set()
    for ext in ("*.gd", "*.tscn", "*.tres"):
        for path in glob.glob(os.path.join(ROOT, "**", ext), recursive=True):
            if ".godot" in path:
                continue
            text = open(path, "r", encoding="utf-8", errors="ignore").read()
            for uri in re.findall(r"res://[A-Za-z0-9_./\-]+", text):
                if not uri.endswith(KNOWN_EXTENSIONS):
                    continue
                if uri in seen:
                    continue
                seen.add(uri)
                if not os.path.isfile(res_to_path(uri)):
                    rel = os.path.relpath(path, ROOT)
                    errors.append(f"broken res:// reference in {rel}: {uri}")
    return errors


def main() -> None:
    checks = [
        ("temp_files", check_temp_files()),
        ("project_godot", check_project_godot()),
        ("export_presets", check_export_presets()),
        ("campaign_json", check_campaign_json()),
        ("audio_bus", check_audio_bus()),
        ("solutions", check_solutions()),
        ("resource_references", check_resource_references()),
    ]
    total = 0
    for label, errs in checks:
        if errs:
            total += len(errs)
            print(f"[FAIL] {label}:")
            for e in errs:
                print(f"  - {e}")
        else:
            print(f"[OK]   {label}")
    sys.exit(1 if total else 0)


if __name__ == "__main__":
    main()
