param(
    [int]$Port = 18910
)

$ErrorActionPreference = "Stop"
$GodotExe = "D:\Software\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
$ProjectDir = "d:\Games\game-3d"
$RunTag = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds().ToString()
$AccountsDir = Join-Path $env:APPDATA "Godot\app_userdata\game3D\accounts"
$LogDir = Join-Path $ProjectDir "tools\net_qa_logs"

New-Item -ItemType Directory -Force -Path $AccountsDir | Out-Null
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

# Seed fixed password-check account
$PwSeedPath = Join-Path $AccountsDir "qa_net_pwcheck.json"
$SeedJson = @{
    "_auth_hash" = "correct_secret_hash"
    "stats" = @{
        "name" = "PwCheck"
        "selected_class" = "Kiếm Tu"
        "realm_index" = 0
        "exp" = 0
    }
} | ConvertTo-Json -Depth 4
[System.IO.File]::WriteAllText($PwSeedPath, $SeedJson, [System.Text.UTF8Encoding]::new($false))

$SrvOut = Join-Path $LogDir "server_out.log"
$SrvErr = Join-Path $LogDir "server_err.log"
$C1Out  = Join-Path $LogDir "client1_out.log"
$C1Err  = Join-Path $LogDir "client1_err.log"
$C2Out  = Join-Path $LogDir "client2_out.log"
$C2Err  = Join-Path $LogDir "client2_err.log"

Write-Host "=== [NET-QA] Starting Dedicated Server on 127.0.0.1:$Port (tag=$RunTag) ==="
$SrvProc = Start-Process -FilePath $GodotExe -ArgumentList @(
    "--headless", "--path", $ProjectDir, "--", "--server", "--port=$Port"
) -RedirectStandardOutput $SrvOut -RedirectStandardError $SrvErr -PassThru -NoNewWindow

# Wait up to 12s for Dedicated Server to finish loading autoloads + main_scene and open WebSocket port
$SrvReady = $false
for ($i = 0; $i -lt 24; $i++) {
    Start-Sleep -Milliseconds 500
    if ($SrvProc.HasExited) { break }
    if (Test-Path $SrvOut) {
        $txt = Get-Content $SrvOut -Raw -ErrorAction SilentlyContinue
        if ($txt -and ($txt -match "WebSocket Server|San sang|Sẵn sàng|$Port")) {
            Start-Sleep -Seconds 2
            $SrvReady = $true
            break
        }
    }
}
if ($SrvProc.HasExited) {
    Write-Host "[NET-QA][FAIL] Dedicated Server exited prematurely!"
    Get-Content $SrvOut, $SrvErr -ErrorAction SilentlyContinue
    exit 1
}

Write-Host "=== [NET-QA] Starting Client 1 & Client 2 ==="
$C1Proc = Start-Process -FilePath $GodotExe -ArgumentList @(
    "--headless", "--path", $ProjectDir, "res://tools/net_qa_client.tscn",
    "--", "--net-qa-role=client1", "--net-qa-port=$Port", "--net-qa-tag=$RunTag"
) -RedirectStandardOutput $C1Out -RedirectStandardError $C1Err -PassThru -NoNewWindow

$C2Proc = Start-Process -FilePath $GodotExe -ArgumentList @(
    "--headless", "--path", $ProjectDir, "res://tools/net_qa_client.tscn",
    "--", "--net-qa-role=client2", "--net-qa-port=$Port", "--net-qa-tag=$RunTag"
) -RedirectStandardOutput $C2Out -RedirectStandardError $C2Err -PassThru -NoNewWindow

$null = $C1Proc.Handle
$null = $C2Proc.Handle
$WaitOk1 = $C1Proc.WaitForExit(45000)
$WaitOk2 = $C2Proc.WaitForExit(45000)
if ($WaitOk1) { $C1Proc.WaitForExit() }
if ($WaitOk2) { $C2Proc.WaitForExit() }

if (-not $WaitOk1) { try { Stop-Process -Id $C1Proc.Id -Force } catch {} }
if (-not $WaitOk2) { try { Stop-Process -Id $C2Proc.Id -Force } catch {} }

Start-Sleep -Milliseconds 500
if (-not $SrvProc.HasExited) {
    try { Stop-Process -Id $SrvProc.Id -Force } catch {}
}

Write-Host "`n--- SERVER LOG ---"
Get-Content $SrvOut -ErrorAction SilentlyContinue
if (Test-Path $SrvErr) {
    $se = Get-Content $SrvErr -Raw
    if ($se -and $se.Trim().Length -gt 0) { Write-Host "[SERVER STDERR]`n$se" }
}

Write-Host "`n--- CLIENT 1 LOG ---"
Get-Content $C1Out -ErrorAction SilentlyContinue
if (Test-Path $C1Err) {
    $c1e = Get-Content $C1Err -Raw
    if ($c1e -and $c1e.Trim().Length -gt 0) { Write-Host "[CLIENT 1 STDERR]`n$c1e" }
}

Write-Host "`n--- CLIENT 2 LOG ---"
Get-Content $C2Out -ErrorAction SilentlyContinue
if (Test-Path $C2Err) {
    $c2e = Get-Content $C2Err -Raw
    if ($c2e -and $c2e.Trim().Length -gt 0) { Write-Host "[CLIENT 2 STDERR]`n$c2e" }
}

# Verify server persisted qa_net_c1_<RunTag>.json with updated EXP (100 + 777 = 877)
$C1SavePath = Join-Path $AccountsDir "qa_net_c1_$RunTag.json"
$C2SavePath = Join-Path $AccountsDir "qa_net_c2_$RunTag.json"
$DiskOk = $false
if (Test-Path $C1SavePath) {
    $C1Json = Get-Content $C1SavePath -Raw | ConvertFrom-Json
    $SavedExp = [int]$C1Json.stats.exp
    if ($SavedExp -ge 877) {
        $DiskOk = $true
        Write-Host "`n[NET-QA][SERVER][PASS] server_disk_save_verified (c1 exp=$SavedExp)"
    } else {
        Write-Host "`n[NET-QA][SERVER][FAIL] server_disk_save_mismatch (exp=$SavedExp, expected >= 877)"
    }
} else {
    Write-Host "`n[NET-QA][SERVER][FAIL] server_disk_save_missing ($C1SavePath)"
}

# Cleanup temporary QA account files
Remove-Item -Force -ErrorAction SilentlyContinue $PwSeedPath, $C1SavePath, $C2SavePath

$C1Exit = if ($WaitOk1) { $C1Proc.ExitCode } else { 1 }
$C2Exit = if ($WaitOk2) { $C2Proc.ExitCode } else { 1 }
if ($C1Exit -eq 0 -and $C2Exit -eq 0 -and $DiskOk) {
    Write-Host "`n=== [NET-QA] ALL MULTIPLAYER CHECKS PASSED ==="
    exit 0
} else {
    Write-Host "`n=== [NET-QA] FAILED (c1=$C1Exit, c2=$C2Exit, disk=$DiskOk) ==="
    exit 1
}
