"""Run Godot regression checks locally or in GitHub Actions."""
import argparse
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SUITES = [
    ("rules_tests", "RULES"),
    ("unit_tests", "SERVICES"),
    ("smoke", "NOIR"),
    ("session_tests", "CLUB"),
    ("persistence_tests", "PENALTY"),
    ("replay", "ROUTES"),
    ("replay --legend", "ROUTES"),
    ("replay --casino", "ROUTES"),
    ("replay --casino --legend", "ROUTES"),
]


def run(command, marker=None):
    print("+", *command, flush=True)
    result = subprocess.run(
        command, cwd=ROOT, timeout=300, stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace"
    )
    print(result.stdout)
    if result.returncode or re.search(r"^(?:SCRIPT ERROR:|ERROR:|FAIL )", result.stdout, re.M):
        raise SystemExit(result.returncode or 1)
    if marker and not re.search(rf"^END {marker} 0\b", result.stdout, re.M):
        raise SystemExit(f"No completion marker for {marker}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--visual", action="store_true")
    args = parser.parse_args()
    base = [args.godot, "--headless", "--path", "."]
    run(base + ["--editor", "--import", "--quit"])
    for case, marker in SUITES:
        name, *flags = case.split()
        run(base + ["--fixed-fps", "60", "--quit-after", "50000", "--script",
                    f"res://tests/{name}.gd", "--", "--no-save", *flags], marker)
    if args.visual:
        run([args.godot, "--path", ".", "--fixed-fps", "30", "--windowed",
             "--resolution", "1280x720", "--quit-after", "1900", "--script",
             "res://tests/controls.gd", "--", "--no-save", "--out=" + str(ROOT / "shots")], "STREET")


if __name__ == "__main__":
    main()
