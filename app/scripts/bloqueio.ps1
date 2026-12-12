# Tela de bloqueio combinando com a área de trabalho:
#  - imagem = papel de parede atual (no Wallpaper Engine, uma captura do quadro atual; senão a prévia do projeto)
#  - relógio do Lock Screen Clock Styler (estilo Pixel) com o LED na cor mais próxima do tema
# config.json: bloqueioMonet (bool). Desligado: remove a imagem forçada e volta a cor do relógio.
# Rodar como administrador (PersonalizationCSP fica em HKLM).

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
Start-Transcript -Path (Join-Path $PSScriptRoot 'bloqueio.log') -Force | Out-Null

$cfg = Get-MonetConfig
$dir = Join-Path $script:MonetBase 'bloqueio'
$csp = 'SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
$clk = 'SOFTWARE\Windhawk\Engine\Mods\lock-screen-clock-styler'
$origFile = Join-Path $script:MonetBase 'bloqueio-original.json'

$kc = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$clk\Settings", $true)
if (-not (Test-Path $origFile)) {
    $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($csp)
    @{ path = $(if ($k) { $k.GetValue('LockScreenImagePath') }); led = $(if ($kc) { $kc.GetValue('pixelSettings.ledColor') }) } |
        ConvertTo-Json | Set-Content $origFile -Encoding UTF8
    if ($k) { $k.Close() }
}
function Touch-Clock { $m = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($clk, $true); if ($m) { $m.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $m.Close() } }

if ($cfg.bloqueioMonet -eq $false) {
    $o = Get-Content $origFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $k = [Microsoft.Win32.Registry]::LocalMachine.CreateSubKey($csp)
    if ($o.path) { $k.SetValue('LockScreenImagePath', $o.path); $k.SetValue('LockScreenImageUrl', $o.path) }
    else { foreach ($n in 'LockScreenImagePath', 'LockScreenImageUrl', 'LockScreenImageStatus') { $k.DeleteValue($n, $false) } }
    $k.Close()
    if ($kc -and $o.led) { $kc.SetValue('pixelSettings.ledColor', $o.led); Touch-Clock }
    Write-Host 'Bloqueio: restaurado.'; Stop-Transcript | Out-Null; return
}

# ---- imagem ----
New-Item -ItemType Directory -Force $dir | Out-Null
$img = $null
$weExe = Get-Process wallpaper32, wallpaper64 -ErrorAction SilentlyContinue | Select-Object -First 1 | ForEach-Object { $_.Path }
if ($cfg.fontePapel -eq 'we' -and $weExe) {
    $shot = Join-Path $dir 'we-captura.jpg'
    Remove-Item $shot -Force -ErrorAction SilentlyContinue
    Start-Process $weExe -ArgumentList '-control', 'screenshot', '-file', "`"$shot`"" -Wait -WindowStyle Hidden
    for ($i = 0; $i -lt 20 -and -not (Test-Path $shot); $i++) { Start-Sleep -Milliseconds 250 }
    if (Test-Path $shot) { $img = $shot }
    elseif ($cfg.weArquivo -and (Test-Path $cfg.weArquivo)) {
        $prev = Get-ChildItem (Split-Path $cfg.weArquivo) -Filter 'preview.*' -ErrorAction SilentlyContinue | Where-Object Extension -in '.jpg', '.jpeg', '.png' | Select-Object -First 1
        if ($prev) { $img = $prev.FullName }
    }
}
if (-not $img) {
    $wp = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper
    if ($wp -and (Test-Path $wp)) { $img = $wp }
    elseif (Test-Path "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper") { $img = "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper" }
}
$msg = @()
if ($img) {
    # nome novo a cada troca: a tela de bloqueio guarda a imagem em cache pelo caminho
    $hash = (Get-FileHash $img -Algorithm MD5).Hash.Substring(0, 10)
    $dest = Join-Path $dir "bloqueio-$hash.jpg"
    if (-not (Test-Path $dest)) {
        Get-ChildItem $dir -Filter 'bloqueio-*.jpg' | Remove-Item -Force -ErrorAction SilentlyContinue
        Add-Type -AssemblyName System.Drawing
        $b = [Drawing.Image]::FromFile($img); $b.Save($dest, [Drawing.Imaging.ImageFormat]::Jpeg); $b.Dispose()
    }
    $k = [Microsoft.Win32.Registry]::LocalMachine.CreateSubKey($csp)
    $k.SetValue('LockScreenImagePath', $dest); $k.SetValue('LockScreenImageUrl', $dest); $k.SetValue('LockScreenImageStatus', 1, 'DWord'); $k.Close()
    $msg += "imagem $([IO.Path]::GetFileName($img))"
}

# ---- cor do relógio (o mod só aceita cores prontas: pega a mais próxima do tema) ----
if ($kc) {
    $man = Get-Content (Join-Path $script:MonetBase 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $h = [double]$man.matiz; $c = [double]$man.chroma
    if ($cfg.estiloCor -eq 'mono') { $c = 0 }
    $led = if ($c -lt 0.25) { 'silver' } else {
        $tab = @{ red = 0; coral = 12; orange = 30; amber = 42; yellow = 58; green = 125; cyan = 185; blue = 215; violet = 270; magenta = 315 }
        ($tab.GetEnumerator() | Sort-Object { $d = [math]::Abs($_.Value - $h) % 360; [math]::Min($d, 360 - $d) } | Select-Object -First 1).Key
    }
    if ($kc.GetValue('pixelSettings.ledColor') -ne $led) { $kc.SetValue('pixelSettings.ledColor', $led); Touch-Clock }
    $kc.Close(); $msg += "relógio $led"
}
Write-Host "Bloqueio: $($msg -join ', ')."
Stop-Transcript | Out-Null
