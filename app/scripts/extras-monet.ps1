# Extras Monet: aplica a paleta Material You 3 nos mods adicionais já instalados no Windhawk:
#  - gpu-accelerated-explorer-view (cor e cantos da seleção no Explorador GPU)
#  - desktop-icon-selection-style (caixa de seleção da Área de Trabalho)
#  - windows-11-settings-styler (superfície/cartões em Configurações mantendo o tema StoreFrame11)
# config.json: extrasExpressive (bool, padrão true). Desligado: restaura extras-original.json.

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
Start-Transcript -Path (Join-Path $PSScriptRoot 'extras-monet.log') -Force | Out-Null

$cfg = Get-MonetConfig
$P = Get-MonetPalette ([double]::NaN) ([double]::NaN) $cfg
function Rad([double]$v) { Get-MonetRadius $v $cfg }
$root = 'SOFTWARE\Windhawk\Engine\Mods'
$origFile = Join-Path $script:MonetBase 'extras-original.json'

function Open-Set($m, $w = $false) { [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$root\$m\Settings", $w) }
function Touch($m) { $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$root\$m", $true); if ($k) { $k.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $k.Close() } }

$alvos = [ordered]@{
    'gpu-accelerated-explorer-view' = 'Selection.selectionColor', 'Selection.selectionRadius', 'Selection.gridSelectionRadius'
    'desktop-icon-selection-style'  = 'fillColor', 'glowColor', 'borderColor', 'cornerRadius'
}

if (-not (Test-Path $origFile)) {
    $o = [ordered]@{}
    foreach ($m in $alvos.Keys) {
        $k = Open-Set $m; if (-not $k) { continue }
        $d = [ordered]@{}
        foreach ($n in $alvos[$m]) {
            $v = $k.GetValue($n)
            if ($null -ne $v) { $d[$n] = @{ v = $v; k = "$($k.GetValueKind($n))" } }
        }
        $o[$m] = $d; $k.Close()
    }
    $o | ConvertTo-Json -Depth 5 | Set-Content $origFile -Encoding UTF8
}

function Set-Vals($m, $vals) {
    $k = Open-Set $m $true; if (-not $k) { return $false }
    foreach ($n in $vals.Keys) {
        $v = $vals[$n]
        if ($v -is [int]) { $k.SetValue($n, $v, 'DWord') } else { $k.SetValue($n, [string]$v) }
    }
    $k.Close(); Touch $m; $true
}

if ($cfg.extrasExpressive -eq $false) {
    if (Test-Path $origFile) {
        $o = Get-Content $origFile -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($m in $o.PSObject.Properties) {
            $k = Open-Set $m.Name $true; if (-not $k) { continue }
            foreach ($p in $m.Value.PSObject.Properties) {
                if ($p.Value.k -eq 'DWord') { $k.SetValue($p.Name, [int]$p.Value.v, 'DWord') }
                else { $k.SetValue($p.Name, [string]$p.Value.v) }
            }
            $k.Close(); Touch $m.Name
        }
    }
    $ks = Open-Set 'windows-11-settings-styler' $true
    if ($ks) {
        $ks.GetValueNames() | Where-Object { $_.StartsWith('controlStyles') } | ForEach-Object { $ks.DeleteValue($_) }
        $ks.SetValue('controlStyles[0].target', ''); $ks.SetValue('controlStyles[0].styles[0]', '')
        $ks.Close(); Touch 'windows-11-settings-styler'
    }
    Write-Host 'Extras Monet: valores originais restaurados.'
    Stop-Transcript | Out-Null; return
}

$feitos = @()

# 1) GPU Accelerated Explorer View
$selColor = if ($cfg.aplicarDestaque) { 'accent' } else { $P.primary }
if (Set-Vals 'gpu-accelerated-explorer-view' ([ordered]@{
    'Selection.selectionColor'      = $selColor
    'Selection.selectionRadius'     = [int](Rad 8)
    'Selection.gridSelectionRadius' = [int](Rad 14)
})) { $feitos += 'Explorer GPU' }

# 2) Desktop Icon Selection Style
if (Set-Vals 'desktop-icon-selection-style' ([ordered]@{
    'fillColor'    = $P.primary
    'glowColor'    = $P.primary
    'borderColor'  = $P.onSurface
    'cornerRadius' = [int](Rad 10)
})) { $feitos += 'Área de trabalho' }

# 3) Windows 11 Settings Styler (sobrepõe superfícies/cartões mantendo o layout StoreFrame11)
$ks = Open-Set 'windows-11-settings-styler' $true
if ($ks) {
    $rules = @(
        @{ t = 'NavigationView#NavigationView > Grid#RootGrid'; s = @("Background=$($P.surface)") }
        @{ t = 'Grid#ContentGrid'; s = @("Background=$($P.surface)") }
        @{ t = 'Border#SettingsCardRootBorder, SettingsCard'; s = @("CornerRadius=$(Rad 14)") }
    )
    $ks.GetValueNames() | Where-Object { $_.StartsWith('controlStyles') } | ForEach-Object { $ks.DeleteValue($_) }
    for ($i = 0; $i -lt $rules.Count; $i++) {
        $ks.SetValue("controlStyles[$i].target", $rules[$i].t)
        for ($j = 0; $j -lt $rules[$i].s.Count; $j++) { $ks.SetValue("controlStyles[$i].styles[$j]", $rules[$i].s[$j]) }
    }
    $ks.Close(); Touch 'windows-11-settings-styler'; $feitos += 'Configurações'
}

Write-Host "Extras Monet: $($feitos -join ', ') (primária $($P.primary))."
Stop-Transcript | Out-Null
