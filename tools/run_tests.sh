#!/usr/bin/env bash
set -euo pipefail

GODOT_BIN="${GODOT_BIN:-godot}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

echo "==> 1. Running repository hygiene checks..."
python3 tools/check_repo_hygiene.py

echo "==> 2. Validating campaign JSON levels & BFS reachability..."
python3 tools/validate_levels.py

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  echo "WARNING: Godot CLI ('$GODOT_BIN') not found in PATH. Skipping headless Godot tests." >&2
  exit 0
fi

echo "==> 3. Running Godot headless tests..."
"$GODOT_BIN" --headless --editor --path . --import
"$GODOT_BIN" --headless --path . --script res://tests/unit_tests.gd
"$GODOT_BIN" --headless --path . --script res://tests/persistence_tests.gd
"$GODOT_BIN" --headless --path . --script res://tests/session_tests.gd
"$GODOT_BIN" --headless --path . --script res://tests/smoke.gd
"$GODOT_BIN" --headless --path . --script res://tests/replay.gd

echo "==> All checks passed!"
