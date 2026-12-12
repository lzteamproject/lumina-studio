# Explorador de Arquivos com cores Monet (Material 3 Expressive).
#  - janela de cópia/movimentação (File Operation Styler) e barras de progresso (Copy Progress Styles)
#  - ícones/glifos do Explorador (Explorer Glyphs Colorizer)
#  - se o mod "Windows 11 File Explorer Styler" estiver instalado: barra de comandos, abas e endereço em pílula
# config.json: explorerExpressive (bool). Desligado: volta os valores originais guardados na 1ª execução.
# Rodar como administrador (o vigia "Monet Icon Pack" já roda assim).

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
Start-Transcript -Path (Join-Path $PSScriptRoot 'explorador.log') -Force | Out-Null

$cfg = Get-MonetConfig
# o Explorador segue o claro/escuro do Windows (não o modo dos ícones), então a paleta acompanha ele
$pc = [ordered]@{}; foreach ($x in $cfg.Keys) { $pc[$x] = $cfg[$x] }
$luz = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction SilentlyContinue).AppsUseLightTheme
if ($null -ne $luz) { $pc.modo = if ($luz -eq 1) { 'claro' } else { 'escuro' } }
$P = Get-MonetPalette ([double]::NaN) ([double]::NaN) $pc
function Rad([double]$v) { Get-MonetRadius $v $cfg }
$root = 'SOFTWARE\Windhawk\Engine\Mods'
$origFile = Join-Path $script:MonetBase 'explorador-original.json'

$alvos = [ordered]@{
    'copy-progress-styles'      = 'accentColor', 'trackColor', 'cornerRadius'
    'file-operation-styler'     = 'customization.colors.accentOverride', 'customization.colors.backgroundOverride',
                                  'customization.colors.primaryTextOverride', 'customization.colors.secondaryTextOverride', 'customization.colors.inactiveOverride'
    'explorer-glyphs-colorizer' = 'colorMode', 'customColor'
}
function Open-Set($m, $w = $false) { [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$root\$m\Settings", $w) }
function Touch($m) { $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$root\$m", $true); if ($k) { $k.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $k.Close() } }

# guarda os originais uma vez
if (-not (Test-Path $origFile)) {
    $o = [ordered]@{}
    foreach ($m in $alvos.Keys) {
        $k = Open-Set $m; if (-not $k) { continue }
        $d = [ordered]@{}; foreach ($n in $alvos[$m]) { $v = $k.GetValue($n); if ($null -ne $v) { $d[$n] = @{ v = $v; k = "$($k.GetValueKind($n))" } } }
        $o[$m] = $d; $k.Close()
    }
    $o | ConvertTo-Json -Depth 5 | Set-Content $origFile -Encoding UTF8
}

function Set-Vals($m, $vals) {
    $k = Open-Set $m $true; if (-not $k) { return $false }
    foreach ($n in $vals.Keys) { $v = $vals[$n]; if ($v -is [int]) { $k.SetValue($n, $v, 'DWord') } else { $k.SetValue($n, [string]$v) } }
    $k.Close(); Touch $m; $true
}

if ($cfg.explorerExpressive -eq $false) {
    $o = Get-Content $origFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($m in $o.PSObject.Properties) {
        $k = Open-Set $m.Name $true; if (-not $k) { continue }
        foreach ($p in $m.Value.PSObject.Properties) { if ($p.Value.k -eq 'DWord') { $k.SetValue($p.Name, [int]$p.Value.v, 'DWord') } else { $k.SetValue($p.Name, [string]$p.Value.v) } }
        $k.Close(); Touch $m.Name
    }
    $kf = Open-Set 'windows-11-file-explorer-styler' $true
    if ($kf) { $kf.GetValueNames() | Where-Object { $_.StartsWith('controlStyles') } | ForEach-Object { $kf.DeleteValue($_) }; $kf.SetValue('controlStyles[0].target', ''); $kf.SetValue('controlStyles[0].styles[0]', ''); $kf.Close(); Touch 'windows-11-file-explorer-styler' }
    Write-Host 'Explorador: valores originais restaurados.'
    Stop-Transcript | Out-Null; return
}

$feitos = @()
if (Set-Vals 'copy-progress-styles' ([ordered]@{ accentColor = $P.primary; trackColor = $P.high; cornerRadius = [int](Rad 8) })) { $feitos += 'barras de progresso' }
if (Set-Vals 'file-operation-styler' ([ordered]@{
        'customization.colors.accentOverride'        = $P.primary
        'customization.colors.backgroundOverride'    = $P.surface
        'customization.colors.primaryTextOverride'   = $P.onSurface
        'customization.colors.secondaryTextOverride' = $P.soft
        'customization.colors.inactiveOverride'      = $P.high })) { $feitos += 'janela de cópia' }
# glifos: com "usar como cor de destaque" ligado o destaque já é o Monet; senão usa a primária direto
$glifo = if ($cfg.aplicarDestaque) { [ordered]@{ colorMode = 'accent' } } else { [ordered]@{ colorMode = 'custom'; customColor = $P.primary } }
if (Set-Vals 'explorer-glyphs-colorizer' $glifo) { $feitos += 'ícones do Explorador' }

# barra de comandos/abas: só se o File Explorer Styler estiver instalado
$fes = 'windows-11-file-explorer-styler'
if (Open-Set $fes) {
    function S($c, $op = 1) { "<SolidColorBrush Color=`"$c`" Opacity=`"$op`"/>" }
    $rules = @(
        # abas em pílula (sem as curvas e linhas do estilo padrão)
        @{ t = 'Grid#TabContainerGrid > Border#LeftBottomBorderLine'; s = @('Visibility=Collapsed') }
        @{ t = 'Grid#TabContainerGrid > Border#RightBottomBorderLine'; s = @('Visibility=Collapsed') }
        @{ t = 'TabViewItem'; s = @('Margin=0,0,4,0') }
        @{ t = 'TabViewItem > Grid#LayoutRoot'; s = @("CornerRadius=$(Rad 16)", 'Margin=2,5,0,5') }
        @{ t = 'TabViewItem > Grid#LayoutRoot > Canvas'; s = @('Visibility=Collapsed') }
        @{ t = 'TabViewItem > Grid#LayoutRoot > Grid#TabContainer'; s = @('Background=Transparent', 'BorderThickness=0') }
        @{ t = 'TabViewItem > Grid#LayoutRoot@CommonStates'; s = @(
            'Background@Normal=Transparent', "Background@PointerOver:=$(S $P.high)", "Background@Pressed:=$(S $P.high)",
            "Background@Selected:=$(S $P.secCont)", "Background@PointerOverSelected:=$(S $P.secCont)", "Background@PressedSelected:=$(S $P.secCont)") }
        @{ t = 'Grid#TabContainerGrid > Border > Button#AddButton'; s = @("CornerRadius=$(Rad 16)") }
        # barra de comandos: cartão arredondado na superfície Monet, botões arredondados
        @{ t = 'FileExplorerExtensions.CommandBarControl_Wave1 > Grid, Grid#CommandBarControlRootGrid'; s = @('Background=Transparent', 'BorderThickness=0') }
        @{ t = 'CommandBar#FileExplorerCommandBar'; s = @("Background:=$(S $P.cont)", "CornerRadius=$(Rad 20)") }
        @{ t = 'CommandBar#FileExplorerSecondaryCommandBar'; s = @("Background:=$(S $P.cont)", "CornerRadius=$(Rad 20)") }
        @{ t = 'Microsoft.UI.Xaml.Controls.AppBarButton'; s = @("CornerRadius=$(Rad 16)") }
        @{ t = 'Microsoft.UI.Xaml.Controls.AppBarToggleButton'; s = @("CornerRadius=$(Rad 16)") }
        @{ t = 'Microsoft.UI.Xaml.Controls.AppBarButton > Grid@CommonStates'; s = @("Background@PointerOver:=$(S $P.high)", "Background@Pressed:=$(S $P.secCont)") }
        # barra de navegação: endereço e pesquisa em pílula
        @{ t = 'Grid#NavigationBarControlGrid'; s = @('Background=Transparent') }
        @{ t = 'Grid#PART_LayoutRoot'; s = @("Background:=$(S $P.high)", "CornerRadius=$(Rad 20)", 'BorderThickness=0') }
        @{ t = 'AutoSuggestBox#FileExplorerSearchBox > Grid#LayoutRoot > TextBox > Grid@CommonStates > Border#BorderElement'; s = @(
            "Background:=$(S $P.high)", "CornerRadius=$(Rad 20)", 'BorderThickness=0') }
        @{ t = 'Microsoft.UI.Xaml.Controls.AppBarButton#backButton'; s = @("CornerRadius=$(Rad 18)") }
        @{ t = 'Microsoft.UI.Xaml.Controls.AppBarButton#forwardButton'; s = @("CornerRadius=$(Rad 18)") }
        @{ t = 'Microsoft.UI.Xaml.Controls.AppBarButton#upButton'; s = @("CornerRadius=$(Rad 18)") }
        @{ t = 'Microsoft.UI.Xaml.Controls.AppBarButton#refreshButton'; s = @("CornerRadius=$(Rad 18)") }
        @{ t = 'ToolTip'; s = @("CornerRadius=$(Rad 10)") }
    )
    $k = Open-Set $fes $true
    $k.GetValueNames() | Where-Object { $_.StartsWith('controlStyles') } | ForEach-Object { $k.DeleteValue($_) }
    for ($i = 0; $i -lt $rules.Count; $i++) {
        $k.SetValue("controlStyles[$i].target", $rules[$i].t)
        for ($j = 0; $j -lt $rules[$i].s.Count; $j++) { $k.SetValue("controlStyles[$i].styles[$j]", $rules[$i].s[$j]) }
    }
    $k.Close(); Touch $fes; $feitos += 'barra de comandos e abas'
}
Write-Host "Explorador: $($feitos -join ', ') (primária $($P.primary))."
Stop-Transcript | Out-Null
