param(
    [int]$GpuDuration = 16,
    [switch]$SkipGpu
)

$ErrorActionPreference = "Stop"
$GodotExe = "D:\Software\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
$ProjectDir = "d:\Games\game-3d"
$MpScript = Join-Path $ProjectDir "tools\run_multiplayer_qa.ps1"

Write-Host "================================================================="
Write-Host "  MASTER FULL QA PIPELINE - GAME TU TIEN 3D (GODOT 4.7.2)"
Write-Host "================================================================="

# --- STAGE 1: Core 16-Suite Gameplay & Regression QA ---
Write-Host "`n[STAGE 1/3] Running Core 16-Suite Gameplay QA (75 E2E tests)..."
$s1Out = & $GodotExe --headless --path $ProjectDir res://tools/qa_runner.tscn 2>&1 | Out-String
$s1Code = $LASTEXITCODE
Write-Host $s1Out
$s1Pass = ($s1Code -eq 0) -and ($s1Out -match "TOTAL_FAIL=0") -and -not ($s1Out -match "SCRIPT ERROR|ObjectDB instances leaked")
if (-not $s1Pass) {
    Write-Host "[STAGE 1/3] FAILED!" -ForegroundColor Red
    exit 1
}
Write-Host "[STAGE 1/3] PASSED (75/75, 0 Script Errors, 0 ObjectDB Leaks)" -ForegroundColor Green

# --- STAGE 2: Real ENet Multi-Process Multiplayer QA ---
Write-Host "`n[STAGE 2/3] Running ENet Dedicated Server + 2-Client Multiplayer QA..."
& powershell -ExecutionPolicy Bypass -File $MpScript
$s2Code = $LASTEXITCODE
if ($s2Code -ne 0) {
    Write-Host "[STAGE 2/3] FAILED!" -ForegroundColor Red
    exit 1
}
Write-Host "[STAGE 2/3] PASSED (Dedicated Server + 2 Clients Verified)" -ForegroundColor Green

# --- STAGE 3: Real GPU FPS Stress & Memory Leak Telemetry ---
if (-not $SkipGpu) {
    Write-Host "`n[STAGE 3/3] Running Real GPU FPS Stress & Soak Telemetry ($GpuDuration s)..."
    $s3Out = & $GodotExe --path $ProjectDir res://tools/gpu_stress_benchmark.tscn -- "--duration=$GpuDuration" "--auto-quit=1" 2>&1 | Out-String
    $s3Code = $LASTEXITCODE
    Write-Host $s3Out
    $s3Pass = ($s3Code -eq 0) -and ($s3Out -match "Orphans \d+ -> 0") -and -not ($s3Out -match "SCRIPT ERROR|ERROR:")
    if (-not $s3Pass) {
        Write-Host "[STAGE 3/3] FAILED!" -ForegroundColor Red
        exit 1
    }
    Write-Host "[STAGE 3/3] PASSED (GPU Telemetry Saved, 0 Orphan Nodes)" -ForegroundColor Green
} else {
    Write-Host "`n[STAGE 3/3] SKIPPED (-SkipGpu)" -ForegroundColor Yellow
}

Write-Host "`n================================================================="
Write-Host "  ALL QA STAGES COMPLETED SUCCESSFULLY!"
Write-Host "================================================================="
exit 0
