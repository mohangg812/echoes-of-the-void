param(
    [string]$GodotPath = "godot"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $RepoRoot

Write-Host "==> 1. Running repository hygiene checks..." -ForegroundColor Cyan
python tools/check_repo_hygiene.py
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "==> 2. Validating campaign JSON levels & BFS reachability..." -ForegroundColor Cyan
python tools/validate_levels.py
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if (-not (Get-Command $GodotPath -ErrorAction SilentlyContinue)) {
    Write-Warning "Godot CLI ('$GodotPath') not found in PATH. Skipping headless Godot tests."
    exit 0
}

Write-Host "==> 3. Running Godot unit tests..." -ForegroundColor Cyan
& $GodotPath --headless --path . --script res://tests/unit_tests.gd
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "==> 4. Running Godot persistence tests..." -ForegroundColor Cyan
& $GodotPath --headless --path . --script res://tests/persistence_tests.gd
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "==> 5. Running Godot session tests..." -ForegroundColor Cyan
& $GodotPath --headless --path . --script res://tests/session_tests.gd
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "==> 6. Running Godot smoke & replay tests..." -ForegroundColor Cyan
& $GodotPath --headless --path . --script res://tests/smoke.gd
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $GodotPath --headless --path . --script res://tests/replay.gd
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "==> All local checks passed!" -ForegroundColor Green
