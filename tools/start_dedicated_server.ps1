param(
    [int]$Port = 8910
)

$GodotExe = "D:\Software\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
$ProjectDir = "d:\Games\game-2d"

Write-Host "================================================================="
Write-Host "  WEBSOCKET DEDICATED SERVER - TU TIEN TAM GIOI 3D (PORT: $Port)"
Write-Host "================================================================="
Write-Host "Cac dia chi may chu (nhap vao o May Chu Online trong game):"
Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -ne "127.0.0.1" -and $_.PrefixOrigin -ne "WellKnown" } |
    ForEach-Object { Write-Host ("  -> ws://{0}:{1} ({2})" -f $_.IPAddress, $Port, $_.InterfaceAlias) }
Write-Host "  -> ws://127.0.0.1:$Port (Choi ngay tren cung may)"
Write-Host "================================================================="
Write-Host "Luu y: Neu dung Wi-Fi/LAN, hay mo TCP Port $Port trong Windows Firewall."
Write-Host ""

& $GodotExe --headless --path $ProjectDir -- --server "--port=$Port"
