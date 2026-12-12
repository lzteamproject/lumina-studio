# Menu Iniciar no estilo Material 3 Expressive, com as cores Monet do momento.
# Mantém o tema do Start Menu Styler (layout) e aplica por cima: superfícies tonais, cantos grandes,
# ícones em placas com o formato escolhido, cabeçalhos em pílula e botão de energia em destaque.
# Lê C:\ProgramData\MonetIconPack\manifest.json (cor) e config.json (modo, formato, menuExpressive).
# Rodar como administrador (o vigia "Monet Icon Pack" já roda assim).

$ErrorActionPreference = 'Stop'
$base = 'C:\ProgramData\MonetIconPack'
Start-Transcript -Path (Join-Path $PSScriptRoot 'menu-iniciar.log') -Force | Out-Null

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
$tile = $man.fundo   # mesma cor das placas da dock

# Formato dos ícones (o mesmo da barra), para uma placa de 48 px
$formas = @{ circulo = '24'; squircle = '15'; arredondado = '9'; quadrado = '4'; gota = '24,24,6,24'; folha = '24,6,24,6'; pilula = '19' }
$cr = $formas['squircle']; if ($cfg -and $cfg.forma -and $formas.ContainsKey($cfg.forma)) { $cr = $formas[$cfg.forma] }

function Acrylic($color, $tint, $lum) { "<AcrylicBrush TintColor=`"$color`" FallbackColor=`"$color`" TintOpacity=`"$tint`" TintLuminosityOpacity=`"$lum`" />" }
function Solid($color, $op = 1) { "<SolidColorBrush Color=`"$color`" Opacity=`"$op`" />" }

$rules = New-Object System.Collections.Generic.List[object]
function Add-Rule($target, [string[]]$styles) { $rules.Add(@{ t = $target; s = $styles }) }

if (-not ($cfg -and $cfg.menuExpressive -eq $false)) {
    # 1) Painéis: superfície tonal translúcida e cantos grandes
    Add-Rule 'Border#AcrylicBorder' @("Background:=$(Acrylic $P.surface 0.82 0.9)", "CornerRadius=$(Rad 32)")
    Add-Rule 'Border#AcrylicOverlay' @("Background:=$(Solid $P.cont 0.55)", "CornerRadius=$(Rad 28)")
    Add-Rule 'Border#StartDropShadow' @("CornerRadius=$(Rad 32)")
    Add-Rule 'Border#RightCompanionDropShadow' @("CornerRadius=$(Rad 32)")
    Add-Rule 'Grid#CompanionRoot > Border#AcrylicBorder' @("Background:=$(Acrylic $P.surface 0.82 0.9)", "CornerRadius=$(Rad 32)")

    # 2) Títulos na cor primária, mais fortes
    Add-Rule 'TextBlock#PinnedListHeaderText' @("Foreground=$($P.primary)", 'FontSize=18', 'FontWeight=SemiBold')
    Add-Rule 'TextBlock#AllListHeadingText' @("Foreground=$($P.primary)", 'FontSize=18', 'FontWeight=SemiBold')

    # 3) Ícones fixados dentro de placas com o formato e a cor da dock
    Add-Rule 'StartMenu.PinnedListTile > Grid > Grid#LogoContainer' @(
        "Background=$tile", "CornerRadius=$cr", 'Width=52', 'Height=52', 'Padding=10')
    Add-Rule 'GridViewItem > Border#ContentBorder@CommonStates > Grid#DroppedFlickerWorkaroundWrapper > Border#BackgroundBorder' @(
        "CornerRadius=$(Rad 22)", "Background@PointerOver:=$(Solid $P.secCont 0.6)", "Background@Pressed:=$(Solid $P.secCont 0.9)")

    # 4) Letras do índice (#, A, B...) como pílulas tonais
    Add-Rule 'Button#Header > Border#Border@CommonStates' @(
        "Background:=$(Solid $P.secCont 1)", "Background@PointerOver:=$(Solid $P.high 1)", "CornerRadius=$(Rad 18)", 'BorderThickness=0')
    Add-Rule 'Button#Header > Border > TextBlock' @("Foreground=$($P.onSecCont)", 'FontWeight=SemiBold')
    Add-Rule 'ListViewItem > Grid@CommonStates > Border#BorderBackground' @("CornerRadius=$(Rad 18)", "Background@PointerOver:=$(Solid $P.secCont 0.6)")

    # 5) Botão "View" em pílula tonal
    Add-Rule 'Microsoft.UI.Xaml.Controls.DropDownButton > Grid@CommonStates' @(
        "Background:=$(Solid $P.secCont 1)", "Background@PointerOver:=$(Solid $P.high 1)", 'BorderThickness=0', "CornerRadius=$(Rad 16)", 'Height=32')
    Add-Rule 'Microsoft.UI.Xaml.Controls.DropDownButton#ViewSelectionButton' @("Foreground=$($P.onSecCont)")

    # 6) Barra de baixo: atalhos e usuário em containers tonais
    Add-Rule 'StartDocked.AppListView#NavigationPanePlacesListView > Windows.UI.Xaml.Controls.Border' @(
        "Background:=$(Solid $P.high 0.85)", "CornerRadius=$(Rad 24)")
    Add-Rule 'StartDocked.NavigationPaneButton#UserTileButton > Grid > Border#BackgroundBorder' @(
        "Background:=$(Solid $P.high 0.85)", "CornerRadius=$(Rad 24)")

    # 7) Energia: círculo cheio na cor primária (destaque Expressive)
    Add-Rule 'StartDocked.NavigationPaneButton#PowerButton > Windows.UI.Xaml.Controls.Grid@CommonStates > Windows.UI.Xaml.Controls.Border#BackgroundBorder' @(
        "Background:=$(Solid $P.primary 1)", "BorderBrush@Normal:=$(Solid $P.secCont 1)", "BorderBrush@PointerOver:=$(Solid $P.onSecCont 1)",
        "CornerRadius=$(Rad 30)", 'BorderThickness=4', 'Margin=-7')
    Add-Rule 'StartDocked.NavigationPaneButton#PowerButton' @("Foreground=$($P.onPrimary)")
}

# ---- pesquisa moderna (Material 3 Expressive / Vidro / Minimal + XAML & WebView2 SearchHost) ----
$web = New-Object System.Collections.Generic.List[object]
function Add-Web($target, [string[]]$styles) { $web.Add(@{ t = $target; s = $styles }) }
if (-not ($cfg -and $cfg.pesquisaExpressive -eq $false)) {
    $estPesq = if ($cfg -and $cfg.estiloPesquisa) { "$($cfg.estiloPesquisa)" } else { 'expressive' }
    $rSearch = switch ($estPesq) { 'minimal' { Rad 22 } default { Rad 32 } }
    $opSearch = switch ($estPesq) { 'vidro' { 0.68 } 'minimal' { 0.90 } default { 0.82 } }

    # Container XAML da janela de pesquisa seguindo EXATAMENTE o tema do Menu Iniciar (Acrylic 0.82 + CornerRadius 32)
    Add-Rule 'Border#TaskbarSearchBackground' @(
        "Background:=$(Acrylic $P.surface $opSearch 0.9)", "CornerRadius=$rSearch",
        "BorderBrush:=$(Solid $P.outline 0.45)", 'BorderThickness=1')
    Add-Rule 'StartMenu.SearchBoxToggleButton > Grid > Border#BorderElement, StartDocked.SearchBoxToggleButton#StartMenuSearchBox > Grid > Border#BorderElement' @(
        "CornerRadius=$(Rad 22)", "Background:=$(Solid $P.high 0.9)", "BorderBrush:=$(Solid $P.outline 0.4)", 'BorderThickness=1')
    # Sobe a caixa ativa do SearchHost (-8px) para encaixar perfeitamente DENTRO da dock flutuante DockLike!
    Add-Rule 'Cortana.UI.Views.CortanaRichSearchBox#SearchTextBox' @(
        'Height=34', 'VerticalAlignment=Center', 'RenderTransform:=<TranslateTransform Y="-8" />')
    Add-Rule 'Cortana.UI.Views.CortanaRichSearchBox#SearchTextBox > Grid > Border#BorderElement' @(
        'CornerRadius=17', "Background:=$(Solid $P.high 0.95)", "BorderBrush:=$(Solid $P.outline 0.55)", 'BorderThickness=1')
    Add-Rule 'Cortana.UI.Views.CortanaRichSearchBox#SearchTextBox > Grid@CommonStates > Border#BorderElement' @(
        'CornerRadius=17', "Background@Normal:=$(Solid $P.high 0.95)", "Background@PointerOver:=$(Solid $P.secCont)", "Background@Focused:=$(Solid $P.high 0.98)",
        "BorderBrush@Focused:=$(Solid $P.primary)", 'BorderThickness@Focused=1.5')

    # Conteúdo WebView2 da Pesquisa espelhando o Menu Iniciar (cabeçalhos em pílula tonal + cartões + placas de ícones Monet)
    $r1 = Rad 28; $r2 = Rad 18; $r3 = Rad 22
    Add-Web 'html, body, #root, .searchApp, .mainContainer, #qfContainer, .qfContainer' @(
        'background: transparent !important', "color: $($P.onSurface) !important", 'font-family: "Segoe UI Variable Text", "Segoe UI", sans-serif !important')
    Add-Web '.mainContainer, #qfContainer' @("border-radius: ${r1}px !important", 'overflow: hidden !important', 'padding: 6px !important')
    Add-Web '.scope-tile__button' @('border-radius: 999px !important', "background: $($P.secCont) !important", "color: $($P.onSecCont) !important", 'border: none !important', 'transition: background 0.16s ease, transform 0.16s ease !important')
    Add-Web '.scope-tile__button:hover' @("background: $($P.high) !important", 'transform: scale(1.03) !important')
    Add-Web '.scope-tile__button[aria-selected="true"], .scope-tile__button[aria-pressed="true"], .scope-tile--selected .scope-tile__button, .selected > .scope-tile__button' @(
        "background: $($P.primary) !important", "color: $($P.onPrimary) !important")
    # Cabeçalho "Sugeridos" em pílula tonal idêntica ao cabeçalho "#" do Menu Iniciar
    Add-Web '.groupTitle, .groupHeader, .topHitHeader' @(
        "color: $($P.primary) !important", "background: $($P.secCont) !important", "border-radius: $(Rad 16)px !important",
        'padding: 6px 14px !important', 'margin: 4px 8px 8px 8px !important', 'font-weight: 600 !important')
    Add-Web '.suggestion:not(.groupHeader), [role="option"], li.suggestion' @(
        "border-radius: ${r2}px !important", 'margin: 2px 8px !important', 'transition: background 0.15s ease, transform 0.15s ease !important')
    # Ícones da pesquisa em placas arredondadas combinando com o Menu Iniciar
    Add-Web '.suggestion .icon, .suggestion img, .suggIcon' @(
        "background: $tile !important", "border-radius: $(Rad 10)px !important", 'padding: 4px !important')
    $hovPesq = if ($cfg -and $cfg.hoverPesquisa) { "$($cfg.hoverPesquisa)" } else { 'pilula' }
    $hovRule = switch ($hovPesq) {
        'borda'   { @("background: $($P.cont) !important", "box-shadow: inset 0 0 0 1.5px $($P.primary) !important", 'transform: translateX(3px) !important') }
        'minimal' { @("background: $($P.high) !important") }
        default   { @("background: $($P.high) !important", 'transform: translateX(4px) !important') }
    }
    Add-Web '.suggestion:not(.groupHeader):hover, [role="option"]:hover' $hovRule
    if ($cfg -and $cfg.ocultarAvisoPesquisa -eq $true) {
        Add-Web '.indexingBanner, .statusBanner, #indexingBanner, [class*="indexing"], [class*="statusBanner"]' @('display: none !important')
    }
    Add-Web '.suggestion[aria-selected="true"], [role="option"][aria-selected="true"]' @("background: $($P.secCont) !important", "border-radius: ${r2}px !important")
    Add-Web '.suggestion[aria-selected="true"] .primaryText, .suggestion[aria-selected="true"] .details' @("color: $($P.onSecCont) !important")
    Add-Web '.darkTheme .leftPill, .leftPill' @("background: $($P.primary) !important", 'border-radius: 999px !important', 'width: 4px !important')
    Add-Web '#qfPreviewPane, .previewContainer, .preview-content-container' @("background: $($P.cont) !important", "border-radius: ${r1}px !important", 'border: none !important')
    Add-Web '.card, .groupContainer.topItemsGroup, .indexingBanner, .statusBanner' @("background: $($P.cont) !important", "border-radius: ${r3}px !important", 'border: none !important')
    Add-Web '#qfPreviewPane button, #qfPreviewPane [role="button"], .previewContainer button' @('border-radius: 999px !important', "background: $($P.high) !important", 'border: none !important')
    Add-Web '#qfPreviewPane button:first-of-type, #qfPreviewPane [role="button"]:first-of-type' @("background: $($P.primary) !important", "color: $($P.onPrimary) !important")
    Add-Web '.contextMenu' @("border-radius: ${r2}px !important", "background: $($P.cont) !important")
    Add-Web '.contextMenu .menuItem' @("border-radius: $(Rad 10)px !important")
}
# ---- junta com o tema de layout (ex.: Down Aero) ----
# O Start Menu Styler aplica o tema DEPOIS das regras próprias, e o tema ganharia nas cores.
# Então copiamos as regras do tema para cá (com nossas cores por cima) e desligamos o tema.
$mod = 'SOFTWARE\Windhawk\Engine\Mods\windows-11-start-menu-styler'
$baseFile = "$base\menu-tema-base.txt"
$temaAtual = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$mod\Settings").GetValue('theme')
if ($temaAtual) { Set-Content $baseFile $temaAtual -Encoding UTF8 }            # lembra o tema de layout
$temaBase = if (Test-Path $baseFile) { (Get-Content $baseFile -Raw).Trim() } else { '' }

function Get-ThemeRules($name) {
    $src = 'C:\ProgramData\Windhawk\ModsSource\windows-11-start-menu-styler.wh.cpp'
    if (-not $name -or -not (Test-Path $src)) { return @() }
    $code = [IO.File]::ReadAllText($src)
    $id = 'g_theme' + ($name -replace '[^A-Za-z0-9]', '_')
    $i = $code.IndexOf("const Theme $id = {{"); if ($i -lt 0) { return @() }
    $j = $code.IndexOf('}};', $i); $block = $code.Substring($i, $j - $i)
    $out = @()
    foreach ($m in [regex]::Matches($block, 'ThemeTargetStyles\{L"((?:[^"\\]|\\.)*)",\s*\{((?:\s*L"(?:[^"\\]|\\.)*",?)*)\s*\}\}', 'Singleline')) {
        $styles = @([regex]::Matches($m.Groups[2].Value, 'L"((?:[^"\\]|\\.)*)"') | ForEach-Object { $_.Groups[1].Value -replace '\\"', '"' -replace '\\\\', '\' })
        $out += @{ t = ($m.Groups[1].Value -replace '\\"', '"'); s = $styles }
    }
    $out
}
function Prop($s) { ($s -split ':?=', 2)[0] }

$final = New-Object System.Collections.Generic.List[object]
if ($rules.Count -gt 0) {
    foreach ($tr in Get-ThemeRules $temaBase) {
        $mine = $rules | Where-Object { $_.t -eq $tr.t } | Select-Object -First 1
        if ($mine) {
            $props = $mine.s | ForEach-Object { Prop $_ }
            $tr.s = @($tr.s | Where-Object { $props -notcontains (Prop $_) }) + $mine.s
            $mine.usado = $true
        }
        $final.Add($tr)
    }
    foreach ($r in $rules) { if (-not $r.usado) { $final.Add($r) } }
}
$rules = $final
$novoTema = if ($rules.Count -gt 0) { '' } else { $temaBase }

# ---- grava ----
$rk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$mod\Settings", $true)
$rk.GetValueNames() | Where-Object { $_.StartsWith('controlStyles') } | ForEach-Object { $rk.DeleteValue($_) }
$rk.SetValue('theme', $novoTema)
if ($rules.Count -eq 0) { $rk.SetValue('controlStyles[0].target', ''); $rk.SetValue('controlStyles[0].styles[0]', '') }
for ($i = 0; $i -lt $rules.Count; $i++) {
    $rk.SetValue("controlStyles[$i].target", $rules[$i].t)
    for ($j = 0; $j -lt $rules[$i].s.Count; $j++) { $rk.SetValue("controlStyles[$i].styles[$j]", $rules[$i].s[$j]) }
}
$rk.GetValueNames() | Where-Object { $_.StartsWith('webContentStyles') } | ForEach-Object { $rk.DeleteValue($_) }
if ($web.Count -eq 0) { $rk.SetValue('webContentStyles[0].target', ''); $rk.SetValue('webContentStyles[0].styles[0]', '') }
for ($i = 0; $i -lt $web.Count; $i++) {
    $rk.SetValue("webContentStyles[$i].target", $web[$i].t)
    for ($j = 0; $j -lt $web[$i].s.Count; $j++) { $rk.SetValue("webContentStyles[$i].styles[$j]", $web[$i].s[$j]) }
}
$rk.Close()
$mk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($mod, $true)
$mk.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $mk.Close()
# Reinicia StartMenuExperienceHost e SearchHost para que o novo estilo da Pesquisa entre na hora!
Start-Sleep -Seconds 2
Get-Process StartMenuExperienceHost, SearchHost -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Write-Host "Menu Iniciar: $($rules.Count) regras, pesquisa $($web.Count) regras CSS (layout: $temaBase) ($modo, matiz $([int]$h), primária $($P.primary))."
Stop-Transcript | Out-Null
