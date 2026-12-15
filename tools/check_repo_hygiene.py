"""Validate portable resource paths before a Windows export."""
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
paths = {p.relative_to(root).as_posix() for folder in ("assets", "scenes", "scripts")
         for p in (root / folder).rglob("*") if p.is_file()}
errors = []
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
jobs = json.loads((root / "assets/contracts.json").read_text(encoding="utf-8"))
if [job["id"] for job in jobs] != list(range(1, 12)):
    errors.append("Building contract IDs must match the locations table")
if errors:
    raise SystemExit("\n".join(errors))
print("Resource paths and building contracts OK")
