"""Validate portable resource paths, export preset, and repository hygiene before a Windows export."""
import configparser
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
paths = {
    p.relative_to(root).as_posix()
    for folder in ("assets", "scenes", "scripts")
    for p in (root / folder).rglob("*")
    if p.is_file()
}
errors = []

# 1. Check for stray temporary/lock files
for item in root.rglob("*"):
    if any(part in {".git", ".godot", "export"} for part in item.parts):
        continue
    if item.is_file() and (item.name.startswith("~$") or item.name.endswith(".tmp")):
        errors.append(f"Temporary file present in workspace: {item.relative_to(root).as_posix()}")

# 2. Validate JSON files and case-sensitive res:// resource references
for name in sorted(paths | {"project.godot"}):
    if name.endswith(".json"):
        json.loads((root / name).read_text(encoding="utf-8"))
    if not name.endswith((".gd", ".tscn", ".godot", ".gdshader")):
        continue
    text = (root / name).read_text(encoding="utf-8")
    for ref in re.findall(r"""["']res://([^"']+)["']""", text):
        if ref.endswith("/") and any(item.startswith(ref) for item in paths):
            continue
        if "%" not in ref and ref not in paths:
            errors.append(f"{name}: missing resource or incorrect case: {ref}")

# 3. Validate building contracts ID sequence
jobs = json.loads((root / "assets/contracts.json").read_text(encoding="utf-8"))
if [job["id"] for job in jobs] != list(range(1, 12)):
    errors.append("Building contract IDs must match the locations table")

# 4. Validate Windows Desktop export preset
preset_file = root / "export_presets.cfg"
if not preset_file.is_file():
    errors.append("Missing export_presets.cfg")
else:
    cp = configparser.ConfigParser()
    cp.read(preset_file, encoding="utf-8")
    export_path = cp.get("preset.0", "export_path", fallback="").strip('"')
    if export_path != "export/ShadowThief.exe":
        errors.append(f"export_presets.cfg: expected export/ShadowThief.exe, got {export_path!r}")

if errors:
    raise SystemExit("\n".join(errors))
print("Repository hygiene, export preset, resource paths, and building contracts OK")
