param(
    [int]$Port = 8910,
    [switch]$KeepAlive
)

$ErrorActionPreference = "Stop"
$GodotConsole = "D:\Software\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
$GodotGui = "D:\Software\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
$ProjectDir = "d:\Games\game-3d"
$ServerUrl = "ws://127.0.0.1:$Port"

# 1. Start local WebSocket Dedicated Server if port is not already listening
$PortBusy = $false
try {
    $tcp = New-Object System.Net.Sockets.TcpClient
    $iar = $tcp.BeginConnect("127.0.0.1", $Port, $null, $null)
    if ($iar.AsyncWaitHandle.WaitOne(250, $false)) {
        $tcp.EndConnect($iar)
        $PortBusy = $true
    }
    $tcp.Close()
} catch {
    $PortBusy = $false
}

if (-not $PortBusy) {
    Write-Host "[2P-TEST] Dang khoi dong Dedicated Server cuc bo tai $ServerUrl ..."
    $SrvProc = Start-Process -FilePath $GodotConsole -ArgumentList @(
        "--headless", "--path", $ProjectDir, "--", "--server", "--port=$Port"
    ) -PassThru -WindowStyle Minimized
    Write-Host "[2P-TEST] Server PID=$($SrvProc.Id)"

    $Ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Milliseconds 400
        try {
            $t2 = New-Object System.Net.Sockets.TcpClient
            $ar2 = $t2.BeginConnect("127.0.0.1", $Port, $null, $null)
            if ($ar2.AsyncWaitHandle.WaitOne(250, $false)) {
                $t2.EndConnect($ar2)
                $t2.Close()
                $Ready = $true
                break
            }
            $t2.Close()
        } catch {}
    }
    if (-not $Ready) {
        Write-Host "[2P-TEST][WARN] Server chua mo kip cong $Port sau 12s, van tiep tuc mo 2 client..."
    } else {
        Write-Host "[2P-TEST] Dedicated Server da san sang tai $ServerUrl!"
    }
} else {
    Write-Host "[2P-TEST] Phat hien Server da chay san tai $ServerUrl."
}

# 2. Mo Man Hinh 1 (Ben trai): Tieu Phong - Kiem Tu (Nam)
Write-Host "[2P-TEST] Mo Man Hinh 1 (Trai): test_p1 / Tieu Phong (Kiem Tu - Nam)..."
$C1 = Start-Process -FilePath $GodotGui -ArgumentList @(
    "--path", $ProjectDir,
    "--position", "20,70",
    "--resolution", "760x540",
    "--",
    "--server-url=$ServerUrl",
    "--auto-acc=test_p1",
    "--auto-pass=123456",
    "--auto-name=Tieu Phong",
    "--auto-class=kiem_tu",
    "--auto-gender=nam"
) -PassThru

Start-Sleep -Milliseconds 1200

# 3. Mo Man Hinh 2 (Ben phai): To Mong Dao - Luyen Dan (Nu) dung cach 2.6m
Write-Host "[2P-TEST] Mo Man Hinh 2 (Phai): test_p2 / To Mong Dao (Luyen Dan - Nu)..."
$C2 = Start-Process -FilePath $GodotGui -ArgumentList @(
    "--path", $ProjectDir,
    "--position", "800,70",
    "--resolution", "760x540",
    "--",
    "--server-url=$ServerUrl",
    "--auto-acc=test_p2",
    "--auto-pass=123456",
    "--auto-name=To Mong Dao",
    "--auto-class=luyen_dan",
    "--auto-gender=nu",
    "--auto-offset-x=2.6"
) -PassThru

Write-Host "[2P-TEST] DA MO XONG 2 MAN HINH ONLINE! Client1 PID=$($C1.Id) | Client2 PID=$($C2.Id)"

if ($KeepAlive) {
    Write-Host "[2P-TEST] Giu tien trinh song song cho den khi ban dong 2 cua so game..."
    while ((-not $C1.HasExited) -or (-not $C2.HasExited)) {
        Start-Sleep -Seconds 1
    }
    if ($SrvProc -and (-not $SrvProc.HasExited)) {
        Stop-Process -Id $SrvProc.Id -Force -ErrorAction SilentlyContinue
    }
}
