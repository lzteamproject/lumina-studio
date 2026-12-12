# Menus de contexto e janelas no estilo Material 3 Expressive, com as cores Monet.
#  - menus clássicos (Translucent Flyouts): acrílico tingido com a superfície Monet, borda tonal, cantos grandes
#  - Win32 UI Modernizer: cor de destaque = primária Monet, realce dos itens em pílula, indicador em pílula no Explorer
#  - menus WinUI (Windows 11): cantos maiores
#  - janelas (Custom Corner Radius): cantos conforme a opção "Cantos" do app
# Desligado (janelasExpressive = false): volta os valores originais guardados na primeira execução.
# Rodar como administrador (o vigia "Monet Icon Pack" já roda assim).

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
Start-Transcript -Path (Join-Path $PSScriptRoot 'janelas.log') -Force | Out-Null

$cfg = Get-MonetConfig
$root = 'SOFTWARE\Windhawk\Engine\Mods'
$origFile = Join-Path $script:MonetBase 'janelas-original.json'

# o que este script controla
$chaves = @{
    'translucent-flyouts-controller' = @('global.effectType', 'global.cornerType', 'global.darkModeGradientColor', 'global.lightModeGradientColor', 'global.darkModeBorderColor', 'global.lightModeBorderColor', 'global.enableDropShadow')
    'win32-ui-modernizer'            = @('GeneralSection.CustomAccentColor', 'GeneralSection.MenuCornerStyle', 'GeneralSection.MenuHoverRadius', 'ExplorerSection.NavPanePill', 'ExplorerSection.AccentColorize')
    'winui-context-menu-animation'   = @('cornerRadius.enabled', 'cornerRadius.radius', 'cornerRadius.smallRadius')
    'custom-corner-radius'           = @('radius', 'smallRadius', 'tooltipRadius')
    'translucent-windows'            = @('BackgroundEffects.type', 'BackgroundEffects.AccentBlurBehind')
    'brave-acrylic'                  = @('transparentBackground', 'popupOpacity')
}

function Get-Val($mod, $name) { $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$root\$mod\Settings"); if ($k) { $v = $k.GetValue($name); $k.Close(); $v } }
function Set-Vals($mod, [hashtable]$vals) {
    $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$root\$mod\Settings", $true)
    if (-not $k) { Write-Host "mod $mod não instalado, pulando"; return }
    foreach ($n in $vals.Keys) {
        $v = $vals[$n]
        if ($v -is [int]) { $k.SetValue($n, $v, 'DWord') } else { $k.SetValue($n, [string]$v, 'String') }
    }
    $k.Close()
    $mk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$root\$mod", $true)
    $mk.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $mk.Close()
}

# guarda os valores originais uma única vez (para poder desligar)
if (-not (Test-Path $origFile)) {
    $o = @{}
    foreach ($mod in $chaves.Keys) { $o[$mod] = @{}; foreach ($n in $chaves[$mod]) { $v = Get-Val $mod $n; if ($null -ne $v) { $o[$mod][$n] = $v } } }
    $o | ConvertTo-Json -Depth 4 | Set-Content $origFile -Encoding UTF8
}

if ($cfg.janelasExpressive -eq $false) {
    $o = Get-Content $origFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($mod in $o.PSObject.Properties) {
        $h = @{}; foreach ($p in $mod.Value.PSObject.Properties) { $h[$p.Name] = if ($p.Value -is [long] -or $p.Value -is [int]) { [int]$p.Value } else { $p.Value } }
        if ($h.Count) { Set-Vals $mod.Name $h }
    }
    Write-Host 'Menus e janelas: valores originais restaurados.'
    Stop-Transcript | Out-Null
    return
}

$P = Get-MonetPalette -cfg $cfg
$cE = [ordered]@{}; foreach ($x in $cfg.Keys) { $cE[$x] = $cfg[$x] }; $cE.modo = 'escuro'; $PE = Get-MonetPalette -cfg $cE
$cC = [ordered]@{}; foreach ($x in $cfg.Keys) { $cC[$x] = $cfg[$x] }; $cC.modo = 'claro';  $PC = Get-MonetPalette -cfg $cC
function Argb([int]$alpha, [string]$hex) { '0x{0:X2}{1}' -f $alpha, $hex.TrimStart('#') }

# Estilo de vidro/transparência: solido | fosco (padrão) | acrilico
$vidro = if ($cfg.estiloVidro) { "$($cfg.estiloVidro)" } else { 'fosco' }
$flyAlpha, $flyEffect, $twType, $twAlphaHex, $braveOp, $braveBg = switch ($vidro) {
    'solido'   { 0xF2, 'solid',          'none',        'EE', 96, 0 }
    'acrilico' { 0x96, 'modern_acrylic', 'acrylicblur', '36', 54, 1 }
    default    { 0xC8, 'modern_acrylic', 'acrylicblur', '62', 74, 1 }
}

# 1) Menus clássicos: acrílico/vidro tingido Monet (os dois modos, o Windows escolhe), borda tonal, cantos grandes
Set-Vals 'translucent-flyouts-controller' @{
    'global.effectType'             = $flyEffect
    'global.cornerType'             = 'large_round'
    'global.darkModeGradientColor'  = (Argb $flyAlpha $PE.surface)
    'global.lightModeGradientColor' = (Argb $flyAlpha $PC.surface)
    'global.darkModeBorderColor'    = (Argb 0xFF $PE.high)
    'global.lightModeBorderColor'   = (Argb 0xFF $PC.high)
    'global.enableDropShadow'       = 1
}

# 1b) Janelas translúcidas e Brave Acrylic acompanhando o estilo de vidro + superfície Monet
$surfHex = $P.surface.TrimStart('#')
Set-Vals 'translucent-windows' @{
    'BackgroundEffects.type'             = $twType
    'BackgroundEffects.AccentBlurBehind' = ($twAlphaHex + $surfHex)
}
Set-Vals 'brave-acrylic' @{
    'transparentBackground' = $braveBg
    'popupOpacity'          = $braveOp
}

# 2) Destaque, realce em pílula e indicador em pílula no painel do Explorer
Set-Vals 'win32-ui-modernizer' @{
    'GeneralSection.CustomAccentColor' = $P.primary
    'GeneralSection.MenuCornerStyle'   = 'round'
    'GeneralSection.MenuHoverRadius'   = (Get-MonetRadius 8 $cfg)
    'ExplorerSection.NavPanePill'      = 'winui_top'
    'ExplorerSection.AccentColorize'   = 'interface'
}

# 3) Menus WinUI (botão direito do Windows 11)
Set-Vals 'winui-context-menu-animation' @{
    'cornerRadius.enabled'     = 1
    'cornerRadius.radius'      = (Get-MonetRadius 14 $cfg)
    'cornerRadius.smallRadius' = (Get-MonetRadius 8 $cfg)
}

# 4) Cantos das janelas
$o = Get-Content $origFile -Raw -Encoding UTF8 | ConvertFrom-Json
$baseR = if ($o.'custom-corner-radius'.radius) { [double]$o.'custom-corner-radius'.radius } else { 20 }
Set-Vals 'custom-corner-radius' @{
    'radius'        = (Get-MonetRadius $baseR $cfg)
    'smallRadius'   = (Get-MonetRadius $baseR $cfg)
    'tooltipRadius' = (Get-MonetRadius ([math]::Min($baseR, 14)) $cfg)
}

Write-Host "Menus e janelas: primária $($P.primary), superfície $($PE.surface)/$($PC.surface), estilo $($cfg.estiloCor), cantos $($cfg.cantos)."
Stop-Transcript | Out-Null
