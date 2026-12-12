# Ícones de pasta Monet: desenha uma pasta no estilo Material nas cores da paleta e aplica no sistema todo
# (HKLM ...\Explorer\Shell Icons 3 e 4). config.json: pastasMonet (bool). Desligado: remove e volta o ícone padrão.
# Rodar como administrador.

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
Start-Transcript -Path (Join-Path $PSScriptRoot 'pastas.log') -Force | Out-Null
Add-Type -AssemblyName System.Drawing

$cfg = Get-MonetConfig
$dir = Join-Path $script:MonetBase 'pastas'
$keyPath = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
$origFile = Join-Path $script:MonetBase 'pastas-original.json'

$k = [Microsoft.Win32.Registry]::LocalMachine.CreateSubKey($keyPath)
if (-not (Test-Path $origFile)) {
    @{ '3' = $k.GetValue('3'); '4' = $k.GetValue('4') } | ConvertTo-Json | Set-Content $origFile -Encoding UTF8
}
function Refresh-Icons { Start-Process "$env:WINDIR\System32\ie4uinit.exe" -ArgumentList '-show' -WindowStyle Hidden -Wait -ErrorAction SilentlyContinue }

if ($cfg.pastasMonet -eq $false) {
    $o = Get-Content $origFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($n in '3', '4') { if ($o.$n) { $k.SetValue($n, $o.$n) } else { $k.DeleteValue($n, $false) } }
    $k.Close(); Refresh-Icons
    Write-Host 'Pastas: ícone padrão restaurado.'; Stop-Transcript | Out-Null; return
}

$P = Get-MonetPalette ([double]::NaN) ([double]::NaN) $cfg
function C($hex, $a = 255) { $c = [Drawing.ColorTranslator]::FromHtml($hex); [Drawing.Color]::FromArgb($a, $c) }
function RoundRect($x, $y, $w, $h, $r) {
    $p = New-Object Drawing.Drawing2D.GraphicsPath; $d = $r * 2
    $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90); $p.CloseFigure(); $p
}
# tons: aba e fundo no container secundário, frente na primária (claro: frente mais escura para contrastar)
$back = C $P.secCont; $front = C $P.primary; $frontLo = C $P.tertiary
function New-Folder([int]$s, [bool]$open) {
    $bmp = New-Object Drawing.Bitmap $s, $s; $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.Clear([Drawing.Color]::Transparent)
    $u = $s / 32.0
    # parte de trás com a aba
    $tab = New-Object Drawing.Drawing2D.GraphicsPath
    $tab.AddArc(2 * $u, 5 * $u, 4 * $u, 4 * $u, 180, 90)
    $tab.AddLine(4 * $u, 5 * $u, 11 * $u, 5 * $u); $tab.AddLine(11 * $u, 5 * $u, 14 * $u, 8 * $u)
    $tab.AddArc(26 * $u, 8 * $u, 4 * $u, 4 * $u, 270, 90); $tab.AddLine(30 * $u, 10 * $u, 30 * $u, 26 * $u)
    $tab.AddLine(30 * $u, 26 * $u, 2 * $u, 26 * $u); $tab.CloseFigure()
    $g.FillPath((New-Object Drawing.SolidBrush $back), $tab)
    # frente
    $fy = if ($open) { 13 } else { 11 }
    $fr = RoundRect (2 * $u) ($fy * $u) (28 * $u) ((27 - $fy) * $u) ([math]::Max(1.0, 3 * $u))
    if ($open) { $m = New-Object Drawing.Drawing2D.Matrix; $m.Shear(-0.12, 0); $m.Translate(1.6 * $u, 0, 'Append'); $fr.Transform($m) }
    $br = New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.PointF 0, ($fy * $u)), (New-Object Drawing.PointF 0, (27 * $u)), $front, ([Drawing.Color]::FromArgb(255,
        [int](($front.R * 3 + $frontLo.R) / 4), [int](($front.G * 3 + $frontLo.G) / 4), [int](($front.B * 3 + $frontLo.B) / 4))))
    $g.FillPath($br, $fr)
    if ($s -ge 48) { $g.DrawLine((New-Object Drawing.Pen ([Drawing.Color]::FromArgb(60, 255, 255, 255)), ($u * 0.8)), 4 * $u, ($fy + 1.2) * $u, 28 * $u, ($fy + 1.2) * $u) }
    $g.Dispose(); $bmp
}
function Save-Ico($file, [bool]$open) {
    $sizes = 256, 128, 64, 48, 32, 24, 20, 16
    $pngs = foreach ($s in $sizes) { $b = New-Folder $s $open; $ms = New-Object IO.MemoryStream; $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $b.Dispose(); , $ms.ToArray() }
    $out = New-Object IO.MemoryStream; $bw = New-Object IO.BinaryWriter $out
    $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count); $off = 6 + 16 * $sizes.Count
    for ($i = 0; $i -lt $sizes.Count; $i++) {
        $d = if ($sizes[$i] -ge 256) { 0 } else { $sizes[$i] }
        $bw.Write([byte]$d); $bw.Write([byte]$d); $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([uint16]1); $bw.Write([uint16]32)
        $bw.Write([uint32]$pngs[$i].Length); $bw.Write([uint32]$off); $off += $pngs[$i].Length
    }
    foreach ($p in $pngs) { $bw.Write($p) }; $bw.Flush(); [IO.File]::WriteAllBytes($file, $out.ToArray())
}

New-Item -ItemType Directory -Force $dir | Out-Null
# nome muda com a cor: o Windows guarda ícones em cache pelo caminho
$id = "$($P.secCont)$($P.primary)$($P.tertiary)" -replace '#', ''
$fechada = Join-Path $dir "pasta-$id.ico"; $aberta = Join-Path $dir "pasta-aberta-$id.ico"
if (-not (Test-Path $fechada)) {
    Get-ChildItem $dir -Filter *.ico | Remove-Item -Force -ErrorAction SilentlyContinue
    Save-Ico $fechada $false; Save-Ico $aberta $true
}
if ($k.GetValue('3') -ne "$fechada,0") {
    $k.SetValue('3', "$fechada,0"); $k.SetValue('4', "$aberta,0")
    Refresh-Icons
}
$k.Close()
Write-Host "Pastas: ícones Monet ($($P.secCont) / $($P.primary))."
Stop-Transcript | Out-Null
