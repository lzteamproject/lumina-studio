# Central de notificações + ações rápidas no estilo Material 3 Expressive, com as cores Monet.
# Mantém o layout do tema do Notification Center Styler (ex.: Matter) e troca cores, cantos e botões.
# Lê C:\ProgramData\MonetIconPack\manifest.json (cor) e config.json (modo, notifExpressive).
# Rodar como administrador (o vigia "Monet Icon Pack" já roda assim).

$ErrorActionPreference = 'Stop'
$base = 'C:\ProgramData\MonetIconPack'
Start-Transcript -Path (Join-Path $PSScriptRoot 'notificacoes.log') -Force | Out-Null

$cfg = if (Test-Path "$base\config.json") { Get-Content "$base\config.json" -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }
$man = Get-Content "$base\manifest.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$modo = if ($cfg -and $cfg.modo) { $cfg.modo } else { 'claro' }
$h = if ($null -ne $man.matiz) { [double]$man.matiz } else { 260.0 }
$k = if ($null -ne $man.chroma) { [double]$man.chroma } else { 1.0 }

# paleta compartilhada (respeita estilo de cor, contraste e cantos escolhidos no app)
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
$mcfg = Get-MonetConfig
$P = Get-MonetPalette $h $k $mcfg
function Rad([double]$v) { Get-MonetRadius $v $mcfg }
function Acrylic($color, $tint, $lum) { "<AcrylicBrush TintColor=`"$color`" FallbackColor=`"$color`" TintOpacity=`"$tint`" TintLuminosityOpacity=`"$lum`" />" }
function Solid($color, $op = 1) { "<SolidColorBrush Color=`"$color`" Opacity=`"$op`" />" }

$rules = New-Object System.Collections.Generic.List[object]
function Add-Rule($target, [string[]]$styles) { $rules.Add(@{ t = $target; s = $styles }) }
$consts = [ordered]@{}

$ativo = -not ($cfg -and $cfg.notifExpressive -eq $false)
if ($ativo) {
    # Variáveis do tema (Matter usa base/overlay/overlay2/accentColor e raios r1..r3)
    $consts['base']        = Acrylic $P.surface 0.85 0.9
    $consts['overlay']     = Solid $P.cont 0.85
    $consts['overlay2']    = Solid $P.high 1
    $consts['accentColor'] = Solid $P.primary 1
    $consts['transparent'] = '<SolidColorBrush Color="Transparent"/>'
    $consts['r1'] = "$(Rad 28)"; $consts['r2'] = "$(Rad 22)"; $consts['r3'] = "$(Rad 18)"

    # Blocos de ações rápidas: pílulas grandes; ligado = cor primária, desligado = tonal
    Add-Rule 'ControlCenter.PaginatedToggleButton > ContentPresenter#ContentPresenter@CommonStates' @(
        "Background@Normal:=$(Solid $P.high 1)", "Background@PointerOver:=$(Solid $P.secCont 1)", "Background@Pressed:=$(Solid $P.secCont 1)",
        "Background@Checked:=$(Solid $P.primary 1)", "Background@CheckedPointerOver:=$(Solid $P.primary 0.88)", "Background@CheckedPressed:=$(Solid $P.primary 0.75)",
        "Foreground@Checked:=$($P.onPrimary)", "Foreground@CheckedPointerOver:=$($P.onPrimary)", "Foreground@CheckedPressed:=$($P.onPrimary)",
        "CornerRadius=$(Rad 24)", 'BorderThickness=0')
    Add-Rule 'QuickActions.AccessibleToggleButton#ToggleButton' @("CornerRadius=$(Rad 24)", 'BorderThickness=0')
    Add-Rule 'QuickActions.AccessibleToggleButton#SplitL2Button' @("CornerRadius=$(Rad 24)", 'BorderThickness=0')

    # Barra de volume/brilho grossa e arredondada (estilo Android 16)
    Add-Rule 'Windows.UI.Xaml.Shapes.Rectangle#HorizontalTrackRect' @('Height=16', 'RadiusX=8', 'RadiusY=8', "Fill:=$(Solid $P.high 1)")
    Add-Rule 'Windows.UI.Xaml.Shapes.Rectangle#HorizontalDecreaseRect' @('Height=16', 'RadiusX=8', 'RadiusY=8', "Fill:=$(Solid $P.primary 1)")

    # Mídia: play em destaque (pílula primária), anterior/próximo tonais
    $mid = 'Windows.UI.Xaml.Controls.ContentPresenter#ContentPresenter@CommonStates'
    Add-Rule "Windows.UI.Xaml.Controls.Button#PlayPauseButton > $mid" @(
        "Background@Normal:=$(Solid $P.primary 1)", "Background@PointerOver:=$(Solid $P.primary 0.85)", "Background@Pressed:=$(Solid $P.primary 0.7)",
        "Foreground=$($P.onPrimary)", 'Width=64', 'Height=44', "CornerRadius=$(Rad 22)")
    foreach ($b in 'PreviousButton', 'NextButton') {
        Add-Rule "Windows.UI.Xaml.Controls.Primitives.RepeatButton#$b > $mid" @(
            "Background@Normal:=$(Solid $P.secCont 1)", "Background@PointerOver:=$(Solid $P.high 1)", "Background@Pressed:=$(Solid $P.high 1)",
            "Foreground=$($P.onSecCont)", 'Width=44', 'Height=44', "CornerRadius=$(Rad 22)")
    }

    # Notificações: cartões grandes e cabeçalho do app em pílula tonal
    Add-Rule 'Border#ToastBackgroundBorder, Border#ToastBackgroundBorder2' @("CornerRadius=$(Rad 24)")
    Add-Rule 'ActionCenter.FlexibleItemView' @("CornerRadius=$(Rad 24)")
    Add-Rule 'Windows.UI.Xaml.Controls.Grid#RootGrid > Windows.UI.Xaml.Controls.ContentPresenter#ContentPresenter' @(
        "Background:=$(Solid $P.secCont 1)", "Foreground=$($P.onSecCont)", "CornerRadius=$(Rad 16)")
    Add-Rule 'Windows.UI.Xaml.Controls.ListViewHeaderItem' @("CornerRadius=$(Rad 16)")
    Add-Rule 'Button#ClearAll' @("Background:=$(Solid $P.secCont 1)", "Foreground=$($P.onSecCont)", "CornerRadius=$(Rad 16)", 'BorderThickness=0')

    # Calendário: dias da semana tonais, dias em círculo
    Add-Rule 'Windows.UI.Xaml.Controls.Grid#WeekDayNames' @("Background:=$(Solid $P.secCont 1)", "CornerRadius=$(Rad 16)")
    Add-Rule 'Windows.UI.Xaml.Controls.CalendarViewDayItem' @("CornerRadius=$(Rad 20)")
    Add-Rule 'Windows.UI.Xaml.Controls.CalendarViewDayItem > Windows.UI.Xaml.Controls.Border' @("CornerRadius=$(Rad 20)")

    # Botões do rodapé (editar, configurações, bateria) em pílula
    Add-Rule 'Windows.UI.Xaml.Controls.Button#FooterButton[AutomationProperties.Name = All settings]' @("CornerRadius=$(Rad 18)")
}

# ---- junta com o tema de layout (o tema seria aplicado depois e ganharia nas cores) ----
$mod = 'SOFTWARE\Windhawk\Engine\Mods\windows-11-notification-center-styler'
$baseFile = "$base\notif-tema-base.txt"
$temaAtual = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$mod\Settings").GetValue('theme')
if ($temaAtual) { Set-Content $baseFile $temaAtual -Encoding UTF8 }
$temaBase = if (Test-Path $baseFile) { (Get-Content $baseFile -Raw).Trim() } else { '' }

$src = 'C:\ProgramData\Windhawk\ModsSource\windows-11-notification-center-styler.wh.cpp'
function Unescape($s) { $s -replace '\\"', '"' -replace '\\\\', '\' }
function Get-ThemeBlock($name) {
    if (-not $name -or -not (Test-Path $src)) { return $null }
    $code = [IO.File]::ReadAllText($src)
    $id = 'g_theme' + ($name -replace '[^A-Za-z0-9]', '_')
    $i = $code.IndexOf("const Theme $id = {{"); if ($i -lt 0) { return $null }
    $code.Substring($i, $code.IndexOf('}};', $i) - $i)
}
$block = Get-ThemeBlock $temaBase
$final = New-Object System.Collections.Generic.List[object]
$themeConsts = [ordered]@{}
if ($ativo -and $block) {
    $strItem = 'L"(?:[^"\\]|\\.)*"'
    foreach ($m in [regex]::Matches($block, "ThemeTargetStyles\{L`"((?:[^`"\\]|\\.)*)`",\s*\{((?:\s*$strItem,?)*)\s*\}\}", 'Singleline')) {
        $styles = @([regex]::Matches($m.Groups[2].Value, 'L"((?:[^"\\]|\\.)*)"') | ForEach-Object { Unescape $_.Groups[1].Value })
        $final.Add(@{ t = (Unescape $m.Groups[1].Value); s = $styles })
    }
    # constantes do tema: segundo bloco { L"nome = valor", ... }
    $last = $block.LastIndexOf('ThemeTargetStyles{')
    $ci = if ($last -ge 0) { $block.IndexOf('}, {', $last) } else { -1 }
    if ($ci -gt 0) {
        $tail = $block.Substring($ci + 4)
        $end = $tail.IndexOf('}, {'); if ($end -gt 0) { $tail = $tail.Substring(0, $end) }   # ignora themeResourceVariables
        foreach ($m in [regex]::Matches($tail, 'L"((?:[^"\\]|\\.)*)"')) {
            $kv = (Unescape $m.Groups[1].Value) -split '=', 2
            if ($kv.Count -eq 2) { $themeConsts[$kv[0].Trim()] = $kv[1].Trim() }
        }
    }
}
function Prop($s) { (($s -split ':?=', 2)[0]).Trim() }
if ($ativo) {
    foreach ($tr in $final) {
        $mine = $rules | Where-Object { $_.t -eq $tr.t } | Select-Object -First 1
        if ($mine) {
            $props = $mine.s | ForEach-Object { Prop $_ }
            $tr.s = @($tr.s | Where-Object { $props -notcontains (Prop $_) }) + $mine.s
            $mine.usado = $true
        }
    }
    foreach ($r in $rules) { if (-not $r.usado) { $final.Add($r) } }
    foreach ($key in $consts.Keys) { $themeConsts[$key] = $consts[$key] }
}
$novoTema = if ($ativo) { '' } else { $temaBase }

# ---- grava ----
$rk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$mod\Settings", $true)
$rk.GetValueNames() | Where-Object { $_.StartsWith('controlStyles') -or $_.StartsWith('styleConstants') } | ForEach-Object { $rk.DeleteValue($_) }
$rk.SetValue('theme', $novoTema)
if ($final.Count -eq 0) { $rk.SetValue('controlStyles[0].target', ''); $rk.SetValue('controlStyles[0].styles[0]', '') }
for ($i = 0; $i -lt $final.Count; $i++) {
    $rk.SetValue("controlStyles[$i].target", $final[$i].t)
    for ($j = 0; $j -lt $final[$i].s.Count; $j++) { $rk.SetValue("controlStyles[$i].styles[$j]", $final[$i].s[$j]) }
}
$n = 0
if ($ativo) { foreach ($key in $themeConsts.Keys) { $rk.SetValue("styleConstants[$n]", "$key=$($themeConsts[$key])"); $n++ } }
if ($n -eq 0) { $rk.SetValue('styleConstants[0]', '') }
$rk.Close()
$mk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($mod, $true)
$mk.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $mk.Close()
Write-Host "Notificações: $($final.Count) regras, $n constantes (layout: $temaBase) ($modo, primária $($P.primary))."
Stop-Transcript | Out-Null
