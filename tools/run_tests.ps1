param([string]$GodotPath = "godot", [switch]$Visual)
$flags = @()
if ($Visual) { $flags += "--visual" }
python "$PSScriptRoot/run_tests.py" --godot $GodotPath @flags
exit $LASTEXITCODE
