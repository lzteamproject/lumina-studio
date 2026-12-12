# Controle de volume/brilho (mod OSD Custom Pill) no estilo Material 3 Expressive.
#  - pílula grossa como o slider do Android 16, flutuando acima da dock
#  - barra na cor de destaque do Windows (= Monet quando "Usar como cor de destaque do Windows" está ligado)
#  - animação de mola conforme a opção "Animação" do app
# config.json: osdExpressive (bool), tamanhoOsd (compacto|padrao|grande), animacao (suave|expressiva|rapida)
# Desligado: volta os valores originais guardados na primeira execução.
# Rodar como administrador (o vigia "Monet Icon Pack" já roda assim).

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
Start-Transcript -Path (Join-Path $PSScriptRoot 'volume.log') -Force | Out-Null

$cfg = Get-MonetConfig
$mod = 'SOFTWARE\Windhawk\Engine\Mods\osd-custom-pill'
$origFile = Join-Path $script:MonetBase 'volume-original.json'
$nomes = 'useWindowsAccent', 'widthPx', 'heightPx', 'bottomOffsetPx', 'responseMs', 'dampingPct',
         'deskWidthPx', 'deskHeightPx', 'deskBottomOffsetPx', 'deskResponseMs', 'deskDampingPct'

$k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$mod\Settings", $true)
if (-not $k) { Write-Host 'OSD Custom Pill não instalado.'; Stop-Transcript | Out-Null; return }

if (-not (Test-Path $origFile)) {
    $o = [ordered]@{}; foreach ($n in $nomes) { $v = $k.GetValue($n); if ($null -ne $v) { $o[$n] = $v } }
    $o | ConvertTo-Json | Set-Content $origFile -Encoding UTF8
}

if ($cfg.osdExpressive -eq $false) {
    $o = Get-Content $origFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($p in $o.PSObject.Properties) { $k.SetValue($p.Name, [int]$p.Value, 'DWord') }
    $msg = 'Volume: valores originais restaurados.'
} else {
    # tamanho da pílula (o "Cantos" do app não muda aqui: a pílula é sempre totalmente redonda)
    $w, $h = switch ("$($cfg.tamanhoOsd)") { 'compacto' { 210, 42 } 'grande' { 320, 62 } default { 264, 52 } }
    # mola: Expressive = resposta rápida com leve quique
    $resp, $damp = switch ("$($cfg.animacao)") { 'suave' { 480, 85 } 'rapida' { 300, 72 } default { 400, 55 } }
    $acima = 84   # a dock flutuante ocupa os 64 px de baixo + folga
    $vals = [ordered]@{
        useWindowsAccent = 1
        widthPx = $w; heightPx = $h; bottomOffsetPx = $acima; responseMs = $resp; dampingPct = $damp
        deskWidthPx = [int]($w * 0.85); deskHeightPx = $h; deskBottomOffsetPx = $acima; deskResponseMs = $resp; deskDampingPct = $damp
    }
    foreach ($n in $vals.Keys) { $k.SetValue($n, [int]$vals[$n], 'DWord') }
    $msg = "Volume: pílula ${w}x$h, mola $resp ms / $damp%, $acima px acima da borda."
}
$k.Close()
$mk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($mod, $true)
$mk.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $mk.Close()
Write-Host $msg
Stop-Transcript | Out-Null
