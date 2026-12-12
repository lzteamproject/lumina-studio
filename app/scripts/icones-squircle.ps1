# Ícones estilo iOS/Android: cada app num quadrado arredondado com a cor do próprio app.
# Corrige também o alinhamento da caixa de pesquisa. Rodar como administrador.
# Para mudar uma cor, edite a tabela $apps abaixo e rode de novo.
# Estilos:  -Estilo cores  (padrão: cada app com a cor dele)
#           -Estilo monet  (icon pack Monet; gere antes com monet-iconpack.ps1)

param([ValidateSet('','cores','monet')][string]$Estilo = '')   # vazio = usa o config.json

# Formatos de ícone (como no Android): cantos do quadrado de 36 px
$formas = @{
    circulo   = '18'
    squircle  = '11'
    arredondado = '7'
    quadrado  = '3'
    gota      = '18,18,4,18'
    folha     = '18,4,18,4'
    pilula    = '14'
}
$cfgPath = 'C:\ProgramData\MonetIconPack\config.json'
$cfg = if (Test-Path $cfgPath) { Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }
if (-not $Estilo) { $Estilo = if ($cfg -and $cfg.temaIcones -eq $false) { 'cores' } else { 'monet' } }
$cr = $formas['squircle']
if ($cfg -and $cfg.forma -and $formas.ContainsKey($cfg.forma)) { $cr = $formas[$cfg.forma] }

$ErrorActionPreference = 'Stop'
Start-Transcript -Path (Join-Path $PSScriptRoot 'icones-squircle.log') -Force | Out-Null

$styler = 'HKLM:\SOFTWARE\Windhawk\Engine\Mods\windows-11-taskbar-styler'
$key    = "$styler\Settings"
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')

# Nome do app como aparece na barra  ->  cor do quadrado
# (para um app novo: adicione uma linha com o nome exato dele e a cor)
$apps = [ordered]@{
    'Brave'                   = '#FFFFFF'
    'Explorador de Arquivos'  = '#2563EB'
    'Microsoft Store'         = '#FFFFFF'
    'keyboard'                = '#2B2B2B'
    'Hydra Neo'               = '#121212'
    'Steam'                   = '#171A21'
    'Discord'                 = '#5865F2'
    'Spotify'                 = '#1DB954'
    'Windhawk'                = '#1F1F1F'
    'WhatsApp'                = '#25D366'
    'Claude'                  = '#D97757'
    'Telegram Desktop'        = '#2AABEE'
    'Configurações'           = '#6B7280'
    'Bloco de notas'          = '#F5F5F5'
    'Segurança do Windows'    = '#E8F0FE'
}
# Sobrepõe cores individuais personalizadas salvas no config.json (coresApps)
if ($cfg -and $cfg.coresApps) {
    foreach ($p in $cfg.coresApps.PSObject.Properties) {
        if ($p.Value -match '^#[0-9A-Fa-f]{6}$') { $apps[$p.Name] = $p.Value }
    }
}
# A barra muda o nome conforme o estado (fixado, nº de janelas): cobre todas as variações
function Get-NameVariants($n) {
    $v = @($n, "$n fixado")
    foreach ($k in 1..4) {
        $w = if ($k -eq 1) { '1 janela em execução' } else { "$k janelas em execução" }
        $v += "$n - $w"; $v += "$n - $w fixado"
        if ($k -gt 1) { $v += "$n- $k executando o windows"; $v += "$n- $k executando o windows fixado" }
    }
    $v
}

$rules = New-Object System.Collections.Generic.List[object]
function Add-Rule($target, [string[]]$styles) { $rules.Add(@{ t = $target; s = $styles }) }

# 1) Fundo da dock: cantos iguais em cima e embaixo
Add-Rule 'Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid' @(
    'CornerRadius=16', 'BorderThickness=1')

# 1b) Área do relógio (bandeja): mesma altura, folgas, cantos e borda da dock, afastada da borda da tela
Add-Rule 'StackPanel#SystemTrayFrameGrid, Grid#SystemTrayFrameGrid' @(
    'Height=48', 'VerticalAlignment=Top', 'Margin=-4,4,10,0',
    'CornerRadius=16', 'BorderThickness=1', 'Padding=8,0,8,0',
    'BorderBrush:=<SolidColorBrush Color="{ThemeResource SurfaceStrokeColorDefault}" />')

# 2) Quadrado de cada botão: 36x36 fixo, um pouco acima dos pontinhos, cantos 11 (formato squircle).
#    Sem cor por padrão (sem cinza); só um realce leve ao passar o mouse.
$tile = 'Grid#IconPanel@CommonStates > Border#BackgroundElement, Taskbar.TaskListLabeledButtonPanel@CommonStates > Border#BackgroundElement'
Add-Rule $tile @(
    'Width=36', 'Height=36', 'HorizontalAlignment=Center', 'VerticalAlignment=Center', 'Margin=0,0,0,3', "CornerRadius=$cr")

if ($Estilo -eq 'monet') {
    # 3) Icon pack Monet: mesmo fundo pastel para todos + desenho de um tom só
    $pack = Get-Content 'C:\ProgramData\MonetIconPack\manifest.json' -Raw -Encoding UTF8 | ConvertFrom-Json
    Add-Rule 'Taskbar.TaskListButton > * > Border#BackgroundElement' @("Background=$($pack.fundo)", "CornerRadius=$cr")
    foreach ($a in $pack.apps) {
        $t = (Get-NameVariants $a.nome | ForEach-Object {
            "Taskbar.TaskListButton[AutomationProperties.Name=$_] > * > Image#Icon"
        }) -join ', '
        Add-Rule $t @("Source=file:///C:/ProgramData/MonetIconPack/$($a.arquivo)")
    }
} else {
    # 3) Cor de cada app (todos os estados, para não piscar cinza ao passar o mouse)
    foreach ($name in $apps.Keys) {
        $c = $apps[$name]
        $t = (Get-NameVariants $name | ForEach-Object {
            "Taskbar.TaskListButton[AutomationProperties.Name=$_] > * > Border#BackgroundElement"
        }) -join ', '
        Add-Rule $t @("Background=$c", "CornerRadius=$cr")
    }
}

# 4) Botão Iniciar: mesmo formato, sem fundo cinza
Add-Rule 'Taskbar.ExperienceToggleButton#LaunchListButton[AutomationProperties.AutomationId=StartButton] > Taskbar.TaskListButtonPanel#ExperienceToggleButtonRootPanel > Border#BackgroundElement' @(
    'Width=36', 'Height=36', 'HorizontalAlignment=Center', 'VerticalAlignment=Center', 'Margin=0,0,0,3', "CornerRadius=$cr", 'Background=Transparent')

# 5) Caixa de pesquisa inativa na barra: 28px limpa sem borda cortada para casar perfeitamente com a caixa ativa do SearchHost
$palBox = Get-MonetPalette
Add-Rule 'Taskbar.SearchBoxButton' @('Height=44', 'VerticalAlignment=Top', 'Margin=0,2,0,0')
Add-Rule 'SearchUx.SearchUI.SearchBoxButton' @('Height=30', 'VerticalAlignment=Center', 'Margin=0,0,0,0')
Add-Rule 'SearchUx.SearchUI.SearchButtonRootGrid#SearchBoxButtonRootPanel' @('Height=30', 'VerticalAlignment=Center', 'Margin=0,0,0,0')
Add-Rule 'SearchUx.SearchUI.SearchButtonRootGrid#SearchBoxButtonRootPanel > Grid > Border#BackgroundElement, SearchUx.SearchUI.SearchButtonRootGrid#SearchBoxButtonRootPanel > Border#BackgroundElement, Taskbar.SearchBoxButton > * > Border#BackgroundElement' @(
    'Height=28', 'VerticalAlignment=Center', 'Margin=0,0,0,0', 'CornerRadius=14', "Background=$($palBox.cont)", 'BorderThickness=0')

# ---- grava ----
$rk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\Windhawk\Engine\Mods\windows-11-taskbar-styler\Settings', $true)
$rk.GetValueNames() | Where-Object { $_.StartsWith('controlStyles') } | ForEach-Object { $rk.DeleteValue($_) }
$rk.Close()
for ($i = 0; $i -lt $rules.Count; $i++) {
    New-ItemProperty -Path $key -Name "controlStyles[$i].target" -Value $rules[$i].t -PropertyType String -Force | Out-Null
    for ($j = 0; $j -lt $rules[$i].s.Count; $j++) {
        New-ItemProperty -Path $key -Name "controlStyles[$i].styles[$j]" -Value $rules[$i].s[$j] -PropertyType String -Force | Out-Null
    }
}
Set-ItemProperty -Path $styler -Name SettingsChangeTime -Value ([int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -Type DWord
# Sincroniza também a cor e estilo da pílula elástica (taskbar-elastic-pill)
$pillMod = 'SOFTWARE\Windhawk\Engine\Mods\taskbar-elastic-pill'
$pk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$pillMod\Settings", $true)
if ($pk) {
    $pal = Get-MonetPalette
    if ($cfg -and $cfg.aplicarDestaque) {
        $pk.SetValue('Colors.ColorMode', 'accent')
    } else {
        $pk.SetValue('Colors.ColorMode', 'custom')
        $pk.SetValue('Colors.CustomColor', $pal.primary)
    }
    $pillStyle = if ($cfg -and $cfg.estiloPilula) { "$($cfg.estiloPilula)" } else { 'stretch' }
    switch ($pillStyle) {
        'mola'    { $pk.SetValue('Animation.AnimationStyle', 'stretch'); $pk.SetValue('Animation.UseSpringPhysics', 1, 'DWord'); $pk.SetValue('PointerInteractions.HoverScale', '1.08') }
        'minimal' { $pk.SetValue('Animation.AnimationStyle', 'stretch'); $pk.SetValue('Animation.UseSpringPhysics', 0, 'DWord'); $pk.SetValue('PointerInteractions.HoverScale', '1.0') }
        default   { $pk.SetValue('Animation.AnimationStyle', 'stretch'); $pk.SetValue('Animation.UseSpringPhysics', 0, 'DWord'); $pk.SetValue('PointerInteractions.HoverScale', '1.05') }
    }
    $pk.Close()
    $pm = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($pillMod, $true)
    if ($pm) { $pm.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $pm.Close() }
}

# Tamanho da dock / ícones (taskbar-icon-size)
$sizeMod = 'SOFTWARE\Windhawk\Engine\Mods\taskbar-icon-size'
$sk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$sizeMod\Settings", $true)
if ($sk) {
    $td = if ($cfg -and $cfg.tamanhoDock) { "$($cfg.tamanhoDock)" } else { 'padrao' }
    $th, $ti, $tw = switch ($td) {
        'compacta' { 52, 24, 44 }
        'grande'   { 72, 32, 58 }
        default    { 64, 28, 52 }
    }
    $sk.SetValue('TaskbarHeight', $th, 'DWord')
    $sk.SetValue('IconSize', $ti, 'DWord')
    $sk.SetValue('TaskbarButtonWidth', $tw, 'DWord')
    $sk.Close()
    $sm = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($sizeMod, $true)
    if ($sm) { $sm.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $sm.Close() }
}

# Animação diversa de ocultar/mostrar a dock (taskbar-autohide-instant-show)
$ahMod = 'SOFTWARE\Windhawk\Engine\Mods\taskbar-autohide-instant-show'
$ak = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$ahMod\Settings", $true)
if ($ak) {
    $anim = if ($cfg -and $cfg.animacaoDock) { "$($cfg.animacaoDock)" } else { 'slideFade' }
    if ($anim -notin @('none','slide','elastic','bounce','fade','slideFade','overshoot')) { $anim = 'slideFade' }
    $va = if ($cfg -and $cfg.velocidadeAutoOcultar) { "$($cfg.velocidadeAutoOcultar)" } else { 'media' }
    $dur, $spd = switch ($va) {
        'rapida'      { 150, 500 }
        'cinematica'  { 360, 180 }
        'suave'       { 300, 240 }
        'instantaneo' { 150, 500 }
        default       { 240, 320 }
    }
    $fps = if ($cfg -and $cfg.fpsDock) { [int]$cfg.fpsDock } else { 120 }
    if ($fps -lt 60 -or $fps -gt 240) { $fps = 120 }
    $ak.SetValue('animationType', $anim)
    $ak.SetValue('showDuration', $dur, 'DWord'); $ak.SetValue('hideDuration', $dur, 'DWord')
    $ak.SetValue('showSpeedup', $spd, 'DWord');  $ak.SetValue('hideSpeedup', $spd, 'DWord')
    $ak.SetValue('frameRate', $fps, 'DWord')
    $ak.SetValue('unhideDelay', 1, 'DWord'); $ak.SetValue('hideDelay', 1, 'DWord')
    $ak.Close()
    $am = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($ahMod, $true)
    if ($am) { $am.SetValue('SettingsChangeTime', [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), 'DWord'); $am.Close() }
}
Write-Host "Gravadas $($rules.Count) regras. O Windhawk aplica em alguns segundos."
Stop-Transcript | Out-Null
