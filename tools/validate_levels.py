"""Validate the building routes before importing the 3D city."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
jobs = json.loads((root / "assets/contracts.json").read_text(encoding="utf-8"))
errors = []
for number, job in enumerate(jobs, 1):
    if job["id"] != number or not job["title"].strip() or job["reward"] <= 0:
        errors.append(f"Invalid building contract {number}")
    previous = 0
    for distance, action in job["stages"]:
        if not previous < distance < job["exit"] or action not in {"L", "R", "J"}:
            errors.append(f"Contract {number}: invalid stage {action} at {distance}")
        previous = distance
    if not job["stages"] or job["half"] <= 0:
        errors.append(f"Contract {number}: missing stages or width")
if errors:
    raise SystemExit("\n".join(errors))
print(f"{len(jobs)} building routes validated")
