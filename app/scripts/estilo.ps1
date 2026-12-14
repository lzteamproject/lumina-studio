# "Lumina Studio" — Suite Material You 3 (Monet) para Windows 11.
# Troca papel de parede (estático ou Wallpaper Engine), cores (Monet), modo claro/escuro,
# ícones temáticos e formato dos ícones da barra.
# O app só grava C:\ProgramData\MonetIconPack\config.json; o vigia "Monet Icon Pack" aplica na barra.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing, System.Windows.Forms
# Código C# compilado uma vez e guardado (abre bem mais rápido nas próximas vezes)
$winSrc = @"
public static class EstiloWin {
    [System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)] public static extern bool SystemParametersInfo(int a, int b, string c, int d);
    [System.Runtime.InteropServices.DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(System.IntPtr h, int attr, ref int v, int size);
    [System.Runtime.InteropServices.DllImport("shell32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);
}
"@
if (-not ('EstiloWin' -as [type])) {
    $src = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'monet-core.cs')) + "`n" + $winSrc
    $md5 = [BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($src))).Replace('-', '').Substring(0, 10)
    $bin = 'C:\ProgramData\MonetIconPack\bin'
    $dll = Join-Path $bin "estilo-$md5.dll"
    if (-not (Test-Path $dll)) {
        New-Item -ItemType Directory -Force $bin | Out-Null
        Get-ChildItem $bin -Filter 'estilo-*.dll' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        try { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition $src -OutputAssembly $dll -OutputType Library }
        catch { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition $src; $dll = $null }
    }
    if ($dll -and -not ('EstiloWin' -as [type])) { Add-Type -Path $dll }
}

# identidade própria na barra de tarefas (mesmo ID do atalho do menu Iniciar)
[void][EstiloWin]::SetCurrentProcessExplicitAppUserModelID('MonetIconPack.PapelDeParedeEstilo')
$base    = 'C:\ProgramData\MonetIconPack'
$cfgPath = Join-Path $base 'config.json'
$cache   = Join-Path $base 'cache'

# ---------------- configuração ----------------
function Read-Config {
    $d = [ordered]@{ modo = 'claro'; fonteCor = 'auto'; seedHue = $null; seedChroma = 1.0; forma = 'squircle';
                     temaIcones = $true; menuExpressive = $true; notifExpressive = $true; janelasExpressive = $true; osdExpressive = $true; pesquisaExpressive = $true; estiloPesquisa = 'expressive'; hoverPesquisa = 'pilula'; ocultarAvisoPesquisa = $true; mostrarPreviaApp = $true; estiloRail = 'auto'; animacaoApp = 'suave'; explorerExpressive = $true; extrasExpressive = $true; pastasMonet = $true; appsTerminal = $true; appsBrave = $true; appsCode = $true; bloqueioMonet = $true; sonsMonet = $true; pacoteSom = 'material'; sonsCustom = @{}; audioFx = $null; modoJogoAuto = $true; trayAtivo = $false; estiloVidro = 'fosco'; tamanhoDock = 'padrao'; estiloPilula = 'stretch'; animacaoDock = 'slideFade'; fpsDock = 120; velocidadeAutoOcultar = 'media'; coresApps = @{}; temaAuto = 'desligado'; horaEscuro = 19; horaClaro = 7; fonte = ''; estiloCor = 'tonal'; contraste = 'padrao'; cantos = 'padrao'; aplicarDestaque = $false; fontePapel = 'we'; weArquivo = ''; imagensExtras = @() }
    if (Test-Path $cfgPath) {
        $c = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in $c.PSObject.Properties) { $d[$p.Name] = $p.Value }
    }
    $d
}
# Splash Screen animada instantânea (aparece em <150ms enquanto o app carrega os módulos)
$script:splashWin = $null
try {
    $spXaml = [xml]@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Width="360" Height="186" WindowStartupLocation="CenterScreen" Topmost="True" ShowInTaskbar="False">
  <Border CornerRadius="26" Background="#F214151B" BorderBrush="#448DD5FF" BorderThickness="1.2" Padding="24">
    <StackPanel VerticalAlignment="Center">
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,0,6">
        <Border Width="12" Height="12" CornerRadius="6" Background="#8DD5FF" Margin="0,0,8,0"/>
        <TextBlock Text="LUMINA STUDIO" FontFamily="Segoe UI Variable Display, Segoe UI" FontSize="22" FontWeight="Bold" Foreground="#F4F6FA"/>
      </StackPanel>
      <TextBlock Text="v1.1.0 · by lzteamproject" FontSize="11.5" Foreground="#9BA4B8" HorizontalAlignment="Center" Margin="0,0,0,16"/>
      <ProgressBar IsIndeterminate="True" Height="4" Background="#242733" Foreground="#8DD5FF" BorderThickness="0"/>
      <TextBlock Text="Carregando temas, prévia viva e módulos…" FontSize="11" Foreground="#7E889E" HorizontalAlignment="Center" Margin="0,10,0,0"/>
    </StackPanel>
  </Border>
</Window>
'@
    $script:splashWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $spXaml))
    $script:splashWin.Show()
    [Windows.Forms.Application]::DoEvents()
} catch {}

function Save-Config {
    if ($script:cfg -and -not $script:inUndoApply) {
        try {
            if (-not $script:undoStack) { $script:undoStack = New-Object System.Collections.Generic.List[string] }
            $snapJson = $script:cfg | ConvertTo-Json -Depth 5 -Compress
            if ($script:undoStack.Count -eq 0 -or $script:undoStack[$script:undoStack.Count - 1] -ne $snapJson) {
                $script:undoStack.Add($snapJson)
                if ($script:undoStack.Count -gt 16) { $script:undoStack.RemoveAt(0) }
            }
            if ($ui -and $ui.BtnUndo) {
                $cnt = [Math]::Max(0, $script:undoStack.Count - 1)
                $ui.BtnUndo.IsEnabled = ($cnt -gt 0)
                $ui.BtnUndo.Content = if ($cnt -gt 0) { "↶ Desfazer ($cnt)" } else { '↶ Desfazer' }
            }
        } catch {}
    }
    $script:cfg | ConvertTo-Json -Depth 5 | Set-Content $cfgPath -Encoding UTF8; Show-ApplyingStatus
}
$cfg = Read-Config

# ---------------- Wallpaper Engine (detecção universal em qualquer disco / SteamLibrary) ----------------
. (Join-Path $PSScriptRoot 'estilo-helpers.ps1')
$weDir = Resolve-WallpaperEngineDir
if ($weDir) { [void](Ensure-PulseLyricsInstalled $weDir) }
$weExe = if ($weDir) { @('wallpaper64.exe', 'wallpaper32.exe') | ForEach-Object { Join-Path $weDir $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1 }

function Get-WECurrent {
    if (-not $script:weDir) { $script:weDir = Resolve-WallpaperEngineDir }
    if (-not $script:weDir) { return $null }
    $cfgFile = Join-Path $script:weDir 'config.json'
    if (-not (Test-Path $cfgFile)) { return $null }
    try {
        $raw = [IO.File]::ReadAllText($cfgFile)
        try {
            $j = $raw | ConvertFrom-Json
            $uBlocks = New-Object System.Collections.Generic.List[object]
            if ($env:USERNAME -and $j.PSObject.Properties[$env:USERNAME]) { $uBlocks.Add($j.PSObject.Properties[$env:USERNAME].Value) }
            foreach ($pr in $j.PSObject.Properties) {
                if ($pr.Name -ne '?installdirectory' -and $pr.Name -ne $env:USERNAME -and $pr.Value) { $uBlocks.Add($pr.Value) }
            }
            $firstFound = $null
            foreach ($ub in $uBlocks) {
                $sw = $ub.general.wallpaperconfig.selectedwallpapers
                if (-not $sw) { continue }
                foreach ($mp in $sw.PSObject.Properties) {
                    $f = "$($mp.Value.file)"
                    if ($f) {
                        $norm = $f -replace '/', '\'
                        if (-not $firstFound) { $firstFound = $norm }
                        if (Test-IsPulseLyricsWallpaper $norm) { return $norm }
                    }
                }
            }
            if ($firstFound) { return $firstFound }
        } catch {}
        $ms = [regex]::Matches($raw, '"selectedwallpapers"\s*:\s*\{(.*?)\}\s*(?:,|\})', 'Singleline')
        $fallback = $null
        foreach ($blk in $ms) {
            foreach ($fm in [regex]::Matches($blk.Groups[1].Value, '"file"\s*:\s*"([^"]+)"')) {
                $p = ($fm.Groups[1].Value -replace '\\\\', '\') -replace '/', '\'
                if (-not $fallback) { $fallback = $p }
                if (Test-IsPulseLyricsWallpaper $p) { return $p }
            }
        }
        return $fallback
    } catch { return $null }
}
function Get-WEList {
    if (-not $script:weDir) { $script:weDir = Resolve-WallpaperEngineDir }
    if ($script:weDir) { [void](Ensure-PulseLyricsInstalled $script:weDir) }
    $roots = New-Object System.Collections.Generic.List[string]
    $vdfCands = New-Object System.Collections.Generic.List[string]
    $vdfCands.Add('C:\Program Files (x86)\Steam\steamapps\libraryfolders.vdf')
    foreach ($rk in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')) {
        foreach ($prop in @('SteamPath', 'InstallPath')) {
            $sp = (Get-ItemProperty $rk -Name $prop -ErrorAction SilentlyContinue).$prop
            if ($sp) { $vdfCands.Add((Join-Path (($sp -replace '/', '\').TrimEnd('\')) 'steamapps\libraryfolders.vdf')) }
        }
    }
    if ($script:weDir) {
        $steamApps = Split-Path (Split-Path $script:weDir)
        if ($steamApps) {
            $vdfCands.Add((Join-Path $steamApps 'libraryfolders.vdf'))
            $roots.Add((Join-Path $steamApps 'workshop\content\431960'))
        }
    }
    foreach ($vdf in ($vdfCands | Select-Object -Unique)) {
        if ($vdf -and (Test-Path $vdf)) {
            Select-String -Path $vdf -Pattern '"path"\s+"([^"]+)"' -ErrorAction SilentlyContinue | ForEach-Object {
                $lp = (($_.Matches[0].Groups[1].Value) -replace '\\\\', '\').TrimEnd('\')
                $roots.Add((Join-Path $lp 'steamapps\workshop\content\431960'))
            }
        }
    }
    if ($script:weDir) {
        $roots.Add((Join-Path $script:weDir 'projects\myprojects'))
        $roots.Add((Join-Path $script:weDir 'projects\defaultprojects'))
    }
    foreach ($r in ($roots | Select-Object -Unique | Where-Object { Test-Path $_ })) {
        foreach ($d in Get-ChildItem $r -Directory -ErrorAction SilentlyContinue) {
            $pj = Join-Path $d.FullName 'project.json'
            if (-not (Test-Path $pj)) { continue }
            try { $p = Get-Content $pj -Raw -Encoding UTF8 | ConvertFrom-Json } catch { continue }
            $prev = if ($p.preview) { Join-Path $d.FullName $p.preview } else { $null }
            [pscustomobject]@{ Title = $p.title; Preview = $prev; Project = $pj; File = $(if ($p.file) { Join-Path $d.FullName $p.file } else { $pj }); Type = $p.type }
        }
    }
}
function Get-StaticList {
    $pics = [Environment]::GetFolderPath('MyPictures')
    $files = @(Get-ChildItem 'C:\Windows\Web\Wallpaper' -Recurse -Include *.jpg, *.jpeg, *.png -ErrorAction SilentlyContinue)
    if ($pics -and (Test-Path $pics)) { $files += Get-ChildItem $pics -Recurse -Depth 2 -Include *.jpg, *.jpeg, *.png -ErrorAction SilentlyContinue | Select-Object -First 80 }
    foreach ($x in $cfg.imagensExtras) { if (Test-Path $x) { $files += Get-Item $x } }
    $files | Sort-Object FullName -Unique
}
function Get-CurrentWallpaperImage {
    if ($cfg.fontePapel -ne 'windows' -and (Get-Process wallpaper32, wallpaper64 -ErrorAction SilentlyContinue)) {
        $weImg = Get-WEActiveWallpaperImage
        if ($weImg -and (Test-Path $weImg)) { return $weImg }
    }
    $w = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper
    if ($w -and (Test-Path $w)) { return $w }
    "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper"
}

# ---------------- paleta (a mesma da barra, menu, notificações e janelas) ----------------
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
. (Join-Path $PSScriptRoot 'cursores.ps1')
. (Join-Path $PSScriptRoot 'audio-fx.ps1')
. (Join-Path $PSScriptRoot 'sound-library.ps1')
. (Join-Path $PSScriptRoot 'pulse-labels.ps1')
. (Join-Path $PSScriptRoot 'troubleshooter.ps1')
. (Join-Path $PSScriptRoot 'device-care.ps1')
. (Join-Path $PSScriptRoot 'windhawk-hub.ps1')
. (Join-Path $PSScriptRoot 'deps-updater.ps1')
. (Join-Path $PSScriptRoot 'lumina-ux.ps1')
. (Join-Path $PSScriptRoot 'mic-voice-fx.ps1')
. (Join-Path $PSScriptRoot 'wallhaven-gallery.ps1')
function Get-Pal($hue, $chroma, $over = @{}) {
    $c = [ordered]@{}; foreach ($x in $cfg.Keys) { $c[$x] = $cfg[$x] }; foreach ($x in $over.Keys) { $c[$x] = $over[$x] }
    Get-MonetPalette $hue $chroma $c
}
function Col($hex) { [Drawing.ColorTranslator]::FromHtml($hex) }
function Get-Tones($hue, $chroma, $modo) {
    $p = Get-Pal $hue $chroma @{ modo = $modo }
    @{ tile = (Col $p.tile); ink = (Col $p.ink); soft = (Col $p.soft) }
}
function Brush($c) { $b = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb($c.R, $c.G, $c.B)); $b.Freeze(); , $b.psobject.BaseObject }
function Get-Seed {
    if ($cfg.fonteCor -eq 'manual' -and $null -ne $cfg.seedHue) { return @([double]$cfg.seedHue, [double]$cfg.seedChroma) }
    $m = Join-Path $base 'manifest.json'
    if (Test-Path $m) { $j = Get-Content $m -Raw -Encoding UTF8 | ConvertFrom-Json; if ($null -ne $j.matiz) { return @([double]$j.matiz, [double]$j.chroma) } }
    @(260.0, 1.0)
}

# ---------------- janela ----------------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Lumina Studio" Width="1180" Height="830" MinWidth="660" MinHeight="520"
        WindowStartupLocation="CenterScreen" FontFamily="Segoe UI Variable Display, Segoe UI" FontSize="14">
  <Window.Resources>
    <Style x:Key="Tab" TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Margin" Value="0,2"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" CornerRadius="16" Padding="10,9,12,9" Background="Transparent" RenderTransformOrigin="0.5,0.5">
              <Border.RenderTransform><ScaleTransform x:Name="sc" ScaleX="1" ScaleY="1"/></Border.RenderTransform>
              <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                <Border x:Name="ind" Width="3.5" Height="16" CornerRadius="2" Background="{DynamicResource Primary}" Margin="0,0,8,0" Opacity="0"/>
                <TextBlock x:Name="ico" Text="{TemplateBinding Tag}" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="15.5" Margin="0,0,10,0" VerticalAlignment="Center" Foreground="{DynamicResource OnSurfaceVar}"/>
                <TextBlock x:Name="t" Text="{TemplateBinding Content}" FontWeight="SemiBold" FontSize="13.5" VerticalAlignment="Center" Foreground="{DynamicResource OnSurfaceVar}"/>
              </StackPanel>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="{DynamicResource Surface}"/>
                <Trigger.EnterActions>
                  <BeginStoryboard><Storyboard>
                    <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleX" To="1.02" Duration="0:0:0.13"/>
                    <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleY" To="1.02" Duration="0:0:0.13"/>
                  </Storyboard></BeginStoryboard>
                </Trigger.EnterActions>
                <Trigger.ExitActions>
                  <BeginStoryboard><Storyboard>
                    <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.15"/>
                    <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.15"/>
                  </Storyboard></BeginStoryboard>
                </Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="{DynamicResource SecondaryContainer}"/>
                <Setter TargetName="t" Property="Foreground" Value="{DynamicResource OnSecondaryContainer}"/>
                <Setter TargetName="ico" Property="Foreground" Value="{DynamicResource OnSecondaryContainer}"/>
                <Setter TargetName="ind" Property="Opacity" Value="1"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Switch" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Background="Transparent">
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              <StackPanel VerticalAlignment="Center" Margin="0,0,12,0">
                <TextBlock Text="{TemplateBinding Content}" Foreground="{DynamicResource OnSurface}" FontSize="14.5" TextWrapping="Wrap"/>
                <TextBlock Text="{TemplateBinding Tag}" Foreground="{DynamicResource OnSurfaceVar}" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
              </StackPanel>
              <Border x:Name="track" Grid.Column="1" Width="52" Height="32" CornerRadius="16" BorderThickness="2"
                      BorderBrush="{DynamicResource Outline}" Background="{DynamicResource SurfaceHigh}" VerticalAlignment="Center">
                <Ellipse x:Name="thumb" Width="16" Height="16" HorizontalAlignment="Left" Margin="6,0" Fill="{DynamicResource Outline}" RenderTransformOrigin="0.5,0.5">
                  <Ellipse.RenderTransform>
                    <TransformGroup>
                      <ScaleTransform x:Name="thSc" ScaleX="1" ScaleY="1"/>
                      <TranslateTransform x:Name="thTr" X="0"/>
                    </TransformGroup>
                  </Ellipse.RenderTransform>
                </Ellipse>
              </Border>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="track" Property="Background" Value="{DynamicResource Primary}"/>
                <Setter TargetName="track" Property="BorderBrush" Value="{DynamicResource Primary}"/>
                <Setter TargetName="thumb" Property="Fill" Value="{DynamicResource OnPrimary}"/>
                <Trigger.EnterActions>
                  <BeginStoryboard><Storyboard>
                    <DoubleAnimation Storyboard.TargetName="thTr" Storyboard.TargetProperty="X" To="18" Duration="0:0:0.18"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                    <DoubleAnimation Storyboard.TargetName="thSc" Storyboard.TargetProperty="ScaleX" To="1.38" Duration="0:0:0.18"/>
                    <DoubleAnimation Storyboard.TargetName="thSc" Storyboard.TargetProperty="ScaleY" To="1.38" Duration="0:0:0.18"/>
                  </Storyboard></BeginStoryboard>
                </Trigger.EnterActions>
                <Trigger.ExitActions>
                  <BeginStoryboard><Storyboard>
                    <DoubleAnimation Storyboard.TargetName="thTr" Storyboard.TargetProperty="X" To="0" Duration="0:0:0.16"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                    <DoubleAnimation Storyboard.TargetName="thSc" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.16"/>
                    <DoubleAnimation Storyboard.TargetName="thSc" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.16"/>
                  </Storyboard></BeginStoryboard>
                </Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Pill" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Background" Value="{DynamicResource Primary}"/>
      <Setter Property="Foreground" Value="{DynamicResource OnPrimary}"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="18,9"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="20" Padding="{TemplateBinding Padding}" Background="{TemplateBinding Background}" RenderTransformOrigin="0.5,0.5">
              <Border.RenderTransform><ScaleTransform x:Name="sc" ScaleX="1" ScaleY="1"/></Border.RenderTransform>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="True"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.92"/>
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleX" To="1.03" Duration="0:0:0.12"/>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleY" To="1.03" Duration="0:0:0.12"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleX" To="0.96" Duration="0:0:0.08"/>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleY" To="0.96" Duration="0:0:0.08"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="PillTonal" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Background" Value="{DynamicResource SecondaryContainer}"/>
      <Setter Property="Foreground" Value="{DynamicResource OnSecondaryContainer}"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="16,8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="20" Padding="{TemplateBinding Padding}" Background="{TemplateBinding Background}" RenderTransformOrigin="0.5,0.5">
              <Border.RenderTransform><ScaleTransform x:Name="sc" ScaleX="1" ScaleY="1"/></Border.RenderTransform>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="True"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.88"/>
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.12"/>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.12"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleX" To="0.96" Duration="0:0:0.08"/>
                  <DoubleAnimation Storyboard.TargetName="sc" Storyboard.TargetProperty="ScaleY" To="0.96" Duration="0:0:0.08"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- barra de rolagem Material: fina, arredondada, sem setas -->
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="12"/>
      <Setter Property="MinWidth" Value="12"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track x:Name="PART_Track" IsDirectionReversed="True">
                <Track.Thumb>
                  <Thumb>
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Border x:Name="th" CornerRadius="4" Width="6" Margin="0,4" Background="{DynamicResource Outline}" HorizontalAlignment="Center"/>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="th" Property="Width" Value="8"/><Setter TargetName="th" Property="Background" Value="{DynamicResource OnSurfaceVar}"/></Trigger>
                          <Trigger Property="IsDragging" Value="True"><Setter TargetName="th" Property="Width" Value="8"/><Setter TargetName="th" Property="Background" Value="{DynamicResource Primary}"/></Trigger>
                        </ControlTemplate.Triggers>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Horizontal"><Setter Property="Height" Value="12"/><Setter Property="Width" Value="Auto"/></Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="FontItem" TargetType="ListBoxItem">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Border x:Name="b" CornerRadius="16" Padding="16,9" Margin="0,1" Background="Transparent">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="{DynamicResource SurfaceHigh}"/></Trigger>
              <Trigger Property="IsSelected" Value="True"><Setter TargetName="b" Property="Background" Value="{DynamicResource SecondaryContainer}"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid Background="{DynamicResource Surface}">
    <Grid.ColumnDefinitions><ColumnDefinition x:Name="ColRail" Width="228"/><ColumnDefinition/></Grid.ColumnDefinitions>

    <!-- Navigation Rail lateral adaptável (colapsa para ícones em janelas estreitas) -->
    <Border x:Name="RailBorder" Grid.Column="0" Background="{DynamicResource SurfaceHigh}" BorderBrush="{DynamicResource Outline}" BorderThickness="1" Margin="12,12,0,12" CornerRadius="24" Padding="11,14">
      <Grid>
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <StackPanel x:Name="RailHeader" Margin="4,0,4,10">
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <Border Width="11" Height="11" CornerRadius="5.5" Background="{DynamicResource Primary}" Margin="0,0,8,0"/>
            <TextBlock x:Name="RailBrandSub" Text="Estilo &amp; Sistema" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
          </StackPanel>
          <TextBlock x:Name="RailBrandTitle" Text="Lumina Studio" FontSize="19" FontWeight="Bold" Margin="0,3,0,8" Foreground="{DynamicResource OnSurface}"/>
          <!-- Busca Global Rápida (Ctrl+K) -->
          <Border x:Name="GlobalSearchBox" CornerRadius="13" Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Outline}" BorderThickness="1" Padding="9,5">
            <Grid>
              <TextBlock x:Name="TxtGlobalSearchHint" Text="🔍 Buscar… (Ctrl+K)" FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}" IsHitTestVisible="False" VerticalAlignment="Center"/>
              <TextBox x:Name="TxtGlobalSearch" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource OnSurface}" CaretBrush="{DynamicResource Primary}" FontSize="12"/>
            </Grid>
          </Border>
          <Border x:Name="GlobalSearchPopup" Visibility="Collapsed" CornerRadius="14" Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Primary}" BorderThickness="1" Padding="4" Margin="0,5,0,0" MaxHeight="200">
            <ScrollViewer VerticalScrollBarVisibility="Auto">
              <StackPanel x:Name="GlobalSearchList"/>
            </ScrollViewer>
          </Border>
        </StackPanel>

        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
          <StackPanel>
            <TextBlock x:Name="RailGrp1" Text="VISUAL" FontSize="10" FontWeight="Bold" Foreground="{DynamicResource OnSurfaceVar}" Opacity="0.68" Margin="10,2,0,3"/>
            <RadioButton x:Name="TabWall"   Style="{StaticResource Tab}" Tag="&#xE91B;" Content="Papéis de parede" ToolTip="Papéis de parede" GroupName="t" IsChecked="True"/>
            <RadioButton x:Name="TabColor"  Style="{StaticResource Tab}" Tag="&#xE790;" Content="Cores" ToolTip="Cores" GroupName="t"/>
            <RadioButton x:Name="TabIcons"  Style="{StaticResource Tab}" Tag="&#xE74C;" Content="Ícones e Dock" ToolTip="Ícones e Dock" GroupName="t"/>
            <RadioButton x:Name="TabUi"     Style="{StaticResource Tab}" Tag="&#xE771;" Content="Interface" ToolTip="Interface" GroupName="t"/>
            <RadioButton x:Name="TabFont"   Style="{StaticResource Tab}" Tag="&#xE8D2;" Content="Fonte e cursor" ToolTip="Fonte e cursor" GroupName="t"/>

            <TextBlock x:Name="RailGrp2" Text="SISTEMA &amp; ÁUDIO" FontSize="10" FontWeight="Bold" Foreground="{DynamicResource OnSurfaceVar}" Opacity="0.68" Margin="10,10,0,3"/>
            <RadioButton x:Name="TabAudio"  Style="{StaticResource Tab}" Tag="&#xE767;" Content="Som e Áudio FX" ToolTip="Som e Áudio FX" GroupName="t"/>
            <RadioButton x:Name="TabCare"   Style="{StaticResource Tab}" Tag="&#xE9D9;" Content="Assistência" ToolTip="Assistência" GroupName="t"/>
            <RadioButton x:Name="TabWindhawk" Style="{StaticResource Tab}" Tag="&#xE90F;" Content="Windhawk" ToolTip="Windhawk Hub" GroupName="t"/>

            <TextBlock x:Name="RailGrp3" Text="AVANÇADO" FontSize="10" FontWeight="Bold" Foreground="{DynamicResource OnSurfaceVar}" Opacity="0.68" Margin="10,10,0,3"/>
            <RadioButton x:Name="TabThemes" Style="{StaticResource Tab}" Tag="&#xE771;" Content="Temas e Backups" ToolTip="Temas e Backups" GroupName="t"/>
            <RadioButton x:Name="TabFix"    Style="{StaticResource Tab}" Tag="&#xEBE8;" Content="Correção de Bugs" ToolTip="Diagnóstico e Correção Automática de Bugs" GroupName="t"/>
            <RadioButton x:Name="TabDeps"   Style="{StaticResource Tab}" Tag="&#xE946;" Content="Sobre" ToolTip="Sobre o Lumina Studio" GroupName="t"/>
          </StackPanel>
        </ScrollViewer>

        <StackPanel x:Name="RailFooter" Grid.Row="2" Margin="2,8,2,0">
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,0,6" Opacity="0.58">
            <Border Width="6" Height="6" CornerRadius="3" Background="{DynamicResource Primary}" VerticalAlignment="Center" Margin="0,1,6,0"/>
            <TextBlock Text="created by: lzteamproject" FontSize="10.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurfaceVar}"/>
          </StackPanel>
          <Border CornerRadius="16" Background="{DynamicResource Surface}" Padding="10,7" Margin="0,0,0,6">
            <CheckBox x:Name="SwDark" Style="{StaticResource Switch}" Content="Escuro" Tag="Ctrl+D"/>
          </Border>
          <Button x:Name="BtnPresentationMode" Style="{StaticResource PillTonal}" Content="🎬 Modo Limpo" Margin="0,0,0,6" ToolTip="Oculta ícones da Área de Trabalho, silencia papel de parede e reduz efeitos para gravação/reunião"/>
          <Button x:Name="BtnReapply" Style="{StaticResource PillTonal}" Content="Reaplicar (Ctrl+R)"/>
        </StackPanel>
      </Grid>
    </Border>

    <!-- Área principal à direita -->
    <Grid Grid.Column="1" Margin="14,12,14,12">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>

      <!-- Barra Superior de Status Vivo, Modos de Contexto & Desfazer (Ctrl+Z) -->
      <Border x:Name="TopCommandBar" Grid.Row="0" CornerRadius="18" Background="{DynamicResource SurfaceHigh}" BorderBrush="{DynamicResource Outline}" BorderThickness="1" Padding="12,7" Margin="0,0,0,10">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <Border Width="8" Height="8" CornerRadius="4" Background="{DynamicResource Primary}" Margin="0,0,8,0"/>
            <TextBlock x:Name="TxtTopLiveStatus" Text="Lumina Studio v1.1.0 · Pronto" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
          </StackPanel>
          <WrapPanel Grid.Column="1" VerticalAlignment="Center">
            <Button x:Name="BtnCtxWork"   Style="{StaticResource PillTonal}" Content="💼 Trabalho" Padding="10,4" FontSize="11.5" Margin="0,0,5,0" ToolTip="Tema limpo, EQ Voz/Podcast e foco"/>
            <Button x:Name="BtnCtxCinema" Style="{StaticResource PillTonal}" Content="🎬 Cinema"   Padding="10,4" FontSize="11.5" Margin="0,0,5,0" ToolTip="Escuro profundo, Dolby Cinema e PulseLyrics suave"/>
            <Button x:Name="BtnCtxGamer"  Style="{StaticResource PillTonal}" Content="🎮 Gamer"    Padding="10,4" FontSize="11.5" Margin="0,0,5,0" ToolTip="EQ Gaming FPS, PulseLyrics Ultra-Light e modo desempenho"/>
            <Button x:Name="BtnCtxNight"  Style="{StaticResource PillTonal}" Content="🌙 Noite"    Padding="10,4" FontSize="11.5" Margin="0,0,8,0" ToolTip="Escuro suave, cores calmas e Lo-Fi"/>
            <Button x:Name="BtnUndo"      Style="{StaticResource PillTonal}" Content="↶ Desfazer" Padding="10,4" FontSize="11.5" IsEnabled="False" ToolTip="Desfazer última alteração (Ctrl+Z)"/>
          </WrapPanel>
        </Grid>
      </Border>

      <!-- Prévia Viva Contextual (Mostra prévia geral quando ocioso, ou foco ao vivo no elemento sendo editado!) -->
      <Border x:Name="HeroPreviewCard" Grid.Row="1" CornerRadius="24" Background="{DynamicResource SurfaceHigh}" BorderBrush="{DynamicResource Outline}" BorderThickness="1" Padding="12" Margin="0,0,0,12">
        <UniformGrid x:Name="HeroGrid" Columns="2">
          <Border CornerRadius="16" Height="156" ClipToBounds="True" Margin="0,0,8,0">
            <Grid>
              <Border CornerRadius="16"><Border.Background><ImageBrush x:Name="PrevWall" Stretch="UniformToFill"/></Border.Background></Border>
              <!-- Camada 1: Prévia Geral (quando não está editando nada) -->
              <Grid x:Name="PrevStageGeneral">
                <Border x:Name="PrevStartCard" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="10,10,0,0"
                        Width="110" CornerRadius="12" Padding="8,6" Background="#D819191A" BorderThickness="1" BorderBrush="#44FFFFFF">
                  <StackPanel>
                    <Border x:Name="PrevSearchPill" Height="11" CornerRadius="5.5" Background="#33FFFFFF" Margin="0,0,0,5"/>
                    <StackPanel Orientation="Horizontal">
                      <Border x:Name="PrevFolderBadge" Width="17" Height="13" CornerRadius="4" Margin="0,0,5,0" Background="#8DD5FF"/>
                      <StackPanel VerticalAlignment="Center">
                        <Border x:Name="PrevAccentBar" Width="48" Height="5" CornerRadius="2.5" Background="#8DD5FF" Margin="0,0,0,3"/>
                        <Border Width="32" Height="3.5" CornerRadius="2" Background="#66FFFFFF"/>
                      </StackPanel>
                    </StackPanel>
                  </StackPanel>
                </Border>
                <Border x:Name="PrevOsd" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,48"
                        Width="96" Height="11" CornerRadius="5.5" Padding="3" Background="#CC19191A">
                  <Border x:Name="PrevOsdFill" HorizontalAlignment="Left" Width="56" CornerRadius="4" Background="#8DD5FF"/>
                </Border>
                <Border x:Name="PrevDock" VerticalAlignment="Bottom" HorizontalAlignment="Center" Margin="0,0,0,8"
                        CornerRadius="12" Padding="6,4" Background="#CC1E1E22">
                  <StackPanel x:Name="PrevIcons" Orientation="Horizontal"/>
                </Border>
              </Grid>
              <!-- Camada 2: Prévia Contextual Focada (elemento sendo editado no momento) -->
              <Border x:Name="PrevStageFocus" Visibility="Collapsed" Background="#B80D0F12" Padding="12">
                <Grid x:Name="PrevFocusContent"/>
              </Border>
            </Grid>
          </Border>
          <StackPanel Margin="10,4,4,4" VerticalAlignment="Center">
            <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
              <Border x:Name="PrevModeBadge" CornerRadius="10" Padding="8,3" Background="{DynamicResource SecondaryContainer}" Margin="0,0,8,0">
                <TextBlock x:Name="PrevModeText" Text="Prévia geral" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource OnSecondaryContainer}"/>
              </Border>
              <Button x:Name="BtnPrevGeneral" Style="{StaticResource PillTonal}" Content="↺ Geral" Visibility="Collapsed" Padding="10,3" FontSize="11"/>
            </StackPanel>
            <TextBlock x:Name="PrevTitle" FontSize="18.5" FontWeight="SemiBold" Margin="0,6,0,0" Foreground="{DynamicResource OnSurface}" TextWrapping="Wrap"/>
            <TextBlock x:Name="PrevSub" FontSize="12.5" Margin="0,4,0,0" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
            <!-- Mini-Player "Tocando Agora" ao vivo (Bridge 38372) -->
            <Border x:Name="NowPlayingStrip" Visibility="Collapsed" CornerRadius="14" Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Outline}" BorderThickness="1" Padding="10,6" Margin="0,10,0,0">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Border Width="28" Height="28" CornerRadius="8" Background="{DynamicResource SecondaryContainer}" Margin="0,0,8,0">
                  <TextBlock Text="♪" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource OnSecondaryContainer}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <TextBlock x:Name="TxtNowPlayingTrack" Text="Tocando agora" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" TextTrimming="CharacterEllipsis"/>
                  <TextBlock x:Name="TxtNowPlayingSub" Text="YouTube Music · Letras sincronizadas" FontSize="10.5" Foreground="{DynamicResource Primary}" TextTrimming="CharacterEllipsis"/>
                </StackPanel>
                <Button Grid.Column="2" x:Name="BtnNowPlayingPulse" Style="{StaticResource PillTonal}" Content="Estúdio" Padding="10,4" FontSize="11" Margin="8,0,0,0" VerticalAlignment="Center"/>
              </Grid>
            </Border>
          </StackPanel>
        </UniformGrid>
      </Border>

      <Grid Grid.Row="2" x:Name="PageHost" ClipToBounds="True">
      <!-- Papéis de parede -->
      <ScrollViewer x:Name="PageWall" VerticalScrollBarVisibility="Auto">
        <StackPanel>
          <TextBlock Text="Destaque Recomendado" FontSize="16" FontWeight="SemiBold" Margin="4,6,0,8" Foreground="{DynamicResource Primary}"/>
          <!-- PulseLyrics Recomendado (Card Visual) lado a lado com Estúdio PulseLyrics -->
          <Grid x:Name="PulseShowcaseGrid" Margin="0,0,0,14">
            <Grid.ColumnDefinitions>
              <ColumnDefinition x:Name="PulseCardCol" Width="272"/>
              <ColumnDefinition x:Name="PulseGapCol"  Width="12"/>
              <ColumnDefinition x:Name="PulseStudioCol" Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- Card Visual do PulseLyrics (sempre visível no topo como Wallpaper Recomendado) -->
            <Border x:Name="PulsePromoCard" Grid.Column="0" CornerRadius="24" Background="{DynamicResource SurfaceHigh}" BorderBrush="{DynamicResource Primary}" BorderThickness="1.5" Padding="14">
              <StackPanel>
                <Border CornerRadius="14" Background="#121218" Height="132" ClipToBounds="True" Margin="0,0,0,10">
                  <Grid>
                    <TextBlock Text="PULSELYRICS" FontSize="18" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center" Foreground="{DynamicResource Primary}"/>
                    <Image x:Name="ImgPulseCover" Stretch="UniformToFill" RenderOptions.BitmapScalingMode="HighQuality"/>
                    <Border CornerRadius="10" Background="{DynamicResource Primary}" Padding="8,3" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="8">
                      <TextBlock Text="★ Recomendado" FontSize="10.5" FontWeight="SemiBold" Foreground="{DynamicResource OnPrimary}"/>
                    </Border>
                    <Border x:Name="BadgePulseActive" CornerRadius="10" Background="{DynamicResource SecondaryContainer}" Padding="8,3" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="8" Visibility="Collapsed">
                      <TextBlock Text="● Ativo" FontSize="10.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSecondaryContainer}"/>
                    </Border>
                  </Grid>
                </Border>
                <TextBlock Text="PulseLyrics" FontSize="16.5" FontWeight="Bold" Foreground="{DynamicResource OnSurface}"/>
                <TextBlock x:Name="TxtPulsePromoSub" Text="Wallpaper interativo autoral · Letras sincronizadas em tempo real com YouTube Music, beat reativo e cores Monet" FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,3,0,10" TextWrapping="Wrap"/>
                <Button x:Name="BtnActivatePulse" Style="{StaticResource Pill}" Content="Usar PulseLyrics" HorizontalAlignment="Stretch"/>
              </StackPanel>
            </Border>

            <!-- Estúdio PulseLyrics (lado a lado quando ativo, oculto quando outro wallpaper está em uso) -->
            <Border x:Name="KineticPerfCard" Grid.Column="2" CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Estúdio PulseLyrics (tempo real pela Bridge)" FontSize="14.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}"/>
                <TextBlock Text="Altera perfil, cores das letras, efeitos, fundo (auto 3440×1440) e personagem PNG ao vivo" FontSize="12" Margin="0,2,0,10" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                <WrapPanel x:Name="WallPerfList"/>
                <TextBlock Text="Paleta das letras" FontSize="12.5" FontWeight="SemiBold" Margin="2,6,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
                <WrapPanel x:Name="KineticPalList"/>
                <TextBlock Text="Reação ao beat / Grain / Shake" FontSize="12.5" FontWeight="SemiBold" Margin="2,6,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
                <WrapPanel x:Name="KineticFxList"/>
                <WrapPanel Margin="0,8,0,0">
                  <Button x:Name="BtnPulseAllSettings" Style="{StaticResource Pill}" Content="⚙ Todas as Configurações (17 seções)" Margin="0,0,8,6"/>
                  <Button x:Name="BtnPulseTestBeat" Style="{StaticResource PillTonal}" Content="⚡ Testar Batida" Margin="0,0,8,6" ToolTip="Envia um pulso de teste ao vivo para ver a reação do PulseLyrics"/>
                  <Button x:Name="BtnPulseTestWord" Style="{StaticResource PillTonal}" Content="✨ Testar Palavra FX" Margin="0,0,8,6" ToolTip="Dispara efeitos cinéticos (love ♥, fire, rain, spin) no papel de parede"/>
                  <Button x:Name="BtnKineticBg" Style="{StaticResource PillTonal}" Content="Trocar fundo (auto 3440×1440)" Margin="0,0,8,6"/>
                  <Button x:Name="BtnKineticPng" Style="{StaticResource PillTonal}" Content="Trocar personagem PNG" Margin="0,0,8,6"/>
                  <Button x:Name="BtnOpenLiveCaptions" Style="{StaticResource PillTonal}" Content="Legendas ao Vivo" Margin="0,0,0,6"/>
                </WrapPanel>
                <TextBlock Text="Papel de parede quando não há música tocando (Idle)" FontSize="12.5" FontWeight="SemiBold" Margin="2,6,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
                <WrapPanel Margin="0,0,0,2">
                  <Button x:Name="BtnPulseIdleImg" Style="{StaticResource PillTonal}" Content="Imagem / GIF (Idle)" Margin="0,0,8,6"/>
                  <Button x:Name="BtnPulseIdleVid" Style="{StaticResource PillTonal}" Content="Vídeo MP4 / WebM (Idle)" Margin="0,0,0,6"/>
                </WrapPanel>
                <CheckBox x:Name="SwAutoLyricsCC" Style="{StaticResource Switch}" Margin="0,6,0,0"
                          Content="Captura automática de letras (Closed Captions)"
                          Tag="Tenta gerar legendas sincronizadas (YouTube CC + Auto-CC) em músicas sem letra"/>
              </StackPanel>
            </Border>
          </Grid>
          <TextBlock Text="Wallpaper Engine &amp; Configurações" FontSize="16" FontWeight="SemiBold" Margin="4,2,0,8" Foreground="{DynamicResource Primary}"/>
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,14">
            <StackPanel>
              <TextBlock Text="Configurações do Papel de Parede (Wallpaper Engine e Windows)" FontSize="14.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}"/>
              <TextBlock Text="Ajuste do papel de parede estático do Windows e limites globais de desempenho do Wallpaper Engine" FontSize="12" Margin="0,2,0,10" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
              <TextBlock Text="Windows — Ajuste da imagem" FontSize="12.5" FontWeight="SemiBold" Margin="2,0,0,6" Foreground="{DynamicResource Primary}"/>
              <WrapPanel x:Name="WinFitList"/>
              <TextBlock Text="Wallpaper Engine — Teto global de FPS" FontSize="12.5" FontWeight="SemiBold" Margin="2,8,0,6" Foreground="{DynamicResource Primary}"/>
              <WrapPanel x:Name="WEFpsList"/>
              <TextBlock Text="Wallpaper Engine — Comportamento em tela cheia / janela maximizada / qualidade" FontSize="12.5" FontWeight="SemiBold" Margin="2,8,0,6" Foreground="{DynamicResource Primary}"/>
              <WrapPanel x:Name="WEBehaviorList"/>
              <CheckBox x:Name="SwWEMusic" Style="{StaticResource Switch}" Margin="0,10,0,4"
                        Content="Som / música do papel de parede"
                        Tag="Ativa ou silencia instantaneamente a música e efeitos sonoros do Wallpaper Engine"/>
              <StackPanel Orientation="Horizontal" Margin="0,8,0,0">
                <Button x:Name="BtnApplyWEGlobal" Style="{StaticResource Pill}" Content="Aplicar e recarregar Wallpaper Engine"/>
              </StackPanel>
            </StackPanel>
          </Border>
          <!-- Rotação Automática / Dia & Noite + Busca e Filtros de Papéis de Parede -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,12">
            <StackPanel>
              <TextBlock Text="Rotação Automática &amp; Biblioteca" FontSize="14.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
              <CheckBox x:Name="SwWallRotate" Style="{StaticResource Switch}" Margin="0,6,0,6"
                        Content="Alternar automaticamente entre Favoritos (ou Dia/Noite)"
                        Tag="Troca o papel de parede automaticamente no intervalo abaixo ou acompanha o tema Claro/Escuro"/>
              <WrapPanel x:Name="WallRotateIntList" Margin="0,0,0,8"/>
              <Grid Margin="0,2,0,0">
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Border CornerRadius="14" Background="{DynamicResource Surface}" Padding="12,6" Margin="0,0,10,0">
                  <Grid>
                    <TextBlock x:Name="TxtWallSearchHint" Text="🔍 Filtrar papéis de parede por nome…" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" IsHitTestVisible="False" VerticalAlignment="Center"/>
                    <TextBox x:Name="TxtWallSearch" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource OnSurface}" CaretBrush="{DynamicResource Primary}" FontSize="12.5"/>
                  </Grid>
                </Border>
                <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="BtnWallFiltAll"    Style="{StaticResource Pill}"      Content="Todos" Margin="0,0,4,0"/>
                  <Button x:Name="BtnWallFiltFav"    Style="{StaticResource PillTonal}" Content="★ Favoritos" Margin="0,0,4,0"/>
                  <Button x:Name="BtnWallFiltWE"     Style="{StaticResource PillTonal}" Content="WE" Margin="0,0,4,0"/>
                  <Button x:Name="BtnWallFiltStatic" Style="{StaticResource PillTonal}" Content="Imagens"/>
                </StackPanel>
              </Grid>
            </StackPanel>
          </Border>
          <WrapPanel x:Name="WEList"/>
          <Grid Margin="4,18,0,8">
            <TextBlock Text="Imagens" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" VerticalAlignment="Center"/>
            <Button x:Name="BtnAddImg" Style="{StaticResource Pill}" Content="+ Escolher imagem" HorizontalAlignment="Right"/>
          </Grid>
          <WrapPanel x:Name="StaticList" Margin="0,0,0,14"/>
          <!-- Galeria Online 4K / Ultrawide (Wallhaven API) -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,16">
            <StackPanel>
              <Grid Margin="0,0,0,8">
                <StackPanel>
                  <TextBlock Text="🌐 Galeria Online de Wallpapers 4K / Ultrawide (Wallhaven)" FontSize="15.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                  <TextBlock x:Name="TxtWhGalleryInfo" Text="Baixe papéis de parede na proporção exata do seu monitor e aplique no Windows ou no modo Idle do PulseLyrics com 1 clique" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                </StackPanel>
                <Button x:Name="BtnWhGalleryLoad" Style="{StaticResource Pill}" Content="Buscar Online" HorizontalAlignment="Right" VerticalAlignment="Center"/>
              </Grid>
              <Grid Margin="0,0,0,10">
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Border CornerRadius="14" Background="{DynamicResource Surface}" Padding="12,6" Margin="0,0,10,0">
                  <Grid>
                    <TextBlock x:Name="TxtWhGalleryHint" Text="Pesquisar (ex: cyberpunk, anime night, minimal, space, nature)…" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" IsHitTestVisible="False" VerticalAlignment="Center"/>
                    <TextBox x:Name="TxtWhGalleryQuery" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource OnSurface}" CaretBrush="{DynamicResource Primary}" FontSize="12.5"/>
                  </Grid>
                </Border>
                <StackPanel Grid.Column="1" Orientation="Horizontal">
                  <Button x:Name="BtnWhGalAll"     Style="{StaticResource Pill}"      Content="Todos" Margin="0,0,4,0"/>
                  <Button x:Name="BtnWhGalAnime"   Style="{StaticResource PillTonal}" Content="Anime" Margin="0,0,4,0"/>
                  <Button x:Name="BtnWhGalMinimal" Style="{StaticResource PillTonal}" Content="Minimal"/>
                </StackPanel>
              </Grid>
              <WrapPanel x:Name="WallhavenGrid"/>
            </StackPanel>
          </Border>
        </StackPanel>
      </ScrollViewer>

      <!-- Cores -->
      <ScrollViewer x:Name="PageColor" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel>
          <TextBlock Text="Cores do papel de parede" FontSize="16" FontWeight="SemiBold" Margin="4,6,0,10" Foreground="{DynamicResource Primary}"/>
          <WrapPanel x:Name="WallSwatches"/>
          <TextBlock Text="Cores básicas" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,10" Foreground="{DynamicResource Primary}"/>
          <WrapPanel x:Name="BasicSwatches"/>
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="20,16" Margin="0,18,0,0">
            <StackPanel>
              <TextBlock Text="Cor personalizada livre (OKLCH)" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}"/>
              <TextBlock Text="Escolha qualquer matiz, saturação ou digite um código #HEX" FontSize="12.5" Margin="0,2,0,12" Foreground="{DynamicResource OnSurfaceVar}"/>
              <Grid Margin="0,0,0,8">
                <Grid.ColumnDefinitions><ColumnDefinition Width="90"/><ColumnDefinition/><ColumnDefinition Width="52"/></Grid.ColumnDefinitions>
                <TextBlock Text="Matiz" VerticalAlignment="Center" Foreground="{DynamicResource OnSurface}"/>
                <Slider Grid.Column="1" x:Name="SlHue" Minimum="0" Maximum="360" Value="220" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="2" x:Name="TxtHueVal" Text="220°" HorizontalAlignment="Right" VerticalAlignment="Center" Foreground="{DynamicResource OnSurfaceVar}"/>
              </Grid>
              <Grid Margin="0,0,0,10">
                <Grid.ColumnDefinitions><ColumnDefinition Width="90"/><ColumnDefinition/><ColumnDefinition Width="52"/></Grid.ColumnDefinitions>
                <TextBlock Text="Saturação" VerticalAlignment="Center" Foreground="{DynamicResource OnSurface}"/>
                <Slider Grid.Column="1" x:Name="SlSat" Minimum="0" Maximum="100" Value="100" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="2" x:Name="TxtSatVal" Text="100%" HorizontalAlignment="Right" VerticalAlignment="Center" Foreground="{DynamicResource OnSurfaceVar}"/>
              </Grid>
              <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                <Border CornerRadius="14" Background="{DynamicResource Surface}" Padding="10,6" Margin="0,0,10,0">
                  <TextBox x:Name="TxtHex" Width="96" Text="#8DD5FF" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource OnSurface}" CaretBrush="{DynamicResource Primary}" FontFamily="Consolas" FontSize="14"/>
                </Border>
                <Button x:Name="BtnApplyHex" Style="{StaticResource Pill}" Content="Aplicar cor" Margin="0,0,14,0"/>
                <StackPanel x:Name="CustomPalDots" Orientation="Horizontal" VerticalAlignment="Center"/>
              </StackPanel>
            </StackPanel>
          </Border>
          <TextBlock Text="Estilo de cor" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,4" Foreground="{DynamicResource Primary}"/>
          <TextBlock Text="Como o Monet mistura as cores, igual ao Android" FontSize="12.5" Margin="4,0,0,10" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="StyleList"/>
          <TextBlock Text="Contraste" FontSize="16" FontWeight="SemiBold" Margin="4,18,0,10" Foreground="{DynamicResource Primary}"/>
          <WrapPanel x:Name="ContrastList"/>
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="20,16" Margin="0,22,0,16">
            <StackPanel>
              <TextBlock Text="Integração de Cores com o Windows 11" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" Margin="0,0,0,8"/>
              <CheckBox x:Name="SwAccent" Style="{StaticResource Switch}" Margin="0,0,0,10"
                        Content="Usar cor selecionada acima como cor de destaque do Windows"
                        Tag="Sincroniza com o papel de parede (se Automático) ou com a cor básica/manual escolhida — nunca pela capa da música"/>
              <CheckBox x:Name="SwWinAccentTaskbar" Style="{StaticResource Switch}" Margin="0,0,0,10"
                        Content="Mostrar cor de destaque na Barra de Tarefas e Iniciar"
                        Tag="Ativa ou desativa a opção nativa do Windows 11 para a Barra de Tarefas e Menu Iniciar"/>
              <CheckBox x:Name="SwWinAccentTitlebar" Style="{StaticResource Switch}"
                        Content="Mostrar cor de destaque nas barras de título e nas bordas da janela"
                        Tag="Ativa ou desativa a cor de destaque nativa do Windows 11 nas barras de título e bordas"/>
            </StackPanel>
          </Border>
        </StackPanel>
      </ScrollViewer>

      <!-- Ícones -->
      <ScrollViewer x:Name="PageIcons" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel>
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="20,16" Margin="0,6,0,0">
            <CheckBox x:Name="SwThemed" Style="{StaticResource Switch}" Content="Ícones temáticos"
                      Tag="Ícones de um tom só com as cores do tema. Desligado: cada app com a cor dele"/>
          </Border>

          <TextBlock Text="Formato dos ícones" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,10" Foreground="{DynamicResource Primary}"/>
          <WrapPanel x:Name="ShapeList" Margin="0,0,0,12"/>
          <TextBlock Text="Barra de tarefas (Dock)" FontSize="16" FontWeight="SemiBold" Margin="4,14,0,8" Foreground="{DynamicResource Primary}"/>
          <TextBlock Text="Tamanho da dock" FontSize="12.5" Margin="4,0,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="DockSizeList"/>
          <TextBlock Text="Pílula elástica" FontSize="12.5" Margin="4,8,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="PillStyleList"/>
          <TextBlock Text="Animação ao ocultar / mostrar a Dock (7 estilos)" FontSize="12.5" Margin="4,8,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="DockAnimList"/>
          <TextBlock Text="Fluidez (FPS) e Duração da animação da Dock" FontSize="12.5" Margin="4,8,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="AutoHideSpeedList"/>
          <TextBlock Text="Cores individuais dos apps (modo 'Ícones temáticos' desligado)" FontSize="16" FontWeight="SemiBold" Margin="4,18,0,4" Foreground="{DynamicResource Primary}"/>
          <TextBlock Text="Clique em um app para definir uma cor #HEX própria (botão direito volta ao padrão)" FontSize="12.5" Margin="4,0,0,10" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="AppColorList" Margin="0,0,0,16"/>
        </StackPanel>
      </ScrollViewer>

      <!-- Interface -->
      <ScrollViewer x:Name="PageUi" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel Margin="0,0,6,0">
          <UniformGrid x:Name="UiSwitchesGrid" Columns="2" Margin="0,2,0,0">
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="0,0,6,10">
              <CheckBox x:Name="SwMenu" Style="{StaticResource Switch}" Content="Menu Iniciar Expressive"
                        Tag="Cores do tema, cantos grandes e ícones da dock"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="6,0,0,10">
              <CheckBox x:Name="SwNotif" Style="{StaticResource Switch}" Content="Notificações e ações rápidas"
                        Tag="Blocos em pílula, mídia e cartões arredondados"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="0,0,6,10">
              <CheckBox x:Name="SwWin" Style="{StaticResource Switch}" Content="Menus e janelas Expressive"
                        Tag="Menus de contexto, realce em pílula e cantos"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="6,0,0,10">
              <CheckBox x:Name="SwOsd" Style="{StaticResource Switch}" Content="Volume e brilho Expressive"
                        Tag="Pílula grossa flutuando acima da dock com mola"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="0,0,6,10">
              <CheckBox x:Name="SwSearch" Style="{StaticResource Switch}" Content="Pesquisa Expressive"
                        Tag="Caixa em pílula, filtros em chips e cartões"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="6,0,0,10">
              <CheckBox x:Name="SwExplorer" Style="{StaticResource Switch}" Content="Explorador de Arquivos Monet"
                        Tag="Janela de cópia, barras de progresso e ícones"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="0,0,6,10">
              <CheckBox x:Name="SwExtras" Style="{StaticResource Switch}" Content="Configurações, GPU &amp; Desktop"
                        Tag="Settings Styler, seleção Explorer GPU e área de trabalho"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="6,0,0,10">
              <CheckBox x:Name="SwFolders" Style="{StaticResource Switch}" Content="Pastas Monet"
                        Tag="Ícones de pasta Material nas cores do tema"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="0,0,6,10">
              <CheckBox x:Name="SwLock" Style="{StaticResource Switch}" Content="Tela de bloqueio combinando"
                        Tag="Papel de parede atual + relógio na cor do tema"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="6,0,0,10">
              <CheckBox x:Name="SwSounds" Style="{StaticResource Switch}" Content="Sons da Interface"
                        Tag="Pacotes de som Material/Pixel/One UI/Glass"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="0,0,6,10">
              <CheckBox x:Name="SwGame" Style="{StaticResource Switch}" Content="Modo Jogo Inteligente"
                        Tag="PulseLyrics em Ultra-Light ao abrir jogos"/>
            </Border>
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,13" Margin="6,0,0,10">
              <CheckBox x:Name="SwTray" Style="{StaticResource Switch}" Content="Quick Switcher na bandeja"
                        Tag="Menu rápido perto do relógio (Claro/Música/Temas)"/>
            </Border>
          </UniformGrid>
          <TextBlock Text="Cores nos apps" FontSize="16" FontWeight="SemiBold" Margin="4,10,0,10" Foreground="{DynamicResource Primary}"/>
          <UniformGrid x:Name="UiAppsGrid" Columns="3" Margin="0,0,0,6">
            <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="14,12" Margin="0,0,6,0">
              <CheckBox x:Name="SwTerminal" Style="{StaticResource Switch}" Content="Terminal" Tag="Esquema Monet"/>
            </Border>
            <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="14,12" Margin="3,0,3,0">
              <CheckBox x:Name="SwBrave" Style="{StaticResource Switch}" Content="Brave" Tag="Cor do navegador"/>
            </Border>
            <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="14,12" Margin="6,0,0,0">
              <CheckBox x:Name="SwCode" Style="{StaticResource Switch}" Content="VS Code" Tag="Workbench Monet"/>
            </Border>
          </UniformGrid>
          <TextBlock Text="Tema escuro automático" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,10" Foreground="{DynamicResource Primary}"/>
          <WrapPanel x:Name="AutoList"/>
          <WrapPanel x:Name="AutoHours" Margin="4,4,0,0">
            <TextBlock Text="Escuro às" VerticalAlignment="Center" Foreground="{DynamicResource OnSurface}" Margin="0,0,10,0"/>
            <Button x:Name="BtnDarkMinus" Style="{StaticResource PillTonal}" Content="−"/>
            <TextBlock x:Name="TxtDark" Width="64" TextAlignment="Center" VerticalAlignment="Center" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}"/>
            <Button x:Name="BtnDarkPlus" Style="{StaticResource PillTonal}" Content="+"/>
            <TextBlock Text="Claro às" VerticalAlignment="Center" Foreground="{DynamicResource OnSurface}" Margin="28,0,10,0"/>
            <Button x:Name="BtnLightMinus" Style="{StaticResource PillTonal}" Content="−"/>
            <TextBlock x:Name="TxtLight" Width="64" TextAlignment="Center" VerticalAlignment="Center" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}"/>
            <Button x:Name="BtnLightPlus" Style="{StaticResource PillTonal}" Content="+"/>
          </WrapPanel>
          <TextBlock Text="Tamanho do controle de volume" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,10" Foreground="{DynamicResource Primary}"/>
          <WrapPanel x:Name="OsdSizeList"/>
          <TextBlock Text="Animação" FontSize="16" FontWeight="SemiBold" Margin="4,12,0,10" Foreground="{DynamicResource Primary}"/>
          <WrapPanel x:Name="AnimList"/>
          <TextBlock Text="Estilo de vidro e transparência" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,4" Foreground="{DynamicResource Primary}"/>
          <TextBlock Text="Controla acrílico/fosco/sólido nos menus, Translucent Windows e Brave" FontSize="12.5" Margin="4,0,0,10" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="GlassList"/>
          <TextBlock Text="Estilo da área de Pesquisa (Search)" FontSize="16" FontWeight="SemiBold" Margin="4,18,0,4" Foreground="{DynamicResource Primary}"/>
          <TextBlock Text="Customiza a janela Sugeridos, resultados, barra de pesquisa e fundo acrílico Monet" FontSize="12.5" Margin="4,0,0,10" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="SearchStyleList"/>
          <TextBlock Text="Hover dos itens da Pesquisa" FontSize="12.5" Margin="4,6,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="SearchHoverList"/>
          <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="16,12" Margin="0,6,0,0">
            <CheckBox x:Name="SwHideSearchBanner" Style="{StaticResource Switch}" Content="Ocultar aviso de indexação na Pesquisa" Tag="Remove a barra 'A indexação de pesquisa foi desativada' no rodapé da Pesquisa"/>
          </Border>
          <!-- Customizador da Tela de Bloqueio (Lock Screen) -->
          <TextBlock Text="Tela de Bloqueio (Lock Screen)" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,4" Foreground="{DynamicResource Primary}"/>
          <TextBlock Text="Escolha uma imagem independente para a tela de bloqueio do Windows 11 ou restaure o padrão sincronizado" FontSize="12.5" Margin="4,0,0,10" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
          <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="16,12" Margin="0,0,0,10">
            <StackPanel>
              <TextBlock x:Name="TxtLockImgStatus" Text="Usando imagem padrão / sincronizada com o papel de parede" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,0,0,8" TextTrimming="CharacterEllipsis"/>
              <WrapPanel>
                <Button x:Name="BtnLockPickImg" Style="{StaticResource Pill}" Content="Escolher imagem da Tela de Bloqueio" Margin="0,0,8,4"/>
                <Button x:Name="BtnLockResetImg" Style="{StaticResource PillTonal}" Content="Sincronizar com papel de parede" Margin="0,0,0,4"/>
              </WrapPanel>
            </StackPanel>
          </Border>

          <!-- Gerenciador Visual da Lista de Jogos (Modo Jogo Automático + D3D Fullscreen) -->
          <TextBlock Text="Modo Jogo Automático (D3D Fullscreen + Lista Personalizada)" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,4" Foreground="{DynamicResource Primary}"/>
          <TextBlock Text="Detecta automaticamente qualquer jogo em tela cheia DirectX/Vulkan e os executáveis abaixo para pausar efeitos pesados" FontSize="12.5" Margin="4,0,0,10" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
          <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="16,12" Margin="0,0,0,10">
            <StackPanel>
              <WrapPanel Margin="0,0,0,8">
                <Button x:Name="BtnAddGameExe" Style="{StaticResource Pill}" Content="+ Adicionar jogo (.exe)" Margin="0,0,8,4"/>
                <Button x:Name="BtnAddGameName" Style="{StaticResource PillTonal}" Content="+ Digitar processo" Margin="0,0,8,4"/>
              </WrapPanel>
              <TextBlock Text="Clique direito em qualquer chip abaixo para remover da lista personalizada:" FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}" Margin="2,0,0,6"/>
              <WrapPanel x:Name="GameListWrap"/>
            </StackPanel>
          </Border>
          <TextBlock Text="Personalizar este App (Lumina Studio)" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,4" Foreground="{DynamicResource Primary}"/>
          <TextBlock Text="Customiza a parte interna do próprio app: prévia, barra lateral e animações" FontSize="12.5" Margin="4,0,0,10" Foreground="{DynamicResource OnSurfaceVar}"/>
          <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="16,12" Margin="0,0,0,10">
            <CheckBox x:Name="SwShowPreview" Style="{StaticResource Switch}" Content="Mostrar Prévia Viva no topo" Tag="Desligue para ganhar mais espaço vertical nas abas"/>
          </Border>
          <TextBlock Text="Barra lateral (Navigation Rail)" FontSize="12.5" Margin="4,0,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="AppRailList"/>
          <TextBlock Text="Animações de navegação do App" FontSize="12.5" Margin="4,6,0,6" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="AppAnimList"/>
          <TextBlock Text="Cantos da interface" FontSize="16" FontWeight="SemiBold" Margin="4,22,0,4" Foreground="{DynamicResource Primary}"/>
          <TextBlock Text="Arredondamento do menu Iniciar, notificações, menus e janelas" FontSize="12.5" Margin="4,0,0,10" Foreground="{DynamicResource OnSurfaceVar}"/>
          <WrapPanel x:Name="CornerList" Margin="0,0,0,16"/>
        </StackPanel>
      </ScrollViewer>

      <!-- Som e Áudio FX (Dolby Atmos / ViPER4Windows + Sons da Interface) -->
      <ScrollViewer x:Name="PageAudio" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel>
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="20,16" Margin="0,6,0,12">
            <StackPanel>
              <TextBlock Text="Som da Interface do Windows" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
              <TextBlock Text="Escolha o pacote de sons de sistema, teste cada evento ou importe seu próprio .wav" FontSize="12.5" Margin="0,2,0,10" Foreground="{DynamicResource OnSurfaceVar}"/>
              <WrapPanel x:Name="SoundPackList"/>
              <TextBlock Text="Testar / Personalizar sons de eventos (clique esquerdo testa · botão direito escolhe .wav)" FontSize="12.5" Margin="2,10,0,8" Foreground="{DynamicResource OnSurfaceVar}"/>
              <WrapPanel x:Name="SoundEventList"/>
            </StackPanel>
          </Border>

          <!-- Biblioteca de Sons Online (Repositórios da Internet) -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="20,16" Margin="0,0,0,12">
            <StackPanel>
              <Grid Margin="0,0,0,6">
                <StackPanel>
                  <TextBlock Text="Biblioteca de Sons Online (Repositórios da Internet)" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                  <TextBlock x:Name="TxtSoundRepoInfo" Text="Baixe pacotes completos de sons .wav do GitHub (macOS, Android, Windows clássico, Games, Abstract) e aplique com 1 clique" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                </StackPanel>
                <Button x:Name="BtnSoundRepoRefresh" Style="{StaticResource PillTonal}" Content="Carregar Catálogo Online" HorizontalAlignment="Right" VerticalAlignment="Center"/>
              </Grid>
              <Grid Margin="0,4,0,8">
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <TextBox x:Name="TbSoundRepoSearch" Height="32" Padding="10,5" Background="{DynamicResource Surface}" Foreground="{DynamicResource OnSurface}" BorderBrush="{DynamicResource Outline}" VerticalContentAlignment="Center"/>
                <WrapPanel Grid.Column="1" x:Name="SoundRepoCatList" Margin="10,0,0,0" VerticalAlignment="Center"/>
              </Grid>
              <Border CornerRadius="16" Background="{DynamicResource Surface}" Padding="8" MaxHeight="240" Margin="0,0,0,10">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                  <StackPanel x:Name="SoundRepoList"/>
                </ScrollViewer>
              </Border>
              <Grid Margin="0,0,0,8">
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <TextBox x:Name="TbSoundUrl" Height="32" Padding="10,5" Background="{DynamicResource Surface}" Foreground="{DynamicResource OnSurface}" BorderBrush="{DynamicResource Outline}" VerticalContentAlignment="Center" ToolTip="Cole uma URL direta de arquivo .wav, .zip ou .ths"/>
                <Button x:Name="BtnSoundUrlInstall" Grid.Column="1" Style="{StaticResource Pill}" Content="+ Baixar da URL" Margin="8,0,0,0"/>
              </Grid>
              <WrapPanel>
                <Button x:Name="BtnSndSiteGh" Style="{StaticResource PillTonal}" Content="GitHub Sound Schemes" Margin="0,0,8,4"/>
                <Button x:Name="BtnSndSiteKenney" Style="{StaticResource PillTonal}" Content="Kenney UI Audio (CC0)" Margin="0,0,8,4"/>
                <Button x:Name="BtnSndSiteFreesound" Style="{StaticResource PillTonal}" Content="Freesound.org" Margin="0,0,8,4"/>
                <Button x:Name="BtnSndSiteMixkit" Style="{StaticResource PillTonal}" Content="Mixkit UI Sounds" Margin="0,0,0,4"/>
              </WrapPanel>
            </StackPanel>
          </Border>

          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,12">
            <StackPanel>
              <TextBlock Text="Áudio FX — Dolby Atmos / ViPER DSP" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
              <TextBlock x:Name="TxtDspStatus" Text="Verificando motor DSP…" FontSize="12.5" Margin="0,2,0,10" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
              <WrapPanel Margin="0,0,0,10">
                <Button x:Name="BtnInstallEqApo" Style="{StaticResource Pill}" Content="Instalar Motor DSP (Equalizer APO)" Margin="0,0,8,8"/>
                <Button x:Name="BtnOpenEqApoCfg" Style="{StaticResource PillTonal}" Content="Configurar Saída DSP" Margin="0,0,8,8"/>
                <Button x:Name="BtnOpenDts" Style="{StaticResource PillTonal}" Content="DTS Custom" Margin="0,0,8,8"/>
                <Button x:Name="BtnOpenRealtek" Style="{StaticResource PillTonal}" Content="Realtek" Margin="0,0,8,8"/>
                <Button x:Name="BtnOpenSpatial" Style="{StaticResource PillTonal}" Content="Som Espacial" Margin="0,0,8,8"/>
              </WrapPanel>
              <CheckBox x:Name="SwAudioFx" Style="{StaticResource Switch}" Content="Ativar Áudio FX (EQ + ViPER Bass + Surround)" Tag="Aplica o processamento DSP em tempo real em todo o Windows via Equalizer APO" Margin="0,4,0,10"/>
              <CheckBox x:Name="SwAntiClip" Style="{StaticResource Switch}" Content="Auto Anti-Clipping (Limiter inteligente)" Tag="Compensa automaticamente o Preamp para impedir distorção com graves altos" Margin="0,0,0,12"/>

              <TextBlock Text="Presets (Dolby / ViPER)" FontSize="13.5" FontWeight="SemiBold" Margin="2,4,0,8" Foreground="{DynamicResource OnSurface}"/>
              <WrapPanel x:Name="AudioPresetList"/>

              <TextBlock Text="Módulos ViPER / Dolby" FontSize="13.5" FontWeight="SemiBold" Margin="2,12,0,8" Foreground="{DynamicResource OnSurface}"/>
              <Grid Margin="0,0,0,6"><Grid.ColumnDefinitions><ColumnDefinition Width="170"/><ColumnDefinition/><ColumnDefinition Width="64"/></Grid.ColumnDefinitions>
                <TextBlock Text="ViPER Bass Boost (80 Hz)" VerticalAlignment="Center" Foreground="{DynamicResource OnSurface}"/>
                <Slider Grid.Column="1" x:Name="SlFxBass" Minimum="0" Maximum="12" TickFrequency="0.5" IsSnapToTickEnabled="True" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="2" x:Name="TxtFxBass" Text="+0 dB" HorizontalAlignment="Right" VerticalAlignment="Center" Foreground="{DynamicResource Primary}"/>
              </Grid>
              <Grid Margin="0,0,0,6"><Grid.ColumnDefinitions><ColumnDefinition Width="170"/><ColumnDefinition/><ColumnDefinition Width="64"/></Grid.ColumnDefinitions>
                <TextBlock Text="Dolby Clarity / Air (8 kHz)" VerticalAlignment="Center" Foreground="{DynamicResource OnSurface}"/>
                <Slider Grid.Column="1" x:Name="SlFxClarity" Minimum="0" Maximum="10" TickFrequency="0.5" IsSnapToTickEnabled="True" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="2" x:Name="TxtFxClarity" Text="+0 dB" HorizontalAlignment="Right" VerticalAlignment="Center" Foreground="{DynamicResource Primary}"/>
              </Grid>
              <Grid Margin="0,0,0,6"><Grid.ColumnDefinitions><ColumnDefinition Width="170"/><ColumnDefinition/><ColumnDefinition Width="64"/></Grid.ColumnDefinitions>
                <TextBlock Text="Surround / Palco Estéreo" VerticalAlignment="Center" Foreground="{DynamicResource OnSurface}"/>
                <Slider Grid.Column="1" x:Name="SlFxSurround" Minimum="0" Maximum="100" TickFrequency="5" IsSnapToTickEnabled="True" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="2" x:Name="TxtFxSurround" Text="0%" HorizontalAlignment="Right" VerticalAlignment="Center" Foreground="{DynamicResource Primary}"/>
              </Grid>
              <Grid Margin="0,0,0,6"><Grid.ColumnDefinitions><ColumnDefinition Width="170"/><ColumnDefinition/><ColumnDefinition Width="64"/></Grid.ColumnDefinitions>
                <TextBlock Text="Tube Warmth (Valvulado)" VerticalAlignment="Center" Foreground="{DynamicResource OnSurface}"/>
                <Slider Grid.Column="1" x:Name="SlFxTube" Minimum="0" Maximum="100" TickFrequency="5" IsSnapToTickEnabled="True" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="2" x:Name="TxtFxTube" Text="0%" HorizontalAlignment="Right" VerticalAlignment="Center" Foreground="{DynamicResource Primary}"/>
              </Grid>
              <Grid Margin="0,0,0,12"><Grid.ColumnDefinitions><ColumnDefinition Width="170"/><ColumnDefinition/><ColumnDefinition Width="64"/></Grid.ColumnDefinitions>
                <TextBlock Text="Preamp Manual" VerticalAlignment="Center" Foreground="{DynamicResource OnSurface}"/>
                <Slider Grid.Column="1" x:Name="SlFxPreamp" Minimum="-12" Maximum="6" TickFrequency="0.5" IsSnapToTickEnabled="True" VerticalAlignment="Center"/>
                <TextBlock Grid.Column="2" x:Name="TxtFxPreamp" Text="0 dB" HorizontalAlignment="Right" VerticalAlignment="Center" Foreground="{DynamicResource Primary}"/>
              </Grid>

              <TextBlock Text="Equalizador Paramétrico 10 Bandas (-12 dB a +12 dB)" FontSize="13.5" FontWeight="SemiBold" Margin="2,4,0,10" Foreground="{DynamicResource OnSurface}"/>
              <ScrollViewer HorizontalScrollBarVisibility="Auto" VerticalScrollBarVisibility="Disabled" Margin="0,0,0,10">
                <UniformGrid x:Name="EqBandGrid" Columns="10" MinWidth="460"/>
              </ScrollViewer>
              <WrapPanel HorizontalAlignment="Right">
                <Button x:Name="BtnFxTestStereo" Style="{StaticResource PillTonal}" Content="🔊 Testar L/R + Grave" Margin="0,0,8,4" ToolTip="Reproduz um teste estéreo Esquerda → Direita → Sub-Grave 72Hz para validar seu EQ e balanço"/>
                <Button x:Name="BtnFxSavePreset" Style="{StaticResource PillTonal}" Content="★ Salvar Preset" Margin="0,0,8,4"/>
                <Button x:Name="BtnFxReset" Style="{StaticResource PillTonal}" Content="Resetar Flat" Margin="0,0,8,4"/>
                <Button x:Name="BtnFxApply" Style="{StaticResource Pill}" Content="Aplicar Áudio FX agora" Margin="0,0,0,4"/>
              </WrapPanel>
            </StackPanel>
          </Border>

          <!-- Áudio Espacial, Surround 7.1 & Plugins de Qualidade -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,12">
            <StackPanel>
              <TextBlock Text="Áudio Espacial, Surround 7.1 &amp; Plugins de Qualidade" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
              <TextBlock Text="Perfis espaciais 100% balanceados (L+R) em tempo real e plugins dedicados para máxima fidelidade sonora" FontSize="12.5" Margin="0,2,0,10" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
              <TextBlock Text="Modo Espacial / Surround Virtual (Equalizer APO)" FontSize="13.5" FontWeight="SemiBold" Margin="2,2,0,8" Foreground="{DynamicResource OnSurface}"/>
              <WrapPanel x:Name="SpatialModeList" Margin="0,0,0,6"/>
              <TextBlock x:Name="TxtSpatialDesc" Text="Estéreo puro balanceado — escolha um perfil espacial acima para expandir o palco sonoro." FontSize="12" Margin="2,0,0,12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>

              <TextBlock Text="Plugins e Motores de Qualidade de Áudio (1 clique)" FontSize="13.5" FontWeight="SemiBold" Margin="2,2,0,8" Foreground="{DynamicResource OnSurface}"/>
              <WrapPanel Margin="0,0,0,6">
                <Button x:Name="BtnPlgWinSpatial" Style="{StaticResource Pill}" Content="Som Espacial Windows 11" Margin="0,0,8,8"/>
                <Button x:Name="BtnPlgHeSuVi" Style="{StaticResource PillTonal}" Content="HeSuVi 7.1 HRTF (APO)" Margin="0,0,8,8"/>
                <Button x:Name="BtnPlgFxSound" Style="{StaticResource PillTonal}" Content="FxSound Enhancer (winget)" Margin="0,0,8,8"/>
                <Button x:Name="BtnPlgPeace" Style="{StaticResource PillTonal}" Content="Peace EQ (APO)" Margin="0,0,8,8"/>
                <Button x:Name="BtnPlgDolby" Style="{StaticResource PillTonal}" Content="Dolby Access (Store)" Margin="0,0,8,8"/>
                <Button x:Name="BtnPlgDts" Style="{StaticResource PillTonal}" Content="DTS Sound Unbound (Store)" Margin="0,0,8,8"/>
              </WrapPanel>
              <Border CornerRadius="14" Background="{DynamicResource Surface}" Padding="12,8" Margin="0,2,0,0">
                <TextBlock Text="✦ Áudio Espacial 100% balanceado (L+R) + Microfone/Voz FX e Mixer por Aplicativo logo abaixo." FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
              </Border>
            </StackPanel>
          </Border>

          <!-- Microfone & Voz FX (Equalizer APO — Entrada) -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,12">
            <StackPanel>
              <Grid Margin="0,0,0,6">
                <StackPanel>
                  <TextBlock Text="🎙️ Microfone &amp; Voz FX (Tempo Real)" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                  <TextBlock x:Name="TxtMicVoiceDesc" Text="Filtros profissionais de voz para Discord, chamadas e gravações via Equalizer APO (Stage: capture)" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                </StackPanel>
                <Button x:Name="BtnOpenMicProps" Style="{StaticResource PillTonal}" Content="Ouvir / Config. Mic" HorizontalAlignment="Right" VerticalAlignment="Center"/>
              </Grid>
              <WrapPanel x:Name="MicVoicePresetList" Margin="0,4,0,0"/>
            </StackPanel>
          </Border>

          <!-- Mixer de Volume por Aplicativo (CoreAudio) -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,16">
            <StackPanel>
              <Grid Margin="0,0,0,8">
                <StackPanel>
                  <TextBlock Text="🎚️ Mixer de Volume por Aplicativo" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                  <TextBlock Text="Controle o volume individual de YouTube Music, Spotify, Discord, jogos e navegador em tempo real" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                </StackPanel>
                <Button x:Name="BtnMixerRefresh" Style="{StaticResource PillTonal}" Content="Atualizar apps" HorizontalAlignment="Right" VerticalAlignment="Center"/>
              </Grid>
              <StackPanel x:Name="AppMixerList"/>
            </StackPanel>
          </Border>
        </StackPanel>
      </ScrollViewer>

      <!-- Assistência do Dispositivo (TODAS as funções do Microsoft PC Manager + Mi Security / Samsung Device Care) -->
      <ScrollViewer x:Name="PageCare" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel Margin="0,0,6,0">
          <!-- 1) Hero Health Check + Boost (Visual harmônico com anel animado e barra de progresso) -->
          <Border CornerRadius="26" Background="{DynamicResource SurfaceHigh}" Padding="20,16" Margin="0,2,0,12">
            <StackPanel>
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="124"/><ColumnDefinition/></Grid.ColumnDefinitions>
                <Grid Width="110" Height="110" HorizontalAlignment="Center" VerticalAlignment="Center">
                  <!-- Halo externo animado (gira suavemente durante otimização/scan) -->
                  <Ellipse x:Name="CareRingHalo" Width="110" Height="110" Stroke="{DynamicResource Primary}" StrokeThickness="3" StrokeDashArray="18,6" Opacity="0.45" RenderTransformOrigin="0.5,0.5">
                    <Ellipse.RenderTransform><RotateTransform x:Name="CareRingRot" Angle="0"/></Ellipse.RenderTransform>
                  </Ellipse>
                  <Border x:Name="CareScoreCircle" Width="96" Height="96" CornerRadius="48" Background="{DynamicResource SecondaryContainer}" HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5">
                    <Border.RenderTransform><ScaleTransform x:Name="CareScoreScale" ScaleX="1" ScaleY="1"/></Border.RenderTransform>
                    <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                      <TextBlock x:Name="TxtCareScore" Text="--" FontSize="32" FontWeight="Bold" HorizontalAlignment="Center" Foreground="{DynamicResource OnSecondaryContainer}"/>
                      <TextBlock x:Name="TxtCareGrade" Text="Analisando" FontSize="11" HorizontalAlignment="Center" Foreground="{DynamicResource OnSecondaryContainer}"/>
                    </StackPanel>
                  </Border>
                </Grid>
                <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="14,0,0,0">
                  <TextBlock Text="Assistência do Dispositivo · PC Manager" FontSize="17.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" TextWrapping="Wrap"/>
                  <TextBlock x:Name="TxtCareSummary" Text="Carregando métricas…" FontSize="12.5" Margin="0,5,0,0" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                  <TextBlock x:Name="TxtCareIssues" Text="" FontSize="12" Margin="0,5,0,0" Foreground="{DynamicResource Primary}" TextWrapping="Wrap"/>
                  <TextBlock x:Name="TxtPcMgrStatus" Text="" FontSize="11.5" Margin="0,3,0,0" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                  <!-- Pill de feedback visual da otimização -->
                  <Border x:Name="CareFeedbackPill" Visibility="Collapsed" HorizontalAlignment="Left" CornerRadius="12" Padding="10,4" Margin="0,8,0,0" Background="{DynamicResource SecondaryContainer}">
                    <TextBlock x:Name="TxtCareFeedback" Text="" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource OnSecondaryContainer}"/>
                  </Border>
                  <!-- Medidores Visuais em Tempo Real (CPU, RAM e Disco) -->
                  <UniformGrid Columns="3" Margin="0,10,0,0">
                    <StackPanel Margin="0,0,10,0">
                      <Grid Margin="0,0,0,3"><TextBlock Text="CPU" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource OnSurfaceVar}"/><TextBlock x:Name="TxtCareCpuPct" Text="--%" FontSize="11" FontWeight="Bold" HorizontalAlignment="Right" Foreground="{DynamicResource Primary}"/></Grid>
                      <Border Height="6" CornerRadius="3" Background="{DynamicResource Surface}"><Border x:Name="CareCpuBar" Height="6" Width="12" CornerRadius="3" HorizontalAlignment="Left" Background="{DynamicResource Primary}"/></Border>
                    </StackPanel>
                    <StackPanel Margin="0,0,10,0">
                      <Grid Margin="0,0,0,3"><TextBlock Text="RAM" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource OnSurfaceVar}"/><TextBlock x:Name="TxtCareRamPct" Text="--%" FontSize="11" FontWeight="Bold" HorizontalAlignment="Right" Foreground="{DynamicResource Primary}"/></Grid>
                      <Border Height="6" CornerRadius="3" Background="{DynamicResource Surface}"><Border x:Name="CareRamBar" Height="6" Width="12" CornerRadius="3" HorizontalAlignment="Left" Background="{DynamicResource Primary}"/></Border>
                    </StackPanel>
                    <StackPanel>
                      <Grid Margin="0,0,0,3"><TextBlock Text="Disco C:" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource OnSurfaceVar}"/><TextBlock x:Name="TxtCareDiskPct" Text="--%" FontSize="11" FontWeight="Bold" HorizontalAlignment="Right" Foreground="{DynamicResource Primary}"/></Grid>
                      <Border Height="6" CornerRadius="3" Background="{DynamicResource Surface}"><Border x:Name="CareDiskBar" Height="6" Width="12" CornerRadius="3" HorizontalAlignment="Left" Background="{DynamicResource Primary}"/></Border>
                    </StackPanel>
                  </UniformGrid>
                </StackPanel>
              </Grid>
              <ProgressBar x:Name="CareActionBar" Height="4" Margin="4,10,4,0" Visibility="Collapsed" IsIndeterminate="True" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource Primary}"/>
              <WrapPanel Margin="0,12,0,0">
                <Button x:Name="BtnCareOptimize" Style="{StaticResource Pill}" Content="⚡ Boost PC" Margin="0,0,8,6"/>
                <Button x:Name="BtnOpenPcMgr" Style="{StaticResource PillTonal}" Content="Microsoft PC Manager" Margin="0,0,8,6"/>
                <Button x:Name="BtnCareRefresh" Style="{StaticResource PillTonal}" Content="Health Check" Margin="0,0,8,6"/>
              </WrapPanel>
            </StackPanel>
          </Border>

          <!-- 2) Grid adaptável (2 cols -> 1 col em janelas menores) -->
          <UniformGrid x:Name="CareGrid1" Columns="2" Margin="0,0,0,12">
            <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="16,14" Margin="0,0,6,0">
              <StackPanel>
                <TextBlock Text="Limpeza Profunda (Deep Cleanup)" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" Margin="0,0,0,8"/>
                <CheckBox x:Name="ChkCleanTemp" Style="{StaticResource Switch}" Content="Temporários (%TEMP%)" Tag="Arquivos temporários de apps" IsChecked="True" Margin="0,0,0,6"/>
                <CheckBox x:Name="ChkCleanBrowser" Style="{StaticResource Switch}" Content="Cache de Navegadores" Tag="Brave/Edge/Chrome (mantém logins)" Margin="0,0,0,6"/>
                <CheckBox x:Name="ChkCleanLogs" Style="{StaticResource Switch}" Content="Logs e Miniaturas antigas" Tag="Logs do app e thumbs > 30 dias" IsChecked="True" Margin="0,0,0,6"/>
                <CheckBox x:Name="ChkCleanRecycle" Style="{StaticResource Switch}" Content="Esvaziar Lixeira" Tag="Remove arquivos da Lixeira" Margin="0,0,0,10"/>
                <Button x:Name="BtnCareDeepClean" Style="{StaticResource Pill}" Content="Executar Limpeza Profunda"/>
              </StackPanel>
            </Border>

            <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="16,14" Margin="6,0,0,0">
              <StackPanel>
                <TextBlock Text="Proteção, Defender &amp; Sistema" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" Margin="0,0,0,6"/>
                <TextBlock x:Name="TxtDefenderDetail" Text="Verificando Windows Defender…" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,0,0,10"/>
                <WrapPanel>
                  <Button x:Name="BtnCareQuickScan" Style="{StaticResource Pill}" Content="Scan Rápido Defender" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareDefender" Style="{StaticResource PillTonal}" Content="Segurança Windows" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareUpdate" Style="{StaticResource PillTonal}" Content="Windows Update" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareDefaultApps" Style="{StaticResource PillTonal}" Content="Apps Padrão" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareAppsFeatures" Style="{StaticResource PillTonal}" Content="Desinstalar Apps" Margin="0,0,8,8"/>
                </WrapPanel>
              </StackPanel>
            </Border>
          </UniformGrid>

          <!-- 3) Grid adaptável: Armazenamento + Caixa de Ferramentas -->
          <UniformGrid x:Name="CareGrid2" Columns="2" Margin="0,0,0,12">
            <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="16,14" Margin="0,0,6,0">
              <StackPanel>
                <Grid Margin="0,0,0,8">
                  <TextBlock Text="Armazenamento dos Discos" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" VerticalAlignment="Center"/>
                  <Button x:Name="BtnCareStorage" Style="{StaticResource PillTonal}" Content="Sensor" HorizontalAlignment="Right"/>
                </Grid>
                <StackPanel x:Name="CareDiskList"/>
              </StackPanel>
            </Border>

            <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="16,14" Margin="6,0,0,0">
              <StackPanel>
                <TextBlock Text="Caixa de Ferramentas (Toolbox)" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" Margin="0,0,0,10"/>
                <WrapPanel>
                  <Button x:Name="BtnCareSnip" Style="{StaticResource PillTonal}" Content="Captura de Tela" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareGameBar" Style="{StaticResource PillTonal}" Content="Gravador / Game Bar" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareTaskMgr" Style="{StaticResource PillTonal}" Content="Gerenciador de Tarefas" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareResMon" Style="{StaticResource PillTonal}" Content="Monitor de Recursos" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareCleanMgr" Style="{StaticResource PillTonal}" Content="Limpeza de Disco" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareNotepad" Style="{StaticResource PillTonal}" Content="Bloco de Notas" Margin="0,0,8,8"/>
                  <Button x:Name="BtnCareCalc" Style="{StaticResource PillTonal}" Content="Calculadora" Margin="0,0,8,8"/>
                </WrapPanel>
              </StackPanel>
            </Border>
          </UniformGrid>

          <!-- 3.5) Otimizações Avançadas de Performance Real -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,12">
            <StackPanel>
              <TextBlock Text="Otimizações Avançadas de Performance Real" FontSize="15.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
              <TextBlock Text="Ajustes reais de energia, jogos, cache de shaders da GPU, rede/ping e integridade do sistema" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,2,0,10" TextWrapping="Wrap"/>
              <WrapPanel>
                <Button x:Name="BtnCareUltimatePower" Style="{StaticResource Pill}"      Content="⚡ Desempenho Máximo" Margin="0,0,8,8"/>
                <Button x:Name="BtnCareGameBoost"     Style="{StaticResource Pill}"      Content="🎮 Modo Jogo (RAM + Sem DVR)" Margin="0,0,8,8"/>
                <Button x:Name="BtnCareShaders"       Style="{StaticResource PillTonal}" Content="Limpar Shaders GPU" Margin="0,0,8,8"/>
                <Button x:Name="BtnCareNetTurbo"      Style="{StaticResource PillTonal}" Content="Turbo Rede / Ping" Margin="0,0,8,8"/>
                <Button x:Name="BtnCareIntegrity"     Style="{StaticResource PillTonal}" Content="Reparar Windows (SFC/DISM)" Margin="0,0,8,8"/>
                <Button x:Name="BtnCareRestartAudio"  Style="{StaticResource PillTonal}" Content="Reiniciar Áudio (APO)" Margin="0,0,0,8"/>
              </WrapPanel>
            </StackPanel>
          </Border>

          <!-- 4) Gerenciamento de Processos (Top RAM) -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="16,14" Margin="0,0,0,12">
            <StackPanel>
              <TextBlock Text="Gerenciamento de Processos (Top consumo de RAM)" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" TextWrapping="Wrap"/>
              <TextBlock Text="Selecione um processo não-crítico e clique em Finalizar para liberar memória" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,2,0,8"/>
              <WrapPanel Margin="0,0,0,8">
                <Button x:Name="BtnCareKillProc" Style="{StaticResource PillTonal}" Content="Finalizar selecionado"/>
              </WrapPanel>
              <ListBox x:Name="CareProcList" Height="150" Background="Transparent" BorderThickness="0"
                       ItemContainerStyle="{StaticResource FontItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
            </StackPanel>
          </Border>

          <!-- 5) Localizador de Arquivos Grandes (> 150 MB) -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="16,14" Margin="0,0,0,12">
            <StackPanel>
              <TextBlock Text="Localizador de Arquivos Grandes (&gt; 150 MB)" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" TextWrapping="Wrap"/>
              <TextBlock Text="Busca em Downloads, Vídeos, Documentos e Área de Trabalho" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,2,0,8"/>
              <WrapPanel Margin="0,0,0,8">
                <Button x:Name="BtnCareScanLarge" Style="{StaticResource Pill}" Content="Procurar arquivos" Margin="0,0,8,6"/>
                <Button x:Name="BtnCareOpenLarge" Style="{StaticResource PillTonal}" Content="Abrir pasta" Margin="0,0,8,6"/>
                <Button x:Name="BtnCareDelLarge" Style="{StaticResource PillTonal}" Content="Lixeira" Margin="0,0,8,6"/>
              </WrapPanel>
              <ListBox x:Name="CareLargeList" Height="130" Background="Transparent" BorderThickness="0"
                       ItemContainerStyle="{StaticResource FontItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
            </StackPanel>
          </Border>

          <!-- 6) Apps na Inicialização -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="16,14" Margin="0,0,0,16">
            <StackPanel>
              <TextBlock Text="Apps na Inicialização (clique para pausar ou reativar)" FontSize="15" FontWeight="SemiBold" Margin="2,0,0,4" Foreground="{DynamicResource Primary}"/>
              <TextBlock Text="Controla apps de usuário (HKCU\Run) de forma 100% reversível" FontSize="12" Margin="2,0,0,10" Foreground="{DynamicResource OnSurfaceVar}"/>
              <WrapPanel x:Name="CareStartupList"/>
            </StackPanel>
          </Border>
        </StackPanel>
      </ScrollViewer>

      <!-- Windhawk Hub (Layout limpo estilo Windhawk Oficial com Preview de Temas, Mods e Exclusões) -->
      <ScrollViewer x:Name="PageWindhawk" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel Margin="0,0,6,0">
          <!-- Cabeçalho + Sub-abas -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,2,0,12">
            <StackPanel>
              <Grid>
                <StackPanel>
                  <TextBlock Text="Windhawk Hub" FontSize="17" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                  <TextBlock x:Name="TxtWhSummary" Text="Carregando mods do Windhawk…" FontSize="12.5" Margin="0,2,0,0" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                </StackPanel>
                <WrapPanel HorizontalAlignment="Right" VerticalAlignment="Center">
                  <Button x:Name="BtnWhSyncPreset" Style="{StaticResource Pill}" Content="⬇ Sincronizar 62 Mods Padrão" Margin="0,0,6,0" ToolTip="Baixa, compila e ativa automaticamente todos os 62 mods e configurações padrão do Lumina Studio"/>
                  <Button x:Name="BtnWhOpenApp" Style="{StaticResource PillTonal}" Content="Abrir Windhawk" Margin="0,0,6,0"/>
                  <Button x:Name="BtnWhCatalog" Style="{StaticResource PillTonal}" Content="Catálogo" Margin="0,0,6,0"/>
                  <Button x:Name="BtnWhRefresh" Style="{StaticResource PillTonal}" Content="Atualizar"/>
                </WrapPanel>
              </Grid>
              <Border CornerRadius="16" Background="{DynamicResource Surface}" Padding="5" Margin="0,12,0,0" HorizontalAlignment="Left">
                <StackPanel Orientation="Horizontal">
                  <Button x:Name="BtnWhSubThemes"   Style="{StaticResource Pill}"      Content="Temas &amp; Preview" Margin="0,0,4,0"/>
                  <Button x:Name="BtnWhSubMods"     Style="{StaticResource PillTonal}" Content="Meus Mods" Margin="0,0,4,0"/>
                  <Button x:Name="BtnWhSubCatalog"  Style="{StaticResource PillTonal}" Content="Catálogo (Instalar)" Margin="0,0,4,0"/>
                  <Button x:Name="BtnWhSubExcludes" Style="{StaticResource PillTonal}" Content="Exclusões"/>
                </StackPanel>
              </Border>
              <CheckBox x:Name="SwWhAlert" Style="{StaticResource Switch}" Margin="2,10,0,0"
                        Content="Avisar ao abrir o app se o Windhawk estiver fechado"
                        Tag="Recomenda iniciar o Windhawk automaticamente caso os mods estejam parados"/>
            </StackPanel>
          </Border>

          <!-- Sub-aba 1: Temas & Preview -->
          <StackPanel x:Name="WhSubPanelThemes">
            <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,12">
              <StackPanel>
                <Grid Margin="0,0,0,10">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="220"/>
                  </Grid.ColumnDefinitions>
                  <WrapPanel x:Name="WhStylerTargetList" VerticalAlignment="Center"/>
                  <Border Grid.Column="1" CornerRadius="14" Background="{DynamicResource Surface}" Padding="10,6" VerticalAlignment="Center">
                    <Grid>
                      <TextBlock x:Name="TxtWhThemeSearchHint" Text="Filtrar tema…" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" IsHitTestVisible="False" VerticalAlignment="Center"/>
                      <TextBox x:Name="TxtWhThemeSearch" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource OnSurface}" CaretBrush="{DynamicResource Primary}" FontSize="12.5"/>
                    </Grid>
                  </Border>
                </Grid>

                <!-- Cartão de Preview em Destaque do Tema Selecionado -->
                <Border x:Name="WhThemeHeroCard" CornerRadius="18" Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Outline}" BorderThickness="1" Padding="14" Margin="0,0,0,12">
                  <Grid>
                    <Grid.ColumnDefinitions>
                      <ColumnDefinition Width="280"/>
                      <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>
                    <Border CornerRadius="12" Background="#111218" Height="132" ClipToBounds="True" Margin="0,0,16,0" Padding="4">
                      <Grid>
                        <TextBlock x:Name="TxtWhHeroFallback" Text="Pré-visualização do tema" HorizontalAlignment="Center" VerticalAlignment="Center" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}"/>
                        <Image x:Name="ImgWhHeroPreview" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality"/>
                      </Grid>
                    </Border>
                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                      <Border x:Name="BadgeWhHeroStatus" CornerRadius="10" Background="{DynamicResource SecondaryContainer}" Padding="9,3" HorizontalAlignment="Left" Margin="0,0,0,6">
                        <TextBlock x:Name="TxtWhHeroBadge" Text="Tema em uso" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource OnSecondaryContainer}"/>
                      </Border>
                      <TextBlock x:Name="TxtWhHeroTitle" Text="DockLike" FontSize="18" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}"/>
                      <TextBlock x:Name="TxtWhHeroSub" Text="Barra de Tarefas · Clique em qualquer card abaixo para visualizar" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,2,0,10" TextWrapping="Wrap"/>
                      <WrapPanel>
                        <Button x:Name="BtnWhApplySelectedTheme" Style="{StaticResource Pill}" Content="Aplicar este tema" Margin="0,0,8,0"/>
                        <Button x:Name="BtnWhResetTheme" Style="{StaticResource PillTonal}" Content="Restaurar padrão (None)"/>
                      </WrapPanel>
                    </StackPanel>
                  </Grid>
                </Border>

                <!-- Galeria Visual de Cards de Temas -->
                <ScrollViewer x:Name="WhThemeScroll" MaxHeight="420" VerticalScrollBarVisibility="Auto">
                  <WrapPanel x:Name="WhThemeChipList" Margin="0,2,0,4"/>
                </ScrollViewer>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- Sub-aba 2: Meus Mods (Master-Detail limpo estilo Windhawk) -->
          <StackPanel x:Name="WhSubPanelMods" Visibility="Collapsed">
            <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,14">
              <StackPanel>
                <Grid Margin="0,0,0,10">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                  </Grid.ColumnDefinitions>
                  <Border CornerRadius="14" Background="{DynamicResource Surface}" Padding="12,7" Margin="0,0,10,0">
                    <Grid>
                      <TextBlock x:Name="TxtWhSearchHint" Text="Pesquisar mod por nome ou ID…" FontSize="13" Foreground="{DynamicResource OnSurfaceVar}" IsHitTestVisible="False" VerticalAlignment="Center"/>
                      <TextBox x:Name="TxtWhSearch" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource OnSurface}" CaretBrush="{DynamicResource Primary}" FontSize="13"/>
                    </Grid>
                  </Border>
                  <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnWhFilterAll" Style="{StaticResource Pill}"      Content="Todos" Margin="0,0,4,0"/>
                    <Button x:Name="BtnWhFilter62"  Style="{StaticResource PillTonal}" Content="★ Padrão (62)" Margin="0,0,4,0"/>
                    <Button x:Name="BtnWhFilterOn"  Style="{StaticResource PillTonal}" Content="Ativos" Margin="0,0,4,0"/>
                    <Button x:Name="BtnWhFilterOff" Style="{StaticResource PillTonal}" Content="Inativos"/>
                  </StackPanel>
                </Grid>

                <Grid>
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="1.15*"/>
                    <ColumnDefinition Width="12"/>
                    <ColumnDefinition Width="1*"/>
                  </Grid.ColumnDefinitions>

                  <!-- Lista limpa de TODOS os Mods instalados -->
                  <Border CornerRadius="16" Background="{DynamicResource Surface}" Padding="6">
                    <ListBox x:Name="WhModList" Height="470" Background="Transparent" BorderThickness="0"
                             ItemContainerStyle="{StaticResource FontItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
                  </Border>

                  <!-- Painel de Preview + Detalhes + Modo Simples/Avançado do Mod Selecionado -->
                  <Border Grid.Column="2" CornerRadius="16" Background="{DynamicResource Surface}" Padding="14">
                    <StackPanel>
                      <!-- Preview Visual Oficial do Mod (imagem inteira sem cortes) -->
                      <Border CornerRadius="12" Background="#111218" Height="185" ClipToBounds="True" Margin="0,0,0,10" Padding="4">
                        <Grid>
                          <TextBlock x:Name="TxtWhModPreviewFallback" Text="Preview do mod selecionado" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                          <Image x:Name="ImgWhModPreview" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality"/>
                        </Grid>
                      </Border>

                      <TextBlock x:Name="TxtWhModTitle" Text="Selecione um mod na lista" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" TextWrapping="Wrap"/>
                      <TextBlock x:Name="TxtWhModMeta" Text="Todos os mods instalados aparecem à esquerda. Clique em qualquer mod para ver o preview, ativar/desativar ou configurar no Modo Simples." FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,3,0,10" TextWrapping="Wrap"/>

                      <WrapPanel Margin="0,0,0,10">
                        <Button x:Name="BtnWhToggleMod" Style="{StaticResource Pill}" Content="Ativar / Desativar" Margin="0,0,6,4"/>
                        <Button x:Name="BtnWhModeSimple" Style="{StaticResource Pill}" Content="Modo Simples" Margin="0,0,4,4"/>
                        <Button x:Name="BtnWhModeAdv" Style="{StaticResource PillTonal}" Content="Avançado" Margin="0,0,0,4"/>
                      </WrapPanel>

                      <!-- Modo Simples (Visual para leigos) -->
                      <ScrollViewer x:Name="WhSimpleScroll" Height="225" VerticalScrollBarVisibility="Auto">
                        <StackPanel x:Name="WhSimpleSettingsPanel"/>
                      </ScrollViewer>

                      <!-- Modo Avançado (Chaves do Registro) -->
                      <StackPanel x:Name="WhAdvPanel" Visibility="Collapsed">
                        <WrapPanel Margin="0,0,0,6">
                          <Button x:Name="BtnWhEditSetting" Style="{StaticResource PillTonal}" Content="Editar valor selecionado"/>
                        </WrapPanel>
                        <ListBox x:Name="WhSettingList" Height="190" Background="Transparent" BorderThickness="0"
                                 ItemContainerStyle="{StaticResource FontItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
                      </StackPanel>
                    </StackPanel>
                  </Border>
                </Grid>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- Sub-aba 3: Catálogo Oficial Integrado + Painel Lateral de Detalhes (estilo Windows 11) -->
          <StackPanel x:Name="WhSubPanelCatalog" Visibility="Collapsed">
            <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,16">
              <StackPanel>
                <Grid Margin="0,0,0,10">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                  </Grid.ColumnDefinitions>
                  <Border CornerRadius="14" Background="{DynamicResource Surface}" Padding="12,7" Margin="0,0,10,0">
                    <Grid>
                      <TextBlock x:Name="TxtWhCatSearchHint" Text="Buscar entre 1.000+ mods oficiais do Windhawk (ex: taskbar, clock, explorer, dark)…" FontSize="13" Foreground="{DynamicResource OnSurfaceVar}" IsHitTestVisible="False" VerticalAlignment="Center"/>
                      <TextBox x:Name="TxtWhCatSearch" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource OnSurface}" CaretBrush="{DynamicResource Primary}" FontSize="13"/>
                    </Grid>
                  </Border>
                  <StackPanel Grid.Column="1" Orientation="Horizontal">
                    <Button x:Name="BtnWhCatOnly62"     Style="{StaticResource PillTonal}" Content="★ Padrão (62)" Margin="0,0,6,0"/>
                    <Button x:Name="BtnWhCatRefresh"    Style="{StaticResource PillTonal}" Content="Atualizar catálogo" Margin="0,0,6,0"/>
                    <Button x:Name="BtnWhCatTogglePane" Style="{StaticResource Pill}" Content="Detalhes"/>
                  </StackPanel>
                </Grid>
                <TextBlock x:Name="TxtWhCatInfo" Text="Carregando catálogo oficial do Windhawk…" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" Margin="2,0,0,8"/>

                <Grid>
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition x:Name="WhCatGapCol" Width="12"/>
                    <ColumnDefinition x:Name="WhCatPaneCol" Width="352"/>
                  </Grid.ColumnDefinitions>

                  <!-- Lista de Mods do Catálogo -->
                  <ScrollViewer x:Name="WhCatalogScroll" Grid.Column="0" MaxHeight="460" VerticalScrollBarVisibility="Auto">
                    <StackPanel x:Name="WhCatalogList"/>
                  </ScrollViewer>

                  <!-- Painel Lateral de Detalhes (estilo Windows 11 Explorer Details Pane) -->
                  <Border x:Name="WhCatalogDetailsPane" Grid.Column="2" CornerRadius="18" Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Outline}" BorderThickness="1" Padding="14">
                    <ScrollViewer x:Name="WhCatDetailsScroll" MaxHeight="440" VerticalScrollBarVisibility="Auto">
                      <StackPanel>
                        <!-- Foto / Preview do Mod -->
                        <Border CornerRadius="14" Background="#111218" Height="174" ClipToBounds="True" Margin="0,0,0,12" Padding="4">
                          <Grid>
                            <TextBlock x:Name="TxtWhCatPreviewFallback" Text="Clique em um mod à esquerda&#x0a;para ver foto e como funciona" TextAlignment="Center" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            <Image x:Name="ImgWhCatPreview" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality"/>
                          </Grid>
                        </Border>

                        <!-- Título + Autor -->
                        <TextBlock x:Name="TxtWhCatDetTitle" Text="Detalhes do Mod" FontSize="16" FontWeight="Bold" Foreground="{DynamicResource OnSurface}" TextWrapping="Wrap"/>
                        <TextBlock x:Name="TxtWhCatDetSub" Text="Selecione qualquer mod na lista" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,2,0,10" TextWrapping="Wrap"/>

                        <!-- Botão Principal de Ação -->
                        <Button x:Name="BtnWhCatDetInstall" Style="{StaticResource Pill}" Content="Baixar e Instalar" HorizontalAlignment="Stretch" Margin="0,0,0,12" Visibility="Collapsed"/>

                        <!-- Tabela de Propriedades (estilo Windows 11 Details Pane) -->
                        <Border CornerRadius="12" Background="{DynamicResource SurfaceHigh}" Padding="10,8" Margin="0,0,0,12">
                          <Grid>
                            <Grid.ColumnDefinitions>
                              <ColumnDefinition Width="92"/>
                              <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Grid.RowDefinitions>
                              <RowDefinition Height="Auto"/>
                              <RowDefinition Height="Auto"/>
                              <RowDefinition Height="Auto"/>
                              <RowDefinition Height="Auto"/>
                            </Grid.RowDefinitions>
                            <TextBlock Grid.Row="0" Grid.Column="0" Text="Status"     FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,2"/>
                            <TextBlock Grid.Row="0" Grid.Column="1" x:Name="TxtWhCatPropStatus" Text="—" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" Margin="0,2" HorizontalAlignment="Right"/>
                            <TextBlock Grid.Row="1" Grid.Column="0" Text="Avaliação"  FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,2"/>
                            <TextBlock Grid.Row="1" Grid.Column="1" x:Name="TxtWhCatPropRating" Text="—" FontSize="11.5" Foreground="{DynamicResource OnSurface}" Margin="0,2" HorizontalAlignment="Right"/>
                            <TextBlock Grid.Row="2" Grid.Column="0" Text="Usuários"   FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,2"/>
                            <TextBlock Grid.Row="2" Grid.Column="1" x:Name="TxtWhCatPropUsers"  Text="—" FontSize="11.5" Foreground="{DynamicResource OnSurface}" Margin="0,2" HorizontalAlignment="Right"/>
                            <TextBlock Grid.Row="3" Grid.Column="0" Text="Processos"  FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,2"/>
                            <TextBlock Grid.Row="3" Grid.Column="1" x:Name="TxtWhCatPropProc"   Text="—" FontSize="11.5" Foreground="{DynamicResource OnSurface}" Margin="0,2" HorizontalAlignment="Right" TextTrimming="CharacterEllipsis"/>
                          </Grid>
                        </Border>

                        <!-- Como funciona -->
                        <TextBlock Text="Como funciona" FontSize="12.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" Margin="0,0,0,6"/>
                        <TextBlock x:Name="TxtWhCatDetHow" Text="Ao clicar em um mod do catálogo, exibimos aqui a foto oficial, os processos afetados e a explicação completa de como ele funciona antes de você instalar." FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" LineHeight="18"/>
                      </StackPanel>
                    </ScrollViewer>
                  </Border>
                </Grid>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- Sub-aba 4: Exclusões Globais -->
          <StackPanel x:Name="WhSubPanelExcludes" Visibility="Collapsed">
            <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,16">
              <StackPanel>
                <Grid Margin="0,0,0,10">
                  <StackPanel>
                    <TextBlock Text="Exclusões Globais de Processos (Jogos / Apps)" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                    <TextBlock Text="Processos nesta lista não recebem injeção global [*] do Windhawk · Clique direito em um chip para remover" FontSize="12" Margin="0,2,0,0" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                  </StackPanel>
                  <Button x:Name="BtnWhAddExclude" Style="{StaticResource Pill}" Content="+ Adicionar .exe" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                </Grid>
                <WrapPanel x:Name="WhExcludeList" Margin="0,4,0,0"/>
              </StackPanel>
            </Border>
          </StackPanel>
        </StackPanel>
      </ScrollViewer>

      <!-- Fonte e cursor -->
      <ScrollViewer x:Name="PageFont" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel Margin="0,0,6,0">
          <StackPanel Margin="4,6,0,8">
            <TextBlock Text="Fonte da interface" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
            <TextBlock Text="Troca a Segoe UI em todo o Windows. Vale por completo depois de sair e entrar na conta." FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
            <WrapPanel Margin="0,8,0,0">
              <Button x:Name="BtnInstallFont" Style="{StaticResource PillTonal}" Content="+ Instalar fonte" Margin="0,0,8,4"/>
              <Button x:Name="BtnApplyFont" Style="{StaticResource Pill}" Content="Usar esta fonte" Margin="0,0,0,4"/>
            </WrapPanel>
          </StackPanel>
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="20,16" Margin="0,8,0,0">
            <StackPanel>
              <TextBlock x:Name="FontPreview" Text="Lumina Studio · Aa Bb Cc 123" FontSize="24" Foreground="{DynamicResource OnSurface}" TextTrimming="CharacterEllipsis"/>
              <TextBlock x:Name="FontCurrent" FontSize="12.5" Margin="0,4,0,0" Foreground="{DynamicResource OnSurfaceVar}"/>
            </StackPanel>
          </Border>
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="16,12" Margin="0,10,0,0">
            <Grid>
              <TextBox x:Name="FontSearch" Background="Transparent" BorderThickness="0" FontSize="14" Foreground="{DynamicResource OnSurface}" CaretBrush="{DynamicResource Primary}" Padding="4,2"/>
              <TextBlock x:Name="FontSearchHint" Text="Pesquisar fontes…" IsHitTestVisible="False" Margin="8,2,0,0" Foreground="{DynamicResource OnSurfaceVar}"/>
            </Grid>
          </Border>
          <ListBox x:Name="FontList" Height="260" Margin="0,8,0,0" Background="Transparent" BorderThickness="0"
                   ItemContainerStyle="{StaticResource FontItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled"
                   VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.VirtualizationMode="Recycling"/>

          <StackPanel Margin="4,22,0,10">
            <TextBlock Text="Cursor" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
            <TextBlock Text="Instale pacotes do VSThemes (.zip/.rar/.7z com install.inf) ou qualquer pasta com .cur/.ani. Botão direito apaga." FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
            <WrapPanel Margin="0,8,0,0">
              <Button x:Name="BtnCursorFolder" Style="{StaticResource PillTonal}" Content="Pasta…" Margin="0,0,8,4"/>
              <Button x:Name="BtnInstallCursor" Style="{StaticResource Pill}" Content="+ Instalar cursor" Margin="0,0,0,4"/>
            </WrapPanel>
          </StackPanel>
          <WrapPanel x:Name="CursorList" Margin="0,0,0,16"/>
        </StackPanel>
      </ScrollViewer>

      <!-- Temas -->
      <ScrollViewer x:Name="PageThemes" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel>
          <!-- Card de Perfil Padrão Oficial & Criador de Novos Temas -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" BorderBrush="{DynamicResource Primary}" BorderThickness="1" Padding="18,14" Margin="0,2,0,14">
            <StackPanel>
              <TextBlock Text="★ Perfil Padrão Oficial &amp; Criador de Temas" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
              <TextBlock Text="O setup completo do Lumina Studio já vem pré-definido como Padrão Oficial. Crie um novo tema do zero quando quiser personalizar do seu jeito — e volte ao Padrão Oficial em 1 clique!" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,3,0,10" TextWrapping="Wrap"/>
              <WrapPanel>
                <Button x:Name="BtnApplyOfficialPreset" Style="{StaticResource Pill}" Content="★ Aplicar Padrão Oficial (Lumina)" Margin="0,0,8,6"/>
                <Button x:Name="BtnCreateNewTheme" Style="{StaticResource PillTonal}" Content="+ Criar Novo Tema (Começar do Zero)" Margin="0,0,8,6"/>
                <Button x:Name="BtnUpdateOfficialPreset" Style="{StaticResource PillTonal}" Content="Atualizar Padrão com Estado Atual" Margin="0,0,0,6"/>
              </WrapPanel>
            </StackPanel>
          </Border>

          <!-- Galeria de Perfis .lumina Curados (1 Clique) -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,14">
            <StackPanel>
              <TextBlock Text="✨ Perfis .lumina Curados Prontos (1 Clique)" FontSize="15.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
              <TextBlock Text="Combos prontos de paleta, cantos, vidro, dock e Áudio FX para transformar todo o visual instantaneamente" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,2,0,10" TextWrapping="Wrap"/>
              <WrapPanel>
                <Button x:Name="BtnProfOled"  Style="{StaticResource PillTonal}" Content="🌌 OLED Minimal" Margin="0,0,8,6"/>
                <Button x:Name="BtnProfAnime" Style="{StaticResource PillTonal}" Content="🌸 Anime Pastel" Margin="0,0,8,6"/>
                <Button x:Name="BtnProfCyber" Style="{StaticResource PillTonal}" Content="🧊 Cyber Glass"  Margin="0,0,8,6"/>
                <Button x:Name="BtnProfMac"   Style="{StaticResource PillTonal}" Content="🍎 macOS Clean"  Margin="0,0,0,6"/>
              </WrapPanel>
            </StackPanel>
          </Border>

          <TextBlock Text="Predefinidos" FontSize="16" FontWeight="SemiBold" Margin="4,6,0,10" Foreground="{DynamicResource Primary}"/>
          <WrapPanel x:Name="PresetList"/>
          <StackPanel Margin="4,16,0,10">
            <TextBlock Text="Meus temas" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
            <TextBlock Text="Salva cor, estilo, contraste, modo, formato, cantos e o que está ligado. Botão direito apaga." FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
            <WrapPanel Margin="0,8,0,0">
              <Button x:Name="BtnSaveTheme" Style="{StaticResource Pill}" Content="+ Salvar tema atual" Margin="0,0,8,6"/>
              <Button x:Name="BtnImport" Style="{StaticResource PillTonal}" Content="Importar" Margin="0,0,8,6"/>
              <Button x:Name="BtnExport" Style="{StaticResource PillTonal}" Content="Exportar" Margin="0,0,8,6"/>
              <Button x:Name="BtnExportPkg" Style="{StaticResource PillTonal}" Content="Perfil .lumina" Margin="0,0,8,6" ToolTip="Exporta um perfil completo (.lumina) com Temas, Áudio FX, PulseLyrics e Windhawk"/>
            </WrapPanel>
          </StackPanel>
          <WrapPanel x:Name="SavedList" Margin="0,0,0,16"/>
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,16" Margin="0,8,0,14">
            <StackPanel>
              <TextBlock Text="Backups Separados" FontSize="16" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
              <TextBlock Text="Cada backup é salvo em um contêiner separado sem sobrescrever os anteriores" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
              <WrapPanel Margin="0,8,0,10">
                <Button x:Name="BtnNewBackup" Style="{StaticResource Pill}" Content="+ Novo backup" Margin="0,0,8,6"/>
                <Button x:Name="BtnRestoreBackup" Style="{StaticResource PillTonal}" Content="Restaurar" Margin="0,0,8,6"/>
                <Button x:Name="BtnOpenBackups" Style="{StaticResource PillTonal}" Content="Abrir pasta" Margin="0,0,8,6"/>
              </WrapPanel>
              <ListBox x:Name="BackupList" Height="150" Background="Transparent" BorderThickness="0"
                       ItemContainerStyle="{StaticResource FontItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
            </StackPanel>
          </Border>
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,16">
            <StackPanel>
              <TextBlock Text="Modo Padrão do Windows (Reset seguro)" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" TextWrapping="Wrap"/>
              <TextBlock Text="Desliga todos os ajustes visuais e restaura os originais salvos sem apagar seus temas ou backups" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,2,0,10"/>
              <WrapPanel>
                <Button x:Name="BtnResetDefault" Style="{StaticResource PillTonal}" Content="Restaurar padrão"/>
              </WrapPanel>
            </StackPanel>
          </Border>
        </StackPanel>
      </ScrollViewer>

      <!-- Sobre o Lumina Studio (Estilo HyperOS 4: Hero animado + Hardware Bento + Atualizações & Dependências) -->
      <ScrollViewer x:Name="PageDeps" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel Margin="0,0,6,0">
          <!-- HyperOS 4 Hero Banner Integrado ao Fundo (Fade suave nas bordas + bolinhas degradê respirando) -->
          <Border x:Name="HyperHeroCard" CornerRadius="28" Background="Transparent" BorderThickness="0" Height="232" Margin="0,0,0,10" ClipToBounds="True" Cursor="Hand">
            <Grid>
              <!-- Camada de Aurora Animada com OpacityMask em fade radial suave (dissolve perfeitamente no fundo) -->
              <Canvas IsHitTestVisible="False">
                <Canvas.OpacityMask>
                  <RadialGradientBrush Center="0.5,0.5" GradientOrigin="0.5,0.5" RadiusX="0.54" RadiusY="0.58">
                    <GradientStop Color="#FFFFFFFF" Offset="0.0"/>
                    <GradientStop Color="#E8FFFFFF" Offset="0.52"/>
                    <GradientStop Color="#66FFFFFF" Offset="0.78"/>
                    <GradientStop Color="#00FFFFFF" Offset="1.0"/>
                  </RadialGradientBrush>
                </Canvas.OpacityMask>
                <Ellipse x:Name="HyperOrb1" Width="380" Height="380" Canvas.Left="-40" Canvas.Top="-110" Opacity="0.34">
                  <Ellipse.Fill>
                    <RadialGradientBrush>
                      <GradientStop Color="#DD7CE8FF" Offset="0.0"/>
                      <GradientStop Color="#887C6BFF" Offset="0.38"/>
                      <GradientStop Color="#285842CC" Offset="0.72"/>
                      <GradientStop Color="#00000000" Offset="1.0"/>
                    </RadialGradientBrush>
                  </Ellipse.Fill>
                </Ellipse>
                <Ellipse x:Name="HyperOrb2" Width="350" Height="350" Canvas.Left="420" Canvas.Top="10" Opacity="0.30">
                  <Ellipse.Fill>
                    <RadialGradientBrush>
                      <GradientStop Color="#DDE08CFF" Offset="0.0"/>
                      <GradientStop Color="#88985CFF" Offset="0.40"/>
                      <GradientStop Color="#284A78FF" Offset="0.74"/>
                      <GradientStop Color="#00000000" Offset="1.0"/>
                    </RadialGradientBrush>
                  </Ellipse.Fill>
                </Ellipse>
                <Ellipse x:Name="HyperOrb3" Width="290" Height="290" Canvas.Left="200" Canvas.Top="-75" Opacity="0.26">
                  <Ellipse.Fill>
                    <RadialGradientBrush>
                      <GradientStop Color="#DD68F0D8" Offset="0.0"/>
                      <GradientStop Color="#776EB8FF" Offset="0.42"/>
                      <GradientStop Color="#228C6BFF" Offset="0.75"/>
                      <GradientStop Color="#00000000" Offset="1.0"/>
                    </RadialGradientBrush>
                  </Ellipse.Fill>
                </Ellipse>
                <Ellipse x:Name="HyperOrb4" Width="260" Height="260" Canvas.Left="280" Canvas.Top="40" Opacity="0.22">
                  <Ellipse.Fill>
                    <RadialGradientBrush>
                      <GradientStop Color="#DDFF8ED4" Offset="0.0"/>
                      <GradientStop Color="#77A67CFF" Offset="0.44"/>
                      <GradientStop Color="#205C92FF" Offset="0.76"/>
                      <GradientStop Color="#00000000" Offset="1.0"/>
                    </RadialGradientBrush>
                  </Ellipse.Fill>
                </Ellipse>
              </Canvas>

              <!-- Conteúdo Central: Logo + Nome Gigante + Botão Interativo Atualizações -->
              <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center" Margin="20,0">
                <!-- Logo Vetorial Lumina Studio -->
                <Border x:Name="HyperLogoWrap" Width="54" Height="54" CornerRadius="18" HorizontalAlignment="Center" Margin="0,0,0,8"
                        Background="#28FFFFFF" BorderBrush="{DynamicResource Primary}" BorderThickness="1.5" RenderTransformOrigin="0.5,0.5">
                  <Border.RenderTransform><ScaleTransform x:Name="HyperLogoScale" ScaleX="1" ScaleY="1"/></Border.RenderTransform>
                  <Path Data="M 16,2 L 19.5,12.5 L 30,16 L 19.5,19.5 L 16,30 L 12.5,19.5 L 2,16 L 12.5,12.5 Z"
                        Fill="{DynamicResource Primary}" Width="32" Height="32" Stretch="Uniform" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>

                <TextBlock Text="Lumina Studio" FontSize="34" FontWeight="Bold" Foreground="#FFFFFF" HorizontalAlignment="Center"/>
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,2,0,12">
                  <TextBlock x:Name="TxtUpdBadge" Text="v1.1.0" FontSize="12.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}" Margin="0,0,8,0"/>
                  <TextBlock x:Name="TxtUpdCurrent" Text="· created by lzteamproject · Windows 11" FontSize="12.5" Foreground="#C8CAD8"/>
                </StackPanel>

                <!-- Pill Interativo de Atualizações -->
                <Border x:Name="HyperUpdatePill" CornerRadius="18" Background="#2AFFFFFF" BorderBrush="#44FFFFFF" BorderThickness="1" Padding="18,7" HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                    <TextBlock Text="&#xE895;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource Primary}" VerticalAlignment="Center" Margin="0,0,8,0"/>
                    <TextBlock x:Name="TxtHyperUpdateCue" Text="Atualizações · Clique para verificar sistema e dependências" FontSize="12.5" FontWeight="SemiBold" Foreground="#FFFFFF" VerticalAlignment="Center"/>
                  </StackPanel>
                </Border>
              </StackPanel>
            </Grid>
          </Border>

          <!-- Resultado Interativo da Verificação (aparece suavemente ao clicar no Hero ou Verificar) -->
          <Border x:Name="UpdResultBox" CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="16,14" Margin="0,0,0,12" Visibility="Collapsed">
            <StackPanel>
              <Grid>
                <StackPanel Margin="0,0,12,0">
                  <TextBlock x:Name="TxtUpdStatus" FontSize="14" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" TextWrapping="Wrap"/>
                  <TextBlock x:Name="TxtUpdNotes" FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" Margin="0,3,0,0" TextWrapping="Wrap"/>
                </StackPanel>
                <WrapPanel HorizontalAlignment="Right" VerticalAlignment="Center">
                  <Button x:Name="BtnInstallUpdate" Style="{StaticResource Pill}" Content="Baixar e Atualizar agora" Margin="0,0,6,0" Visibility="Collapsed"/>
                  <Button x:Name="BtnOpenReleases" Style="{StaticResource PillTonal}" Content="Releases"/>
                </WrapPanel>
              </Grid>
            </StackPanel>
          </Border>

          <!-- Grade Bento de Especificações do Dispositivo (Estilo HyperOS 4) -->
          <TextBlock Text="Sobre o Dispositivo" FontSize="15.5" FontWeight="SemiBold" Margin="4,2,0,8" Foreground="{DynamicResource Primary}"/>
          <UniformGrid x:Name="AboutHwGrid" Columns="3" Margin="0,0,0,12">
            <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="14,12" Margin="0,0,8,8">
              <StackPanel>
                <TextBlock Text="Sistema Operacional" FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}"/>
                <TextBlock x:Name="TxtHwOs" Text="Windows 11" FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" Margin="0,4,0,0" TextWrapping="Wrap"/>
              </StackPanel>
            </Border>
            <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="14,12" Margin="0,0,8,8">
              <StackPanel>
                <TextBlock Text="Processador (CPU)" FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}"/>
                <TextBlock x:Name="TxtHwCpu" Text="Carregando…" FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" Margin="0,4,0,0" TextWrapping="Wrap"/>
              </StackPanel>
            </Border>
            <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="14,12" Margin="0,0,0,8">
              <StackPanel>
                <TextBlock Text="Placa de Vídeo (GPU)" FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}"/>
                <TextBlock x:Name="TxtHwGpu" Text="Carregando…" FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" Margin="0,4,0,0" TextWrapping="Wrap"/>
              </StackPanel>
            </Border>
            <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="14,12" Margin="0,0,8,0">
              <StackPanel>
                <TextBlock Text="Memória RAM" FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}"/>
                <TextBlock x:Name="TxtHwRam" Text="—" FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" Margin="0,4,0,0"/>
              </StackPanel>
            </Border>
            <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="14,12" Margin="0,0,8,0">
              <StackPanel>
                <TextBlock Text="Armazenamento (C:)" FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}"/>
                <TextBlock x:Name="TxtHwDisk" Text="—" FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" Margin="0,4,0,0"/>
              </StackPanel>
            </Border>
            <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="14,12" Margin="0,0,0,0">
              <StackPanel>
                <TextBlock Text="Monitor &amp; Taxa" FontSize="11.5" Foreground="{DynamicResource OnSurfaceVar}"/>
                <TextBlock x:Name="TxtHwMon" Text="—" FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource OnSurface}" Margin="0,4,0,0"/>
              </StackPanel>
            </Border>
          </UniformGrid>

          <!-- Captura Automática de Letras (Closed Captions) -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,12">
            <StackPanel>
              <TextBlock Text="Captura Automática de Letras (Closed Captions)" FontSize="15.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
              <CheckBox x:Name="SwDepsAutoLyricsCC" Style="{StaticResource Switch}" Margin="0,8,0,6"
                        Content="Ativar fallback automático para músicas sem letra"
                        Tag="Usa YouTube Closed Captions + Auto-CC cronometrado quando a música não tiver letra sincronizada"/>
              <WrapPanel Margin="0,4,0,0">
                <Button x:Name="BtnDepsLiveCaptions" Style="{StaticResource PillTonal}" Content="Abrir Legendas ao Vivo do Windows 11 (Áudio em tempo real)"/>
              </WrapPanel>
            </StackPanel>
          </Border>

          <!-- Central de Dependências e Plugins -->
          <Border CornerRadius="24" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,0,12">
            <StackPanel>
              <Grid Margin="0,0,0,10">
                <StackPanel>
                  <TextBlock Text="Dependências, Plugins e Extensões" FontSize="15.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                  <TextBlock Text="Instale a extensão oficial do YouTube Music (via GitHub), PulseLyrics Bridge, Windhawk, Áudio FX e extras em 1 clique" FontSize="12" Margin="0,2,0,0" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                </StackPanel>
                <Button x:Name="BtnDepsRefresh" Style="{StaticResource PillTonal}" Content="Atualizar status" HorizontalAlignment="Right" VerticalAlignment="Center"/>
              </Grid>
              <StackPanel x:Name="DepsListPanel"/>
            </StackPanel>
          </Border>

          <!-- Origem das Atualizações (GitHub) -->
          <Border CornerRadius="20" Background="{DynamicResource SurfaceHigh}" Padding="16,12" Margin="0,0,0,16">
            <Grid>
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
              </Grid.ColumnDefinitions>
              <TextBlock Text="Fonte GitHub:" VerticalAlignment="Center" Margin="0,0,10,0" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}"/>
              <Border Grid.Column="1" CornerRadius="12" Background="{DynamicResource Surface}" Padding="10,5" Margin="0,0,10,0">
                <Grid>
                  <TextBlock x:Name="TxtGithubRepoHint" Text="lzteamproject/lumina-studio" FontSize="12.5" Foreground="{DynamicResource OnSurfaceVar}" IsHitTestVisible="False" VerticalAlignment="Center"/>
                  <TextBox x:Name="TxtGithubRepo" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource OnSurface}" CaretBrush="{DynamicResource Primary}" FontSize="12.5"/>
                </Grid>
              </Border>
              <Button Grid.Column="2" x:Name="BtnCheckUpdate" Style="{StaticResource PillTonal}" Content="Verificar agora"/>
            </Grid>
          </Border>
        </StackPanel>
      </ScrollViewer>

      <!-- Aba Correção de Bugs (Diagnóstico Automático + Reparo em 1 Clique para qualquer Build do Windows 11) -->
      <ScrollViewer x:Name="PageFix" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel Margin="0,0,6,0">
          <Border CornerRadius="26" Background="{DynamicResource SurfaceHigh}" Padding="20,16" Margin="0,4,0,12">
            <StackPanel>
              <Grid>
                <StackPanel>
                  <TextBlock x:Name="TxtFixTitle" Text="Central de Diagnóstico &amp; Correção Automática" FontSize="17.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                  <TextBlock x:Name="TxtFixBuild" Text="Analisando versão do Windows 11, permissões UWP, símbolos PDB e Windhawk…" FontSize="12.5" Margin="0,3,0,0" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap"/>
                </StackPanel>
                <WrapPanel HorizontalAlignment="Right" VerticalAlignment="Center">
                  <Button x:Name="BtnFixRescan" Style="{StaticResource PillTonal}" Content="Reanalisar" Margin="0,0,8,0"/>
                  <Button x:Name="BtnFixAll" Style="{StaticResource Pill}" Content="⚡ Reparar Tudo (1 Clique)"/>
                </WrapPanel>
              </Grid>
              <WrapPanel x:Name="FixChipsWrap" Margin="0,12,0,6"/>
              <Border x:Name="FixIssuesBox" CornerRadius="16" Background="{DynamicResource Surface}" Padding="14,10" Margin="0,4,0,0">
                <TextBlock x:Name="TxtFixIssues" Text="Verificando subsistemas…" FontSize="12.5" Foreground="{DynamicResource OnSurface}" TextWrapping="Wrap"/>
              </Border>
            </StackPanel>
          </Border>

          <UniformGrid x:Name="FixGrid" Columns="2" Margin="0,0,0,16">
            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,6,12">
              <StackPanel>
                <TextBlock Text="1. Temas do Windhawk não aplicam" FontSize="14.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                <TextBlock Text="Corrige permissões UWP (ALL APPLICATION PACKAGES), ativa Transparência, habilita injeção no DWM (dwm.exe) e reinicia os processos XAML do Windows 11." FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <Button x:Name="BtnFixThemes" Style="{StaticResource Pill}" Content="Corrigir Temas &amp; Permissões" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>

            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="6,0,0,12">
              <StackPanel>
                <TextBlock Text="2. Símbolos PDB (Outras versões do Win11)" FontSize="14.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                <TextBlock Text="Em builds diferentes (22H2, 23H2, 24H2, 25H2), o Windhawk precisa baixar os PDBs da Microsoft. Limpa símbolos travados e força novo download." FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <Button x:Name="BtnFixSymbols" Style="{StaticResource PillTonal}" Content="Limpar &amp; Rebaixar Símbolos PDB" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>

            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,6,12">
              <StackPanel>
                <TextBlock Text="3. Recompilar 62 Mods + Micro-Ajustes" FontSize="14.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                <TextBlock Text="Recompila do zero todas as DLLs (64-bit e 32-bit) para o Windows deste PC e reaplica todos os 62 mods com os micro-ajustes do Perfil Padrão." FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <Button x:Name="BtnFixRecompile" Style="{StaticResource PillTonal}" Content="Recompilar &amp; Restaurar 62 Mods" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>

            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="6,0,0,12">
              <StackPanel>
                <TextBlock Text="4. Reiniciar Dock, Menu Iniciar &amp; Pesquisa" FontSize="14.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                <TextBlock Text="Destrava barra de tarefas desalinhada, menu iniciar ou central de notificações reiniciando Explorer e hosts XAML sem reiniciar o PC." FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <Button x:Name="BtnFixShell" Style="{StaticResource PillTonal}" Content="Reiniciar Shell XAML Agora" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>

            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="0,0,6,12">
              <StackPanel>
                <TextBlock Text="5. Remover Conflitos de Barra de Tarefas" FontSize="14.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                <TextBlock Text="Programas como TranslucentTB, RoundedTB, ExplorerPatcher ou StartAllBack bloqueiam os Stylers do Windhawk. Encerra conflitos ativos." FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <Button x:Name="BtnFixConflicts" Style="{StaticResource PillTonal}" Content="Encerrar Conflitos Ativos" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>

            <Border CornerRadius="22" Background="{DynamicResource SurfaceHigh}" Padding="18,14" Margin="6,0,0,12">
              <StackPanel>
                <TextBlock Text="6. Reparar Bridge YouTube Music &amp; Áudio FX" FontSize="14.5" FontWeight="SemiBold" Foreground="{DynamicResource Primary}"/>
                <TextBlock Text="Reinicia o KineticLyricsBridge.exe na porta 38372 e regrava os filtros balanceados (L+R) do Equalizer APO." FontSize="12" Foreground="{DynamicResource OnSurfaceVar}" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <Button x:Name="BtnFixBridge" Style="{StaticResource PillTonal}" Content="Reparar Bridge &amp; Áudio FX" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>
          </UniformGrid>
        </StackPanel>
      </ScrollViewer>
      </Grid>

      <!-- Feedback limpo flutuante (apenas "Aplicando…" com spinner ou "✓ Aplicado", sem logs desnecessários) -->
      <Border x:Name="StatusPill" Grid.Row="2" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,10"
              CornerRadius="18" Padding="14,7" Background="{DynamicResource SecondaryContainer}" Visibility="Collapsed" Opacity="0" IsHitTestVisible="False">
        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
          <Ellipse x:Name="StatusSpinner" Width="14" Height="14" Stroke="{DynamicResource OnSecondaryContainer}" StrokeThickness="2" StrokeDashArray="5,3" Margin="0,0,8,0" RenderTransformOrigin="0.5,0.5">
            <Ellipse.RenderTransform><RotateTransform x:Name="StatusSpinRot" Angle="0"/></Ellipse.RenderTransform>
          </Ellipse>
          <TextBlock x:Name="StatusCheck" Text="&#xE73E;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="13" Margin="0,0,7,0" VerticalAlignment="Center" Visibility="Collapsed" Foreground="{DynamicResource OnSecondaryContainer}"/>
          <TextBlock x:Name="Status" Text="Aplicando…" FontSize="12.5" FontWeight="SemiBold" VerticalAlignment="Center" Foreground="{DynamicResource OnSecondaryContainer}"/>
        </StackPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
'@
$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ico = Join-Path $PSScriptRoot 'estilo.ico'
if (Test-Path $ico) { $win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]$ico) }
$ui = @{}
$xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object {
    $n = $_.Attributes | Where-Object { $_.LocalName -eq 'Name' } | Select-Object -First 1
    $ui[$n.Value] = $win.FindName($n.Value)
}
# Feedback limpo em pílula: "Aplicando…" (spinner animado) -> "✓ Aplicado" -> desaparece suavemente
$script:statusDoneTimer = New-Object Windows.Threading.DispatcherTimer
$script:statusDoneTimer.Interval = [TimeSpan]::FromMilliseconds(1600)
$script:statusDoneTimer.Add_Tick({
    $script:statusDoneTimer.Stop()
    Show-AppliedStatus
})
$script:statusHideTimer = New-Object Windows.Threading.DispatcherTimer
$script:statusHideTimer.Interval = [TimeSpan]::FromMilliseconds(1800)
$script:statusHideTimer.Add_Tick({
    $script:statusHideTimer.Stop()
    $aOut = New-Object Windows.Media.Animation.DoubleAnimation(1.0, 0.0, [Windows.Duration]([TimeSpan]::FromMilliseconds(220)))
    $aOut.Add_Completed({ $ui.StatusPill.Visibility = 'Collapsed' })
    $ui.StatusPill.BeginAnimation([Windows.UIElement]::OpacityProperty, $aOut)
})

function Show-ApplyingStatus([string]$label = 'Aplicando…') {
    $script:statusHideTimer.Stop(); $script:statusDoneTimer.Stop()
    $ui.Status.Text = $label
    $ui.StatusCheck.Visibility = 'Collapsed'
    $ui.StatusSpinner.Visibility = 'Visible'
    $ui.StatusPill.Visibility = 'Visible'
    $ui.StatusPill.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Object Windows.Media.Animation.DoubleAnimation(1.0, [Windows.Duration]([TimeSpan]::FromMilliseconds(140)))))
    $spin = New-Object Windows.Media.Animation.DoubleAnimation(0, 360, [Windows.Duration]([TimeSpan]::FromMilliseconds(750)))
    $spin.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    $ui.StatusSpinRot.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $spin)
    $script:statusDoneTimer.Start()
}
function Show-AppliedStatus([string]$label = 'Aplicado') {
    $script:statusDoneTimer.Stop(); $script:statusHideTimer.Stop()
    $ui.StatusSpinRot.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null)
    $ui.StatusSpinner.Visibility = 'Collapsed'
    $ui.StatusCheck.Visibility = 'Visible'
    $ui.Status.Text = $label
    $ui.StatusPill.Visibility = 'Visible'
    $ui.StatusPill.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Object Windows.Media.Animation.DoubleAnimation(1.0, [Windows.Duration]([TimeSpan]::FromMilliseconds(120)))))
    $script:statusHideTimer.Start()
}
function Set-Status($t) {
    if (-not $t) { return }
    if ($t -match 'Aplicando|Otimizando|Executando|Procurando|Baixando|Reaplicação') { Show-ApplyingStatus 'Aplicando…' }
    elseif ($t -match 'Erro|Não deu|Não foi possível|Digite|Selecione|Escolha|Atenção') { Show-AppliedStatus $t }
    else { Show-AppliedStatus 'Aplicado' }
}
function Th($s) { $p = @(([string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0}', $s)) -split ',' | ForEach-Object { [double]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) }); if ($p.Count -eq 1) { New-Object Windows.Thickness $p[0] } else { New-Object Windows.Thickness $p[0], $p[1], $p[2], $p[3] } }
$hand = [Windows.Input.Cursors]::Hand

# Um único tratador de clique: cada item guarda no Tag o que fazer
function On-Pick($tag) {
    switch ($tag.kind) {
        'auto'   { $script:cfg.fonteCor = 'auto'; Save-Config; Refresh-All; Show-ContextPreview 'cores' }
        'music'  { $script:cfg.fonteCor = 'musica'; Save-Config; Refresh-All; Show-ContextPreview 'cores'; Set-Status 'Monet pela Música (YTM) ativado!' }
        'color'  { $script:cfg.fonteCor = 'manual'; $script:cfg.seedHue = $tag.hue; $script:cfg.seedChroma = $tag.chroma; Save-Config; Refresh-All; Show-ContextPreview 'cores' }
        'shape'  { $script:cfg.forma = $tag.shape; Save-Config; Refresh-All; Show-ContextPreview 'dock' }
        'set'    {
            $script:cfg[$tag.key] = $tag.value; Save-Config; Refresh-All
            switch ($tag.key) {
                { $_ -in 'estiloCor','contraste' } { Show-ContextPreview 'cores' }
                { $_ -in 'tamanhoDock','estiloPilula','animacaoDock','fpsDock','velocidadeAutoOcultar' } { Show-ContextPreview 'dock' }
                { $_ -in 'tamanhoOsd','animacao' } { Show-ContextPreview 'osd' }
                { $_ -in 'estiloVidro','cantos','estiloPesquisa','hoverPesquisa' } { Show-ContextPreview 'pesquisa' }
            }
        }
        'theme'  { Apply-Theme $tag.data; Show-GeneralPreview }
        'cursor' { Set-CursorScheme $tag.name; Update-Cursors; Set-Status 'Cursor aplicado.' }
        'we'     { Set-WEWallpaper $tag.path; Show-GeneralPreview }
        'img'    { Set-StaticWallpaper $tag.path; Show-GeneralPreview }
        'wperf'  { Set-KineticPerfProfile $tag.profile; Show-ContextPreview 'kinetic' }
        'kprop'  {
            $h = @{}; $h[$tag.key] = $tag.value
            $live = Send-KineticLiveConfig $h
            Update-WallPerf; Show-ContextPreview 'kinetic'
            Set-Status $(if ($live) { "PulseLyrics atualizado ao vivo ($($tag.key)=$($tag.value))." } else { "Salvo ($($tag.key)=$($tag.value))." })
        }
        'winfit' {
            Set-WinWallFit $tag.mode; Update-WEWinConfig
            Set-Status "Ajuste do papel de parede do Windows alterado para '$($tag.label)'."
        }
        'wecfg'  {
            $script:weDraft[$tag.key] = $tag.value
            Update-WEWinConfig
            Set-Status "Alteração preparada ($($tag.key)=$($tag.value)). Clique em 'Aplicar e recarregar Wallpaper Engine'."
        }
        'appcol'   { Edit-AppColor $tag.app }
        'sndpack'  {
            $script:cfg.pacoteSom = $tag.pack
            $script:cfg.sonsMonet = ($tag.pack -ne 'windows')
            Save-Config
            & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'sons.ps1') | Out-Null
            Update-AudioTab
            [void](Play-InterfaceSoundEvent 'Notification.Default')
            Set-Status "Pacote de sons '$($tag.label)' aplicado!"
        }
        'sndplay'  {
            if (Play-InterfaceSoundEvent $tag.ev) { Set-Status "Tocando som: $($tag.label)" }
            else { Set-Status "Sem som definido para $($tag.label) (modo silencioso)." }
        }
        'fxpreset' {
            $pr = $script:AudioFxPresets[$tag.preset]
            if ($pr) {
                $fx = Get-AudioFxState
                $fx.preset = $tag.preset; $fx.eq = @($pr.eq); $fx.bass = [double]$pr.bass; $fx.clarity = [double]$pr.clarity
                $fx.surround = [int]$pr.surround; $fx.tube = [int]$pr.tube; $fx.preamp = [double]$pr.preamp; $fx.ativo = $true
                Save-AudioFxState $fx; Update-AudioTab; Show-ContextPreview 'audio'
                Set-Status "Preset Áudio FX '$($pr.nome)' aplicado!"
            }
        }
        'fxspatial' {
            $sp = $script:SpatialModes[$tag.mode]
            if ($sp) {
                $fx = Get-AudioFxState
                $fx.spatialMode = $tag.mode; $fx.ativo = $true
                Save-AudioFxState $fx; Update-AudioTab; Show-ContextPreview 'audio'
                Set-Status "Modo Espacial '$($sp.nome)' aplicado (L+R balanceado)!"
            }
        }
        'carestart' {
            Set-StartupAppState $tag.name (-not $tag.enabled)
            Update-CareTab
            Set-Status $(if ($tag.enabled) { "Inicialização de '$($tag.name)' pausada." } else { "Inicialização de '$($tag.name)' reativada." })
        }
        'whstyler' { $script:whCurStyler = $tag.mod; Update-WindhawkThemes }
        'whtheme'  {
            Show-ApplyingStatus 'Aplicando…'
            if (Invoke-WindhawkAction @{ op = 'setTheme'; mod = $tag.mod; theme = $tag.theme }) {
                Update-WindhawkThemes; Show-AppliedStatus 'Aplicado'
            } else { Show-AppliedStatus 'Cancelado' }
        }
    }
}
$pickHandler = { On-Pick $this.Tag }

# ---------------- tema da própria janela (Material You) ----------------
function Set-Res($key, $c) {
    $b = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb($c.R, $c.G, $c.B))
    if ($win.Resources.Contains($key)) { $win.Resources.Remove($key) }
    $win.Resources.Add($key, $b)
}
function Update-Theme {
    $s = Get-Seed; $p = Get-Pal $s[0] $s[1]
    Set-Res 'Surface'              (Col $p.surface)
    Set-Res 'SurfaceHigh'          (Col $p.cont)
    Set-Res 'OnSurface'            (Col $p.onSurface)
    Set-Res 'OnSurfaceVar'         (Col $p.soft)
    Set-Res 'Outline'              (Col $p.outline)
    Set-Res 'Primary'              (Col $p.primary)
    Set-Res 'OnPrimary'            (Col $p.onPrimary)
    Set-Res 'SecondaryContainer'   (Col $p.secCont)
    Set-Res 'OnSecondaryContainer' (Col $p.onSecCont)
    try {
        $hwnd = (New-Object Windows.Interop.WindowInteropHelper $win).Handle
        if ($hwnd -ne [IntPtr]::Zero) {
            $darkBar = if ($cfg.modo -eq 'claro') { 0 } else { 1 }
            [void][EstiloWin]::DwmSetWindowAttribute($hwnd, 20, [ref]$darkBar, 4)
            $mica = 2 # DWMSBT_MAINWINDOW (Mica nativo Windows 11)
            [void][EstiloWin]::DwmSetWindowAttribute($hwnd, 38, [ref]$mica, 4)
            $round = 2 # DWMWCP_ROUND
            [void][EstiloWin]::DwmSetWindowAttribute($hwnd, 33, [ref]$round, 4)
        }
    } catch { }
}
$win.Add_SourceInitialized({
    $hwnd = (New-Object Windows.Interop.WindowInteropHelper $win).Handle
    $darkBar = if ($cfg.modo -eq 'claro') { 0 } else { 1 }
    [void][EstiloWin]::DwmSetWindowAttribute($hwnd, 20, [ref]$darkBar, 4)
    $mica = 2
    [void][EstiloWin]::DwmSetWindowAttribute($hwnd, 38, [ref]$mica, 4)
    $round = 2
    [void][EstiloWin]::DwmSetWindowAttribute($hwnd, 33, [ref]$round, 4)
})

# ---------------- prévia ----------------
$formas = [ordered]@{ circulo = 'Círculo'; squircle = 'Squircle'; arredondado = 'Arredondado'; quadrado = 'Quadrado'; gota = 'Gota'; folha = 'Folha'; pilula = 'Pílula' }
$raios  = @{ circulo = '18'; squircle = '11'; arredondado = '7'; quadrado = '3'; gota = '18,18,4,18'; folha = '18,4,18,4'; pilula = '14' }
function Scale-Radius($r, $f) {
    $p = @($r -split ',' | ForEach-Object { [double]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) * $f })
    if ($p.Count -eq 1) { New-Object Windows.CornerRadius $p[0] } else { New-Object Windows.CornerRadius $p[0], $p[1], $p[2], $p[3] }
}

function New-ImageFromBytes([byte[]]$bytes) {
    $bi = New-Object Windows.Media.Imaging.BitmapImage
    $bi.BeginInit(); $bi.StreamSource = New-Object IO.MemoryStream (, $bytes); $bi.CacheOption = 'OnLoad'; $bi.EndInit(); $bi.Freeze(); $bi
}
function New-Tile($size, $shape, $tones, $mask) {
    $b = New-Object Windows.Controls.Border
    $b.Width = $size; $b.Height = $size; $b.Margin = Th 4
    $b.CornerRadius = Scale-Radius $raios[$shape] ($size / 36)
    if ($cfg.temaIcones) { $b.Background = Brush $tones.tile } else { $b.Background = Brush ([System.Drawing.Color]::FromArgb(60, 60, 66)) }
    if ($mask -and (Test-Path $mask)) {
        $img = New-Object Windows.Controls.Image
        $ink  = if ($cfg.temaIcones) { $tones.ink } else { [System.Drawing.Color]::White }
        $soft = if ($cfg.temaIcones) { $tones.soft } else { [System.Drawing.Color]::Gainsboro }
        $img.Source = New-ImageFromBytes ([Monet]::ColorizeBytes($mask, $ink, $soft))
        $img.Margin = Th ($size * 0.18)
        $b.Child = $img
    }
    $b
}
$script:cachedWallKey = ''
$script:cachedHuesKey = ''
$script:cachedHuesVal = @()
$script:prevIdleTimer = New-Object Windows.Threading.DispatcherTimer
$script:prevIdleTimer.Interval = [TimeSpan]::FromSeconds(7)
$script:prevIdleTimer.Add_Tick({ $script:prevIdleTimer.Stop(); Show-GeneralPreview })

function Show-GeneralPreview {
    $script:prevIdleTimer.Stop()
    $ui.PrevStageFocus.Visibility = 'Collapsed'
    $ui.PrevStageGeneral.Visibility = 'Visible'
    $ui.PrevModeText.Text = 'Prévia geral'
    $ui.BtnPrevGeneral.Visibility = 'Collapsed'
    Update-Preview
}

function Show-ContextPreview([string]$mode, [string]$extra = '') {
    if ($cfg.mostrarPreviaApp -eq $false) { return }
    $script:prevIdleTimer.Stop()
    $ui.PrevStageGeneral.Visibility = 'Collapsed'
    $ui.PrevStageFocus.Visibility = 'Visible'
    $ui.BtnPrevGeneral.Visibility = 'Visible'
    $ui.PrevFocusContent.Children.Clear()

    $s = Get-Seed; $p = Get-Pal $s[0] $s[1]; $t = Get-Tones $s[0] $s[1] $cfg.modo
    $rScale = Get-MonetRadiusScale $cfg

    switch ($mode) {
        'cores' {
            $ui.PrevModeText.Text = 'Editando: Paleta Monet (OKLCH)'
            $ui.PrevTitle.Text = "Paleta $(Cur 'estiloCor' 'tonal') · contraste $(Cur 'contraste' 'padrao')"
            $ui.PrevSub.Text = "Primary $($p.primary) · Secondary $($p.secCont) · Tertiary $($p.tertiary) · Surface $($p.surface)"
            $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = 4
            foreach ($item in @(
                @{ n = 'Primary'; bg = $p.primary; fg = $p.onPrimary },
                @{ n = 'Secondary'; bg = $p.secCont; fg = $p.onSecCont },
                @{ n = 'Tertiary'; bg = $p.tertiary; fg = $p.onPrimary },
                @{ n = 'Surface'; bg = $p.surface; fg = $p.onSurface }
            )) {
                $b = New-Object Windows.Controls.Border; $b.CornerRadius = New-Object Windows.CornerRadius ([int](14 * $rScale)); $b.Margin = Th 4; $b.Padding = Th '6,10'; $b.Background = Brush (Col $item.bg)
                $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
                $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $item.n; $t1.FontSize = 11; $t1.FontWeight = 'SemiBold'; $t1.HorizontalAlignment = 'Center'; $t1.Foreground = Brush (Col $item.fg)
                $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $item.bg; $t2.FontSize = 10; $t2.Opacity = 0.85; $t2.HorizontalAlignment = 'Center'; $t2.Margin = Th '0,4,0,0'; $t2.Foreground = Brush (Col $item.fg)
                [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); $b.Child = $sp
                [void]$ug.Children.Add($b)
            }
            [void]$ui.PrevFocusContent.Children.Add($ug)
        }
        'dock' {
            $ui.PrevModeText.Text = 'Editando: Dock e Ícones'
            $ui.PrevTitle.Text = "Dock $(Cur 'tamanhoDock' 'padrao') · formato $($formas[$cfg.forma])"
            $ui.PrevSub.Text = "Animação: $(Cur 'animacaoDock' 'slideFade') ($(if ($cfg.fpsDock) { $cfg.fpsDock } else { 120 }) FPS) · Pílula: $(Cur 'estiloPilula' 'stretch')"
            $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'; $sp.HorizontalAlignment = 'Center'
            $dockSz = switch (Cur 'tamanhoDock' 'padrao') { 'compacta' { 38 } 'grande' { 52 } default { 44 } }
            $dk = New-Object Windows.Controls.Border; $dk.CornerRadius = New-Object Windows.CornerRadius 18; $dk.Padding = Th '12,8'; $dk.Background = Brush (Col $p.surface); $dk.BorderBrush = Brush (Col $p.outline); $dk.BorderThickness = Th 1
            $row = New-Object Windows.Controls.StackPanel; $row.Orientation = 'Horizontal'
            $masks = @(Get-ChildItem $cache -Filter *.png -ErrorAction SilentlyContinue | Select-Object -First 4)
            foreach ($m in $masks) { [void]$row.Children.Add((New-Tile $dockSz $cfg.forma $t $m.FullName)) }
            $dk.Child = $row; [void]$sp.Children.Add($dk)
            $pill = New-Object Windows.Controls.Border; $pill.Width = 42; $pill.Height = 5; $pill.CornerRadius = New-Object Windows.CornerRadius 2.5; $pill.Margin = Th '0,8,0,0'; $pill.HorizontalAlignment = 'Center'; $pill.Background = Brush (Col $p.primary)
            [void]$sp.Children.Add($pill)
            [void]$ui.PrevFocusContent.Children.Add($sp)
        }
        'osd' {
            $ui.PrevModeText.Text = 'Editando: Controle de Volume (OSD)'
            $ui.PrevTitle.Text = "Pílula OSD $(Cur 'tamanhoOsd' 'padrao') · mola $(Cur 'animacao' 'expressiva')"
            $ui.PrevSub.Text = 'Flutua acima da dock com animação elástica na cor Monet'
            $pw, $ph = switch (Cur 'tamanhoOsd' 'padrao') { 'compacto' { 170, 32 } 'grande' { 248, 46 } default { 212, 38 } }
            $osd = New-Object Windows.Controls.Border; $osd.Width = $pw; $osd.Height = $ph; $osd.CornerRadius = New-Object Windows.CornerRadius ($ph / 2); $osd.Padding = Th 5; $osd.Background = Brush (Col $p.cont); $osd.BorderBrush = Brush (Col $p.outline); $osd.BorderThickness = Th 1; $osd.HorizontalAlignment = 'Center'; $osd.VerticalAlignment = 'Center'
            $fill = New-Object Windows.Controls.Border; $fill.HorizontalAlignment = 'Left'; $fill.Width = [int]($pw * 0.65); $fill.CornerRadius = New-Object Windows.CornerRadius (($ph - 10) / 2); $fill.Background = Brush (Col $p.primary)
            $osd.Child = $fill
            [void]$ui.PrevFocusContent.Children.Add($osd)
        }
        'pesquisa' {
            $ui.PrevModeText.Text = 'Editando: Pesquisa, Vidro e Cantos'
            $ui.PrevTitle.Text = "Pesquisa $(Cur 'estiloPesquisa' 'expressive') · Vidro $(Cur 'estiloVidro' 'fosco')"
            $ui.PrevSub.Text = "Cantos: $(Cur 'cantos' 'padrao') · Hover: $(Cur 'hoverPesquisa' 'pilula')"
            $op = switch (Cur 'estiloVidro' 'fosco') { 'solido' { 0.96 } 'acrilico' { 0.62 } default { 0.80 } }
            $box = New-Object Windows.Controls.Border; $box.CornerRadius = New-Object Windows.CornerRadius ([int](20 * $rScale)); $box.Padding = Th '12,10'; $box.Background = Brush (Col $p.surface); $box.Opacity = $op; $box.BorderBrush = Brush (Col $p.outline); $box.BorderThickness = Th 1
            $sp = New-Object Windows.Controls.StackPanel
            $hdr = New-Object Windows.Controls.TextBlock; $hdr.Text = 'Sugeridos'; $hdr.FontSize = 11.5; $hdr.FontWeight = 'SemiBold'; $hdr.Foreground = Brush (Col $p.primary); $hdr.Margin = Th '2,0,0,6'
            [void]$sp.Children.Add($hdr)
            $it1 = New-Object Windows.Controls.Border; $it1.CornerRadius = New-Object Windows.CornerRadius ([int](10 * $rScale)); $it1.Padding = Th '10,6'; $it1.Background = Brush (Col $p.secCont); $it1.Margin = Th '0,0,0,5'
            if ((Cur 'hoverPesquisa' 'pilula') -eq 'borda') { $it1.BorderBrush = Brush (Col $p.primary); $it1.BorderThickness = Th 1.5 }
            $tt1 = New-Object Windows.Controls.TextBlock; $tt1.Text = 'Item selecionado · Pílula Monet'; $tt1.FontSize = 11; $tt1.Foreground = Brush (Col $p.onSecCont); $it1.Child = $tt1
            [void]$sp.Children.Add($it1)
            $it2 = New-Object Windows.Controls.Border; $it2.CornerRadius = New-Object Windows.CornerRadius ([int](10 * $rScale)); $it2.Padding = Th '10,5'; $it2.Background = Brush (Col $p.high)
            $tt2 = New-Object Windows.Controls.TextBlock; $tt2.Text = 'Outro aplicativo sugerido'; $tt2.FontSize = 10.5; $tt2.Foreground = Brush (Col $p.onSurface); $it2.Child = $tt2
            [void]$sp.Children.Add($it2)
            $box.Child = $sp; [void]$ui.PrevFocusContent.Children.Add($box)
        }
        'fonte' {
            $fname = if ($extra) { $extra } elseif ($cfg.fonte) { $cfg.fonte } else { 'Segoe UI' }
            $ui.PrevModeText.Text = 'Editando: Fonte do Sistema'
            $ui.PrevTitle.Text = "Prévia da fonte: $fname"
            $ui.PrevSub.Text = 'Assim ficarão títulos, menus e números em todo o Windows'
            $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
            $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = 'Aa Bb Cc · 12:45'; $t1.FontSize = 26; $t1.FontWeight = 'SemiBold'; $t1.Foreground = Brush (Col $p.primary); $t1.FontFamily = New-Object Windows.Media.FontFamily $fname
            $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = 'Lumina Studio — Windows 11'; $t2.FontSize = 13; $t2.Margin = Th '0,4,0,0'; $t2.Foreground = Brush (Col $p.onSurface); $t2.FontFamily = New-Object Windows.Media.FontFamily $fname
            [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2)
            [void]$ui.PrevFocusContent.Children.Add($sp)
        }
        'audio' {
            $fx = Get-AudioFxState
            $ui.PrevModeText.Text = 'Editando: Áudio FX (Dolby / ViPER)'
            $ui.PrevTitle.Text = "EQ 10 Bandas · Bass +$([math]::Round([double]$fx.bass,1)) dB · Surround $($fx.surround)%"
            $ui.PrevSub.Text = "Clarity +$([math]::Round([double]$fx.clarity,1)) dB · Tube $($fx.tube)% · Anti-Clip $(if ($fx.antiClip -ne $false) { 'Ativo' } else { 'Off' })"
            $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = 10; $ug.VerticalAlignment = 'Bottom'; $ug.Height = 105
            $eq = @($fx.eq)
            for ($i = 0; $i -lt 10; $i++) {
                $v = if ($i -lt $eq.Count) { [double]$eq[$i] } else { 0 }
                $hBar = [math]::Max(10, [int]((($v + 12.0) / 24.0) * 90.0))
                $bar = New-Object Windows.Controls.Border; $bar.Width = 14; $bar.Height = $hBar; $bar.CornerRadius = New-Object Windows.CornerRadius 6; $bar.VerticalAlignment = 'Bottom'; $bar.HorizontalAlignment = 'Center'; $bar.Background = Brush (Col $p.primary)
                [void]$ug.Children.Add($bar)
            }
            [void]$ui.PrevFocusContent.Children.Add($ug)
        }
        'kinetic' {
            $kp = Get-KineticStudioProps
            if ($script:lastKineticProf) { $kp.perfprofile = $script:lastKineticProf }
            $ui.PrevModeText.Text = 'Editando: Estúdio PulseLyrics'
            $ui.PrevTitle.Text = "PulseLyrics · $($kp.perfprofile) · paleta $($kp.colorpal)"
            $ui.PrevSub.Text = "Beat: $($kp.beatmode) · Grain $($kp.grainamt)% · Shake $($kp.shakeamt)%"
            $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'; $sp.HorizontalAlignment = 'Center'
            $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = 'PULSELYRICS'; $t1.FontSize = 24; $t1.FontWeight = 'Bold'; $t1.HorizontalAlignment = 'Center'; $t1.Foreground = Brush (Col $p.primary)
            $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = "Perfil: $($kp.perfprofile.ToUpper()) · Paleta: $($kp.colorpal)"; $t2.FontSize = 12; $t2.HorizontalAlignment = 'Center'; $t2.Margin = Th '0,6,0,0'; $t2.Foreground = Brush (Col $p.onSurface)
            [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2)
            [void]$ui.PrevFocusContent.Children.Add($sp)
        }
        default { Show-GeneralPreview; return }
    }

    # Animação suave de entrada na prévia contextual
    $ease = New-Object Windows.Media.Animation.QuinticEase; $ease.EasingMode = 'EaseOut'
    $aOp = New-Object Windows.Media.Animation.DoubleAnimation(0.0, 1.0, [Windows.Duration]([TimeSpan]::FromMilliseconds(180))); $aOp.EasingFunction = $ease
    $ui.PrevStageFocus.BeginAnimation([Windows.UIElement]::OpacityProperty, $aOp)
    $script:prevIdleTimer.Start()
}

function Update-Preview {
    $ui.HeroPreviewCard.Visibility = if ($cfg.mostrarPreviaApp -eq $false) { 'Collapsed' } else { 'Visible' }
    if ($cfg.mostrarPreviaApp -eq $false) { return }
    $s = Get-Seed; $t = Get-Tones $s[0] $s[1] $cfg.modo
    $p = Get-Pal $s[0] $s[1]
    try {
        $img = Get-CurrentWallpaperImage
        $wKey = if ($img -and (Test-Path $img)) { "$img|$((Get-Item $img).LastWriteTimeUtc.Ticks)" } else { '' }
        if ($wKey -and $wKey -ne $script:cachedWallKey) {
            $bi = New-Object Windows.Media.Imaging.BitmapImage
            $bi.BeginInit(); $bi.UriSource = [Uri]$img; $bi.DecodePixelWidth = 640; $bi.CacheOption = 'OnLoad'; $bi.EndInit(); $bi.Freeze()
            $ui.PrevWall.ImageSource = $bi
            $script:cachedWallKey = $wKey
        }
    } catch { }
    # Atualiza Prévia Viva: Mini Menu Iniciar, Pasta Monet, OSD de Volume e Dock (#6)
    $rScale = Get-MonetRadiusScale $cfg
    $ui.PrevStartCard.Background = Brush (Col $p.surface)
    $ui.PrevStartCard.BorderBrush = Brush (Col $p.outline)
    $ui.PrevStartCard.CornerRadius = New-Object Windows.CornerRadius ([int](14 * $rScale))
    $ui.PrevSearchPill.Background = Brush (Col $p.high)
    $ui.PrevFolderBadge.Background = Brush (Col $p.primary)
    $ui.PrevAccentBar.Background = Brush (Col $p.primary)
    $ui.PrevOsd.Background = Brush (Col $p.cont)
    $ui.PrevOsdFill.Background = Brush (Col $p.primary)
    $ui.PrevDock.Background = Brush (Col $p.surface)
    $ui.PrevIcons.Children.Clear()
    $masks = Get-ChildItem $cache -Filter *.png -ErrorAction SilentlyContinue | Select-Object -First 7
    foreach ($m in $masks) { [void]$ui.PrevIcons.Children.Add((New-Tile 34 $cfg.forma $t $m.FullName)) }
    $ui.PrevTitle.Text = if ($cfg.fontePapel -eq 'windows') { 'Papel de parede do Windows' } else { 'Wallpaper Engine' }
    $corDesc = switch ($cfg.fonteCor) {
        'manual' { 'Cor escolhida por você' }
        'musica' { 'Monet reativo à música (YouTube Music)' }
        default  { 'Cores automáticas do papel de parede' }
    }
    $ui.PrevSub.Text = "$corDesc  ·  formato: $($formas[$cfg.forma])  ·  vidro: $(Cur 'estiloVidro' 'fosco')"
}

# ---------------- amostras de cor ----------------
function New-Swatch($hue, $chroma, $selected, $tag, $label) {
    $g = New-Object Windows.Controls.Grid; $g.Width = 64; $g.Height = 64
    $inner = New-Object Windows.Controls.Grid; $inner.Width = 64; $inner.Height = 64
    $inner.Clip = New-Object Windows.Media.EllipseGeometry ((New-Object Windows.Point 32, 32), 26, 26)
    [void]$g.Children.Add($inner)
    $parts = @(
        @{ r = '6,6,52,26';  c = [Monet]::Hsl($hue, 0.60 * $chroma, 0.74) },
        @{ r = '6,32,26,26'; c = [Monet]::Hsl($hue + 30, 0.40 * $chroma, 0.62) },
        @{ r = '32,32,26,26'; c = [Monet]::Hsl($hue - 40, 0.35 * $chroma, 0.80) }
    )
    foreach ($p in $parts) {
        $q = $p.r -split ','; $rect = New-Object Windows.Shapes.Rectangle
        $rect.Width = $q[2]; $rect.Height = $q[3]; $rect.HorizontalAlignment = 'Left'; $rect.VerticalAlignment = 'Top'
        $rect.Margin = Th "$($q[0]),$($q[1]),0,0"; $rect.Fill = Brush $p.c
        [void]$inner.Children.Add($rect)
    }
    if ($selected) {
        $ring = New-Object Windows.Shapes.Ellipse; $ring.Width = 62; $ring.Height = 62
        $ring.Stroke = $win.Resources['OnSurface']; $ring.StrokeThickness = 2.5
        [void]$g.Children.Add($ring)
    }
    $outer = New-Object Windows.Controls.StackPanel; $outer.Margin = Th '6,0,10,6'; $outer.Cursor = $hand; $outer.Tag = $tag; $outer.Background = [Windows.Media.Brushes]::Transparent
    [void]$outer.Children.Add($g)
    if ($label) { $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $label; $tb.FontSize = 11.5; $tb.HorizontalAlignment = 'Center'; $tb.Foreground = $win.Resources['OnSurfaceVar']; [void]$outer.Children.Add($tb) }
    $outer.Add_MouseLeftButtonUp($pickHandler)
    $outer
}
$basicas = @(
    @{ n = 'Azul'; h = 215 }, @{ n = 'Ciano'; h = 185 }, @{ n = 'Verde'; h = 140 }, @{ n = 'Amarelo'; h = 48 },
    @{ n = 'Laranja'; h = 25 }, @{ n = 'Vermelho'; h = 5 }, @{ n = 'Rosa'; h = 330 }, @{ n = 'Roxo'; h = 270 }
)
function Update-Swatches {
    $ui.WallSwatches.Children.Clear(); $ui.BasicSwatches.Children.Clear()
    $auto  = ($cfg.fonteCor -ne 'manual' -and $cfg.fonteCor -ne 'musica')
    $music = ($cfg.fonteCor -eq 'musica')
    $s = Get-Seed
    [void]$ui.WallSwatches.Children.Add((New-Swatch $s[0] $s[1] $auto @{ kind = 'auto' } 'Automático'))
    [void]$ui.WallSwatches.Children.Add((New-Swatch 340 1.0 $music @{ kind = 'music' } 'Música (YTM)'))
    try {
        $curImg = Get-CurrentWallpaperImage
        $hKey = if ($curImg -and (Test-Path $curImg)) { "$curImg|$((Get-Item $curImg).LastWriteTimeUtc.Ticks)" } else { '' }
        if ($hKey -and $hKey -ne $script:cachedHuesKey) {
            $script:cachedHuesVal = @([Monet]::TopHues($curImg, 4))
            $script:cachedHuesKey = $hKey
        }
        $hues = $script:cachedHuesVal
    } catch { $hues = @() }
    foreach ($h in $hues) {
        $hh = $h
        $sel = ($cfg.fonteCor -eq 'manual') -and [math]::Abs([double]$cfg.seedHue - $hh) -lt 1 -and [double]$cfg.seedChroma -ge 0.5
        [void]$ui.WallSwatches.Children.Add((New-Swatch $hh 1.0 $sel @{ kind = 'color'; hue = $hh; chroma = 1.0 } ''))
    }
    foreach ($b in $basicas) {
        $hh = [double]$b.h
        $sel = ($cfg.fonteCor -eq 'manual') -and [math]::Abs([double]$cfg.seedHue - $hh) -lt 1 -and [double]$cfg.seedChroma -ge 0.5
        [void]$ui.BasicSwatches.Children.Add((New-Swatch $hh 1.0 $sel @{ kind = 'color'; hue = $hh; chroma = 1.0 } $b.n))
    }
    $selN = ($cfg.fonteCor -eq 'manual') -and [double]$cfg.seedChroma -lt 0.5
    [void]$ui.BasicSwatches.Children.Add((New-Swatch 220 0.12 $selN @{ kind = 'color'; hue = 220.0; chroma = 0.12 } 'Neutro'))
    Update-CustomColorPreview
}
function Update-CustomColorPreview {
    $h = [double]$ui.SlHue.Value; $sat = [double]$ui.SlSat.Value / 100.0
    $ui.TxtHueVal.Text = "$([int][math]::Round($h))°"
    $ui.TxtSatVal.Text = "$([int][math]::Round($sat * 100))%"
    $p = Get-Pal $h $sat
    $ui.CustomPalDots.Children.Clear()
    foreach ($c in $p.primary, $p.secCont, $p.tertiary, $p.surface) {
        $e = New-Object Windows.Shapes.Ellipse; $e.Width = 22; $e.Height = 22; $e.Margin = Th '3,0,3,0'
        $e.Fill = Brush (Col $c); $e.Stroke = $win.Resources['Outline']; $e.StrokeThickness = 1
        [void]$ui.CustomPalDots.Children.Add($e)
    }
    if (-not $ui.TxtHex.IsFocused) { $ui.TxtHex.Text = $p.primary }
}

# ---------------- formatos ----------------
function Update-Shapes {
    $ui.ShapeList.Children.Clear()
    $s = Get-Seed; $t = Get-Tones $s[0] $s[1] $cfg.modo
    $mask = Get-ChildItem $cache -Filter *.png -ErrorAction SilentlyContinue | Select-Object -First 1
    foreach ($f in $formas.Keys) {
        $ff = $f
        $card = New-Object Windows.Controls.Border; $card.CornerRadius = 20; $card.Padding = Th '14,14,14,10'; $card.Margin = Th '0,0,12,12'; $card.Cursor = $hand; $card.Tag = @{ kind = 'shape'; shape = $f }
        $card.Background = if ($cfg.forma -eq $f) { $win.Resources['SecondaryContainer'] } else { $win.Resources['SurfaceHigh'] }
        $sp = New-Object Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Tile 64 $f $t $(if ($mask) { $mask.FullName })))
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $formas[$f]; $tb.HorizontalAlignment = 'Center'; $tb.Margin = Th '0,6,0,0'
        $tb.Foreground = $win.Resources['OnSurface']; [void]$sp.Children.Add($tb)
        $card.Child = $sp
        $card.Add_MouseLeftButtonUp($pickHandler)
        [void]$ui.ShapeList.Children.Add($card)
    }
}

# ---------------- variantes: estilo de cor, contraste, cantos ----------------
function New-Chip($label, $selected, $tag, $dots = @()) {
    $b = New-Object Windows.Controls.Border; $b.CornerRadius = 20; $b.Padding = Th '14,9,18,9'; $b.Margin = Th '0,0,10,10'; $b.Cursor = $hand; $b.Tag = $tag
    $b.Background = if ($selected) { $win.Resources['SecondaryContainer'] } else { $win.Resources['SurfaceHigh'] }
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.IsHitTestVisible = $false
    if ($selected) { $ck = New-Object Windows.Controls.TextBlock; $ck.Text = [char]0xE73E; $ck.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $ck.Margin = Th '0,1,8,0'; $ck.Foreground = $win.Resources['OnSecondaryContainer']; [void]$sp.Children.Add($ck) }
    foreach ($d in $dots) { $e = New-Object Windows.Shapes.Ellipse; $e.Width = 16; $e.Height = 16; $e.Margin = Th '0,0,4,0'; $e.Fill = Brush (Col $d); [void]$sp.Children.Add($e) }
    $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $label; $tb.Margin = Th '4,0,0,0'; $tb.VerticalAlignment = 'Center'
    $tb.Foreground = if ($selected) { $win.Resources['OnSecondaryContainer'] } else { $win.Resources['OnSurface'] }
    [void]$sp.Children.Add($tb); $b.Child = $sp
    $b.Add_MouseEnter({ $this.Opacity = 0.85 })
    $b.Add_MouseLeave({ $this.Opacity = 1.0 })
    $b.Add_MouseLeftButtonDown({ param($s,$e) $e.Handled = $true; On-Pick $s.Tag })
    $b
}
$estilos   = [ordered]@{ tonal = 'Tonal'; vibrante = 'Vibrante'; expressivo = 'Expressivo'; suave = 'Suave'; mono = 'Monocromático' }
$contrastes = [ordered]@{ padrao = 'Padrão'; medio = 'Médio'; alto = 'Alto' }
$cantosOp  = [ordered]@{ menor = 'Menor'; padrao = 'Padrão'; maior = 'Maior'; maximo = 'Máximo' }
function Cur($key, $def) { $v = $script:cfg[$key]; if ($v) { "$v" } else { $def } }
function Update-Chips {
    $s = Get-Seed
    $ui.StyleList.Children.Clear(); $ui.ContrastList.Children.Clear(); $ui.CornerList.Children.Clear()
    foreach ($e in $estilos.Keys) {
        $p = Get-Pal $s[0] $s[1] @{ estiloCor = $e }
        [void]$ui.StyleList.Children.Add((New-Chip $estilos[$e] ((Cur 'estiloCor' 'tonal') -eq $e) @{ kind = 'set'; key = 'estiloCor'; value = $e } @($p.primary, $p.secCont, $p.tertiary)))
    }
    foreach ($c in $contrastes.Keys) { [void]$ui.ContrastList.Children.Add((New-Chip $contrastes[$c] ((Cur 'contraste' 'padrao') -eq $c) @{ kind = 'set'; key = 'contraste'; value = $c })) }
    foreach ($c in $cantosOp.Keys) { [void]$ui.CornerList.Children.Add((New-Chip $cantosOp[$c] ((Cur 'cantos' 'padrao') -eq $c) @{ kind = 'set'; key = 'cantos'; value = $c })) }
    $ui.OsdSizeList.Children.Clear(); $ui.AnimList.Children.Clear(); $ui.GlassList.Children.Clear(); $ui.SearchStyleList.Children.Clear(); $ui.SearchHoverList.Children.Clear(); $ui.AppRailList.Children.Clear(); $ui.AppAnimList.Children.Clear()
    foreach ($c in ([ordered]@{ compacto = 'Compacto'; padrao = 'Padrão'; grande = 'Grande' }).GetEnumerator()) { [void]$ui.OsdSizeList.Children.Add((New-Chip $c.Value ((Cur 'tamanhoOsd' 'padrao') -eq $c.Key) @{ kind = 'set'; key = 'tamanhoOsd'; value = $c.Key })) }
    foreach ($c in ([ordered]@{ suave = 'Suave'; expressiva = 'Expressiva'; rapida = 'Rápida' }).GetEnumerator()) { [void]$ui.AnimList.Children.Add((New-Chip $c.Value ((Cur 'animacao' 'expressiva') -eq $c.Key) @{ kind = 'set'; key = 'animacao'; value = $c.Key })) }
    foreach ($c in ([ordered]@{ solido = 'Sólido Material'; fosco = 'Vidro Fosco'; acrilico = 'Acrílico Intenso' }).GetEnumerator()) { [void]$ui.GlassList.Children.Add((New-Chip $c.Value ((Cur 'estiloVidro' 'fosco') -eq $c.Key) @{ kind = 'set'; key = 'estiloVidro'; value = $c.Key })) }
    foreach ($c in ([ordered]@{ expressive = 'Material 3 Expressive'; vidro = 'Vidro Translúcido'; minimal = 'Minimal Compacto' }).GetEnumerator()) { [void]$ui.SearchStyleList.Children.Add((New-Chip $c.Value ((Cur 'estiloPesquisa' 'expressive') -eq $c.Key) @{ kind = 'set'; key = 'estiloPesquisa'; value = $c.Key })) }
    foreach ($c in ([ordered]@{ pilula = 'Pílula Monet'; borda = 'Borda Brilhante'; minimal = 'Minimal' }).GetEnumerator()) { [void]$ui.SearchHoverList.Children.Add((New-Chip $c.Value ((Cur 'hoverPesquisa' 'pilula') -eq $c.Key) @{ kind = 'set'; key = 'hoverPesquisa'; value = $c.Key })) }
    foreach ($c in ([ordered]@{ auto = 'Automática'; expandida = 'Expandida'; compacta = 'Compacta (Ícones)' }).GetEnumerator()) { [void]$ui.AppRailList.Children.Add((New-Chip $c.Value ((Cur 'estiloRail' 'auto') -eq $c.Key) @{ kind = 'set'; key = 'estiloRail'; value = $c.Key })) }
    foreach ($c in ([ordered]@{ suave = 'Preditiva Suave (260ms)'; rapida = 'Rápida (140ms)'; cinematica = 'Cinemática (400ms)'; desligada = 'Desligada' }).GetEnumerator()) { [void]$ui.AppAnimList.Children.Add((New-Chip $c.Value ((Cur 'animacaoApp' 'suave') -eq $c.Key) @{ kind = 'set'; key = 'animacaoApp'; value = $c.Key })) }
}

# ---------------- Painel da Dock & Cores individuais por app (#5) ----------------
function Update-DockPanel {
    $ui.DockSizeList.Children.Clear(); $ui.PillStyleList.Children.Clear(); $ui.DockAnimList.Children.Clear(); $ui.AutoHideSpeedList.Children.Clear(); $ui.AppColorList.Children.Clear()
    foreach ($c in ([ordered]@{ compacta = 'Compacta (52 px)'; padrao = 'Padrão (64 px)'; grande = 'Grande (72 px)' }).GetEnumerator()) {
        [void]$ui.DockSizeList.Children.Add((New-Chip $c.Value ((Cur 'tamanhoDock' 'padrao') -eq $c.Key) @{ kind = 'set'; key = 'tamanhoDock'; value = $c.Key }))
    }
    foreach ($c in ([ordered]@{ stretch = 'Esticar'; mola = 'Mola elástica'; minimal = 'Minimal' }).GetEnumerator()) {
        [void]$ui.PillStyleList.Children.Add((New-Chip $c.Value ((Cur 'estiloPilula' 'stretch') -eq $c.Key) @{ kind = 'set'; key = 'estiloPilula'; value = $c.Key }))
    }
    foreach ($c in ([ordered]@{
        slideFade = 'Deslizar + Fade (Sedoso)'
        overshoot = 'Mola Sutil (Overshoot)'
        elastic   = 'Elástico (Spring)'
        bounce    = 'Quique (Bounce)'
        fade      = 'Fade Puro'
        slide     = 'Deslizar Clássico'
        none      = 'Instantâneo'
    }).GetEnumerator()) {
        [void]$ui.DockAnimList.Children.Add((New-Chip $c.Value ((Cur 'animacaoDock' 'slideFade') -eq $c.Key) @{ kind = 'set'; key = 'animacaoDock'; value = $c.Key }))
    }
    $curFps = if ($cfg.fpsDock) { [int]$cfg.fpsDock } else { 120 }
    foreach ($fps in @(60, 120, 144)) {
        [void]$ui.AutoHideSpeedList.Children.Add((New-Chip "$fps FPS" ($curFps -eq $fps) @{ kind = 'set'; key = 'fpsDock'; value = $fps }))
    }
    foreach ($c in ([ordered]@{ rapida = 'Rápida (150ms)'; media = 'Suave (240ms)'; cinematica = 'Cinemática (360ms)' }).GetEnumerator()) {
        [void]$ui.AutoHideSpeedList.Children.Add((New-Chip $c.Value ((Cur 'velocidadeAutoOcultar' 'media') -eq $c.Key) @{ kind = 'set'; key = 'velocidadeAutoOcultar'; value = $c.Key }))
    }
    $appNames = @('Brave','Explorador de Arquivos','Discord','Spotify','Steam','WhatsApp','Claude','Hydra Neo','Windhawk','Telegram Desktop','Antigravity')
    $mPath = Join-Path $base 'manifest.json'
    if (Test-Path $mPath) {
        try {
            $mj = Get-Content $mPath -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($a in $mj.apps) { if ($appNames -notcontains $a.nome) { $appNames += $a.nome } }
        } catch { }
    }
    $customMap = @{}
    if ($cfg.coresApps) {
        if ($cfg.coresApps -is [System.Collections.IDictionary]) { $customMap = $cfg.coresApps }
        else { foreach ($pp in $cfg.coresApps.PSObject.Properties) { $customMap[$pp.Name] = $pp.Value } }
    }
    foreach ($an in ($appNames | Sort-Object -Unique)) {
        $dot = if ($customMap.ContainsKey($an)) { @($customMap[$an]) } else { @() }
        $chip = New-Chip $an ($customMap.ContainsKey($an)) @{ kind = 'appcol'; app = $an } $dot
        $chip.Add_MouseRightButtonUp({
            $nm = $this.Tag.app
            $ht = @{}
            if ($cfg.coresApps -is [hashtable]) { $ht = $cfg.coresApps }
            elseif ($cfg.coresApps) { foreach ($pp in $cfg.coresApps.PSObject.Properties) { $ht[$pp.Name] = $pp.Value } }
            if ($ht.ContainsKey($nm)) { $ht.Remove($nm); $script:cfg.coresApps = $ht; Save-Config; Update-DockPanel; Set-Status "Cor de '$nm' voltou ao padrão." }
        })
        [void]$ui.AppColorList.Children.Add($chip)
    }
}
function Edit-AppColor([string]$appName) {
    Add-Type -AssemblyName Microsoft.VisualBasic
    $cur = '#3B82F6'
    if ($cfg.coresApps) {
        if ($cfg.coresApps -is [hashtable] -and $cfg.coresApps.ContainsKey($appName)) { $cur = $cfg.coresApps[$appName] }
        elseif ($cfg.coresApps.PSObject.Properties[$appName]) { $cur = $cfg.coresApps.$appName }
    }
    $v = [Microsoft.VisualBasic.Interaction]::InputBox("Cor #HEX para o ícone '$appName' (ex: #5865F2):", 'Cor do app', $cur)
    $v = "$v".Trim()
    if (-not $v) { return }
    if ($v -notmatch '^#[0-9A-Fa-f]{6}$') { Set-Status 'Digite uma cor válida no formato #RRGGBB (ex: #5865F2).'; return }
    $ht = @{}
    if ($cfg.coresApps -is [hashtable]) { $ht = $cfg.coresApps }
    elseif ($cfg.coresApps) { foreach ($pp in $cfg.coresApps.PSObject.Properties) { $ht[$pp.Name] = $pp.Value } }
    $ht[$appName] = $v.ToUpper()
    $script:cfg.coresApps = $ht
    Save-Config; Update-DockPanel
    Set-Status "Cor de '$appName' definida para $($v.ToUpper())."
}

# ---------------- temas (predefinidos e salvos) ----------------
$temaChaves = 'modo', 'fonteCor', 'seedHue', 'seedChroma', 'estiloCor', 'contraste', 'cantos', 'forma', 'temaIcones', 'menuExpressive', 'notifExpressive', 'janelasExpressive', 'osdExpressive', 'tamanhoOsd', 'animacao', 'estiloVidro', 'tamanhoDock', 'estiloPilula', 'velocidadeAutoOcultar', 'pesquisaExpressive', 'explorerExpressive', 'extrasExpressive', 'pastasMonet', 'bloqueioMonet', 'sonsMonet', 'appsTerminal', 'appsBrave', 'appsCode', 'modoJogoAuto', 'temaAuto', 'horaEscuro', 'horaClaro', 'aplicarDestaque'
$temasDir = Join-Path $base 'temas'
$presets = [ordered]@{
    'Pixel'      = @{ estiloCor = 'tonal';      forma = 'circulo';   cantos = 'padrao'; contraste = 'padrao'; temaIcones = $true }
    'Expressive' = @{ estiloCor = 'expressivo'; forma = 'gota';      cantos = 'maximo'; contraste = 'padrao'; temaIcones = $true }
    'Pastel'     = @{ estiloCor = 'suave';      forma = 'circulo';   cantos = 'maior';  contraste = 'padrao'; temaIcones = $true }
    'Minimal'    = @{ estiloCor = 'mono';       forma = 'quadrado';  cantos = 'menor';  contraste = 'medio';  temaIcones = $true }
    'Vibrante'   = @{ estiloCor = 'vibrante';   forma = 'squircle';  cantos = 'padrao'; contraste = 'medio';  temaIcones = $true }
    'Cores dos apps' = @{ estiloCor = 'tonal';  forma = 'squircle';  cantos = 'padrao'; contraste = 'padrao'; temaIcones = $false }
}
function New-ThemeCard($name, $data, $saved) {
    $s = Get-Seed
    $hue = if ($data.fonteCor -eq 'manual' -and $null -ne $data.seedHue) { [double]$data.seedHue } else { $s[0] }
    $chr = if ($data.fonteCor -eq 'manual' -and $null -ne $data.seedChroma) { [double]$data.seedChroma } else { $s[1] }
    $over = @{}; foreach ($k in $data.Keys) { $over[$k] = $data[$k] }
    $p = Get-Pal $hue $chr $over
    $card = New-Object Windows.Controls.Border; $card.CornerRadius = 22; $card.Padding = Th '12,12,12,10'; $card.Margin = Th '0,0,12,12'; $card.Cursor = $hand; $card.Width = 150
    $card.Background = $win.Resources['SurfaceHigh']; $card.Tag = @{ kind = 'theme'; data = $data; name = $name; saved = $saved }
    $sp = New-Object Windows.Controls.StackPanel
    $row = New-Object Windows.Controls.StackPanel; $row.Orientation = 'Horizontal'; $row.HorizontalAlignment = 'Center'
    $tones = @{ tile = (Col $p.tile); ink = (Col $p.ink); soft = (Col $p.soft) }
    $forma = if ($data.forma) { $data.forma } else { $cfg.forma }
    $masks = @(Get-ChildItem $cache -Filter *.png -ErrorAction SilentlyContinue | Select-Object -First 3)
    $old = $cfg.temaIcones; if ($null -ne $data.temaIcones) { $script:cfg.temaIcones = $data.temaIcones }
    foreach ($m in $masks) { [void]$row.Children.Add((New-Tile 34 $forma $tones $m.FullName)) }
    $script:cfg.temaIcones = $old
    [void]$sp.Children.Add($row)
    $dots = New-Object Windows.Controls.StackPanel; $dots.Orientation = 'Horizontal'; $dots.HorizontalAlignment = 'Center'; $dots.Margin = Th '0,8,0,0'
    foreach ($c in $p.primary, $p.secCont, $p.tertiary) { $e = New-Object Windows.Shapes.Ellipse; $e.Width = 14; $e.Height = 14; $e.Margin = Th '2,0,2,0'; $e.Fill = Brush (Col $c); [void]$dots.Children.Add($e) }
    [void]$sp.Children.Add($dots)
    $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $name; $tb.HorizontalAlignment = 'Center'; $tb.Margin = Th '0,6,0,0'; $tb.TextTrimming = 'CharacterEllipsis'
    $tb.Foreground = $win.Resources['OnSurface']; [void]$sp.Children.Add($tb)
    $card.Child = $sp
    $card.Add_MouseLeftButtonUp($pickHandler)
    if ($saved) { $card.Add_MouseRightButtonUp({ Remove-Theme $this.Tag.name }) }
    $card
}
function Update-Themes {
    $ui.PresetList.Children.Clear(); $ui.SavedList.Children.Clear()
    foreach ($n in $presets.Keys) { [void]$ui.PresetList.Children.Add((New-ThemeCard $n $presets[$n] $false)) }
    if (Test-Path $temasDir) {
        foreach ($f in Get-ChildItem $temasDir -Filter *.json) {
            try { $j = Get-Content $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { continue }
            $d = @{}; foreach ($p in $j.PSObject.Properties) { $d[$p.Name] = $p.Value }
            [void]$ui.SavedList.Children.Add((New-ThemeCard $f.BaseName $d $true))
        }
    }
    if ($ui.SavedList.Children.Count -eq 0) {
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Nenhum tema salvo ainda.'; $tb.Margin = Th '4,0,0,0'; $tb.Foreground = $win.Resources['OnSurfaceVar']
        [void]$ui.SavedList.Children.Add($tb)
    }
}
function Apply-Theme($data) {
    foreach ($k in $data.Keys) { $script:cfg[$k] = $data[$k] }
    $ui.SwDark.IsChecked = ($cfg.modo -eq 'escuro'); $ui.SwAccent.IsChecked = [bool]$cfg.aplicarDestaque; $ui.SwThemed.IsChecked = [bool]$cfg.temaIcones
    Sync-Switches
    Save-Config; Refresh-All
}
function Save-Theme {
    Add-Type -AssemblyName Microsoft.VisualBasic
    $n = [Microsoft.VisualBasic.Interaction]::InputBox('Nome do tema:', 'Salvar tema', "Meu tema $((Get-Date).ToString('dd-MM HH.mm'))")
    $n = ($n -replace '[\\/:*?"<>|]', '').Trim()
    if (-not $n) { return }
    New-Item -ItemType Directory -Force $temasDir | Out-Null
    $d = [ordered]@{}; foreach ($k in $temaChaves) { if ($cfg.Contains($k)) { $d[$k] = $cfg[$k] } }
    $d | ConvertTo-Json | Set-Content (Join-Path $temasDir "$n.json") -Encoding UTF8
    Set-Status "Tema '$n' salvo."; Update-Themes
}
function Export-Theme {
    $dlg = New-Object System.Windows.Forms.SaveFileDialog; $dlg.Filter = 'Tema (*.json)|*.json'; $dlg.FileName = 'Meu tema.json'; $dlg.Title = 'Exportar tema atual'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $d = [ordered]@{}; foreach ($k in $temaChaves) { if ($cfg.Contains($k)) { $d[$k] = $cfg[$k] } }
    $d | ConvertTo-Json | Set-Content $dlg.FileName -Encoding UTF8; Set-Status "Tema exportado para $($dlg.FileName)."
}
function Import-Theme {
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Perfil Lumina ou Tema (*.lumina;*.zip;*.json)|*.lumina;*.zip;*.json'
    $dlg.Title = 'Importar perfil completo (.lumina) ou tema (.json)'
    $dlg.Multiselect = $true
    if ($dlg.ShowDialog() -ne 'OK') { return }
    New-Item -ItemType Directory -Force $temasDir | Out-Null
    $n = 0; $profApplied = $false
    foreach ($p in $dlg.FileNames) {
        $ext = [IO.Path]::GetExtension($p).ToLowerInvariant()
        if ($ext -in @('.lumina', '.zip')) {
            try {
                $imp = Import-FullThemePackage $p $temaChaves
                if ($imp -and $imp.Count -gt 0) {
                    Apply-Theme $imp
                    if ($imp.Contains('audioFx') -and $imp.audioFx) { try { [void](Apply-AudioFxDsp $imp.audioFx) } catch {} }
                    $profApplied = $true; $n++
                }
            } catch { Set-Status "Erro ao importar perfil: $($_.Exception.Message)" }
            continue
        }
        try { $j = Get-Content $p -Raw -Encoding UTF8 | ConvertFrom-Json } catch { continue }
        $d = [ordered]@{}; foreach ($pp in $j.PSObject.Properties) { if ($temaChaves -contains $pp.Name) { $d[$pp.Name] = $pp.Value } }
        if ($d.Count -eq 0) { continue }
        $d | ConvertTo-Json | Set-Content (Join-Path $temasDir ([IO.Path]::GetFileName($p))) -Encoding UTF8; $n++
    }
    Update-Themes
    if ($profApplied) { Show-AppliedStatus 'Perfil completo (.lumina) importado e aplicado!' }
    else { Set-Status "$n tema(s) importado(s) para 'Meus temas'." }
}
function Remove-Theme($name) {
    $r = [Windows.MessageBox]::Show("Apagar o tema '$name'?", 'Apagar tema', 'YesNo', 'Question')
    if ($r -eq 'Yes') { Remove-Item (Join-Path $temasDir "$name.json") -Force -ErrorAction SilentlyContinue; Update-Themes }
}

# ---------------- papéis de parede ----------------
# ---------------- Motor Nativo de Preview GIF Animado (Composição Completa GDI+ sem cintilação + velocidade real) ----------------
$script:gifSlots = New-Object System.Collections.Generic.List[object]
$script:gifFrameCache = @{}
$script:gifTimer = New-Object Windows.Threading.DispatcherTimer
$script:gifTimer.Interval = [TimeSpan]::FromMilliseconds(45)
$script:gifTimer.Add_Tick({
    if ($ui.PageWall.Visibility -ne 'Visible') { return }
    $now = [Environment]::TickCount
    foreach ($slot in $script:gifSlots) {
        if (-not $slot.Image -or $slot.Frames.Count -le 1) { continue }
        if (($now - $slot.LastTick) -ge $slot.Delays[$slot.Index]) {
            $slot.Index = ($slot.Index + 1) % $slot.Frames.Count
            $slot.Image.Source = $slot.Frames[$slot.Index]
            $slot.LastTick = $now
        }
    }
})

function Get-DecodedGif([string]$gifPath) {
    if ($script:gifFrameCache.ContainsKey($gifPath)) { return $script:gifFrameCache[$gifPath] }
    $ms = $null; $gImg = $null
    try {
        $bytes = [IO.File]::ReadAllBytes($gifPath)
        $ms = New-Object IO.MemoryStream(,$bytes)
        $gImg = [System.Drawing.Image]::FromStream($ms)
        $dim = [System.Drawing.Imaging.FrameDimension]::Time
        $totalFrames = $gImg.GetFrameCount($dim)
        if ($totalFrames -le 0) { return $null }

        # Lê os tempos reais de cada frame (PropertyId 0x5100 = FrameDelay em centésimos de segundo)
        $delayBytes = $null
        try { $delayBytes = $gImg.GetPropertyItem(0x5100).Value } catch {}

        # Escala limpa para miniatura (max 240px de largura) mantendo proporção e composição completa sem flicker
        $tw = [Math]::Min(240, [Math]::Max(64, $gImg.Width))
        $th = [Math]::Max(36, [int][Math]::Round($gImg.Height * ($tw / [double]$gImg.Width)))

        $frames = New-Object System.Collections.Generic.List[object]
        $delays = New-Object System.Collections.Generic.List[int]
        $maxFrames = [Math]::Min($totalFrames, 36)
        $stride = if ($totalFrames -gt $maxFrames) { [double]$totalFrames / $maxFrames } else { 1.0 }

        for ($k = 0; $k -lt $maxFrames; $k++) {
            $fi = [int][Math]::Floor($k * $stride)
            if ($fi -ge $totalFrames) { $fi = $totalFrames - 1 }
            [void]$gImg.SelectActiveFrame($dim, $fi)

            # Compõe o frame inteiro sobre um fundo escuro limpo (elimina qualquer quadro preto/delta transparente!)
            $bmp = New-Object System.Drawing.Bitmap($tw, $th, [System.Drawing.Imaging.PixelFormat]::Format32bppPArgb)
            $gr = [System.Drawing.Graphics]::FromImage($bmp)
            $gr.Clear([System.Drawing.Color]::FromArgb(255, 16, 16, 22))
            $gr.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBilinear
            $gr.DrawImage($gImg, 0, 0, $tw, $th)
            $gr.Dispose()

            $rect = New-Object System.Drawing.Rectangle(0, 0, $tw, $th)
            $bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppPArgb)
            try {
                $bs = [Windows.Media.Imaging.BitmapSource]::Create($tw, $th, 96, 96, [Windows.Media.PixelFormats]::Pbgra32, $null, $bd.Scan0, ($bd.Stride * $th), $bd.Stride)
                $bs.Freeze()
                $frames.Add($bs)
            } finally {
                $bmp.UnlockBits($bd)
                $bmp.Dispose()
            }

            $dMs = 100
            if ($delayBytes -and (($fi * 4 + 3) -lt $delayBytes.Length)) {
                $cs = [BitConverter]::ToInt32($delayBytes, $fi * 4)
                $dMs = $cs * 10
                if ($dMs -le 20) { $dMs = 100 } # padrão de navegadores para GIFs com delay 0
            }
            if ($stride -gt 1.0) { $dMs = [int][Math]::Round($dMs * $stride) }
            if ($dMs -lt 80)  { $dMs = 80 }
            if ($dMs -gt 500) { $dMs = 500 }
            $delays.Add($dMs)
        }

        $entry = @{ Frames = $frames.ToArray(); Delays = $delays.ToArray() }
        $script:gifFrameCache[$gifPath] = $entry
        return $entry
    } catch { return $null }
    finally {
        if ($gImg) { $gImg.Dispose() }
        if ($ms)   { $ms.Dispose() }
    }
}

function Register-AnimatedGif($imgCtrl, [string]$gifPath, [string]$group = 'wall') {
    $data = Get-DecodedGif $gifPath
    if (-not $data -or $data.Frames.Count -eq 0) { return $false }
    $imgCtrl.Source = $data.Frames[0]
    if ($data.Frames.Count -gt 1) {
        $script:gifSlots.Add([pscustomobject]@{
            Group    = $group
            Image    = $imgCtrl
            Frames   = $data.Frames
            Delays   = $data.Delays
            Index    = 0
            LastTick = [Environment]::TickCount
        })
        if (-not $script:gifTimer.IsEnabled) { $script:gifTimer.Start() }
    }
    return $true
}

function Clear-AnimatedGifGroup([string]$group) {
    for ($i = $script:gifSlots.Count - 1; $i -ge 0; $i--) {
        if ($script:gifSlots[$i].Group -eq $group) { $script:gifSlots.RemoveAt($i) }
    }
}

function New-WallCard($title, $imgPath, $tag, $selected) {
    $card = New-Object Windows.Controls.Border; $card.Width = 184; $card.Margin = Th '0,0,12,12'; $card.CornerRadius = 18; $card.Cursor = $hand; $card.Tag = $tag
    $card.Background = if ($selected) { $win.Resources['SecondaryContainer'] } else { $win.Resources['SurfaceHigh'] }
    $card.Padding = Th 6
    $sp = New-Object Windows.Controls.StackPanel
    $ib = New-Object Windows.Controls.Border; $ib.Height = 104; $ib.CornerRadius = 14; $ib.Background = $win.Resources['Surface']; $ib.ClipToBounds = $true
    if ($imgPath -and (Test-Path $imgPath)) {
        $isGif = ([IO.Path]::GetExtension($imgPath).ToLowerInvariant() -eq '.gif')
        try {
            $thumbPath = Get-CachedThumb $imgPath 260
            $bi = New-Object Windows.Media.Imaging.BitmapImage
            $bi.BeginInit(); $bi.UriSource = [Uri]$thumbPath; $bi.DecodePixelWidth = 260; $bi.CacheOption = 'OnLoad'; $bi.EndInit(); $bi.Freeze()

            if ($isGif) {
                # Zero lag na abertura: carrega estático instantâneo e anima suavemente ao passar o mouse (hover-to-animate)!
                $im = New-Object Windows.Controls.Image
                $im.Stretch = 'UniformToFill'
                $im.Source = $bi
                [Windows.Media.RenderOptions]::SetBitmapScalingMode($im, 'HighQuality')
                $gWrap = New-Object Windows.Controls.Grid
                [void]$gWrap.Children.Add($im)
                $gb = New-Object Windows.Controls.Border; $gb.CornerRadius = New-Object Windows.CornerRadius(6); $gb.Padding = Th '5,1,5,1'; $gb.Margin = Th 5
                $gb.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(175, 16, 16, 22))
                $gb.HorizontalAlignment = 'Right'; $gb.VerticalAlignment = 'Bottom'
                $gt = New-Object Windows.Controls.TextBlock; $gt.Text = 'GIF'; $gt.FontSize = 9.5; $gt.FontWeight = 'Bold'; $gt.Foreground = $win.Resources['Primary']
                $gb.Child = $gt
                [void]$gWrap.Children.Add($gb)
                $ib.Child = $gWrap

                $ib.Tag = @{ img = $im; gif = $imgPath; staticBmp = $bi }
                $ib.Add_MouseEnter({
                    $d = $this.Tag
                    Clear-AnimatedGifGroup 'hover'
                    [void](Register-AnimatedGif $d.img $d.gif 'hover')
                })
                $ib.Add_MouseLeave({
                    $d = $this.Tag
                    Clear-AnimatedGifGroup 'hover'
                    $d.img.Source = $d.staticBmp
                })
            } else {
                $br = New-Object Windows.Media.ImageBrush $bi; $br.Stretch = 'UniformToFill'; $ib.Background = $br
            }
        } catch { }
    }
    [void]$sp.Children.Add($ib)
    $botRow = New-Object Windows.Controls.Grid; $botRow.Margin = Th '6,6,4,2'
    $cA = New-Object Windows.Controls.ColumnDefinition; $cA.Width = New-Object Windows.GridLength(1, [Windows.GridUnitType]::Star)
    $cB = New-Object Windows.Controls.ColumnDefinition; $cB.Width = [Windows.GridLength]::Auto
    [void]$botRow.ColumnDefinitions.Add($cA); [void]$botRow.ColumnDefinitions.Add($cB)
    $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $title; $tb.TextTrimming = 'CharacterEllipsis'; $tb.FontSize = 12.5; $tb.VerticalAlignment = 'Center'
    $tb.Foreground = $win.Resources['OnSurface']; [Windows.Controls.Grid]::SetColumn($tb, 0); [void]$botRow.Children.Add($tb)

    # Estrela de Favorito clicável em cada papel de parede
    $favArr = @(); if ($cfg.wallFavoritos) { $favArr = @($cfg.wallFavoritos) }
    $isFav = ($favArr -contains $tag.path)
    $star = New-Object Windows.Controls.TextBlock; $star.Text = if ($isFav) { '★' } else { '☆' }; $star.FontSize = 14; $star.Margin = Th '4,0,2,0'; $star.Cursor = $hand; $star.VerticalAlignment = 'Center'
    $star.Foreground = if ($isFav) { $win.Resources['Primary'] } else { $win.Resources['OnSurfaceVar'] }
    $star.ToolTip = 'Favoritar / desfavoritar papel de parede'
    $star.Tag = $tag.path
    $star.Add_MouseLeftButtonUp({
        param($s, $e); $e.Handled = $true
        $p = [string]$s.Tag
        $curFavs = New-Object System.Collections.Generic.List[string]
        if ($script:cfg.wallFavoritos) { foreach ($x in @($script:cfg.wallFavoritos)) { if ($x) { $curFavs.Add("$x") } } }
        if ($curFavs.Contains($p)) {
            [void]$curFavs.Remove($p); $s.Text = '☆'; $s.Foreground = $win.Resources['OnSurfaceVar']
            Show-AppliedStatus 'Removido dos favoritos'
        } else {
            $curFavs.Add($p); $s.Text = '★'; $s.Foreground = $win.Resources['Primary']
            Show-AppliedStatus 'Adicionado aos ★ Favoritos!'
        }
        Set-CfgSafe 'wallFavoritos' $curFavs.ToArray()
        Save-Config
    })
    [Windows.Controls.Grid]::SetColumn($star, 1); [void]$botRow.Children.Add($star)
    [void]$sp.Children.Add($botRow)

    $card.BorderThickness = New-Object Windows.Thickness($(if ($selected) { 1.5 } else { 1 }))
    $card.BorderBrush = if ($selected) { $win.Resources['Primary'] } else { $win.Resources['Outline'] }
    $card.Add_MouseEnter({ $this.BorderBrush = $win.Resources['Primary'] })
    $card.Add_MouseLeave({ if ($this.Tag.path -ne $script:curWE) { $this.BorderBrush = $win.Resources['Outline'] } })
    $card.Child = $sp
    $card.Add_MouseLeftButtonUp($pickHandler)
    $card
}
function Set-WEWallpaper($proj) {
    if (-not $script:weDir) { $script:weDir = Resolve-WallpaperEngineDir }
    if (-not $script:weExe -and $script:weDir) {
        $script:weExe = @('wallpaper64.exe', 'wallpaper32.exe') | ForEach-Object { Join-Path $script:weDir $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1
    }
    if (-not $script:weExe) { Set-Status 'Wallpaper Engine não encontrado.'; return }
    Start-Process $script:weExe -ArgumentList '-control', 'openWallpaper', '-file', "`"$proj`"" -WindowStyle Hidden
    $script:curWE = $proj
    $script:cfg.fontePapel = 'we'; $script:cfg.weArquivo = $proj
    if (-not $script:cfg.fonteCor) { $script:cfg.fonteCor = 'auto' }
    if (Test-IsPulseLyricsWallpaper $proj) { Ensure-KineticBridgeRunning }
    Save-Config
    Update-WallPerf
    $script:later.Start()
}
function Set-StaticWallpaper($path) {
    $script:curWE = ''
    $script:cfg.weArquivo = ''
    if ($weExe -and (Get-Process wallpaper32, wallpaper64 -ErrorAction SilentlyContinue)) {
        Start-Process $weExe -ArgumentList '-control', 'closeWallpaper' -Wait
    }
    Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Wallpapers' -Name BackgroundType -Value 0 -ErrorAction SilentlyContinue
    [void][EstiloWin]::SystemParametersInfo(0x14, 0, $path, 3)
    $script:cfg.fontePapel = 'windows'; $script:cfg.fonteCor = 'auto'
    Save-Config; Update-WallPerf; Refresh-All
}
function Load-Walls {
    Clear-AnimatedGifGroup 'wall'
    $ui.WEList.Children.Clear(); $ui.StaticList.Children.Clear()
    $script:curWE = Get-WECurrent
    $weItems = @(Get-WEList | Sort-Object Title)
    if (-not $weItems) {
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Nenhum papel de parede do Wallpaper Engine encontrado.'; $tb.Foreground = $win.Resources['OnSurfaceVar']
        [void]$ui.WEList.Children.Add($tb)
    }
    $script:queue = New-Object System.Collections.Queue
    foreach ($w in $weItems) { $queue.Enqueue(@{ kind = 'we'; item = $w }) }
    foreach ($f in Get-StaticList) { $queue.Enqueue(@{ kind = 'img'; item = $f }) }
    # carrega aos poucos para a janela não travar
    $script:loader.Start()
}
$loader = New-Object Windows.Threading.DispatcherTimer; $loader.Interval = [TimeSpan]::FromMilliseconds(10)
$loader.Add_Tick({
        for ($n = 0; $n -lt 4 -and $queue.Count -gt 0; $n++) {
            $q = $queue.Dequeue()
            if ($q.kind -eq 'we') {
                $w = $q.item; $proj = $w.Project
                $sel = ($cfg.fontePapel -ne 'windows') -and $script:curWE -and ($w.File -eq $script:curWE)
                [void]$ui.WEList.Children.Add((New-WallCard $w.Title $w.Preview @{ kind = 'we'; path = $proj } $sel))
            } else {
                $f = $q.item; $p = $f.FullName
                [void]$ui.StaticList.Children.Add((New-WallCard $f.BaseName $p @{ kind = 'img'; path = $p } $false))
            }
        }
        if ($queue.Count -eq 0) { $script:loader.Stop() }
})
$later = New-Object Windows.Threading.DispatcherTimer; $later.Interval = [TimeSpan]::FromSeconds(2)
$later.Add_Tick({ $script:later.Stop(); Refresh-All })

# ---------------- eventos + navegação preditiva Material 3 Expressive ----------------
$tabs = [ordered]@{ TabWall = 'PageWall'; TabColor = 'PageColor'; TabIcons = 'PageIcons'; TabUi = 'PageUi'; TabAudio = 'PageAudio'; TabCare = 'PageCare'; TabWindhawk = 'PageWindhawk'; TabFont = 'PageFont'; TabThemes = 'PageThemes'; TabFix = 'PageFix'; TabDeps = 'PageDeps' }
$tabOrder = @($tabs.Keys)
$script:lastTabIdx = 0

function Animate-PageIn($el, [int]$dir) {
    $animMode = Cur 'animacaoApp' 'suave'
    $el.BeginAnimation([Windows.UIElement]::OpacityProperty, $null)
    if ($animMode -eq 'desligada') {
        $el.RenderTransform = $null; $el.Opacity = 1.0; return
    }
    $ms = switch ($animMode) { 'rapida' { 140 } 'cinematica' { 400 } default { 260 } }
    $el.RenderTransformOrigin = New-Object Windows.Point 0.5, 0.5
    $tg = New-Object Windows.Media.TransformGroup
    $sc = New-Object Windows.Media.ScaleTransform 0.985, 0.985
    $tr = New-Object Windows.Media.TranslateTransform 0, ($dir * 26.0)
    $tg.Children.Add($sc); $tg.Children.Add($tr)
    $el.RenderTransform = $tg
    $el.Opacity = 0.0

    $ease = New-Object Windows.Media.Animation.QuinticEase
    $ease.EasingMode = 'EaseOut'
    $dur = [Windows.Duration]([TimeSpan]::FromMilliseconds($ms))

    $aOp = New-Object Windows.Media.Animation.DoubleAnimation(0.0, 1.0, $dur); $aOp.EasingFunction = $ease
    $aY  = New-Object Windows.Media.Animation.DoubleAnimation(($dir * 26.0), 0.0, $dur); $aY.EasingFunction = $ease
    $aSx = New-Object Windows.Media.Animation.DoubleAnimation(0.985, 1.0, $dur); $aSx.EasingFunction = $ease
    $aSy = New-Object Windows.Media.Animation.DoubleAnimation(0.985, 1.0, $dur); $aSy.EasingFunction = $ease

    $el.BeginAnimation([Windows.UIElement]::OpacityProperty, $aOp)
    $tr.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $aY)
    $sc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $aSx)
    $sc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $aSy)
}

$tabHandler = {
    $newIdx = [array]::IndexOf($tabOrder, $this.Name)
    $dir = if ($newIdx -ge $script:lastTabIdx) { 1 } else { -1 }
    $script:lastTabIdx = $newIdx
    $script:activeTabName = $this.Name
    foreach ($k in $tabs.Keys) {
        $page = $ui[$tabs[$k]]
        if ($ui[$k].IsChecked) {
            $page.Visibility = 'Visible'
            Animate-PageIn $page $dir
        } else {
            $page.Visibility = 'Collapsed'
        }
    }
    # Popula imediatamente os elementos leves da aba aberta (corrige closure do PowerShell 5.1)
    switch ($script:activeTabName) {
        'TabWall'   { Update-WallPerf; Update-WEWinConfig }
        'TabColor'  { Update-Swatches; Update-Chips }
        'TabIcons'  { Update-Shapes; Update-DockPanel }
        'TabUi'     { Update-Chips; Update-Auto }
        'TabAudio'  { Update-AudioTab }
        'TabCare'     { Update-CareTabAsync }
        'TabWindhawk' { Update-WindhawkTab }
        'TabFont'     { Update-Cursors; if ($ui.FontList.Items.Count -eq 0) { $win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action]{ Load-Fonts }) | Out-Null } }
        'TabThemes' { Update-Themes; $win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action]{ Update-Backups }) | Out-Null }
        'TabFix'    { Update-FixTab }
        'TabDeps'   { Update-DepsTab }
    }
}
foreach ($k in $tabs.Keys) { $ui[$k].Add_Checked($tabHandler) }

$ui.SwDark.IsChecked   = ($cfg.modo -eq 'escuro')
$ui.SwAccent.IsChecked = [bool]$cfg.aplicarDestaque
$ui.SwThemed.IsChecked = [bool]$cfg.temaIcones
# liga/desliga de cada parte da interface (switch -> chave do config.json)
$swMap = [ordered]@{ SwMenu = 'menuExpressive'; SwNotif = 'notifExpressive'; SwWin = 'janelasExpressive'; SwOsd = 'osdExpressive'
                     SwSearch = 'pesquisaExpressive'; SwHideSearchBanner = 'ocultarAvisoPesquisa'; SwShowPreview = 'mostrarPreviaApp'; SwExplorer = 'explorerExpressive'; SwExtras = 'extrasExpressive'; SwFolders = 'pastasMonet'; SwLock = 'bloqueioMonet'
                     SwSounds = 'sonsMonet'; SwTerminal = 'appsTerminal'; SwBrave = 'appsBrave'; SwCode = 'appsCode'; SwGame = 'modoJogoAuto' }
function Sync-Switches { foreach ($s in $swMap.Keys) { $ui[$s].IsChecked = ($cfg[$swMap[$s]] -ne $false) } }
foreach ($s in $swMap.Keys) { $ui[$s].Add_Click({ $script:cfg[$swMap[$this.Name]] = [bool]$this.IsChecked; Save-Config; if ($this.Name -eq 'SwShowPreview') { Update-Preview; Update-ResponsiveLayout } }) }
Sync-Switches
$ui.BtnSaveTheme.Add_Click({ Save-Theme })
$ui.BtnExport.Add_Click({ Export-Theme })
$ui.BtnImport.Add_Click({ Import-Theme })

# tema escuro automático
function Update-Auto {
    $ui.AutoList.Children.Clear()
    foreach ($c in ([ordered]@{ desligado = 'Desligado'; horario = 'Por horário' }).GetEnumerator()) {
        [void]$ui.AutoList.Children.Add((New-Chip $c.Value ((Cur 'temaAuto' 'desligado') -eq $c.Key) @{ kind = 'set'; key = 'temaAuto'; value = $c.Key }))
    }
    $ui.AutoHours.Visibility = if ($cfg.temaAuto -eq 'horario') { 'Visible' } else { 'Collapsed' }
    $ui.TxtDark.Text = '{0:00}:00' -f [int]$(if ($null -ne $cfg.horaEscuro) { $cfg.horaEscuro } else { 19 })
    $ui.TxtLight.Text = '{0:00}:00' -f [int]$(if ($null -ne $cfg.horaClaro) { $cfg.horaClaro } else { 7 })
}
function Step-Hour($key, $d, $def) { $v = if ($null -ne $cfg[$key]) { [int]$cfg[$key] } else { $def }; $script:cfg[$key] = ($v + $d + 24) % 24; Save-Config; Update-Auto }
$ui.BtnDarkMinus.Add_Click({ Step-Hour 'horaEscuro' -1 19 }); $ui.BtnDarkPlus.Add_Click({ Step-Hour 'horaEscuro' 1 19 })
$ui.BtnLightMinus.Add_Click({ Step-Hour 'horaClaro' -1 7 }); $ui.BtnLightPlus.Add_Click({ Step-Hour 'horaClaro' 1 7 })

# ---------------- fonte ----------------
$script:fontNames = $null
function Load-Fonts {
    if (-not $script:fontNames) { $script:fontNames = @([Windows.Media.Fonts]::SystemFontFamilies | ForEach-Object { $_.Source } | Where-Object { $_ -notmatch '^(Segoe (Fluent|MDL2|UI Emoji|UI Symbol)|Marlett|Wingdings|Webdings|Symbol)' } | Sort-Object -Unique) }
    $q = $ui.FontSearch.Text.Trim()
    $ui.FontList.Items.Clear()
    $first = New-Object Windows.Controls.TextBlock; $first.Text = 'Padrão do Windows (Segoe UI)'; $first.FontSize = 15; $first.Tag = ''; $first.Foreground = $win.Resources['OnSurface']
    if (-not $q) { [void]$ui.FontList.Items.Add($first) }
    foreach ($n in $script:fontNames) {
        if ($q -and $n -notlike "*$q*") { continue }
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $n; $tb.FontFamily = New-Object Windows.Media.FontFamily $n; $tb.FontSize = 15; $tb.Tag = $n
        $tb.Foreground = $win.Resources['OnSurface']; [void]$ui.FontList.Items.Add($tb)
        if ($n -eq $cfg.fonte) { $ui.FontList.SelectedItem = $tb }
    }
    $ui.FontCurrent.Text = 'Em uso: ' + $(if ($cfg.fonte) { $cfg.fonte } else { 'Segoe UI (padrão)' })
}
$ui.FontSearch.Add_TextChanged({ $ui.FontSearchHint.Visibility = if ($ui.FontSearch.Text) { 'Collapsed' } else { 'Visible' }; Load-Fonts })
$ui.FontList.Add_SelectionChanged({
    $it = $ui.FontList.SelectedItem; if (-not $it) { return }
    $ui.FontPreview.FontFamily = if ($it.Tag) { New-Object Windows.Media.FontFamily $it.Tag } else { New-Object Windows.Media.FontFamily 'Segoe UI Variable Display, Segoe UI' }
    Show-ContextPreview 'fonte' $(if ($it.Tag) { [string]$it.Tag } else { 'Segoe UI' })
})
$ui.BtnApplyFont.Add_Click({
    $it = $ui.FontList.SelectedItem; if (-not $it) { Set-Status 'Escolha uma fonte na lista.'; return }
    $script:cfg.fonte = [string]$it.Tag; Save-Config; Load-Fonts
    Set-Status $(if ($cfg.fonte) { "Fonte '$($cfg.fonte)' aplicada. Saia e entre na conta para valer em tudo." } else { 'Segoe UI restaurada. Saia e entre na conta para valer em tudo.' })
})
$ui.BtnInstallFont.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Fontes ou pacote|*.ttf;*.otf;*.ttc;*.zip'; $dlg.Title = 'Instalar fonte'; $dlg.Multiselect = $true
    if ($dlg.ShowDialog() -ne 'OK') { return }
    try {
        $fams = foreach ($p in $dlg.FileNames) { Install-FontFiles $p }
        $script:fontNames = @($script:fontNames + $fams | Sort-Object -Unique)
        Load-Fonts; Set-Status "Instalada: $(($fams | Select-Object -Unique) -join ', '). Escolha na lista e toque em 'Usar esta fonte'."
    } catch { Set-Status "Não deu para instalar: $($_.Exception.Message)" }
})

# ---------------- cursor ----------------
function Update-Cursors {
    $ui.CursorList.Children.Clear()
    $atual = Get-CurrentCursorScheme
    $padrao = New-Chip 'Padrão do Windows' ($atual -in 'Windows Default', 'Padrão do Windows', '') @{ kind = 'cursor'; name = '' }
    [void]$ui.CursorList.Children.Add($padrao)
    foreach ($n in Get-CursorSchemes) {
        $c = New-Chip $n ($n -eq $atual) @{ kind = 'cursor'; name = $n }
        $c.Add_MouseRightButtonUp({
            $n = $this.Tag.name
            if ([Windows.MessageBox]::Show("Apagar o cursor '$n'?", 'Apagar cursor', 'YesNo', 'Question') -eq 'Yes') { Remove-CursorScheme $n; Update-Cursors }
        })
        [void]$ui.CursorList.Children.Add($c)
    }
}
function Install-Cursor($p) {
    try { $r = Install-CursorPack $p; Set-CursorScheme $r.name; Update-Cursors; Set-Status "Cursor '$($r.name)' instalado e aplicado ($($r.count) ponteiros)." }
    catch { Set-Status "Não deu para instalar o cursor: $($_.Exception.Message)" }
}
$ui.BtnInstallCursor.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Pacote de cursor|*.zip;*.rar;*.7z;*.inf;*.cur;*.ani'; $dlg.Title = 'Instalar cursor'
    if ($dlg.ShowDialog() -eq 'OK') { Install-Cursor $dlg.FileName }
})
$ui.BtnCursorFolder.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog; $dlg.Description = 'Pasta com os arquivos .cur/.ani (e o install.inf, se tiver)'
    if ($dlg.ShowDialog() -eq 'OK') { Install-Cursor $dlg.SelectedPath }
})
$ui.SwDark.Add_Click({   $script:cfg.modo = if ($ui.SwDark.IsChecked) { 'escuro' } else { 'claro' }; Save-Config; Refresh-All })
$ui.SwAccent.Add_Click({ $script:cfg.aplicarDestaque = [bool]$ui.SwAccent.IsChecked; Save-Config })
$ui.SwThemed.Add_Click({ $script:cfg.temaIcones = [bool]$ui.SwThemed.IsChecked; Save-Config; Refresh-All })
$ui.BtnAddImg.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Imagens|*.jpg;*.jpeg;*.png;*.bmp'; $dlg.Title = 'Escolher papel de parede'
    if ($dlg.ShowDialog() -eq 'OK') {
        $script:cfg.imagensExtras = @($cfg.imagensExtras) + $dlg.FileName | Select-Object -Unique
        Set-StaticWallpaper $dlg.FileName; Load-Walls
    }
})

function Get-KineticPerfProfile {
    try {
        if ($weDir -and (Test-Path (Join-Path $weDir 'config.json'))) {
            $raw = [IO.File]::ReadAllText((Join-Path $weDir 'config.json'))
            $m = [regex]::Match($raw, '"perfprofile"\s*:\s*"([^"]+)"')
            if ($m.Success) { return $m.Groups[1].Value }
        }
    } catch { }
    'balanced'
}
function Test-KineticLyricsActive {
    if ($cfg.fontePapel -in @('windows', 'estatico')) { return $false }
    $cur = if ($script:curWE) { "$($script:curWE)" } else { "$(Get-WECurrent)" }
    if ($cur) { return (Test-IsPulseLyricsWallpaper $cur) }
    if ($cfg.weArquivo) { return (Test-IsPulseLyricsWallpaper "$($cfg.weArquivo)") }
    return $false
}
function Update-WallPerf {
    # Carrega preview GIF animado do card recomendado PulseLyrics
    if (-not $script:pulseGifBound) {
        $covCands = @()
        if ($script:weDir) { $covCands += (Join-Path $script:weDir 'projects\myprojects\kinetic_lyrics_ytm\preview.gif') }
        $covCands += @(
            'C:\ProgramData\MonetIconPack\extras\kinetic-lyrics-ytm\preview.gif',
            'C:\Program Files (x86)\Steam\steamapps\common\wallpaper_engine\projects\myprojects\kinetic_lyrics_ytm\preview.gif'
        )
        $cov = $covCands | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
        if ($cov) {
            try {
                if (Register-AnimatedGif $ui.ImgPulseCover $cov 'pulse') { $script:pulseGifBound = $true }
            } catch {}
        }
    }
    $isPulse = Test-KineticLyricsActive
    $ui.BadgePulseActive.Visibility = if ($isPulse) { 'Visible' } else { 'Collapsed' }
    $ui.BtnActivatePulse.Content    = if ($isPulse) { '● PulseLyrics em uso' } else { 'Usar PulseLyrics' }
    $ui.BtnActivatePulse.Style      = if ($isPulse) { $win.Resources['PillTonal'] } else { $win.Resources['Pill'] }
    if (-not $isPulse) {
        $ui.KineticPerfCard.Visibility = 'Collapsed'
        $ui.PulseCardCol.Width   = New-Object Windows.GridLength(1, [Windows.GridUnitType]::Star)
        $ui.PulseGapCol.Width    = New-Object Windows.GridLength(0)
        $ui.PulseStudioCol.Width = New-Object Windows.GridLength(0)
        return
    }
    $ui.PulseCardCol.Width   = New-Object Windows.GridLength(272)
    $ui.PulseGapCol.Width    = New-Object Windows.GridLength(12)
    $ui.PulseStudioCol.Width = New-Object Windows.GridLength(1, [Windows.GridUnitType]::Star)
    $ui.KineticPerfCard.Visibility = 'Visible'
    $kp = Get-KineticStudioProps
    if ($script:lastKineticProf) { $kp.perfprofile = $script:lastKineticProf }
    $ui.WallPerfList.Children.Clear(); $ui.KineticPalList.Children.Clear(); $ui.KineticFxList.Children.Clear()
    $opts = [ordered]@{ ultralight = 'Ultra-Light (30 FPS)'; balanced = 'Balanced (60 FPS)'; recording = 'Recording Ultra' }
    foreach ($k in $opts.Keys) { [void]$ui.WallPerfList.Children.Add((New-Chip $opts[$k] ($kp.perfprofile -eq $k) @{ kind = 'wperf'; profile = $k })) }
    $pals = [ordered]@{ pastel = 'Pastel'; lavender = 'Lavender'; sunset = 'Sunset'; dream = 'Dream'; mint = 'Mint'; warm = 'Warm'; mono = 'Mono' }
    foreach ($k in $pals.Keys) { [void]$ui.KineticPalList.Children.Add((New-Chip $pals[$k] ($kp.colorpal -eq $k) @{ kind = 'kprop'; key = 'colorpal'; value = $k })) }
    foreach ($b in ([ordered]@{ off = 'Beat: Off'; punch = 'Beat: Punch'; strobe = 'Beat: Strobe'; cinema = 'Beat: Cinema' }).GetEnumerator()) {
        [void]$ui.KineticFxList.Children.Add((New-Chip $b.Value ($kp.beatmode -eq $b.Key) @{ kind = 'kprop'; key = 'beatmode'; value = $b.Key }))
    }
    foreach ($g in @(0, 45, 100)) {
        [void]$ui.KineticFxList.Children.Add((New-Chip "Grain $g%" ([int]$kp.grainamt -eq $g) @{ kind = 'kprop'; key = 'grainamt'; value = $g }))
    }
    foreach ($sh in @(0, 65, 150)) {
        [void]$ui.KineticFxList.Children.Add((New-Chip "Shake $sh%" ([int]$kp.shakeamt -eq $sh) @{ kind = 'kprop'; key = 'shakeamt'; value = $sh }))
    }
}
function Set-KineticPerfProfile($prof) {
    $sentLive = $false
    if (Invoke-WEApplyProperties @{ perfprofile = $prof }) { $sentLive = $true }
    try {
        Ensure-KineticBridgeRunning
        $body = "{`"profile`":`"$prof`"}"
        Invoke-RestMethod -Uri 'http://127.0.0.1:38372/profile' -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 2 | Out-Null
        $sentLive = $true
    } catch { }
    $script:lastKineticProf = $prof
    Update-WallPerf
    if ($sentLive) { Set-Status "Perfil do PulseLyrics alterado ao vivo para '$prof'!" }
    else { Set-Status "Perfil '$prof' enviado ao Wallpaper Engine." }
}

$script:weDraft = Get-WEGlobalSettings
function Update-WEWinConfig {
    $ui.WinFitList.Children.Clear(); $ui.WEFpsList.Children.Clear(); $ui.WEBehaviorList.Children.Clear()
    $curFit = Get-WinWallFit
    foreach ($m in ([ordered]@{ fill = 'Preencher'; fit = 'Ajustar'; stretch = 'Esticar'; tile = 'Lado a lado'; center = 'Centralizar'; span = 'Estender' }).GetEnumerator()) {
        [void]$ui.WinFitList.Children.Add((New-Chip $m.Value ($curFit -eq $m.Key) @{ kind = 'winfit'; mode = $m.Key; label = $m.Value }))
    }
    foreach ($fps in @(30, 60, 90, 120, 144)) {
        [void]$ui.WEFpsList.Children.Add((New-Chip "$fps FPS" ([int]$script:weDraft.fps -eq $fps) @{ kind = 'wecfg'; key = 'fps'; value = $fps }))
    }
    foreach ($fs in ([ordered]@{ pause = 'Tela cheia: Pausar'; stop = 'Tela cheia: Parar'; run = 'Tela cheia: Continuar' }).GetEnumerator()) {
        [void]$ui.WEBehaviorList.Children.Add((New-Chip $fs.Value ($script:weDraft.fullscreen -eq $fs.Key) @{ kind = 'wecfg'; key = 'fullscreen'; value = $fs.Key }))
    }
    foreach ($mx in ([ordered]@{ pause = 'Maximizado: Pausar'; run = 'Maximizado: Continuar' }).GetEnumerator()) {
        [void]$ui.WEBehaviorList.Children.Add((New-Chip $mx.Value ($script:weDraft.maximized -eq $mx.Key) @{ kind = 'wecfg'; key = 'maximized'; value = $mx.Key }))
    }
    foreach ($pr in ([ordered]@{ low = 'Qualidade: Baixa'; medium = 'Qualidade: Média'; high = 'Qualidade: Alta' }).GetEnumerator()) {
        [void]$ui.WEBehaviorList.Children.Add((New-Chip $pr.Value ($script:weDraft.preset -eq $pr.Key) @{ kind = 'wecfg'; key = 'preset'; value = $pr.Key }))
    }
}

function Update-Backups {
    $ui.BackupList.Items.Clear()
    $list = @(Get-BackupContainers)
    if ($list.Count -eq 0) {
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = "Nenhum backup encontrado em $script:BackupDir"; $tb.Foreground = $win.Resources['OnSurfaceVar']
        [void]$ui.BackupList.Items.Add($tb); return
    }
    foreach ($b in $list) {
        $tb = New-Object Windows.Controls.TextBlock
        $tb.Text = "$($b.Name)   ·   $($b.Date)   ·   $($b.SizeMB) MB"
        $tb.Tag = $b.Path; $tb.Foreground = $win.Resources['OnSurface']; $tb.FontSize = 13
        [void]$ui.BackupList.Items.Add($tb)
    }
}

# Eventos dos novos controles (Blocos A, B, C, D + Config WE/Windows)
$ui.BtnPrevGeneral.Add_Click({ Show-GeneralPreview })
$ui.SlHue.Add_ValueChanged({ Update-CustomColorPreview; Show-ContextPreview 'cores' })
$ui.SlSat.Add_ValueChanged({ Update-CustomColorPreview; Show-ContextPreview 'cores' })
$ui.BtnApplyHex.Add_Click({
    $hex = "$($ui.TxtHex.Text)".Trim()
    if ($hex -match '^#?[0-9A-Fa-f]{6}$') {
        if (-not $hex.StartsWith('#')) { $hex = "#$hex" }
        $col = [Drawing.ColorTranslator]::FromHtml($hex)
        $script:cfg.fonteCor = 'manual'
        $script:cfg.seedHue = [math]::Round([double]$col.GetHue(), 1)
        $script:cfg.seedChroma = [math]::Max(0.08, [math]::Round([double]$col.GetSaturation(), 2))
        $ui.SlHue.Value = $script:cfg.seedHue; $ui.SlSat.Value = $script:cfg.seedChroma * 100
    } else {
        $script:cfg.fonteCor = 'manual'
        $script:cfg.seedHue = [math]::Round([double]$ui.SlHue.Value, 1)
        $script:cfg.seedChroma = [math]::Max(0.05, [math]::Round([double]$ui.SlSat.Value / 100.0, 2))
    }
    Save-Config; Refresh-All; Set-Status "Cor personalizada aplicada (matiz $($script:cfg.seedHue)°)."
})

$ui.BtnKineticBg.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Imagens|*.jpg;*.jpeg;*.png;*.bmp;*.webp'; $dlg.Title = 'Escolher fundo do PulseLyrics (otimizado automaticamente)'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    try {
        Set-Status 'Otimizando imagem para a resolução nativa do monitor…'
        $opt = Optimize-WallpaperForMonitor $dlg.FileName
        $live = Send-KineticLiveConfig @{ idlebgfile = $opt }
        Set-Status $(if ($live) { "Fundo otimizado ($([IO.Path]::GetFileName($opt))) aplicado ao vivo!" } else { "Fundo otimizado salvo: $opt" })
        Refresh-All
    } catch { Set-Status "Erro ao otimizar fundo: $($_.Exception.Message)" }
})
$ui.BtnKineticPng.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'PNG / GIF|*.png;*.gif;*.webp'; $dlg.Title = 'Escolher personagem PNG do PulseLyrics'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $live = Send-KineticLiveConfig @{ pngfile = $dlg.FileName }
    Set-Status $(if ($live) { 'Personagem PNG aplicado ao vivo!' } else { 'Personagem PNG salvo no config do Wallpaper Engine.' })
})
$ui.BtnApplyWEGlobal.Add_Click({
    try {
        [void](Apply-WEGlobalSettings $script:weDraft -RestartWE)
        Set-Status "Wallpaper Engine atualizado ($($script:weDraft.fps) FPS, tela cheia: $($script:weDraft.fullscreen), qualidade: $($script:weDraft.preset)) e recarregado!"
    } catch { Set-Status "Erro ao aplicar no Wallpaper Engine: $($_.Exception.Message)" }
})

# Quick Switcher Tray (#10)
$ui.SwTray.IsChecked = [bool]$cfg.trayAtivo
$ui.SwTray.Add_Click({
    $on = [bool]$ui.SwTray.IsChecked
    $script:cfg.trayAtivo = $on; Save-Config
    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $trayScript = Join-Path $PSScriptRoot 'tray-estilo.ps1'
    $runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    if ($on) {
        $cmd = "$env:WINDIR\System32\conhost.exe --headless `"$ps`" -NoProfile -ExecutionPolicy Bypass -File `"$trayScript`""
        Set-ItemProperty -Path $runKey -Name 'MonetEstiloTray' -Value $cmd -ErrorAction SilentlyContinue
        Start-Process "$env:WINDIR\System32\conhost.exe" -ArgumentList "--headless `"$ps`" -NoProfile -ExecutionPolicy Bypass -File `"$trayScript`""
        Set-Status 'Ícone rápido na bandeja ativado.'
    } else {
        Remove-ItemProperty -Path $runKey -Name 'MonetEstiloTray' -ErrorAction SilentlyContinue
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like '*tray-estilo.ps1*' } |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Set-Status 'Ícone rápido na bandeja desativado.'
    }
})

# Exportar Perfil Completo (.lumina / .zip)
$ui.BtnExportPkg.Add_Click({
    $dlg = New-Object System.Windows.Forms.SaveFileDialog
    $dlg.Filter = 'Perfil Completo Lumina (*.lumina)|*.lumina|Pacote ZIP (*.zip)|*.zip'
    $dlg.FileName = 'Meu-Perfil-Lumina.lumina'
    $dlg.Title = 'Exportar perfil completo (Temas + Áudio FX + PulseLyrics + Windhawk)'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    try {
        Export-FullThemePackage $script:cfg $temaChaves $dlg.FileName
        Show-AppliedStatus "Perfil completo exportado!"
        Set-Status "Perfil completo salvo em $($dlg.FileName) (para importar, clique em 'Importar')."
    } catch { Set-Status "Erro ao exportar perfil: $($_.Exception.Message)" }
})

# Backups no HD (#9)
$ui.BtnOpenBackups.Add_Click({ if (Test-Path $script:BackupDir) { Start-Process 'explorer.exe' -ArgumentList "`"$($script:BackupDir)`"" } })
$ui.BtnNewBackup.Add_Click({
    Add-Type -AssemblyName Microsoft.VisualBasic
    $lbl = [Microsoft.VisualBasic.Interaction]::InputBox('Nome/etiqueta para o novo backup separado:', 'Novo Backup no HD', 'Manual')
    if (-not $lbl) { return }
    try {
        $dst = New-SeparateBackupContainer $lbl
        Update-Backups; Set-Status "Backup separado criado em $dst"
    } catch { Set-Status "Erro ao criar backup: $($_.Exception.Message)" }
})
$ui.BtnRestoreBackup.Add_Click({
    $it = $ui.BackupList.SelectedItem
    if (-not $it -or -not $it.Tag) { Set-Status 'Selecione um backup na lista primeiro.'; return }
    $r = [Windows.MessageBox]::Show("Restaurar o backup selecionado?`nUm backup de segurança separado será criado antes.", 'Restaurar backup', 'YesNo', 'Question')
    if ($r -ne 'Yes') { return }
    try {
        [void](Restore-BackupContainer $it.Tag)
        $script:cfg = Read-Config
        Refresh-All; Set-Status 'Backup restaurado com segurança!'
    } catch { Set-Status "Erro ao restaurar: $($_.Exception.Message)" }
})

# Reset Seguro para Padrão do Windows (#12)
$ui.BtnResetDefault.Add_Click({
    $r = [Windows.MessageBox]::Show("Restaurar o visual padrão do Windows?`nSeus temas salvos e backups no HD NÃO serão apagados.", 'Modo Padrão do Windows', 'YesNo', 'Question')
    if ($r -ne 'Yes') { return }
    foreach ($k in 'temaIcones','menuExpressive','notifExpressive','janelasExpressive','osdExpressive','pesquisaExpressive','explorerExpressive','extrasExpressive','pastasMonet','bloqueioMonet','sonsMonet','appsTerminal','appsBrave','appsCode','aplicarDestaque') {
        $script:cfg[$k] = $false
    }
    $script:cfg.fonte = ''; $script:cfg.forceReapply = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $ui.SwAccent.IsChecked = $false; $ui.SwThemed.IsChecked = $false; Sync-Switches
    Save-Config; Refresh-All
    Set-Status 'Modo Padrão do Windows aplicado (originais restaurados).'
})

$ui.BtnReapply.Add_Click({
    $script:cfg.forceReapply = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Save-Config
    Set-Status 'Reaplicação completa disparada…'
})

# ---------------- Som da Interface + Áudio FX (Dolby / ViPER) ----------------
$script:eqSliders = @(); $script:eqLabels = @(); $script:fxUpdating = $false
function Get-AudioFxState {
    $d = Get-DefaultAudioFxConfig
    $validKeys = @('ativo','preset','eq','bass','clarity','surround','tube','preamp','antiClip','spatialMode')
    $src = $script:cfg.audioFx
    if ($src) {
        if ($src -is [System.Collections.IDictionary]) {
            foreach ($k in $validKeys) { if ($src.Contains($k)) { $d[$k] = $src[$k] } }
        } else {
            foreach ($p in $src.PSObject.Properties) { if ($validKeys -contains $p.Name) { $d[$p.Name] = $p.Value } }
        }
    }
    $d
}
function Save-AudioFxState($fx) {
    $script:cfg.audioFx = $fx
    Save-Config
    $applied = Apply-AudioFxDsp $fx
    $st = Get-AudioFxEngineStatus
    $ui.TxtDspStatus.Text = $st.StatusText
    $applied
}

# Cria os 10 sliders verticais do EQ uma vez
$bandLabels = @('31','62','125','250','500','1k','2k','4k','8k','16k')
for ($bi = 0; $bi -lt 10; $bi++) {
    $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'; $sp.Margin = Th '2,0,2,0'
    $valTb = New-Object Windows.Controls.TextBlock; $valTb.Text = '0'; $valTb.FontSize = 11; $valTb.HorizontalAlignment = 'Center'; $valTb.Foreground = $win.Resources['Primary']
    $sl = New-Object Windows.Controls.Slider; $sl.Orientation = 'Vertical'; $sl.Height = 110; $sl.Minimum = -12; $sl.Maximum = 12; $sl.TickFrequency = 1; $sl.IsSnapToTickEnabled = $true; $sl.HorizontalAlignment = 'Center'; $sl.Tag = $bi
    $sl.Add_ValueChanged({
        if ($script:fxUpdating) { return }
        $idx = [int]$this.Tag; $v = [int][math]::Round($this.Value)
        $script:eqLabels[$idx].Text = if ($v -gt 0) { "+$v" } else { "$v" }
        Show-ContextPreview 'audio'
    })
    $hzTb = New-Object Windows.Controls.TextBlock; $hzTb.Text = $bandLabels[$bi]; $hzTb.FontSize = 11; $hzTb.HorizontalAlignment = 'Center'; $hzTb.Margin = Th '0,4,0,0'; $hzTb.Foreground = $win.Resources['OnSurfaceVar']
    [void]$sp.Children.Add($valTb); [void]$sp.Children.Add($sl); [void]$sp.Children.Add($hzTb)
    [void]$ui.EqBandGrid.Children.Add($sp)
    $script:eqSliders += $sl; $script:eqLabels += $valTb
}

function Update-AudioTab {
    # 1) Pacotes de som da interface
    $ui.SoundPackList.Children.Clear()
    $curPack = if ($cfg.pacoteSom) { "$($cfg.pacoteSom)" } elseif ($cfg.sonsMonet -eq $false) { 'windows' } else { 'material' }
    foreach ($pk in ([ordered]@{ material = 'Material You'; pixel = 'Pixel Minimal'; oneui = 'One UI Suave'; glass = 'iOS Glass'; windows = 'Padrão Windows'; mudo = 'Silencioso' }).GetEnumerator()) {
        [void]$ui.SoundPackList.Children.Add((New-Chip $pk.Value ($curPack -eq $pk.Key) @{ kind = 'sndpack'; pack = $pk.Key; label = $pk.Value }))
    }
    # 2) Botões de teste / customização por evento
    $ui.SoundEventList.Children.Clear()
    $evMap = [ordered]@{
        'Notification.Default' = '▶ Notificação'
        'SystemExclamation'    = '▶ Aviso'
        'SystemHand'           = '▶ Erro'
        'DeviceConnect'        = '▶ Conectar USB'
        'DeviceDisconnect'     = '▶ Desconectar USB'
        'WindowsUAC'           = '▶ UAC'
    }
    foreach ($ek in $evMap.Keys) {
        $ch = New-Chip $evMap[$ek] $false @{ kind = 'sndplay'; ev = $ek; label = $evMap[$ek] }
        $ch.Add_MouseRightButtonUp({
            $evKey = $this.Tag.ev
            $dlg = New-Object System.Windows.Forms.OpenFileDialog; $dlg.Filter = 'Áudio WAV (*.wav)|*.wav'; $dlg.Title = "Escolher .wav para $evKey"
            if ($dlg.ShowDialog() -ne 'OK') { return }
            $ht = @{}
            if ($cfg.sonsCustom -is [System.Collections.IDictionary]) { $ht = $cfg.sonsCustom }
            elseif ($cfg.sonsCustom) { foreach ($pp in $cfg.sonsCustom.PSObject.Properties) { $ht[$pp.Name] = $pp.Value } }
            $ht[$evKey] = $dlg.FileName
            $script:cfg.sonsCustom = $ht; Save-Config
            & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'sons.ps1') | Out-Null
            [void](Play-InterfaceSoundEvent $evKey)
            Set-Status "Som personalizado aplicado para $evKey!"
        })
        [void]$ui.SoundEventList.Children.Add($ch)
    }

    # 3) Áudio FX DSP
    $st = Get-AudioFxEngineStatus
    $ui.TxtDspStatus.Text = $st.StatusText
    $ui.BtnInstallEqApo.Visibility = if ($st.EqApoInstalled) { 'Collapsed' } else { 'Visible' }
    $fx = Get-AudioFxState
    $script:fxUpdating = $true
    $ui.SwAudioFx.IsChecked = [bool]$fx.ativo
    $ui.SwAntiClip.IsChecked = ($fx.antiClip -ne $false)
    $ui.SlFxBass.Value = [double]$fx.bass; $ui.TxtFxBass.Text = "+$([math]::Round([double]$fx.bass,1)) dB"
    $ui.SlFxClarity.Value = [double]$fx.clarity; $ui.TxtFxClarity.Text = "+$([math]::Round([double]$fx.clarity,1)) dB"
    $ui.SlFxSurround.Value = [int]$fx.surround; $ui.TxtFxSurround.Text = "$([int]$fx.surround)%"
    $ui.SlFxTube.Value = [int]$fx.tube; $ui.TxtFxTube.Text = "$([int]$fx.tube)%"
    $ui.SlFxPreamp.Value = [double]$fx.preamp; $ui.TxtFxPreamp.Text = "$([math]::Round([double]$fx.preamp,1)) dB"
    $eq = @($fx.eq)
    for ($i = 0; $i -lt 10; $i++) {
        $v = if ($i -lt $eq.Count) { [double]$eq[$i] } else { 0.0 }
        $script:eqSliders[$i].Value = $v
        $script:eqLabels[$i].Text = if ($v -gt 0) { "+$([int]$v)" } else { "$([int]$v)" }
    }
    $script:fxUpdating = $false

    $ui.AudioPresetList.Children.Clear()
    foreach ($pk in $script:AudioFxPresets.Keys) {
        [void]$ui.AudioPresetList.Children.Add((New-Chip $script:AudioFxPresets[$pk].nome ($fx.preset -eq $pk) @{ kind = 'fxpreset'; preset = $pk }))
    }

    $ui.SpatialModeList.Children.Clear()
    $curSp = if ($fx.spatialMode) { "$($fx.spatialMode)" } else { 'off' }
    foreach ($sk in $script:SpatialModes.Keys) {
        [void]$ui.SpatialModeList.Children.Add((New-Chip $script:SpatialModes[$sk].nome ($curSp -eq $sk) @{ kind = 'fxspatial'; mode = $sk }))
    }
    if ($script:SpatialModes[$curSp]) {
        $ui.TxtSpatialDesc.Text = "$($script:SpatialModes[$curSp].nome) — $($script:SpatialModes[$curSp].desc)"
    }
    if ($script:soundRepoItems.Count -eq 0) { $script:soundRepoItems = @(Get-InstalledOnlineSoundPacks) }
    Render-SoundRepoList
}

$ui.SlFxBass.Add_ValueChanged({ if (-not $script:fxUpdating) { $ui.TxtFxBass.Text = "+$([math]::Round($this.Value,1)) dB"; Show-ContextPreview 'audio' } })
$ui.SlFxClarity.Add_ValueChanged({ if (-not $script:fxUpdating) { $ui.TxtFxClarity.Text = "+$([math]::Round($this.Value,1)) dB"; Show-ContextPreview 'audio' } })
$ui.SlFxSurround.Add_ValueChanged({ if (-not $script:fxUpdating) { $ui.TxtFxSurround.Text = "$([int]$this.Value)%"; Show-ContextPreview 'audio' } })
$ui.SlFxTube.Add_ValueChanged({ if (-not $script:fxUpdating) { $ui.TxtFxTube.Text = "$([int]$this.Value)%"; Show-ContextPreview 'audio' } })
$ui.SlFxPreamp.Add_ValueChanged({ if (-not $script:fxUpdating) { $ui.TxtFxPreamp.Text = "$([math]::Round($this.Value,1)) dB"; Show-ContextPreview 'audio' } })

function Collect-AndApplyFx {
    $fx = Get-AudioFxState
    $fx.ativo    = [bool]$ui.SwAudioFx.IsChecked
    $fx.antiClip = [bool]$ui.SwAntiClip.IsChecked
    $fx.bass     = [math]::Round([double]$ui.SlFxBass.Value, 1)
    $fx.clarity  = [math]::Round([double]$ui.SlFxClarity.Value, 1)
    $fx.surround = [int]$ui.SlFxSurround.Value
    $fx.tube     = [int]$ui.SlFxTube.Value
    $fx.preamp   = [math]::Round([double]$ui.SlFxPreamp.Value, 1)
    $fx.eq       = @($script:eqSliders | ForEach-Object { [int][math]::Round($_.Value) })
    $live = Save-AudioFxState $fx
    Set-Status $(if ($live) { 'Áudio FX DSP aplicado em tempo real via Equalizer APO!' } else { 'Perfil Áudio FX salvo! Instale o Motor DSP (Equalizer APO) para efeito em tempo real no sistema.' })
}
$ui.SwAudioFx.Add_Click({ Collect-AndApplyFx })
$ui.SwAntiClip.Add_Click({ Collect-AndApplyFx })
$ui.BtnFxApply.Add_Click({ Collect-AndApplyFx })
$ui.BtnFxReset.Add_Click({ On-Pick @{ kind = 'fxpreset'; preset = 'flat' } })
$ui.BtnInstallEqApo.Add_Click({
    $setup = 'C:\ProgramData\MonetIconPack\cache\EqualizerAPO-Setup.exe'
    if (-not (Test-Path $setup)) {
        Set-Status 'Baixando instalador oficial do Equalizer APO…'
        & curl.exe -L -A 'Wget/1.21' -o $setup 'https://sourceforge.net/projects/equalizerapo/files/latest/download' --max-time 60
    }
    if (Test-Path $setup) {
        Start-Process $setup
        Set-Status 'Instalador do Equalizer APO aberto! Marque sua saída de áudio no Configurator ao final.'
    } else {
        Set-Status 'Não foi possível baixar o Equalizer APO.'
    }
})
$ui.BtnOpenEqApoCfg.Add_Click({
    $cfgExe = 'C:\Program Files\EqualizerAPO\Configurator.exe'
    if (Test-Path $cfgExe) { Start-Process $cfgExe; Set-Status 'Configurator do Equalizer APO aberto.' }
    else { Set-Status 'Instale primeiro o Motor DSP (Equalizer APO).' }
})
$ui.BtnOpenDts.Add_Click({ Start-Process 'explorer.exe' -ArgumentList 'shell:AppsFolder\DTSInc.DTSCustomforAsus_t5j2fzbtdg37r!App' })
$ui.BtnOpenRealtek.Add_Click({ Start-Process 'explorer.exe' -ArgumentList 'shell:AppsFolder\RealtekSemiconductorCorp.RealtekAudioControl_dt26b99r8h8gj!App' })
$ui.BtnOpenSpatial.Add_Click({ Start-Process 'ms-settings:sound' })

$ui.BtnPlgWinSpatial.Add_Click({ Set-Status (Invoke-AudioPluginAction 'win_spatial') })
$ui.BtnPlgHeSuVi.Add_Click({ Set-Status (Invoke-AudioPluginAction 'hesuvi') })
$ui.BtnPlgFxSound.Add_Click({ Set-Status (Invoke-AudioPluginAction 'fxsound') })
$ui.BtnPlgPeace.Add_Click({ Set-Status (Invoke-AudioPluginAction 'peace') })
$ui.BtnPlgDolby.Add_Click({ Set-Status (Invoke-AudioPluginAction 'dolby_access') })
$ui.BtnPlgDts.Add_Click({ Set-Status (Invoke-AudioPluginAction 'dts_unbound') })

# ---------------- Biblioteca de Sons Online (Repositórios da Internet) ----------------
$script:soundRepoItems = @()
$script:soundRepoCat   = 'Todos'

function Render-SoundRepoList {
    $ui.SoundRepoCatList.Children.Clear()
    foreach ($cat in @('Todos','Baixados','Other-OS','Windows','Abstract','Games','Entertainment')) {
        $ch = New-Object Windows.Controls.Border
        $ch.CornerRadius = [Windows.CornerRadius]::new(14); $ch.Padding = Th '10,4,10,4'; $ch.Margin = Th '0,0,6,0'; $ch.Cursor = $hand; $ch.Tag = $cat
        $sel = ($script:soundRepoCat -eq $cat)
        $ch.Background = if ($sel) { $win.Resources['SecondaryContainer'] } else { $win.Resources['Surface'] }
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $cat; $tb.FontSize = 11.5
        $tb.Foreground = if ($sel) { $win.Resources['OnSecondaryContainer'] } else { $win.Resources['OnSurface'] }
        $ch.Child = $tb
        $ch.Add_MouseLeftButtonDown({ param($s,$e) $e.Handled = $true; $script:soundRepoCat = "$($s.Tag)"; Render-SoundRepoList })
        [void]$ui.SoundRepoCatList.Children.Add($ch)
    }

    $ui.SoundRepoList.Children.Clear()
    $q = if ($ui.TbSoundRepoSearch.Text) { $ui.TbSoundRepoSearch.Text.Trim() } else { '' }
    $list = @($script:soundRepoItems)
    if ($script:soundRepoCat -eq 'Baixados') {
        $list = @(Get-InstalledOnlineSoundPacks)
    } elseif ($script:soundRepoCat -ne 'Todos') {
        $list = @($list | Where-Object { $_.Category -eq $script:soundRepoCat })
    }
    if ($q) {
        $list = @($list | Where-Object { $_.Name -like "*$q*" -or $_.Category -like "*$q*" })
    }

    if ($list.Count -eq 0) {
        $empty = New-Object Windows.Controls.TextBlock
        $empty.Text = if ($script:soundRepoItems.Count -eq 0) { 'Clique em "Carregar Catálogo Online" para listar 100+ pacotes de sons .wav do GitHub.' } else { 'Nenhum pacote encontrado para esse filtro.' }
        $empty.FontSize = 12; $empty.Foreground = $win.Resources['OnSurfaceVar']; $empty.Margin = Th '8,10,8,10'
        [void]$ui.SoundRepoList.Children.Add($empty)
        return
    }

    $curPack = if ($script:cfg.pacoteSom) { "$($script:cfg.pacoteSom)" } else { '' }
    $shown = 0
    foreach ($it in $list) {
        if ($shown -ge 45) { break }
        $shown++
        $row = New-Object Windows.Controls.Border
        $row.CornerRadius = [Windows.CornerRadius]::new(12); $row.Background = $win.Resources['SurfaceHigh']; $row.Padding = Th '12,8,12,8'; $row.Margin = Th '0,0,0,6'
        $rg = New-Object Windows.Controls.Grid
        [void]$rg.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = '*' }))
        [void]$rg.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 'Auto' }))

        $info = New-Object Windows.Controls.StackPanel; $info.VerticalAlignment = 'Center'
        $isActive = ($curPack -eq "online:$($it.Id)")
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $(if ($isActive) { "✓ $($it.Name) (Em uso)" } else { "$($it.Name)" }); $t1.FontSize = 13; $t1.FontWeight = 'SemiBold'
        $t1.Foreground = if ($isActive) { $win.Resources['Primary'] } else { $win.Resources['OnSurface'] }
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = "Categoria: $($it.Category)" + $(if ($it.Installed) { ' · Baixado no PC' } else { ' · Repositório GitHub (.wav)' }); $t2.FontSize = 11; $t2.Foreground = $win.Resources['OnSurfaceVar']
        [void]$info.Children.Add($t1); [void]$info.Children.Add($t2)
        [Windows.Controls.Grid]::SetColumn($info, 0); [void]$rg.Children.Add($info)

        $acts = New-Object Windows.Controls.StackPanel; $acts.Orientation = 'Horizontal'; $acts.VerticalAlignment = 'Center'
        if ($it.Installed) {
            $bPlay = New-Object Windows.Controls.Button; $bPlay.Content = '▶ Testar'; $bPlay.Style = $win.Resources['PillTonal']; $bPlay.Margin = Th '0,0,6,0'; $bPlay.Tag = $it
            $bPlay.Add_Click({ [void](Play-OnlineSoundPreview $this.Tag.Id) })
            [void]$acts.Children.Add($bPlay)

            $bApp = New-Object Windows.Controls.Button; $bApp.Content = if ($isActive) { 'Em uso' } else { 'Aplicar' }; $bApp.Style = $win.Resources['Pill']; $bApp.Tag = $it
            $bApp.Add_Click({
                $pk = $this.Tag
                $script:cfg.pacoteSom = "online:$($pk.Id)"; $script:cfg.sonsMonet = $true; Save-Config
                & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'sons.ps1') | Out-Null
                [void](Play-OnlineSoundPreview $pk.Id)
                Update-AudioTab; Render-SoundRepoList
                Set-Status "Pacote de sons '$($pk.Name)' aplicado ao Windows!"
            })
            [void]$acts.Children.Add($bApp)
        } else {
            $bDl = New-Object Windows.Controls.Button; $bDl.Content = 'Baixar e Aplicar'; $bDl.Style = $win.Resources['Pill']; $bDl.Tag = $it
            $bDl.Add_Click({
                $pk = $this.Tag; $this.Content = 'Baixando…'; $this.IsEnabled = $false
                [Windows.Forms.Application]::DoEvents()
                $res = Install-OnlineSoundPack $pk.Url $pk.Id
                $this.IsEnabled = $true
                if ($res.Ok) {
                    $pk.Installed = $true
                    $script:cfg.pacoteSom = "online:$($res.Id)"; $script:cfg.sonsMonet = $true; Save-Config
                    & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'sons.ps1') | Out-Null
                    [void](Play-OnlineSoundPreview $res.Id)
                    Update-AudioTab; Render-SoundRepoList
                    Set-Status "$($res.Message) Aplicado ao Windows!"
                } else {
                    $this.Content = 'Baixar e Aplicar'
                    Set-Status $res.Message
                }
            })
            [void]$acts.Children.Add($bDl)
        }
        [Windows.Controls.Grid]::SetColumn($acts, 1); [void]$rg.Children.Add($acts)
        $row.Child = $rg
        [void]$ui.SoundRepoList.Children.Add($row)
    }
}

$ui.BtnSoundRepoRefresh.Add_Click({
    $ui.TxtSoundRepoInfo.Text = 'Carregando catálogo de pacotes de som do GitHub…'
    [Windows.Forms.Application]::DoEvents()
    $script:soundRepoItems = @(Get-OnlineSoundCatalog)
    $ui.TxtSoundRepoInfo.Text = "$($script:soundRepoItems.Count) pacotes de sons .wav disponíveis (ORelio/Sound-Manager-Schemes + baixados locais)."
    Render-SoundRepoList
})
$ui.TbSoundRepoSearch.Add_TextChanged({ Render-SoundRepoList })
$ui.BtnSoundUrlInstall.Add_Click({
    $u = "$($ui.TbSoundUrl.Text)".Trim()
    if (-not $u -or $u -notmatch '^https?://') { Set-Status 'Cole uma URL válida começando com https:// (.wav, .zip ou .ths).'; return }
    $name = [IO.Path]::GetFileNameWithoutExtension(($u -split '\?')[0])
    Set-Status "Baixando pacote de som de $u…"
    [Windows.Forms.Application]::DoEvents()
    $res = Install-OnlineSoundPack $u $name
    if ($res.Ok) {
        $script:cfg.pacoteSom = "online:$($res.Id)"; $script:cfg.sonsMonet = $true; Save-Config
        & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'sons.ps1') | Out-Null
        [void](Play-OnlineSoundPreview $res.Id)
        $script:soundRepoCat = 'Baixados'; $ui.TbSoundUrl.Text = ''
        Update-AudioTab; Render-SoundRepoList
        Set-Status "$($res.Message) Aplicado ao Windows!"
    } else { Set-Status $res.Message }
})
$ui.BtnSndSiteGh.Add_Click({ Start-Process 'https://github.com/ORelio/Sound-Manager-Schemes' })
$ui.BtnSndSiteKenney.Add_Click({ Start-Process 'https://kenney.nl/assets/interface-sounds' })
$ui.BtnSndSiteFreesound.Add_Click({ Start-Process 'https://freesound.org/search/?q=ui+notification+click' })
$ui.BtnSndSiteMixkit.Add_Click({ Start-Process 'https://mixkit.co/free-sound-effects/notification/' })

# ---------------- Editor Completo PulseLyrics (16 Seções do Wallpaper Engine) ----------------
$script:pulseEd = @{}
function Show-PulseLyricsAllSettingsDialog {
    $weCfgPath = Get-WEConfigPath
    $curWeDir  = if ($weCfgPath) { Split-Path $weCfgPath } else { Resolve-WallpaperEngineDir }
    $projPath  = if ($curWeDir) { Ensure-PulseLyricsInstalled $curWeDir } else { $null }
    if (-not $projPath -or -not (Test-Path $projPath)) {
        $projPath = 'C:\ProgramData\MonetIconPack\extras\kinetic-lyrics-ytm\project.json'
    }
    if (-not (Test-Path $projPath)) {
        Set-Status 'project.json do PulseLyrics não encontrado.'
        return
    }
    try { $proj = Get-Content -Raw $projPath -Encoding UTF8 | ConvertFrom-Json } catch { Set-Status 'Erro ao ler project.json do PulseLyrics.'; return }

    # Carrega valores atuais salvos no config.json do Wallpaper Engine (userproperties + wproperties)
    $savedVals = @{}
    if ($weCfgPath -and (Test-Path $weCfgPath)) {
        try {
            $wec = Get-Content -Raw $weCfgPath -Encoding UTF8 | ConvertFrom-Json
            foreach ($uProp in $wec.PSObject.Properties) {
                $up = $uProp.Value.general.userproperties
                if ($up) {
                    foreach ($wpKey in $up.PSObject.Properties) {
                        if ($wpKey.Name -match '(?i)(kinetic[_-]?lyrics|pulselyrics)') {
                            foreach ($kv in $wpKey.Value.PSObject.Properties) {
                                $savedVals[$kv.Name] = $kv.Value.value
                            }
                        }
                    }
                }
                if ($uProp.Value.wproperties) {
                    foreach ($wpKey in $uProp.Value.wproperties.PSObject.Properties) {
                        if ($wpKey.Name -match '(?i)(kinetic[_-]?lyrics|pulselyrics)') {
                            $monObj = if ($wpKey.Value.Monitor0) { $wpKey.Value.Monitor0 } else { ($wpKey.Value.PSObject.Properties | Select-Object -First 1).Value }
                            if ($monObj) {
                                foreach ($kv in $monObj.PSObject.Properties) { $savedVals[$kv.Name] = $kv.Value }
                            }
                        }
                    }
                }
            }
        } catch {}
    }

    # Agrupa todas as propriedades pelas 17 seções com nomes e descrições amigáveis em PT-BR
    $orderedProps = @($proj.general.properties.PSObject.Properties | Sort-Object { [int]$_.Value.order })
    $rawGroups = @{}
    $curId = 'g_general'
    $rawGroups[$curId] = [pscustomobject]@{
        id    = $curId
        title = if ($script:PulseGroupMeta[$curId]) { $script:PulseGroupMeta[$curId].title } else { 'Geral & Perfil' }
        desc  = if ($script:PulseGroupMeta[$curId]) { $script:PulseGroupMeta[$curId].desc } else { '' }
        items = (New-Object System.Collections.Generic.List[object])
    }
    foreach ($p in $orderedProps) {
        $v = $p.Value
        if ($p.Name -eq 'schemecolor') { continue }
        if ($v.type -eq 'group') {
            $curId = $p.Name
            $gm = $script:PulseGroupMeta[$curId]
            $rawGroups[$curId] = [pscustomobject]@{
                id    = $curId
                title = if ($gm) { $gm.title } else { "$($v.text)" }
                desc  = if ($gm) { $gm.desc } else { '' }
                items = (New-Object System.Collections.Generic.List[object])
            }
        } else {
            $pm = $script:PulsePropMeta[$p.Name]
            $curVal = if ($savedVals.ContainsKey($p.Name)) { $savedVals[$p.Name] } else { $v.value }
            $rawGroups[$curId].items.Add([pscustomobject]@{
                name    = $p.Name
                label   = if ($pm) { $pm.name } else { "$($v.text)" }
                desc    = if ($pm) { $pm.desc } else { "$($v.text)" }
                unit    = if ($pm -and $pm.unit) { $pm.unit } else { '' }
                def     = $v
                defVal  = $v.value
                val     = $curVal
            })
        }
    }
    $groups = New-Object System.Collections.Generic.List[object]
    foreach ($gid in $script:PulseGroupOrder) {
        if ($rawGroups.ContainsKey($gid) -and $rawGroups[$gid].items.Count -gt 0) { $groups.Add($rawGroups[$gid]) }
    }
    foreach ($gid in $rawGroups.Keys) {
        if (($script:PulseGroupOrder -notcontains $gid) -and $rawGroups[$gid].items.Count -gt 0) { $groups.Add($rawGroups[$gid]) }
    }

    $dlg = New-Object Windows.Window
    $dlg.Title = 'PulseLyrics — Ajustes Finos e Configurações Completas'
    $dlg.Width = 990; $dlg.Height = 670; $dlg.MinWidth = 780; $dlg.MinHeight = 540
    $dlg.WindowStartupLocation = 'CenterOwner'; $dlg.Owner = $win
    foreach ($rk in $win.Resources.Keys) { try { $dlg.Resources[$rk] = $win.Resources[$rk] } catch {} }
    $dlg.Background = $win.Resources['Bg']; $dlg.Foreground = $win.Resources['OnSurface']
    $dlg.FontFamily = New-Object Windows.Media.FontFamily 'Segoe UI Variable Text, Segoe UI'

    $root = New-Object Windows.Controls.Grid; $root.Margin = Th '16,14,16,14'
    [void]$root.RowDefinitions.Add((New-Object Windows.Controls.RowDefinition -Property @{ Height = 'Auto' }))
    [void]$root.RowDefinitions.Add((New-Object Windows.Controls.RowDefinition -Property @{ Height = '*' }))
    [void]$root.RowDefinitions.Add((New-Object Windows.Controls.RowDefinition -Property @{ Height = 'Auto' }))

    # Cabeçalho + busca
    $hdr = New-Object Windows.Controls.Grid; $hdr.Margin = Th '0,0,0,12'
    [void]$hdr.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = '*' }))
    [void]$hdr.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 270 }))
    $hStack = New-Object Windows.Controls.StackPanel
    $hTitle = New-Object Windows.Controls.TextBlock; $hTitle.Text = 'Estúdio PulseLyrics — Ajustes Finos'; $hTitle.FontSize = 18; $hTitle.FontWeight = 'SemiBold'; $hTitle.Foreground = $win.Resources['Primary']
    $hSub   = New-Object Windows.Controls.TextBlock; $hSub.Text = 'Personalize cada detalhe do papel de parede em tempo real com nomes claros em português'; $hSub.FontSize = 12; $hSub.Foreground = $win.Resources['OnSurfaceVar']
    [void]$hStack.Children.Add($hTitle); [void]$hStack.Children.Add($hSub)
    [Windows.Controls.Grid]::SetColumn($hStack, 0); [void]$hdr.Children.Add($hStack)

    $tbSearch = New-Object Windows.Controls.TextBox
    $tbSearch.Height = 32; $tbSearch.Padding = Th '10,5,10,5'; $tbSearch.VerticalAlignment = 'Center'
    $tbSearch.Background = $win.Resources['SurfaceHigh']; $tbSearch.Foreground = $win.Resources['OnSurface']; $tbSearch.BorderBrush = $win.Resources['Outline']
    $tbSearch.ToolTip = 'Pesquise por nome (ex: relógio, grave, fonte, PNG, cor, shake...)'
    [Windows.Controls.Grid]::SetColumn($tbSearch, 1); [void]$hdr.Children.Add($tbSearch)
    [Windows.Controls.Grid]::SetRow($hdr, 0); [void]$root.Children.Add($hdr)

    # Corpo: seções organizadas à esquerda + ajustes finos à direita
    $body = New-Object Windows.Controls.Grid
    [void]$body.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 260 }))
    [void]$body.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 12 }))
    [void]$body.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = '*' }))

    $leftBorder = New-Object Windows.Controls.Border; $leftBorder.CornerRadius = [Windows.CornerRadius]::new(18); $leftBorder.Background = $win.Resources['SurfaceHigh']; $leftBorder.Padding = Th '8,8,8,8'
    $leftScroll = New-Object Windows.Controls.ScrollViewer; $leftScroll.VerticalScrollBarVisibility = 'Auto'
    $leftPanel  = New-Object Windows.Controls.StackPanel
    $leftScroll.Content = $leftPanel; $leftBorder.Child = $leftScroll
    [Windows.Controls.Grid]::SetColumn($leftBorder, 0); [void]$body.Children.Add($leftBorder)

    $rightBorder = New-Object Windows.Controls.Border; $rightBorder.CornerRadius = [Windows.CornerRadius]::new(18); $rightBorder.Background = $win.Resources['SurfaceHigh']; $rightBorder.Padding = Th '16,14,16,14'
    $rightScroll = New-Object Windows.Controls.ScrollViewer; $rightScroll.VerticalScrollBarVisibility = 'Auto'
    $rightPanel  = New-Object Windows.Controls.StackPanel
    $rightScroll.Content = $rightPanel; $rightBorder.Child = $rightScroll
    [Windows.Controls.Grid]::SetColumn($rightBorder, 2); [void]$body.Children.Add($rightBorder)
    [Windows.Controls.Grid]::SetRow($body, 1); [void]$root.Children.Add($body)

    # Rodapé
    $ftr = New-Object Windows.Controls.Grid; $ftr.Margin = Th '0,12,0,0'
    $lblSt = New-Object Windows.Controls.TextBlock; $lblSt.Text = 'Alterações aplicadas ao vivo · clique em ↺ em qualquer item para restaurar o padrão.'; $lblSt.FontSize = 12; $lblSt.Foreground = $win.Resources['OnSurfaceVar']; $lblSt.VerticalAlignment = 'Center'
    $btnClose = New-Object Windows.Controls.Button; $btnClose.Content = 'Fechar'; $btnClose.Style = $dlg.Resources['Pill']; $btnClose.HorizontalAlignment = 'Right'
    [void]$ftr.Children.Add($lblSt); [void]$ftr.Children.Add($btnClose)
    [Windows.Controls.Grid]::SetRow($ftr, 2); [void]$root.Children.Add($ftr)

    $dlg.Content = $root

    $script:pulseEd = @{
        dlg        = $dlg
        groups     = $groups
        leftPanel  = $leftPanel
        rightPanel = $rightPanel
        lblSt      = $lblSt
        tbSearch   = $tbSearch
        activeIdx  = 0
        navBtns    = @()
    }

    function Convert-WeColorToBrush([string]$weCol) {
        try {
            $p = ($weCol -split '\s+') | Where-Object { $_ -ne '' }
            if ($p.Count -ge 3) {
                $r = [byte][math]::Max(0, [math]::Min(255, [math]::Round([double]::Parse($p[0], [Globalization.CultureInfo]::InvariantCulture) * 255)))
                $g = [byte][math]::Max(0, [math]::Min(255, [math]::Round([double]::Parse($p[1], [Globalization.CultureInfo]::InvariantCulture) * 255)))
                $b = [byte][math]::Max(0, [math]::Min(255, [math]::Round([double]::Parse($p[2], [Globalization.CultureInfo]::InvariantCulture) * 255)))
                return (New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb($r, $g, $b)))
            }
        } catch {}
        return [Windows.Media.Brushes]::White
    }

    function Render-PulseEdSection([int]$idx, [string]$filter = '') {
        $ed = $script:pulseEd
        $ed.activeIdx = $idx
        for ($i = 0; $i -lt $ed.navBtns.Count; $i++) {
            $b = $ed.navBtns[$i]
            $tb = $b.Child
            if ($i -eq $idx -and [string]::IsNullOrWhiteSpace($filter)) {
                $b.Background = $win.Resources['SecondaryContainer']
                $tb.Foreground = $win.Resources['OnSecondaryContainer']
                $tb.FontWeight = 'SemiBold'
            } else {
                $b.Background = [Windows.Media.Brushes]::Transparent
                $tb.Foreground = $win.Resources['OnSurface']
                $tb.FontWeight = 'Normal'
            }
        }
        $rp = $ed.rightPanel; $rp.Children.Clear()
        $itemsToShow = New-Object System.Collections.Generic.List[object]
        $secDesc = ''
        if (-not [string]::IsNullOrWhiteSpace($filter)) {
            $secTitle = "Resultados para '$filter'"
            foreach ($g in $ed.groups) {
                foreach ($it in $g.items) {
                    if ($it.label -like "*$filter*" -or $it.desc -like "*$filter*" -or $it.def.text -like "*$filter*" -or $it.name -like "*$filter*" -or $g.title -like "*$filter*") { $itemsToShow.Add($it) }
                }
            }
            $secDesc = "$($itemsToShow.Count) ajuste(s) encontrado(s) em todas as categorias."
        } else {
            $g = $ed.groups[$idx]
            $secTitle = "$($g.title)"
            $secDesc  = "$($g.desc)"
            foreach ($it in $g.items) { $itemsToShow.Add($it) }
        }
        $tHdr = New-Object Windows.Controls.TextBlock; $tHdr.Text = $secTitle; $tHdr.FontSize = 16; $tHdr.FontWeight = 'SemiBold'; $tHdr.Foreground = $win.Resources['Primary']; $tHdr.Margin = Th '0,0,0,2'
        [void]$rp.Children.Add($tHdr)
        if ($secDesc) {
            $tSub = New-Object Windows.Controls.TextBlock; $tSub.Text = $secDesc; $tSub.FontSize = 12; $tSub.Foreground = $win.Resources['OnSurfaceVar']; $tSub.TextWrapping = 'Wrap'; $tSub.Margin = Th '0,0,0,12'
            [void]$rp.Children.Add($tSub)
        }

        foreach ($it in $itemsToShow) {
            $row = New-Object Windows.Controls.Border; $row.CornerRadius = [Windows.CornerRadius]::new(14); $row.Background = $win.Resources['Surface']; $row.Padding = Th '12,10,10,10'; $row.Margin = Th '0,0,0,8'
            $rg = New-Object Windows.Controls.Grid
            [void]$rg.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = '*' }))
            [void]$rg.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 240 }))
            [void]$rg.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 34 }))

            $lblWrap = New-Object Windows.Controls.StackPanel; $lblWrap.VerticalAlignment = 'Center'; $lblWrap.Margin = Th '0,0,12,0'
            $l1 = New-Object Windows.Controls.TextBlock; $l1.Text = "$($it.label)"; $l1.FontSize = 13; $l1.FontWeight = 'SemiBold'; $l1.Foreground = $win.Resources['OnSurface']; $l1.TextWrapping = 'Wrap'
            $l2 = New-Object Windows.Controls.TextBlock; $l2.Text = "$($it.desc)"; $l2.FontSize = 11; $l2.Foreground = $win.Resources['OnSurfaceVar']; $l2.TextWrapping = 'Wrap'; $l2.Margin = Th '0,2,0,0'
            [void]$lblWrap.Children.Add($l1); [void]$lblWrap.Children.Add($l2)
            [Windows.Controls.Grid]::SetColumn($lblWrap, 0); [void]$rg.Children.Add($lblWrap)

            $tp = "$($it.def.type)"
            switch ($tp) {
                'bool' {
                    $cb = New-Object Windows.Controls.CheckBox; $cb.IsChecked = [bool]$it.val; $cb.HorizontalAlignment = 'Right'; $cb.VerticalAlignment = 'Center'
                    $cb.Content = if ([bool]$it.val) { 'Ativado' } else { 'Desativado' }; $cb.Foreground = $win.Resources['OnSurface']; $cb.FontWeight = 'Medium'
                    $cb.Tag = $it
                    $cb.Add_Click({
                        $item = $this.Tag; $nv = [bool]$this.IsChecked
                        $item.val = $nv; $this.Content = if ($nv) { 'Ativado' } else { 'Desativado' }
                        [void](Send-KineticLiveConfig @{ $item.name = $nv })
                        $script:pulseEd.lblSt.Text = "Aplicado: $($item.label) → $(if ($nv) { 'Ativado' } else { 'Desativado' })"
                    })
                    [Windows.Controls.Grid]::SetColumn($cb, 1); [void]$rg.Children.Add($cb)
                }
                'combo' {
                    $cmb = New-Object Windows.Controls.ComboBox; $cmb.Height = 30; $cmb.VerticalAlignment = 'Center'; $cmb.Tag = $it
                    $cmb.Foreground = Brush (Col '#141418'); $cmb.FontWeight = 'Medium'
                    $selIdx = 0; $ci = 0
                    foreach ($opt in @($it.def.options)) {
                        $cbi = New-Object Windows.Controls.ComboBoxItem; $cbi.Content = "$($opt.label)"; $cbi.Tag = "$($opt.value)"
                        $cbi.Foreground = Brush (Col '#141418'); $cbi.Background = [Windows.Media.Brushes]::White
                        [void]$cmb.Items.Add($cbi)
                        if ("$($opt.value)" -eq "$($it.val)") { $selIdx = $ci }
                        $ci++
                    }
                    if ($cmb.Items.Count -gt 0) { $cmb.SelectedIndex = $selIdx }
                    $cmb.Add_SelectionChanged({
                        if (-not $this.IsLoaded) { return }
                        $item = $this.Tag; $si = $this.SelectedItem
                        if ($si) {
                            $nv = "$($si.Tag)"; $item.val = $nv
                            [void](Send-KineticLiveConfig @{ $item.name = $nv })
                            $script:pulseEd.lblSt.Text = "Aplicado: $($item.label) → $($si.Content)"
                        }
                    })
                    [Windows.Controls.Grid]::SetColumn($cmb, 1); [void]$rg.Children.Add($cmb)
                }
                'slider' {
                    $sp = New-Object Windows.Controls.Grid; $sp.VerticalAlignment = 'Center'
                    [void]$sp.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = '*' }))
                    [void]$sp.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 62 }))
                    $sl = New-Object Windows.Controls.Slider; $sl.Minimum = [double]$it.def.min; $sl.Maximum = [double]$it.def.max; $sl.Value = [double]$it.val; $sl.VerticalAlignment = 'Center'
                    $step = if ($it.def.step) { [double]$it.def.step } elseif (([double]$it.def.max - [double]$it.def.min) -le 5) { 0.05 } else { 1.0 }
                    $sl.TickFrequency = $step; $sl.IsSnapToTickEnabled = $true
                    $vl = New-Object Windows.Controls.TextBlock; $vl.Text = "$([math]::Round([double]$it.val,2))$($it.unit)"; $vl.HorizontalAlignment = 'Right'; $vl.VerticalAlignment = 'Center'; $vl.Foreground = $win.Resources['Primary']; $vl.FontSize = 12; $vl.FontWeight = 'SemiBold'
                    $sl.Tag = @{ item = $it; lbl = $vl }
                    $sl.Add_ValueChanged({
                        $info = $this.Tag; $nv = [math]::Round([double]$this.Value, 2)
                        $info.lbl.Text = "$nv$($info.item.unit)"
                    })
                    $sl.Add_PreviewMouseLeftButtonUp({
                        $info = $this.Tag; $item = $info.item; $nv = [math]::Round([double]$this.Value, 2)
                        $item.val = $nv
                        [void](Send-KineticLiveConfig @{ $item.name = $nv })
                        $script:pulseEd.lblSt.Text = "Aplicado: $($item.label) → $nv$($item.unit)"
                    })
                    [Windows.Controls.Grid]::SetColumn($sl, 0); [void]$sp.Children.Add($sl)
                    [Windows.Controls.Grid]::SetColumn($vl, 1); [void]$sp.Children.Add($vl)
                    [Windows.Controls.Grid]::SetColumn($sp, 1); [void]$rg.Children.Add($sp)
                }
                'color' {
                    $cp = New-Object Windows.Controls.StackPanel; $cp.Orientation = 'Horizontal'; $cp.HorizontalAlignment = 'Right'; $cp.VerticalAlignment = 'Center'
                    $sw = New-Object Windows.Controls.Border; $sw.Width = 28; $sw.Height = 28; $sw.CornerRadius = [Windows.CornerRadius]::new(8); $sw.BorderBrush = $win.Resources['Outline']; $sw.BorderThickness = Th '1'; $sw.Margin = Th '0,0,8,0'
                    $sw.Background = Convert-WeColorToBrush "$($it.val)"
                    $bc = New-Object Windows.Controls.Button; $bc.Content = 'Escolher Cor'; $bc.Style = $dlg.Resources['PillTonal']; $bc.Padding = Th '12,5,12,5'; $bc.Tag = @{ item = $it; sw = $sw }
                    $bc.Add_Click({
                        $info = $this.Tag; $item = $info.item
                        $cd = New-Object System.Windows.Forms.ColorDialog; $cd.FullOpen = $true
                        if ($cd.ShowDialog() -eq 'OK') {
                            $c = $cd.Color; $inv = [Globalization.CultureInfo]::InvariantCulture
                            $weStr = "$([math]::Round($c.R/255.0,3).ToString($inv)) $([math]::Round($c.G/255.0,3).ToString($inv)) $([math]::Round($c.B/255.0,3).ToString($inv))"
                            $item.val = $weStr
                            $info.sw.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb($c.R, $c.G, $c.B))
                            [void](Send-KineticLiveConfig @{ $item.name = $weStr })
                            $script:pulseEd.lblSt.Text = "Cor aplicada: $($item.label)"
                        }
                    })
                    [void]$cp.Children.Add($sw); [void]$cp.Children.Add($bc)
                    [Windows.Controls.Grid]::SetColumn($cp, 1); [void]$rg.Children.Add($cp)
                }
                'file' {
                    $fp = New-Object Windows.Controls.Grid; $fp.VerticalAlignment = 'Center'
                    [void]$fp.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = '*' }))
                    [void]$fp.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 'Auto' }))
                    $tb = New-Object Windows.Controls.TextBox; $tb.Text = "$($it.val)"; $tb.Height = 28; $tb.VerticalContentAlignment = 'Center'; $tb.Background = $win.Resources['SurfaceHigh']; $tb.Foreground = $win.Resources['OnSurface']; $tb.BorderBrush = $win.Resources['Outline']
                    $bt = New-Object Windows.Controls.Button; $bt.Content = 'Procurar'; $bt.Padding = Th '10,4,10,4'; $bt.Margin = Th '6,0,0,0'; $bt.Style = $dlg.Resources['PillTonal']; $bt.Tag = @{ item = $it; tb = $tb }
                    $bt.Add_Click({
                        $info = $this.Tag; $item = $info.item
                        $ofd = New-Object System.Windows.Forms.OpenFileDialog; $ofd.Filter = 'Imagens/Vídeos|*.png;*.jpg;*.jpeg;*.webp;*.gif;*.mp4;*.webm|Todos|*.*'
                        if ($ofd.ShowDialog() -eq 'OK') {
                            $info.tb.Text = $ofd.FileName; $item.val = $ofd.FileName
                            [void](Send-KineticLiveConfig @{ $item.name = $ofd.FileName })
                            $script:pulseEd.lblSt.Text = "Aplicado: $($item.label)"
                        }
                    })
                    [Windows.Controls.Grid]::SetColumn($tb, 0); [void]$fp.Children.Add($tb)
                    [Windows.Controls.Grid]::SetColumn($bt, 1); [void]$fp.Children.Add($bt)
                    [Windows.Controls.Grid]::SetColumn($fp, 1); [void]$rg.Children.Add($fp)
                }
                default {
                    $tpG = New-Object Windows.Controls.Grid; $tpG.VerticalAlignment = 'Center'
                    [void]$tpG.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = '*' }))
                    [void]$tpG.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 'Auto' }))
                    $tb = New-Object Windows.Controls.TextBox; $tb.Text = "$($it.val)"; $tb.Height = 28; $tb.VerticalContentAlignment = 'Center'; $tb.Background = $win.Resources['SurfaceHigh']; $tb.Foreground = $win.Resources['OnSurface']; $tb.BorderBrush = $win.Resources['Outline']
                    $bt = New-Object Windows.Controls.Button; $bt.Content = 'OK'; $bt.Padding = Th '10,4,10,4'; $bt.Margin = Th '6,0,0,0'; $bt.Style = $dlg.Resources['PillTonal']; $bt.Tag = @{ item = $it; tb = $tb }
                    $bt.Add_Click({
                        $info = $this.Tag; $item = $info.item; $nv = $info.tb.Text
                        $item.val = $nv
                        [void](Send-KineticLiveConfig @{ $item.name = $nv })
                        $script:pulseEd.lblSt.Text = "Aplicado: $($item.label)"
                    })
                    [Windows.Controls.Grid]::SetColumn($tb, 0); [void]$tpG.Children.Add($tb)
                    [Windows.Controls.Grid]::SetColumn($bt, 1); [void]$tpG.Children.Add($bt)
                    [Windows.Controls.Grid]::SetColumn($tpG, 1); [void]$rg.Children.Add($tpG)
                }
            }

            # Botão ↺ Restaurar padrão deste ajuste fino
            $bRst = New-Object Windows.Controls.Border; $bRst.Width = 26; $bRst.Height = 26; $bRst.CornerRadius = [Windows.CornerRadius]::new(13); $bRst.HorizontalAlignment = 'Right'; $bRst.VerticalAlignment = 'Center'; $bRst.Cursor = $hand; $bRst.Background = [Windows.Media.Brushes]::Transparent; $bRst.ToolTip = "Restaurar padrão ($($it.defVal))"; $bRst.Tag = $it
            $bRstTxt = New-Object Windows.Controls.TextBlock; $bRstTxt.Text = '↺'; $bRstTxt.FontSize = 13; $bRstTxt.Foreground = $win.Resources['OnSurfaceVar']; $bRstTxt.HorizontalAlignment = 'Center'; $bRstTxt.VerticalAlignment = 'Center'
            $bRst.Child = $bRstTxt
            $bRst.Add_MouseEnter({ $this.Background = $win.Resources['SurfaceHigh'] })
            $bRst.Add_MouseLeave({ $this.Background = [Windows.Media.Brushes]::Transparent })
            $bRst.Add_MouseLeftButtonDown({
                param($s,$e); $e.Handled = $true
                $item = $s.Tag; $item.val = $item.defVal
                [void](Send-KineticLiveConfig @{ $item.name = $item.defVal })
                $script:pulseEd.lblSt.Text = "Restaurado padrão: $($item.label)"
                Render-PulseEdSection $script:pulseEd.activeIdx $script:pulseEd.tbSearch.Text
            })
            [Windows.Controls.Grid]::SetColumn($bRst, 2); [void]$rg.Children.Add($bRst)

            $row.Child = $rg
            [void]$rp.Children.Add($row)
        }
    }

    $btns = New-Object System.Collections.Generic.List[object]
    for ($gi = 0; $gi -lt $groups.Count; $gi++) {
        $g = $groups[$gi]
        $nb = New-Object Windows.Controls.Border
        $nb.CornerRadius = [Windows.CornerRadius]::new(12); $nb.Padding = Th '12,8,10,8'; $nb.Margin = Th '0,0,0,4'; $nb.Cursor = $hand
        $nb.Background = [Windows.Media.Brushes]::Transparent; $nb.Tag = $gi
        $ntb = New-Object Windows.Controls.TextBlock; $ntb.Text = "$($g.title) ($($g.items.Count))"; $ntb.FontSize = 12.5; $ntb.Foreground = $win.Resources['OnSurface']; $ntb.TextTrimming = 'CharacterEllipsis'
        $nb.Child = $ntb
        $nb.Add_MouseEnter({ if ([int]$this.Tag -ne $script:pulseEd.activeIdx) { $this.Background = $win.Resources['Surface'] } })
        $nb.Add_MouseLeave({ if ([int]$this.Tag -ne $script:pulseEd.activeIdx) { $this.Background = [Windows.Media.Brushes]::Transparent } })
        $nb.Add_MouseLeftButtonDown({
            param($s,$e); $e.Handled = $true
            $script:pulseEd.tbSearch.Text = ''
            Render-PulseEdSection ([int]$s.Tag) ''
        })
        [void]$leftPanel.Children.Add($nb)
        $btns.Add($nb)
    }
    $script:pulseEd.navBtns = $btns.ToArray()
    $tbSearch.Add_TextChanged({ Render-PulseEdSection $script:pulseEd.activeIdx $this.Text })
    $btnClose.Add_Click({ $script:pulseEd.dlg.Close() })

    Render-PulseEdSection 0 ''
    [void]$dlg.ShowDialog()
}
$ui.BtnPulseAllSettings.Add_Click({ Show-PulseLyricsAllSettingsDialog })

$ui.BtnPulseIdleImg.Add_Click({
    $ofd = New-Object System.Windows.Forms.OpenFileDialog
    $ofd.Title  = 'Escolher Imagem ou GIF para o modo Idle (sem música)'
    $ofd.Filter = 'Imagens e GIFs|*.png;*.jpg;*.jpeg;*.webp;*.gif|Todos os arquivos|*.*'
    if ($ofd.ShowDialog() -ne 'OK') { return }
    $ok = Send-KineticLiveConfig @{ clockstyle = 'mond'; idlebgmode = 'image'; idlebgfile = $ofd.FileName }
    Set-Status $(if ($ok) { "Fundo Idle (Imagem/GIF) aplicado: $(Split-Path $ofd.FileName -Leaf)" } else { "Fundo Idle salvo: $(Split-Path $ofd.FileName -Leaf)" })
})

$ui.BtnPulseIdleVid.Add_Click({
    $ofd = New-Object System.Windows.Forms.OpenFileDialog
    $ofd.Title  = 'Escolher Vídeo animado (.mp4 / .webm) para o modo Idle (sem música)'
    $ofd.Filter = 'Vídeos MP4 / WebM|*.mp4;*.webm|Todos os arquivos|*.*'
    if ($ofd.ShowDialog() -ne 'OK') { return }
    $ok = Send-KineticLiveConfig @{ clockstyle = 'mond'; idlebgmode = 'video'; idlevidfile = $ofd.FileName }
    Set-Status $(if ($ok) { "Fundo Idle (Vídeo) aplicado: $(Split-Path $ofd.FileName -Leaf)" } else { "Fundo Idle (Vídeo) salvo: $(Split-Path $ofd.FileName -Leaf)" })
})

# ---------------- Assistência do Dispositivo (TODAS as funções do Microsoft PC Manager) ----------------
function Set-CareBusy([bool]$busy, [string]$msg = '') {
    $ui.CareActionBar.Visibility = if ($busy) { 'Visible' } else { 'Collapsed' }
    if ($busy) {
        $rot = New-Object Windows.Media.Animation.DoubleAnimation(0, 360, [Windows.Duration]([TimeSpan]::FromMilliseconds(1600)))
        $rot.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $ui.CareRingRot.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $rot)
        $ui.CareRingHalo.Opacity = 0.95
        if ($msg) { $ui.TxtCareGrade.Text = $msg }
    } else {
        $ui.CareRingRot.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null)
        $ui.CareRingHalo.Opacity = 0.45
    }
}
function Pulse-CareSuccess([string]$feedbackText = '') {
    $ease = New-Object Windows.Media.Animation.QuinticEase; $ease.EasingMode = 'EaseOut'
    $a1 = New-Object Windows.Media.Animation.DoubleAnimation(1.0, 1.09, [Windows.Duration]([TimeSpan]::FromMilliseconds(180))); $a1.AutoReverse = $true; $a1.EasingFunction = $ease
    $ui.CareScoreScale.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $a1)
    $ui.CareScoreScale.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $a1)
    if ($feedbackText) {
        $ui.TxtCareFeedback.Text = "✓  $feedbackText"
        $ui.CareFeedbackPill.Visibility = 'Visible'
        $ui.CareFeedbackPill.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Object Windows.Media.Animation.DoubleAnimation(0.0, 1.0, [Windows.Duration]([TimeSpan]::FromMilliseconds(220)))))
    }
}

# Carregamento assíncrono da aba Assistência (com anel girando + barras animadas!)
$script:careJob = $null
$script:careTimer = New-Object Windows.Threading.DispatcherTimer
$script:careTimer.Interval = [TimeSpan]::FromMilliseconds(120)
$script:careTimer.Add_Tick({
    if (-not $script:careJob) { $script:careTimer.Stop(); return }
    if (-not $script:careJob.Async.IsCompleted) { return }
    $script:careTimer.Stop()
    Set-CareBusy $false
    try {
        $res = $script:careJob.Ps.EndInvoke($script:careJob.Async)
        if ($res -and $res.Count -gt 0) { Render-CareSnapshot $res[0] }
    } catch { $ui.TxtCareSummary.Text = "Erro: $($_.Exception.Message)" }
    finally { try { $script:careJob.Ps.Dispose() } catch { }; $script:careJob = $null }
})
function Update-CareTabAsync {
    if ($script:careJob) { return }
    Set-CareBusy $true 'Verificando…'
    $ps = [PowerShell]::Create()
    [void]$ps.AddScript(". '$PSScriptRoot\device-care.ps1'; Get-DeviceHealthSnapshot")
    $script:careJob = @{ Ps = $ps; Async = $ps.BeginInvoke() }
    $script:careTimer.Start()
}
function Render-CareSnapshot($snap) {
    try {
        $ui.TxtCareScore.Text = "$($snap.Score)"
        $ui.TxtCareGrade.Text = $snap.Grade
        $ui.TxtCareSummary.Text = "RAM: $($snap.UsedRamGB) / $($snap.TotalRamGB) GB ($($snap.RamPct)%)  ·  Temporários: $($snap.TempMB) MB  ·  Cache navegadores: $($snap.BrowserCacheMB) MB  ·  Inicialização: $($snap.StartupEnabled) ativos"
        $ui.TxtCareIssues.Text = 'Health Check: ' + ($snap.Issues -join ' · ')
        $ui.TxtPcMgrStatus.Text = if ($snap.PcManagerOk) { 'Microsoft PC Manager integrado' + $(if ($snap.PcManagerSvc) { ' (serviço ativo)' } else { '' }) } else { 'Microsoft PC Manager não instalado' }
        $defState = if ($snap.DefenderOk) { 'Protegido (Tempo real ativo)' } else { 'Atenção: proteção desativada' }
        $ui.TxtDefenderDetail.Text = "Windows Defender: $defState`nDefinições: $($snap.DefenderVer)  ·  Último scan rápido: $($snap.DefenderScan)"

        $ease = New-Object Windows.Media.Animation.QuinticEase; $ease.EasingMode = 'EaseOut'
        $ui.CareDiskList.Children.Clear()
        foreach ($d in $snap.Disks) {
            $g = New-Object Windows.Controls.Grid; $g.Margin = Th '0,0,0,8'
            [void]$g.RowDefinitions.Add((New-Object Windows.Controls.RowDefinition))
            [void]$g.RowDefinitions.Add((New-Object Windows.Controls.RowDefinition))
            $top = New-Object Windows.Controls.Grid
            $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $d.Label; $t1.FontSize = 12.5; $t1.FontWeight = 'SemiBold'; $t1.Foreground = $win.Resources['OnSurface']
            $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = "$($d.FreeGB) GB livres ($($d.UsedPct)%)"; $t2.HorizontalAlignment = 'Right'; $t2.FontSize = 12; $t2.Foreground = $win.Resources['OnSurfaceVar']
            [void]$top.Children.Add($t1); [void]$top.Children.Add($t2)
            [Windows.Controls.Grid]::SetRow($top, 0); [void]$g.Children.Add($top)
            $barBg = New-Object Windows.Controls.Border; $barBg.Height = 8; $barBg.CornerRadius = 4; $barBg.Margin = Th '0,4,0,0'; $barBg.Background = $win.Resources['Surface']
            $pb = New-Object Windows.Controls.ProgressBar; $pb.Minimum = 0; $pb.Maximum = 100; $pb.Value = 0; $pb.Height = 8; $pb.Background = [Windows.Media.Brushes]::Transparent; $pb.BorderThickness = Th 0; $pb.Foreground = $win.Resources['Primary']
            $aBar = New-Object Windows.Media.Animation.DoubleAnimation(0.0, [double]$d.UsedPct, [Windows.Duration]([TimeSpan]::FromMilliseconds(480))); $aBar.EasingFunction = $ease
            $pb.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, $aBar)
            $barBg.Child = $pb
            [Windows.Controls.Grid]::SetRow($barBg, 1); [void]$g.Children.Add($barBg)
            [void]$ui.CareDiskList.Children.Add($g)
        }
        $ui.CareProcList.Items.Clear()
        foreach ($pr in $snap.TopProcesses) {
            $tb = New-Object Windows.Controls.TextBlock
            $tagTxt = if ($pr.Protected) { ' [Sistema]' } else { '' }
            $tb.Text = "$($pr.Name) (PID $($pr.Id))   —   $($pr.RamMB) MB$tagTxt"
            $tb.Tag = $pr; $tb.FontSize = 12.5; $tb.Foreground = $win.Resources['OnSurface']
            [void]$ui.CareProcList.Items.Add($tb)
        }
        $ui.CareStartupList.Children.Clear()
        foreach ($sa in $snap.StartupApps) {
            $lbl = if ($sa.Enabled) { "$($sa.Name) · Ativo" } else { "$($sa.Name) · Pausado" }
            [void]$ui.CareStartupList.Children.Add((New-Chip $lbl $sa.Enabled @{ kind = 'carestart'; name = $sa.Name; enabled = $sa.Enabled }))
        }
        # Atualiza barras animadas de CPU, RAM e Disco C: no Hero
        try {
            $m = Get-LiveSystemMeters
            $ui.TxtCareCpuPct.Text  = "$($m.CpuPct)%"
            $ui.TxtCareRamPct.Text  = "$($m.RamPct)%"
            $ui.TxtCareDiskPct.Text = "$($m.DiskPct)%"
            $maxW = 140.0
            $ui.CareCpuBar.BeginAnimation([Windows.FrameworkElement]::WidthProperty,  (New-Object Windows.Media.Animation.DoubleAnimation([Math]::Max(8, $maxW * $m.CpuPct / 100.0),  [Windows.Duration]([TimeSpan]::FromMilliseconds(420)))))
            $ui.CareRamBar.BeginAnimation([Windows.FrameworkElement]::WidthProperty,  (New-Object Windows.Media.Animation.DoubleAnimation([Math]::Max(8, $maxW * $m.RamPct / 100.0),  [Windows.Duration]([TimeSpan]::FromMilliseconds(420)))))
            $ui.CareDiskBar.BeginAnimation([Windows.FrameworkElement]::WidthProperty, (New-Object Windows.Media.Animation.DoubleAnimation([Math]::Max(8, $maxW * $m.DiskPct / 100.0), [Windows.Duration]([TimeSpan]::FromMilliseconds(420)))))
        } catch {}
        Pulse-CareSuccess
    } catch { $ui.TxtCareSummary.Text = "Erro: $($_.Exception.Message)" }
}
function Update-CareTab { Update-CareTabAsync }
$ui.BtnCareOptimize.Add_Click({
    Set-CareBusy $true 'Otimizando…'
    Show-ApplyingStatus 'Otimizando…'
    $r = Invoke-DeviceBoost
    Set-CareBusy $false
    Update-CareTab
    Pulse-CareSuccess "Boost concluído · $($r.RamFreedMB) MB RAM + $($r.DiskFreedMB) MB disco liberados"
    Show-AppliedStatus 'Aplicado'
})
$ui.BtnCareDeepClean.Add_Click({
    Set-CareBusy $true 'Limpando…'
    Show-ApplyingStatus 'Limpando…'
    $r = Invoke-DeviceDeepCleanup -Temp ([bool]$ui.ChkCleanTemp.IsChecked) -RecycleBin ([bool]$ui.ChkCleanRecycle.IsChecked) -BrowserCache ([bool]$ui.ChkCleanBrowser.IsChecked) -Logs ([bool]$ui.ChkCleanLogs.IsChecked)
    Set-CareBusy $false
    Update-CareTab
    Pulse-CareSuccess "Limpeza concluída · $($r.FreedMB) MB liberados ($($r.Removed) arquivos)"
    Show-AppliedStatus 'Aplicado'
})
$ui.BtnCareKillProc.Add_Click({
    $it = $ui.CareProcList.SelectedItem
    if (-not $it -or -not $it.Tag) { Set-Status 'Selecione um processo na lista primeiro.'; return }
    $pr = $it.Tag
    try {
        [void](Stop-UserProcessSafe $pr.Id $pr.Name)
        Update-CareTab
        Set-Status "Processo '$($pr.Name)' finalizado."
    } catch { Set-Status "Não foi possível finalizar: $($_.Exception.Message)" }
})
$ui.BtnCareScanLarge.Add_Click({
    Set-Status 'Procurando arquivos grandes (> 150 MB)…'
    $ui.CareLargeList.Items.Clear()
    $files = @(Find-LargeFiles '' 150 20)
    if ($files.Count -eq 0) {
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Nenhum arquivo maior que 150 MB encontrado nas pastas de usuário.'; $tb.Foreground = $win.Resources['OnSurfaceVar']
        [void]$ui.CareLargeList.Items.Add($tb)
    } else {
        foreach ($lf in $files) {
            $tb = New-Object Windows.Controls.TextBlock
            $tb.Text = "$($lf.SizeMB) MB   ·   $($lf.Name)   ($($lf.Dir))"
            $tb.Tag = $lf; $tb.FontSize = 12.5; $tb.Foreground = $win.Resources['OnSurface']
            [void]$ui.CareLargeList.Items.Add($tb)
        }
    }
    Set-Status "Busca concluída: $($files.Count) arquivo(s) grande(s) encontrado(s)."
})
$ui.BtnCareOpenLarge.Add_Click({
    $it = $ui.CareLargeList.SelectedItem
    if ($it -and $it.Tag) { Start-Process 'explorer.exe' -ArgumentList "/select,`"$($it.Tag.Path)`"" }
})
$ui.BtnCareDelLarge.Add_Click({
    $it = $ui.CareLargeList.SelectedItem
    if (-not $it -or -not $it.Tag) { Set-Status 'Selecione um arquivo grande na lista primeiro.'; return }
    $lf = $it.Tag
    if ([Windows.MessageBox]::Show("Enviar '$($lf.Name)' ($($lf.SizeMB) MB) para a Lixeira?", 'Enviar para Lixeira', 'YesNo', 'Question') -eq 'Yes') {
        try {
            [void](Move-FileToRecycleBin $lf.Path)
            $ui.CareLargeList.Items.Remove($it)
            Set-Status "Arquivo '$($lf.Name)' enviado para a Lixeira."
        } catch { Set-Status "Erro ao mover para Lixeira: $($_.Exception.Message)" }
    }
})
$ui.BtnCareQuickScan.Add_Click({ [void](Start-DefenderQuickScan); Set-Status 'Verificação Rápida do Windows Defender iniciada em segundo plano.' })
$ui.BtnOpenPcMgr.Add_Click({ [void](Open-MicrosoftPCManager); Set-Status 'Microsoft PC Manager aberto.' })
$ui.BtnCareRefresh.Add_Click({ Update-CareTab; Set-Status 'Health Check atualizado.' })
$ui.BtnCareDefender.Add_Click({ Start-Process 'windowsdefender://' })
$ui.BtnCareStorage.Add_Click({ Start-Process 'ms-settings:storagesense' })
$ui.BtnCareUpdate.Add_Click({ Start-Process 'ms-settings:windowsupdate' })
$ui.BtnCareDefaultApps.Add_Click({ Start-Process 'ms-settings:defaultapps' })
$ui.BtnCareAppsFeatures.Add_Click({ Start-Process 'ms-settings:appsfeatures' })
$ui.BtnCareSnip.Add_Click({ Start-Process 'ms-screenclip:' })
$ui.BtnCareGameBar.Add_Click({ Start-Process 'ms-gamebar:' })
$ui.BtnCareTaskMgr.Add_Click({ Start-Process 'taskmgr.exe' })
$ui.BtnCareResMon.Add_Click({ Start-Process 'resmon.exe' })
$ui.BtnCareCleanMgr.Add_Click({ Start-Process 'cleanmgr.exe' })
$ui.BtnCareNotepad.Add_Click({ Start-Process 'notepad.exe' })
$ui.BtnCareCalc.Add_Click({ Start-Process 'calc.exe' })

# ---------------- Windhawk Hub (Cards com Preview Oficial + Sub-abas Limpas) ----------------
$script:whCurStyler    = 'windows-11-taskbar-styler'
$script:whModsCache    = @()
$script:whModFilter    = 'all'
$script:whSelectedTheme = $null
$script:whSubTab       = 'themes'
$script:whImgCache     = @{}

function Get-WhPreviewBitmap([string]$url, [int]$decodeW = 240) {
    if (-not $url) { return $null }
    $ck = "$url|$decodeW"
    if ($script:whImgCache.ContainsKey($ck)) { return $script:whImgCache[$ck] }
    try {
        $bi = New-Object Windows.Media.Imaging.BitmapImage
        $bi.BeginInit()
        $bi.UriSource = New-Object System.Uri($url, [System.UriKind]::Absolute)
        $bi.DecodePixelWidth = $decodeW
        $bi.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bi.EndInit()
        $script:whImgCache[$ck] = $bi
        return $bi
    } catch { return $null }
}

function Set-WhSubTab([string]$tab) {
    $script:whSubTab = $tab
    $ui.WhSubPanelThemes.Visibility   = if ($tab -eq 'themes')   { 'Visible' } else { 'Collapsed' }
    $ui.WhSubPanelMods.Visibility     = if ($tab -eq 'mods')     { 'Visible' } else { 'Collapsed' }
    $ui.WhSubPanelCatalog.Visibility  = if ($tab -eq 'catalog')  { 'Visible' } else { 'Collapsed' }
    $ui.WhSubPanelExcludes.Visibility = if ($tab -eq 'excludes') { 'Visible' } else { 'Collapsed' }
    $pill   = $win.Resources['Pill']
    $tonal  = $win.Resources['PillTonal']
    $ui.BtnWhSubThemes.Style   = if ($tab -eq 'themes')   { $pill } else { $tonal }
    $ui.BtnWhSubMods.Style     = if ($tab -eq 'mods')     { $pill } else { $tonal }
    $ui.BtnWhSubCatalog.Style  = if ($tab -eq 'catalog')  { $pill } else { $tonal }
    $ui.BtnWhSubExcludes.Style = if ($tab -eq 'excludes') { $pill } else { $tonal }
}
$ui.BtnWhSubThemes.Add_Click({   Set-WhSubTab 'themes' })
$ui.BtnWhSubMods.Add_Click({     Set-WhSubTab 'mods'; Update-WindhawkModList })
$ui.BtnWhSubCatalog.Add_Click({  Set-WhSubTab 'catalog'; Update-WindhawkCatalog })
$ui.BtnWhSubExcludes.Add_Click({ Set-WhSubTab 'excludes' })

$script:whCatalogCache = @()
$script:whCatSelectedMod = $null
$script:whCatPaneOpen = $true

function Set-WhCatPaneVisible([bool]$open) {
    $script:whCatPaneOpen = $open
    $ui.WhCatalogDetailsPane.Visibility = if ($open) { 'Visible' } else { 'Collapsed' }
    $ui.WhCatGapCol.Width  = New-Object Windows.GridLength($(if ($open) { 12 } else { 0 }))
    $ui.WhCatPaneCol.Width = New-Object Windows.GridLength($(if ($open) { 352 } else { 0 }))
    $ui.BtnWhCatTogglePane.Style = if ($open) { $win.Resources['Pill'] } else { $win.Resources['PillTonal'] }
}
$ui.BtnWhCatTogglePane.Add_Click({ Set-WhCatPaneVisible (-not $script:whCatPaneOpen) })

function Invoke-WhCatInstallOrRemove($modObj, $sourceBtn = $null) {
    if (-not $modObj) { return }
    if ($modObj.Installed) {
        if ([Windows.MessageBox]::Show("Desinstalar o mod '$($modObj.Name)' do Windhawk?", 'Desinstalar Mod', 'YesNo', 'Question') -ne 'Yes') { return }
        Show-ApplyingStatus "Removendo $($modObj.Name)…"
        if (Invoke-WindhawkAction @{ op = 'uninstallMod'; mod = $modObj.Id }) {
            [void](Sync-WindhawkCatalogInstalledState $script:whCatalogCache)
            Update-WindhawkTab; Update-WindhawkCatalog
            Show-AppliedStatus "Mod '$($modObj.Name)' removido!"
        } else { Show-AppliedStatus 'Erro ao remover mod' }
        return
    }

    # Instalação assíncrona 100% silenciosa (sem janela PowerShell) com barra de progresso nítida DENTRO do botão!
    $proc = Start-WindhawkActionAsync @{ op = 'installMod'; mod = $modObj.Id }
    if (-not $proc) { Show-AppliedStatus 'Instalação cancelada'; return }

    $targetBtn = if ($sourceBtn) { $sourceBtn } else { $ui.BtnWhCatDetInstall }
    $origContent = $targetBtn.Content
    $origPad     = $targetBtn.Padding
    $origWidth   = $targetBtn.Width
    $origBg      = $targetBtn.Background
    $targetBtn.IsHitTestVisible = $false
    $targetBtn.Padding = New-Object Windows.Thickness(0)
    $targetBtn.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromRgb(26, 28, 38))
    $btnW = if ($targetBtn -eq $ui.BtnWhCatDetInstall) { 260 } else { 148 }
    $targetBtn.Width = $btnW

    $pGrid = New-Object Windows.Controls.Grid
    $pGrid.Width = $btnW; $pGrid.Height = 32
    $pTrack = New-Object Windows.Controls.Border
    $pTrack.CornerRadius = New-Object Windows.CornerRadius(16)
    $pTrack.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromRgb(28, 30, 42))
    $pTrack.BorderBrush = $win.Resources['Primary']
    $pTrack.BorderThickness = New-Object Windows.Thickness(1)
    $pFill = New-Object Windows.Controls.Border
    $pFill.CornerRadius = New-Object Windows.CornerRadius(16)
    $pFill.HorizontalAlignment = 'Left'
    $pFill.Width = 22
    $pFill.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromRgb(76, 141, 246))
    $pTxt = New-Object Windows.Controls.TextBlock
    $pTxt.Text = 'Baixando 10%'
    $pTxt.FontSize = 11.5; $pTxt.FontWeight = 'SemiBold'
    $pTxt.Foreground = [Windows.Media.Brushes]::White
    $pTxt.HorizontalAlignment = 'Center'; $pTxt.VerticalAlignment = 'Center'
    [void]$pGrid.Children.Add($pTrack)
    [void]$pGrid.Children.Add($pFill)
    [void]$pGrid.Children.Add($pTxt)
    $targetBtn.Content = $pGrid

    $ctx = [pscustomobject]@{
        Proc = $proc; Btn = $targetBtn; Orig = $origContent; OrigPad = $origPad; OrigW = $origWidth; OrigBg = $origBg; BtnW = $btnW
        Fill = $pFill; Txt = $pTxt; Mod = $modObj; CurPct = 10.0; TargetPct = 18.0
    }
    $t = New-Object Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromMilliseconds(85)
    $t.Tag = $ctx
    $t.Add_Tick({
        $c = $this.Tag
        $progFile = 'C:\ProgramData\MonetIconPack\cache\wh-progress.txt'
        if (Test-Path $progFile) {
            try {
                $parts = ((Get-Content $progFile -Raw -Encoding UTF8).Trim()) -split '\|', 2
                if ($parts.Count -ge 2) {
                    $np = [double]$parts[0]
                    if ($np -gt $c.TargetPct) { $c.TargetPct = $np }
                    $c.Txt.Text = "$($parts[1]) $([int]$c.CurPct)%"
                }
            } catch {}
        }
        if ($c.CurPct -lt $c.TargetPct) { $c.CurPct = [Math]::Min($c.TargetPct, $c.CurPct + 3.5) }
        elseif ($c.CurPct -lt 90) { $c.CurPct += 0.65 }
        $c.Fill.Width = [Math]::Max(18, ($c.BtnW * ($c.CurPct / 100.0)))

        if ($c.Proc.HasExited) {
            $this.Stop()
            $resFile = 'C:\ProgramData\MonetIconPack\cache\wh-action-result.txt'
            $res = if (Test-Path $resFile) { (Get-Content $resFile -Raw -Encoding UTF8).Trim() } else { '' }
            $c.Btn.IsHitTestVisible = $true
            $c.Btn.Padding = $c.OrigPad
            $c.Btn.Width   = $c.OrigW
            $c.Btn.Background = $c.OrigBg
            if ($res -like 'OK*') {
                $c.Fill.Width = $c.BtnW
                $c.Txt.Text = 'Instalado ✓'
                [void](Sync-WindhawkCatalogInstalledState $script:whCatalogCache)
                Update-WindhawkTab; Update-WindhawkCatalog
                Show-AppliedStatus "Mod '$($c.Mod.Name)' instalado!"
            } else {
                $c.Btn.Content = $c.Orig
                $errMsg = if ($res) { $res -replace '^ERR:', '' } else { 'Falha na compilação do mod.' }
                [Windows.MessageBox]::Show("Não foi possível instalar '$($c.Mod.Name)':`n$errMsg", 'Catálogo Windhawk', 'OK', 'Warning') | Out-Null
                Show-AppliedStatus 'Falha na instalação'
            }
        }
    })
    $t.Start()
}

function Show-WhCatalogDetails($cm) {
    if (-not $cm) { return }
    $script:whCatSelectedMod = $cm
    if (-not $script:whCatPaneOpen) { Set-WhCatPaneVisible $true }

    # Destaca o card selecionado na lista
    foreach ($ch in $ui.WhCatalogList.Children) {
        if ($ch -is [Windows.Controls.Border] -and $ch.Tag) {
            $isSel = ($ch.Tag.Id -eq $cm.Id)
            $ch.BorderThickness = New-Object Windows.Thickness($(if ($isSel) { 1.5 } else { 0 }))
            $ch.BorderBrush = if ($isSel) { $win.Resources['Primary'] } else { $null }
        }
    }

    $ui.TxtWhCatDetTitle.Text = $cm.Name
    $ui.TxtWhCatDetSub.Text   = "por $($cm.Author) · v$($cm.Version) · ID: $($cm.Id)"
    $ui.TxtWhCatPropStatus.Text = if ($cm.Installed) { '● Instalado' } else { '○ Disponível' }
    $ui.TxtWhCatPropRating.Text = "★ $($cm.Rating) / 5.0"
    $ui.TxtWhCatPropUsers.Text  = "$($cm.Users)"
    $ui.TxtWhCatPropProc.Text   = 'Carregando…'
    $ui.TxtWhCatDetHow.Text     = if ($cm.Desc) { "$($cm.Desc)`n`nCarregando detalhes e preview oficial…" } else { 'Carregando detalhes…' }

    $ui.BtnWhCatDetInstall.Visibility = 'Visible'
    $ui.BtnWhCatDetInstall.Content = if ($cm.Installed) { 'Desinstalar mod' } else { 'Baixar e Instalar' }
    $ui.BtnWhCatDetInstall.Style   = if ($cm.Installed) { $win.Resources['PillTonal'] } else { $win.Resources['Pill'] }

    # Busca assíncrona em segundo plano (zero travamento da interface ao clicar nos mods!)
    $script:whDetReqId = if ($script:whDetReqId) { $script:whDetReqId + 1 } else { 1 }
    $reqId = $script:whDetReqId
    $hubScript = Join-Path $PSScriptRoot 'windhawk-hub.ps1'
    $psJob = [PowerShell]::Create()
    [void]$psJob.AddScript({
        param($hubPath, $modId)
        . $hubPath
        Get-WindhawkCatalogModDetails $modId
    }).AddArgument($hubScript).AddArgument($cm.Id)
    $handle = $psJob.BeginInvoke()

    $dt = New-Object Windows.Threading.DispatcherTimer
    $dt.Interval = [TimeSpan]::FromMilliseconds(75)
    $dt.Tag = [pscustomobject]@{ PS = $psJob; Handle = $handle; ReqId = $reqId; Mod = $cm }
    $dt.Add_Tick({
        $c = $this.Tag
        if (-not $c.Handle.IsCompleted) { return }
        $this.Stop()
        $det = $null
        try { $det = $c.PS.EndInvoke($c.Handle) | Select-Object -First 1 } catch {}
        try { $c.PS.Dispose() } catch {}
        if ($c.ReqId -ne $script:whDetReqId) { return }
        if ($det) {
            $ui.TxtWhCatPropProc.Text = $det.Include
            $ui.TxtWhCatDetHow.Text   = if ($det.HowItWorks) { $det.HowItWorks } else { $c.Mod.Desc }
            $bmp = Get-WhPreviewBitmap $det.PreviewUrl 520
            if ($bmp) {
                $ui.ImgWhCatPreview.Source = $bmp
                $ui.TxtWhCatPreviewFallback.Visibility = 'Collapsed'
            } else {
                $ui.ImgWhCatPreview.Source = $null
                $ui.TxtWhCatPreviewFallback.Text = "$($c.Mod.Name)`n(Sem imagem oficial no README)"
                $ui.TxtWhCatPreviewFallback.Visibility = 'Visible'
            }
        } else {
            $ui.TxtWhCatPropProc.Text = 'Todos os processos'
            $ui.TxtWhCatDetHow.Text   = $c.Mod.Desc
        }
    })
    $dt.Start()
}

$ui.BtnWhCatDetInstall.Add_Click({ Invoke-WhCatInstallOrRemove $script:whCatSelectedMod $this })

function Update-WindhawkCatalog([switch]$Force) {
    if ($Force -or $script:whCatalogCache.Count -eq 0) {
        $ui.TxtWhCatInfo.Text = 'Baixando catálogo oficial do Windhawk…'
        $script:whCatalogCache = @(Get-WindhawkCatalog -ForceRefresh:$Force)
    } else {
        [void](Sync-WindhawkCatalogInstalledState $script:whCatalogCache)
    }
    if ($script:whCatSelectedMod) {
        $selMatch = $script:whCatalogCache | Where-Object { $_.Id -eq $script:whCatSelectedMod.Id } | Select-Object -First 1
        if ($selMatch) {
            $script:whCatSelectedMod = $selMatch
            $ui.TxtWhCatPropStatus.Text   = if ($selMatch.Installed) { '● Instalado' } else { '○ Disponível' }
            $ui.BtnWhCatDetInstall.Content = if ($selMatch.Installed) { 'Desinstalar mod' } else { 'Baixar e Instalar' }
            $ui.BtnWhCatDetInstall.Style   = if ($selMatch.Installed) { $win.Resources['PillTonal'] } else { $win.Resources['Pill'] }
        }
    }
    $q = "$($ui.TxtWhCatSearch.Text)".Trim()
    $ui.WhCatalogList.Children.Clear()
    $baseCat = $script:whCatalogCache
    if ($script:whCatOnly62) {
        $c62 = Get-Curated62ModsSet
        $baseCat = @($baseCat | Where-Object { $c62.ContainsKey("$($_.Id)".ToLowerInvariant()) })
    }
    $filtered = if ($q) {
        @($baseCat | Where-Object { ($_.Name -like "*$q*") -or ($_.Id -like "*$q*") -or ($_.Desc -like "*$q*") -or ($_.Author -like "*$q*") } | Select-Object -First 65)
    } else {
        @($baseCat | Select-Object -First $(if ($script:whCatOnly62) { 65 } else { 45 }))
    }
    $ui.TxtWhCatInfo.Text = "Mostrando $($filtered.Count) de $($baseCat.Count) mods $(if ($script:whCatOnly62) { 'do Padrão Oficial (62)' } else { 'oficiais' }) · Clique em um mod para ver foto e como funciona no painel ao lado"
    foreach ($cm in $filtered) {
        $card = New-Object Windows.Controls.Border
        $card.CornerRadius = New-Object Windows.CornerRadius(16)
        $card.Background = $win.Resources['Surface']
        $card.Padding = New-Object Windows.Thickness(14,10,14,10)
        $card.Margin = New-Object Windows.Thickness(0,0,0,8)
        $card.Cursor = [Windows.Input.Cursors]::Hand
        $card.Tag = $cm

        $g = New-Object Windows.Controls.Grid
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = New-Object Windows.GridLength(1, [Windows.GridUnitType]::Star)
        $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = [Windows.GridLength]::Auto
        [void]$g.ColumnDefinitions.Add($c1); [void]$g.ColumnDefinitions.Add($c2)

        $sp = New-Object Windows.Controls.StackPanel
        $top = New-Object Windows.Controls.StackPanel; $top.Orientation = 'Horizontal'
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = "$($cm.Name)  v$($cm.Version)"; $t1.FontSize = 13.5; $t1.FontWeight = 'SemiBold'; $t1.Foreground = $win.Resources['OnSurface']; $t1.VerticalAlignment = 'Center'
        [void]$top.Children.Add($t1)
        $metaStr = "★ $($cm.Rating) · $($cm.Users) usuários"
        if ($cm.Installed) { $metaStr = "● Instalado · $metaStr" }
        $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = New-Object Windows.CornerRadius(9); $bd.Padding = New-Object Windows.Thickness(8,2,8,2); $bd.Margin = New-Object Windows.Thickness(8,0,0,0)
        $bd.Background = if ($cm.Installed) { $win.Resources['SecondaryContainer'] } else { $win.Resources['SurfaceHigh'] }
        $bt = New-Object Windows.Controls.TextBlock; $bt.Text = $metaStr; $bt.FontSize = 10.5; $bt.FontWeight = 'SemiBold'
        $bt.Foreground = if ($cm.Installed) { $win.Resources['OnSecondaryContainer'] } else { $win.Resources['OnSurfaceVar'] }
        $bd.Child = $bt
        [void]$top.Children.Add($bd)
        [void]$sp.Children.Add($top)

        $ds = New-Object Windows.Controls.TextBlock; $ds.Text = "$($cm.Desc)  (por $($cm.Author))"; $ds.FontSize = 12; $ds.Foreground = $win.Resources['OnSurfaceVar']; $ds.Margin = New-Object Windows.Thickness(0,3,12,0); $ds.TextWrapping = 'Wrap'
        [void]$sp.Children.Add($ds)
        [void]$g.Children.Add($sp)

        $btn = New-Object Windows.Controls.Button
        $btn.Style = if ($cm.Installed) { $win.Resources['PillTonal'] } else { $win.Resources['Pill'] }
        $btn.Content = if ($cm.Installed) { 'Desinstalar' } else { 'Instalar' }
        $btn.VerticalAlignment = 'Center'
        $btn.Tag = $cm
        [Windows.Controls.Grid]::SetColumn($btn, 1)
        $btn.Add_Click({
            $_.Handled = $true
            Invoke-WhCatInstallOrRemove $this.Tag $this
        })
        [void]$g.Children.Add($btn)

        $card.Child = $g
        $card.Add_MouseLeftButtonDown({ Show-WhCatalogDetails $this.Tag })
        [void]$ui.WhCatalogList.Children.Add($card)
    }
    if ($filtered.Count -gt 0 -and (-not $script:whCatSelectedMod)) {
        Show-WhCatalogDetails $filtered[0]
    }
}
$ui.TxtWhCatSearch.Add_TextChanged({
    $ui.TxtWhCatSearchHint.Visibility = if ($ui.TxtWhCatSearch.Text) { 'Collapsed' } else { 'Visible' }
    Update-WindhawkCatalog
})
$script:whCatOnly62 = $false
$ui.BtnWhCatOnly62.Add_Click({
    $script:whCatOnly62 = -not $script:whCatOnly62
    $ui.BtnWhCatOnly62.Style = if ($script:whCatOnly62) { $win.Resources['Pill'] } else { $win.Resources['PillTonal'] }
    Update-WindhawkCatalog
})
$ui.BtnWhCatRefresh.Add_Click({ Update-WindhawkCatalog -Force; Show-AppliedStatus 'Catálogo atualizado' })

function Set-WhHeroTheme($th, [string]$curT, [string]$stylerLabel) {
    $script:whSelectedTheme = $th
    if (-not $th) { return }
    $isCur = ($curT -eq $th.Key)
    $ui.TxtWhHeroTitle.Text = $th.Label
    $ui.TxtWhHeroBadge.Text = if ($isCur) { '● Em uso agora' } else { 'Pré-visualizando' }
    $ui.TxtWhHeroSub.Text   = "$stylerLabel · $(if ($th.PreviewUrl) { 'Preview oficial do Windhawk' } else { 'Tema embutido do Styler' })"
    $ui.BtnWhApplySelectedTheme.Content = if ($isCur) { 'Reaplicar tema' } else { 'Aplicar este tema' }
    $bmp = Get-WhPreviewBitmap $th.PreviewUrl 420
    if ($bmp) {
        $ui.ImgWhHeroPreview.Source = $bmp
        $ui.TxtWhHeroFallback.Visibility = 'Collapsed'
    } else {
        $ui.ImgWhHeroPreview.Source = $null
        $ui.TxtWhHeroFallback.Text = $th.Label
        $ui.TxtWhHeroFallback.Visibility = 'Visible'
    }
}

function New-WhThemeCard($th, [bool]$isCur, [string]$stylerLabel) {
    $card = New-Object Windows.Controls.Border
    $card.Width = 204; $card.Height = 136; $card.Margin = New-Object Windows.Thickness(0,0,10,10)
    $card.CornerRadius = New-Object Windows.CornerRadius(16)
    $card.Background = $win.Resources['Surface']
    $card.BorderThickness = New-Object Windows.Thickness($(if ($isCur) { 2 } else { 1 }))
    $card.BorderBrush = if ($isCur) { $win.Resources['Primary'] } else { $win.Resources['Outline'] }
    $card.Cursor = [Windows.Input.Cursors]::Hand
    $card.Padding = New-Object Windows.Thickness(8)
    $card.Tag = @{ theme = $th; cur = $isCur; stylerLabel = $stylerLabel }

    $sp = New-Object Windows.Controls.StackPanel
    $imgWrap = New-Object Windows.Controls.Border
    $imgWrap.Height = 82; $imgWrap.CornerRadius = New-Object Windows.CornerRadius(10)
    $imgWrap.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromRgb(20, 20, 24))
    $imgWrap.ClipToBounds = $true

    $g = New-Object Windows.Controls.Grid
    $fb = New-Object Windows.Controls.TextBlock
    $fb.Text = $th.Label; $fb.FontSize = 11.5; $fb.HorizontalAlignment = 'Center'; $fb.VerticalAlignment = 'Center'
    $fb.Foreground = $win.Resources['OnSurfaceVar']; $fb.TextTrimming = 'CharacterEllipsis'; $fb.Margin = New-Object Windows.Thickness(8,0,8,0)
    [void]$g.Children.Add($fb)

    if ($th.PreviewUrl) {
        $im = New-Object Windows.Controls.Image
        $im.Stretch = 'UniformToFill'
        [Windows.Media.RenderOptions]::SetBitmapScalingMode($im, 'HighQuality')
        $bmp = Get-WhPreviewBitmap $th.PreviewUrl 220
        if ($bmp) { $im.Source = $bmp; $fb.Visibility = 'Collapsed' }
        [void]$g.Children.Add($im)
    }
    if ($isCur) {
        $badge = New-Object Windows.Controls.Border
        $badge.CornerRadius = New-Object Windows.CornerRadius(8); $badge.Padding = New-Object Windows.Thickness(7,2,7,2)
        $badge.Background = $win.Resources['Primary']; $badge.HorizontalAlignment = 'Right'; $badge.VerticalAlignment = 'Top'
        $badge.Margin = New-Object Windows.Thickness(5)
        $bt = New-Object Windows.Controls.TextBlock; $bt.Text = 'Ativo'; $bt.FontSize = 10; $bt.FontWeight = 'SemiBold'; $bt.Foreground = $win.Resources['OnPrimary']
        $badge.Child = $bt
        [void]$g.Children.Add($badge)
    }
    $imgWrap.Child = $g
    [void]$sp.Children.Add($imgWrap)

    $lbl = New-Object Windows.Controls.TextBlock
    $lbl.Text = $th.Label; $lbl.FontSize = 12.5; $lbl.FontWeight = if ($isCur) { 'SemiBold' } else { 'Medium' }
    $lbl.Foreground = $win.Resources['OnSurface']; $lbl.Margin = New-Object Windows.Thickness(2,7,2,0)
    $lbl.TextTrimming = 'CharacterEllipsis'
    [void]$sp.Children.Add($lbl)

    $card.Child = $sp
    $card.Add_MouseLeftButtonDown({
        $d = $this.Tag
        Set-WhHeroTheme $d.theme $script:whCurThemeValue $d.stylerLabel
    })
    return $card
}

function Update-WindhawkThemes {
    $ui.WhStylerTargetList.Children.Clear(); $ui.WhThemeChipList.Children.Clear()
    $stylers = Get-WindhawkStylerMods
    if (-not $stylers.Contains($script:whCurStyler) -and $stylers.Count -gt 0) {
        $script:whCurStyler = @($stylers.Keys)[0]
    }
    foreach ($k in $stylers.Keys) {
        [void]$ui.WhStylerTargetList.Children.Add((New-Chip $stylers[$k] ($script:whCurStyler -eq $k) @{ kind = 'whstyler'; mod = $k }))
    }
    $curT = Get-WindhawkCurrentTheme $script:whCurStyler
    $script:whCurThemeValue = $curT
    $stylerLabel = $stylers[$script:whCurStyler]
    $q = "$($ui.TxtWhThemeSearch.Text)".Trim()
    $themes = @(Get-WindhawkBuiltinThemes $script:whCurStyler)
    $activeObj = $themes | Where-Object { $_.Key -eq $curT } | Select-Object -First 1
    if (-not $activeObj -and $themes.Count -gt 0) { $activeObj = $themes[0] }
    if ($activeObj) { Set-WhHeroTheme $activeObj $curT $stylerLabel }

    $shown = 0
    foreach ($th in $themes) {
        if ($q -and ($th.Label -notlike "*$q*") -and ($th.Key -notlike "*$q*")) { continue }
        [void]$ui.WhThemeChipList.Children.Add((New-WhThemeCard $th ($curT -eq $th.Key) $stylerLabel))
        $shown++
    }
    if ($shown -eq 0) {
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Nenhum tema encontrado para este filtro.'; $tb.Foreground = $win.Resources['OnSurfaceVar']
        [void]$ui.WhThemeChipList.Children.Add($tb)
    }
}

$ui.TxtWhThemeSearch.Add_TextChanged({
    $ui.TxtWhThemeSearchHint.Visibility = if ($ui.TxtWhThemeSearch.Text) { 'Collapsed' } else { 'Visible' }
    Update-WindhawkThemes
})
$ui.BtnWhApplySelectedTheme.Add_Click({
    if (-not $script:whSelectedTheme) { return }
    Show-ApplyingStatus 'Aplicando tema Windhawk…'
    if (Invoke-WindhawkAction @{ op = 'setTheme'; mod = $script:whCurStyler; theme = $script:whSelectedTheme.Key }) {
        Update-WindhawkThemes; Show-AppliedStatus 'Aplicado'
    }
})
$ui.BtnWhResetTheme.Add_Click({
    Show-ApplyingStatus 'Restaurando tema padrão…'
    if (Invoke-WindhawkAction @{ op = 'setTheme'; mod = $script:whCurStyler; theme = '' }) {
        Update-WindhawkThemes; Show-AppliedStatus 'Aplicado'
    }
})

function Set-WhModFilter([string]$f) {
    $script:whModFilter = $f
    $pill = $win.Resources['Pill']; $tonal = $win.Resources['PillTonal']
    $ui.BtnWhFilterAll.Style = if ($f -eq 'all') { $pill } else { $tonal }
    $ui.BtnWhFilter62.Style  = if ($f -eq '62')  { $pill } else { $tonal }
    $ui.BtnWhFilterOn.Style  = if ($f -eq 'on')  { $pill } else { $tonal }
    $ui.BtnWhFilterOff.Style = if ($f -eq 'off') { $pill } else { $tonal }
    Update-WindhawkModList
}
$ui.BtnWhFilterAll.Add_Click({ Set-WhModFilter 'all' })
$ui.BtnWhFilter62.Add_Click({  Set-WhModFilter '62'  })
$ui.BtnWhFilterOn.Add_Click({  Set-WhModFilter 'on'  })
$ui.BtnWhFilterOff.Add_Click({ Set-WhModFilter 'off' })

function Update-WindhawkModList {
    $q = "$($ui.TxtWhSearch.Text)".Trim()
    $c62 = if ($script:whModFilter -eq '62') { Get-Curated62ModsSet } else { $null }
    $ui.WhModList.Items.Clear()
    foreach ($m in $script:whModsCache) {
        if ($script:whModFilter -eq 'on'  -and -not $m.Enabled) { continue }
        if ($script:whModFilter -eq 'off' -and $m.Enabled)      { continue }
        if ($script:whModFilter -eq '62'  -and -not $c62.ContainsKey("$($m.Id)".ToLowerInvariant())) { continue }
        if ($q -and ($m.Name -notlike "*$q*") -and ($m.Id -notlike "*$q*")) { continue }
        $row = New-Object Windows.Controls.StackPanel
        $row.Margin = New-Object Windows.Thickness(2,3,2,3); $row.Tag = $m
        $top = New-Object Windows.Controls.TextBlock
        $dot = if ($m.Enabled) { '●' } else { '○' }
        $top.Text = "$dot  $($m.Name)   v$($m.Version)"
        $top.FontSize = 13; $top.FontWeight = 'SemiBold'
        $top.Foreground = if ($m.Enabled) { $win.Resources['OnSurface'] } else { $win.Resources['OnSurfaceVar'] }
        $sub = New-Object Windows.Controls.TextBlock
        $sub.Text = if ($m.Desc) { $m.Desc } else { "$($m.Id) · [$($m.Include)]" }
        $sub.FontSize = 11.5; $sub.Foreground = $win.Resources['OnSurfaceVar']; $sub.TextTrimming = 'CharacterEllipsis'
        [void]$row.Children.Add($top); [void]$row.Children.Add($sub)
        [void]$ui.WhModList.Items.Add($row)
    }
}
function Update-WindhawkTab {
    $script:whModsCache = @(Get-WindhawkModsList)
    $onCount = @($script:whModsCache | Where-Object { $_.Enabled }).Count
    $ui.TxtWhSummary.Text = "$($script:whModsCache.Count) mods instalados ($onCount ativos) · Visual limpo com previews oficiais"
    Update-WindhawkThemes
    if ($script:whSubTab -eq 'mods') { Update-WindhawkModList }
    $ui.WhExcludeList.Children.Clear()
    foreach ($ex in (Get-WindhawkExclusions)) {
        $c = New-Chip $ex $false @{ kind = 'none' }
        $c.Tag = @{ proc = $ex }
        $c.Add_MouseRightButtonUp({
            $pr = $this.Tag.proc
            if ([Windows.MessageBox]::Show("Remover '$pr' das exclusões do Windhawk?", 'Remover exclusão', 'YesNo', 'Question') -eq 'Yes') {
                if (Invoke-WindhawkAction @{ op = 'removeExclude'; proc = $pr }) { Update-WindhawkTab; Show-AppliedStatus 'Aplicado' }
            }
        })
        [void]$ui.WhExcludeList.Children.Add($c)
    }
}
$ui.TxtWhSearch.Add_TextChanged({
    $ui.TxtWhSearchHint.Visibility = if ($ui.TxtWhSearch.Text) { 'Collapsed' } else { 'Visible' }
    Update-WindhawkModList
})
$script:whEditMode = 'simple'
function Set-WhEditMode([string]$mode) {
    $script:whEditMode = $mode
    $ui.WhSimpleScroll.Visibility = if ($mode -eq 'simple') { 'Visible' } else { 'Collapsed' }
    $ui.WhAdvPanel.Visibility     = if ($mode -eq 'adv')    { 'Visible' } else { 'Collapsed' }
    $pill = $win.Resources['Pill']; $tonal = $win.Resources['PillTonal']
    $ui.BtnWhModeSimple.Style = if ($mode -eq 'simple') { $pill } else { $tonal }
    $ui.BtnWhModeAdv.Style    = if ($mode -eq 'adv')    { $pill } else { $tonal }
}
$ui.BtnWhModeSimple.Add_Click({ Set-WhEditMode 'simple' })
$ui.BtnWhModeAdv.Add_Click({    Set-WhEditMode 'adv' })

$ui.BtnActivatePulse.Add_Click({
    if (-not $script:weDir) { $script:weDir = Resolve-WallpaperEngineDir }
    $proj = if ($script:weDir) { Ensure-PulseLyricsInstalled $script:weDir } else { $null }
    if ($proj -and (Test-Path $proj)) {
        $script:curWE = $proj
        $script:cfg.fontePapel = 'we'
        $script:cfg.weArquivo  = $proj
        Save-Config
        try {
            if (-not $script:weExe -and $script:weDir) {
                $script:weExe = @('wallpaper64.exe','wallpaper32.exe') | ForEach-Object { Join-Path $script:weDir $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1
            }
            if ($script:weExe) { Start-Process -FilePath $script:weExe -ArgumentList "-control openWallpaper -file `"$proj`"" -WindowStyle Hidden }
        } catch {}
        Ensure-KineticBridgeRunning
        Update-WallPerf; Update-Preview
        Show-AppliedStatus 'PulseLyrics ativado!'
    } else {
        Show-AppliedStatus 'Wallpaper Engine não encontrado neste PC. Instale o Wallpaper Engine na Steam.'
    }
})

function Populate-WhSimpleSettings([string]$modId) {
    $ui.WhSimpleSettingsPanel.Children.Clear()
    $items = @(Get-WindhawkModSimpleSettings $modId)
    if ($items.Count -eq 0) {
        $tb = New-Object Windows.Controls.TextBlock
        $tb.Text = 'Este mod não possui opções simples configuráveis (use o Modo Avançado ou o botão Ativar/Desativar).'
        $tb.FontSize = 12; $tb.Foreground = $win.Resources['OnSurfaceVar']; $tb.TextWrapping = 'Wrap'
        [void]$ui.WhSimpleSettingsPanel.Children.Add($tb)
        return
    }
    foreach ($it in $items) {
        $box = New-Object Windows.Controls.Border
        $box.CornerRadius = New-Object Windows.CornerRadius(12)
        $box.Background = $win.Resources['SurfaceHigh']
        $box.Padding = New-Object Windows.Thickness(10,8,10,8)
        $box.Margin = New-Object Windows.Thickness(0,0,0,7)

        $sp = New-Object Windows.Controls.StackPanel
        if ($it.Type -eq 'bool') {
            $cb = New-Object Windows.Controls.CheckBox
            $cb.Style = $win.Resources['Switch']
            $cb.Content = $it.Label
            $cb.Tag = if ($it.Desc) { $it.Desc } else { "Chave: $($it.Key)" }
            $cb.IsChecked = ($it.Value -in @('1','true','True'))
            $cb.DataContext = @{ mod = $modId; key = $it.Key; kind = 'DWord' }
            $cb.Add_Click({
                $d = $this.DataContext; $v = if ($this.IsChecked) { '1' } else { '0' }
                Show-ApplyingStatus 'Aplicando…'
                if (Invoke-WindhawkAction @{ op = 'setSetting'; mod = $d.mod; key = $d.key; value = $v; kind = $d.kind }) { Show-AppliedStatus 'Aplicado' }
            })
            [void]$sp.Children.Add($cb)
        } elseif ($it.Type -eq 'select' -and $it.Options.Count -gt 0) {
            $lbl = New-Object Windows.Controls.TextBlock; $lbl.Text = $it.Label; $lbl.FontSize = 12.5; $lbl.FontWeight = 'SemiBold'; $lbl.Foreground = $win.Resources['OnSurface']
            [void]$sp.Children.Add($lbl)
            if ($it.Desc) {
                $ds = New-Object Windows.Controls.TextBlock; $ds.Text = $it.Desc; $ds.FontSize = 11; $ds.Foreground = $win.Resources['OnSurfaceVar']; $ds.TextWrapping = 'Wrap'; $ds.Margin = New-Object Windows.Thickness(0,1,0,5)
                [void]$sp.Children.Add($ds)
            }
            $row = New-Object Windows.Controls.Grid
            $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = New-Object Windows.GridLength(1, [Windows.GridUnitType]::Star)
            $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = [Windows.GridLength]::Auto
            [void]$row.ColumnDefinitions.Add($c1); [void]$row.ColumnDefinitions.Add($c2)
            $cmb = New-Object Windows.Controls.ComboBox; $cmb.Height = 30; $cmb.Margin = New-Object Windows.Thickness(0,0,6,0)
            $cmb.Foreground = Brush (Col '#141418'); $cmb.FontWeight = 'Medium'
            $selIdx = 0; $idx = 0
            foreach ($o in $it.Options) {
                $ci = New-Object Windows.Controls.ComboBoxItem; $ci.Content = $o.Label; $ci.Tag = $o.Key
                $ci.Foreground = Brush (Col '#141418'); $ci.Background = [Windows.Media.Brushes]::White
                [void]$cmb.Items.Add($ci)
                if ($o.Key -eq $it.Value) { $selIdx = $idx }
                $idx++
            }
            if ($cmb.Items.Count -gt 0) { $cmb.SelectedIndex = $selIdx }
            [void]$row.Children.Add($cmb)
            $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['PillTonal']; $b.Content = 'Aplicar'; $b.Padding = New-Object Windows.Thickness(12,4,12,4)
            $b.Tag = @{ mod = $modId; key = $it.Key; kind = $it.Kind; cmb = $cmb }
            [Windows.Controls.Grid]::SetColumn($b, 1)
            $b.Add_Click({
                $d = $this.Tag; $sel = $d.cmb.SelectedItem; if (-not $sel) { return }
                Show-ApplyingStatus 'Aplicando…'
                if (Invoke-WindhawkAction @{ op = 'setSetting'; mod = $d.mod; key = $d.key; value = "$($sel.Tag)"; kind = $d.kind }) { Show-AppliedStatus 'Aplicado' }
            })
            [void]$row.Children.Add($b)
            [void]$sp.Children.Add($row)
        } else {
            $lbl = New-Object Windows.Controls.TextBlock; $lbl.Text = $it.Label; $lbl.FontSize = 12.5; $lbl.FontWeight = 'SemiBold'; $lbl.Foreground = $win.Resources['OnSurface']
            [void]$sp.Children.Add($lbl)
            if ($it.Desc) {
                $ds = New-Object Windows.Controls.TextBlock; $ds.Text = $it.Desc; $ds.FontSize = 11; $ds.Foreground = $win.Resources['OnSurfaceVar']; $ds.TextWrapping = 'Wrap'; $ds.Margin = New-Object Windows.Thickness(0,1,0,5)
                [void]$sp.Children.Add($ds)
            }
            $row = New-Object Windows.Controls.Grid
            $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = New-Object Windows.GridLength(1, [Windows.GridUnitType]::Star)
            $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = [Windows.GridLength]::Auto
            [void]$row.ColumnDefinitions.Add($c1); [void]$row.ColumnDefinitions.Add($c2)
            $tbWrap = New-Object Windows.Controls.Border; $tbWrap.CornerRadius = New-Object Windows.CornerRadius(10); $tbWrap.Background = $win.Resources['Surface']; $tbWrap.Padding = New-Object Windows.Thickness(8,4,8,4); $tbWrap.Margin = New-Object Windows.Thickness(0,0,6,0)
            $tbx = New-Object Windows.Controls.TextBox; $tbx.Text = $it.Value; $tbx.Background = 'Transparent'; $tbx.BorderThickness = New-Object Windows.Thickness(0); $tbx.Foreground = $win.Resources['OnSurface']; $tbx.FontSize = 12.5
            $tbWrap.Child = $tbx
            [void]$row.Children.Add($tbWrap)
            $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['PillTonal']; $b.Content = 'Salvar'; $b.Padding = New-Object Windows.Thickness(12,4,12,4)
            $b.Tag = @{ mod = $modId; key = $it.Key; kind = $it.Kind; tbx = $tbx }
            [Windows.Controls.Grid]::SetColumn($b, 1)
            $b.Add_Click({
                $d = $this.Tag
                Show-ApplyingStatus 'Aplicando…'
                if (Invoke-WindhawkAction @{ op = 'setSetting'; mod = $d.mod; key = $d.key; value = "$($d.tbx.Text)"; kind = $d.kind }) { Show-AppliedStatus 'Aplicado' }
            })
            [void]$row.Children.Add($b)
            [void]$sp.Children.Add($row)
        }
        $box.Child = $sp
        [void]$ui.WhSimpleSettingsPanel.Children.Add($box)
    }
}

$ui.WhModList.Add_SelectionChanged({
    $it = $ui.WhModList.SelectedItem; $ui.WhSettingList.Items.Clear()
    if (-not $it -or -not $it.Tag) { return }
    $m = $it.Tag
    $ui.TxtWhModTitle.Text = "$($m.Name) (v$($m.Version))"
    $stTxt = if ($m.Enabled) { '● Ativo' } else { '○ Desativado' }
    $authTxt = if ($m.Author) { " · por $($m.Author)" } else { '' }
    $ui.TxtWhModMeta.Text = "$stTxt$authTxt · Alvo: $($m.Include)`n$($m.Desc)"
    $ui.BtnWhToggleMod.Content = if ($m.Enabled) { 'Desativar mod' } else { 'Ativar mod' }

    # Carrega preview oficial do mod selecionado (alta nitidez, sem cortes)
    $bmp = Get-WhPreviewBitmap $m.PreviewUrl 600
    if ($bmp) {
        $ui.ImgWhModPreview.Source = $bmp
        $ui.TxtWhModPreviewFallback.Visibility = 'Collapsed'
    } else {
        $ui.ImgWhModPreview.Source = $null
        $ui.TxtWhModPreviewFallback.Text = $m.Name
        $ui.TxtWhModPreviewFallback.Visibility = 'Visible'
    }

    # Popula Modo Simples (visual) e Modo Avançado (chaves do registro)
    Populate-WhSimpleSettings $m.Id
    foreach ($s in (Get-WindhawkModSettings $m.Id)) {
        $tb = New-Object Windows.Controls.TextBlock
        $tb.Text = "$($s.Key)  =  $($s.Value)"
        $tb.Tag = @{ mod = $m.Id; key = $s.Key; value = $s.Value; kind = $s.Kind }
        $tb.FontSize = 12.5; $tb.Foreground = $win.Resources['OnSurface']
        [void]$ui.WhSettingList.Items.Add($tb)
    }
})
$ui.BtnWhToggleMod.Add_Click({
    $it = $ui.WhModList.SelectedItem
    if (-not $it -or -not $it.Tag) { Show-AppliedStatus 'Selecione um mod'; return }
    $m = $it.Tag; Show-ApplyingStatus 'Aplicando…'
    if (Invoke-WindhawkAction @{ op = 'toggle'; mod = $m.Id; enable = (-not $m.Enabled) }) { Update-WindhawkTab; Update-WindhawkModList; Show-AppliedStatus 'Aplicado' }
})
$ui.BtnWhEditSetting.Add_Click({
    $it = $ui.WhSettingList.SelectedItem
    if (-not $it -or -not $it.Tag) { Show-AppliedStatus 'Selecione uma configuração'; return }
    $s = $it.Tag
    Add-Type -AssemblyName Microsoft.VisualBasic
    $nv = [Microsoft.VisualBasic.Interaction]::InputBox("Novo valor para $($s.key) ($($s.kind)):", "Editar $($s.mod)", $s.value)
    if ($nv -eq '' -and $s.value -ne '') { return }
    Show-ApplyingStatus 'Aplicando…'
    if (Invoke-WindhawkAction @{ op = 'setSetting'; mod = $s.mod; key = $s.key; value = $nv; kind = $s.kind }) {
        $ui.WhModList.SelectedItem = $ui.WhModList.SelectedItem
        Show-AppliedStatus 'Aplicado'
    }
})
$ui.BtnWhAddExclude.Add_Click({
    Add-Type -AssemblyName Microsoft.VisualBasic
    $np = [Microsoft.VisualBasic.Interaction]::InputBox('Nome do executável para excluir (ex: MeuJogo.exe):', 'Adicionar exclusão Windhawk', '')
    $np = "$np".Trim(); if (-not $np) { return }
    Show-ApplyingStatus 'Aplicando…'
    if (Invoke-WindhawkAction @{ op = 'addExclude'; proc = $np }) { Update-WindhawkTab; Show-AppliedStatus 'Aplicado' }
})
$script:whSyncRunning = $false
$ui.BtnWhSyncPreset.Add_Click({
    if ($script:whSyncRunning) { return }
    $syncScript = Join-Path $PSScriptRoot 'windhawk-sync-preset.ps1'
    if (-not (Test-Path $syncScript)) { Set-Status 'Script windhawk-sync-preset.ps1 não encontrado.'; return }

    $progFile = Join-Path $cache 'wh-sync-progress.txt'
    $resFile  = Join-Path $cache 'wh-sync-result.txt'
    New-Item -ItemType Directory -Force $cache | Out-Null
    Remove-Item $progFile, $resFile -Force -ErrorAction SilentlyContinue

    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $proc = $null
    try {
        $proc = Start-Process -FilePath $ps -ArgumentList "-STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$syncScript`" -BaseDir `"$base`" -NoGui" -Verb RunAs -PassThru -WindowStyle Hidden
    } catch {
        Set-Status 'Sincronização cancelada pelo usuário (UAC).'
        return
    }
    if (-not $proc) { return }

    $script:whSyncRunning = $true
    Show-ApplyingStatus 'Sincronizando 62 mods padrão do Windhawk…'
    $targetBtn = $ui.BtnWhSyncPreset
    $origContent = $targetBtn.Content
    $origPad     = $targetBtn.Padding
    $origW       = $targetBtn.Width
    $origBg      = $targetBtn.Background
    $btnW        = [Math]::Max(215, [int]$targetBtn.ActualWidth)

    $targetBtn.IsHitTestVisible = $false
    $targetBtn.Padding = New-Object Windows.Thickness(0)
    $targetBtn.Width   = $btnW
    $targetBtn.Background = [Windows.Media.Brushes]::Transparent

    $pGrid = New-Object Windows.Controls.Grid
    $pGrid.Width = $btnW; $pGrid.Height = 32
    $pTrack = New-Object Windows.Controls.Border
    $pTrack.CornerRadius = New-Object Windows.CornerRadius(16)
    $pTrack.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromRgb(28, 30, 42))
    $pTrack.BorderBrush = $win.Resources['Primary']
    $pTrack.BorderThickness = New-Object Windows.Thickness(1)
    $pFill = New-Object Windows.Controls.Border
    $pFill.CornerRadius = New-Object Windows.CornerRadius(16)
    $pFill.HorizontalAlignment = 'Left'
    $pFill.Width = 18
    $pFill.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromRgb(76, 141, 246))
    $pTxt = New-Object Windows.Controls.TextBlock
    $pTxt.Text = 'Preparando 4%'
    $pTxt.FontSize = 11.5; $pTxt.FontWeight = 'SemiBold'
    $pTxt.Foreground = [Windows.Media.Brushes]::White
    $pTxt.HorizontalAlignment = 'Center'; $pTxt.VerticalAlignment = 'Center'
    [void]$pGrid.Children.Add($pTrack)
    [void]$pGrid.Children.Add($pFill)
    [void]$pGrid.Children.Add($pTxt)
    $targetBtn.Content = $pGrid

    $ctx = [pscustomobject]@{
        Proc = $proc; Btn = $targetBtn; Orig = $origContent; OrigPad = $origPad; OrigW = $origW; OrigBg = $origBg; BtnW = $btnW
        Fill = $pFill; Txt = $pTxt; ProgFile = $progFile; ResFile = $resFile; CurPct = 4.0; TargetPct = 8.0; Label = 'Sincronizando…'
    }
    $st = New-Object Windows.Threading.DispatcherTimer
    $st.Interval = [TimeSpan]::FromMilliseconds(110)
    $st.Tag = $ctx
    $st.Add_Tick({
        $c = $this.Tag
        if (Test-Path $c.ProgFile) {
            try {
                $parts = ((Get-Content $c.ProgFile -Raw -Encoding UTF8).Trim()) -split '\|', 2
                if ($parts.Count -ge 2) {
                    $np = [double]$parts[0]
                    if ($np -gt $c.TargetPct) { $c.TargetPct = $np }
                    $c.Label = $parts[1]
                }
            } catch {}
        }
        if ($c.CurPct -lt $c.TargetPct) { $c.CurPct = [Math]::Min($c.TargetPct, $c.CurPct + 2.8) }
        elseif ($c.CurPct -lt 92) { $c.CurPct += 0.25 }
        $c.Fill.Width = [Math]::Max(18, ($c.BtnW * ($c.CurPct / 100.0)))
        $shortLbl = if ($c.Label.Length -gt 24) { $c.Label.Substring(0, 23) + '…' } else { $c.Label }
        $c.Txt.Text = "$shortLbl $([int]$c.CurPct)%"

        if ($c.Proc.HasExited) {
            $this.Stop()
            $script:whSyncRunning = $false
            $res = if (Test-Path $c.ResFile) { (Get-Content $c.ResFile -Raw -Encoding UTF8).Trim() } else { '' }
            $c.Btn.IsHitTestVisible = $true
            $c.Btn.Padding    = $c.OrigPad
            $c.Btn.Width      = $c.OrigW
            $c.Btn.Background = $c.OrigBg
            $c.Btn.Content    = $c.Orig
            Update-WindhawkTab
            if ($script:whCatalogCache.Count -gt 0) {
                [void](Sync-WindhawkCatalogInstalledState $script:whCatalogCache)
                if ($script:whSubTab -eq 'catalog') { Update-WindhawkCatalog }
            }
            if ($res -like 'OK:*') {
                $nums = ($res -replace '^OK:', '') -split '\|'
                $appN = if ($nums.Count -ge 1) { $nums[0] } else { '62' }
                Show-AppliedStatus "✓ $appN mods padrão sincronizados e ativados!"
            } elseif ($res -like 'ERR:*') {
                $errMsg = $res -replace '^ERR:', ''
                [Windows.MessageBox]::Show("Não foi possível concluir a sincronização:`n$errMsg", 'Sincronizar Mods Windhawk', 'OK', 'Warning') | Out-Null
                Show-AppliedStatus 'Falha ao sincronizar mods'
            } else {
                Show-AppliedStatus 'Mods padrão sincronizados!'
            }
        }
    })
    $st.Start()
})
$ui.BtnWhOpenApp.Add_Click({ [void](Open-WindhawkUI) })
$ui.BtnWhCatalog.Add_Click({ Set-WhSubTab 'catalog'; Update-WindhawkCatalog })
$ui.BtnWhRefresh.Add_Click({
    Update-WindhawkTab
    if ($script:whCatalogCache.Count -gt 0) {
        [void](Sync-WindhawkCatalogInstalledState $script:whCatalogCache)
        if ($script:whSubTab -eq 'catalog') { Update-WindhawkCatalog }
    }
    Show-AppliedStatus 'Atualizado'
})

# ---------------- Dependências, Closed Captions & Auto-Updater GitHub ----------------
$script:latestRelInfo = $null
function Sync-AutoLyricsCC([bool]$enabled) {
    Set-CfgSafe 'autoLyricsFallback' $enabled
    Save-Config
    $ui.SwAutoLyricsCC.IsChecked     = $enabled
    $ui.SwDepsAutoLyricsCC.IsChecked = $enabled
    try { [void](Invoke-WEApplyProperties @{ ccfallback = $enabled }) } catch {}
    try {
        Ensure-KineticBridgeRunning
        $valJson = if ($enabled) { 'true' } else { 'false' }
        Invoke-RestMethod -Uri 'http://127.0.0.1:38372/config' -Method Post -ContentType 'application/json' -Body "{`"ccfallback`":$valJson}" -TimeoutSec 2 | Out-Null
    } catch {}
    Show-AppliedStatus $(if ($enabled) { 'Auto-CC ativado' } else { 'Auto-CC desativado' })
}
$ui.SwWEMusic.IsChecked = ($cfg.weAudioAtivo -ne $false)

# Controles nativos de Cor de Destaque do Windows 11 (Barra de Tarefas/Iniciar + Barras de Título/Bordas)
try {
    $ui.SwWinAccentTaskbar.IsChecked  = ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name ColorPrevalence -ErrorAction SilentlyContinue).ColorPrevalence -eq 1)
    $ui.SwWinAccentTitlebar.IsChecked = ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\DWM' -Name ColorPrevalence -ErrorAction SilentlyContinue).ColorPrevalence -eq 1)
} catch {}
$ui.SwWinAccentTaskbar.Add_Click({
    $v = if ($ui.SwWinAccentTaskbar.IsChecked) { 1 } else { 0 }
    try { Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name ColorPrevalence -Value $v -Type DWord } catch {}
    Show-AppliedStatus $(if ($v -eq 1) { 'Cor na Barra/Iniciar ativada' } else { 'Cor na Barra/Iniciar desativada' })
})
$ui.SwWinAccentTitlebar.Add_Click({
    $v = if ($ui.SwWinAccentTitlebar.IsChecked) { 1 } else { 0 }
    try { Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\DWM' -Name ColorPrevalence -Value $v -Type DWord } catch {}
    Show-AppliedStatus $(if ($v -eq 1) { 'Cor nas bordas/títulos ativada' } else { 'Cor nas bordas/títulos desativada' })
})

# Botões de Performance Avançada na Assistência do Dispositivo
$ui.BtnCareUltimatePower.Add_Click({ Show-ApplyingStatus 'Ativando energia máxima…'; $m = Invoke-CareUltimatePower; Show-AppliedStatus $m })
$ui.BtnCareGameBoost.Add_Click({     Show-ApplyingStatus 'Otimizando jogos…';       $m = Invoke-CareGamingBoost;   Update-CareTabAsync; Show-AppliedStatus $m })
$ui.BtnCareShaders.Add_Click({       Show-ApplyingStatus 'Limpando shaders GPU…';   $r = Invoke-CareCleanShaderCache; Show-AppliedStatus "Shaders limpos: $($r.FreedMB) MB ($($r.Files) arquivos)" })
$ui.BtnCareNetTurbo.Add_Click({      Show-ApplyingStatus 'Otimizando rede…';        $m = Invoke-CareNetworkTurbo;  Show-AppliedStatus $m })
$ui.BtnCareIntegrity.Add_Click({     $m = Invoke-CareSystemIntegrity; Show-AppliedStatus $m })
$ui.BtnCareRestartAudio.Add_Click({  $m = Invoke-CareRestartAudio;    Show-AppliedStatus $m })

# Padrão Oficial (Lumina Preset Completo: Config + PulseLyrics Micro-Ajustes + 62 Mods Windhawk) & Criador de Novos Temas
$script:OfficialPresetPath = 'C:\ProgramData\MonetIconPack\presets\padrao-oficial.json'
$ui.BtnUpdateOfficialPreset.Add_Click({
    New-Item -ItemType Directory -Force (Split-Path $script:OfficialPresetPath) | Out-Null
    $snap = [ordered]@{}
    foreach ($k in $script:cfg.Keys) {
        if ($k -notin @('extPromptedOnce','ignorarAlertaWindhawk')) { $snap[$k] = $script:cfg[$k] }
    }
    if (Test-Path (Join-Path $base 'menu-tema-base.txt'))  { $snap['menuBaseTheme']  = (Get-Content -Raw (Join-Path $base 'menu-tema-base.txt')).Trim() }
    if (Test-Path (Join-Path $base 'notif-tema-base.txt')) { $snap['notifBaseTheme'] = (Get-Content -Raw (Join-Path $base 'notif-tema-base.txt')).Trim() }
    # Captura micro-ajustes atuais do PulseLyrics (sem caminhos pessoais)
    try {
        $wecP = Get-WEConfigPath
        if ($wecP -and (Test-Path $wecP)) {
            $wj = Get-Content -Raw $wecP -Encoding UTF8 | ConvertFrom-Json
            foreach ($up in $wj.PSObject.Properties) {
                if ($up.Value.wproperties) {
                    foreach ($wk in $up.Value.wproperties.PSObject.Properties) {
                        if ($wk.Name -match '(?i)(kinetic[_-]?lyrics|pulselyrics)') {
                            $monObj = if ($wk.Value.Monitor0) { $wk.Value.Monitor0 } else { ($wk.Value.PSObject.Properties | Select-Object -First 1).Value }
                            if ($monObj) {
                                $pp = [ordered]@{}
                                foreach ($kv in $monObj.PSObject.Properties) {
                                    if ("$($kv.Value)" -notmatch 'Users[/\\]') { $pp[$kv.Name] = $kv.Value }
                                }
                                $snap['pulseProperties'] = $pp
                            }
                        }
                    }
                }
            }
        }
    } catch {}
    $snap | ConvertTo-Json -Depth 6 | Set-Content $script:OfficialPresetPath -Encoding UTF8
    Copy-Item $script:OfficialPresetPath (Join-Path $base 'presets\config.default.json') -Force -ErrorAction SilentlyContinue
    Show-AppliedStatus 'Padrão Oficial atualizado com todos os seus micro-ajustes!'
})
$ui.BtnApplyOfficialPreset.Add_Click({
    if (-not (Test-Path $script:OfficialPresetPath)) { Show-AppliedStatus 'Preset Padrão Oficial não encontrado'; return }
    try {
        $p = Get-Content $script:OfficialPresetPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $h = [ordered]@{}
        foreach ($pr in $p.PSObject.Properties) {
            if ($pr.Name -notin @('pulseProperties','menuBaseTheme','notifBaseTheme')) { $h[$pr.Name] = $pr.Value }
        }
        if ($p.menuBaseTheme)  { Set-Content (Join-Path $base 'menu-tema-base.txt')  "$($p.menuBaseTheme)"  -Encoding UTF8 }
        if ($p.notifBaseTheme) { Set-Content (Join-Path $base 'notif-tema-base.txt') "$($p.notifBaseTheme)" -Encoding UTF8 }
        $script:cfg = $h
        Save-Config; Sync-Switches; Refresh-All
        if ($p.pulseProperties) {
            $ppHt = @{}
            foreach ($kp in $p.pulseProperties.PSObject.Properties) { $ppHt[$kp.Name] = $kp.Value }
            if ($ppHt.Count -gt 0) { [void](Send-KineticLiveConfig $ppHt) }
        }
        # Também sincroniza os 62 mods + micro-ajustes do Windhawk
        $syncWh = Join-Path $PSScriptRoot 'windhawk-sync-preset.ps1'
        if (Test-Path $syncWh) {
            $psExe = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
            try {
                $prWh = Start-Process -FilePath $psExe -ArgumentList "-STA -NoProfile -ExecutionPolicy Bypass -File `"$syncWh`" -BaseDir `"$base`"" -Verb RunAs -PassThru -WindowStyle Hidden
                $prWh.WaitForExit()
            } catch {}
        }
        Show-AppliedStatus '★ Padrão Oficial completo (App + PulseLyrics + 62 Mods Windhawk) restaurado!'
    } catch { Show-AppliedStatus 'Erro ao restaurar Padrão Oficial' }
})

# ---------------- Aba Correção de Bugs (Diagnóstico & Reparo Automático) ----------------
function Update-FixTab {
    try {
        $d = Get-LuminaBugDiagnostics
        $ui.TxtFixBuild.Text = "$($d.Build) · $($d.InstalledMods)/62 mods instalados · $($d.PdbCount) símbolos PDB em cache"
        $ui.FixChipsWrap.Children.Clear()

        $badges = @(
            @{ lbl = $(if ($d.WhServiceOk) { '✓ Windhawk Ativo' } else { '⚠ Windhawk Parado' }); ok = $d.WhServiceOk }
            @{ lbl = $(if ($d.UwpAclOk) { '✓ Permissão UWP OK' } else { '⚠ Falta Permissão UWP' }); ok = $d.UwpAclOk }
            @{ lbl = $(if ($d.DwmIncludeOk) { '✓ Injeção DWM OK' } else { '⚠ Falta DWM Include' }); ok = $d.DwmIncludeOk }
            @{ lbl = $(if ($d.TransparencyOk) { '✓ Transparência Ativa' } else { '⚠ Transparência Off' }); ok = $d.TransparencyOk }
            @{ lbl = $(if ($d.CorruptPdbs -eq 0 -and $d.PdbCount -gt 0) { "✓ Símbolos PDB ($($d.PdbCount))" } else { '⚠ Símbolos PDB Pendentes' }); ok = ($d.CorruptPdbs -eq 0 -and $d.PdbCount -gt 0) }
            @{ lbl = $(if (-not $d.Conflicts) { '✓ Sem Conflitos' } else { "⚠ Conflito: $($d.Conflicts)" }); ok = (-not $d.Conflicts) }
            @{ lbl = $(if ($d.BridgeOk) { '✓ Bridge 38372 OK' } else { '⚠ Bridge Parada' }); ok = $d.BridgeOk }
        )
        foreach ($bg in $badges) {
            $bd = New-Object Windows.Controls.Border
            $bd.CornerRadius = [Windows.CornerRadius]::new(14); $bd.Padding = Th '11,5,11,5'; $bd.Margin = Th '0,0,8,6'
            $bd.Background = if ($bg.ok) { $win.Resources['SecondaryContainer'] } else { $win.Resources['Surface'] }
            $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $bg.lbl; $tb.FontSize = 11.5; $tb.FontWeight = 'SemiBold'
            $tb.Foreground = if ($bg.ok) { $win.Resources['OnSecondaryContainer'] } else { $win.Resources['Primary'] }
            $bd.Child = $tb
            [void]$ui.FixChipsWrap.Children.Add($bd)
        }

        if ($d.Healthy) {
            $ui.TxtFixIssues.Text = '✓ Nenhum problema detectado! Todos os serviços, permissões UWP, injeção DWM, símbolos PDB, 62 mods e Bridge estão funcionando perfeitamente.'
        } else {
            $ui.TxtFixIssues.Text = "Problemas detectados ($($d.Issues.Count)):`n• " + ($d.Issues -join "`n• ") + "`n`nDica: clique em '⚡ Reparar Tudo (1 Clique)' acima para corrigir automaticamente!"
        }
    } catch {
        $ui.TxtFixIssues.Text = "Erro ao executar diagnóstico: $($_.Exception.Message)"
    }
}

function Run-BugFixAction([string]$mode) {
    Show-ApplyingStatus 'Reparando…'
    [Windows.Forms.Application]::DoEvents()
    $msg = Invoke-LuminaBugFix -mode $mode
    Update-FixTab
    Set-Status $msg
}

$ui.BtnFixRescan.Add_Click({ Update-FixTab; Show-AppliedStatus 'Diagnóstico atualizado' })
$ui.BtnFixAll.Add_Click({ Run-BugFixAction 'all' })
$ui.BtnFixThemes.Add_Click({ Run-BugFixAction 'themes' })
$ui.BtnFixSymbols.Add_Click({ Run-BugFixAction 'symbols' })
$ui.BtnFixRecompile.Add_Click({ Run-BugFixAction 'recompile' })
$ui.BtnFixShell.Add_Click({ Run-BugFixAction 'shell' })
$ui.BtnFixConflicts.Add_Click({ Run-BugFixAction 'conflicts' })
$ui.BtnFixBridge.Add_Click({ Run-BugFixAction 'bridge' })
$ui.BtnCreateNewTheme.Add_Click({
    Add-Type -AssemblyName Microsoft.VisualBasic
    $tName = [Microsoft.VisualBasic.Interaction]::InputBox('Nome do novo tema (os ajustes visuais serão resetados para você criar do zero; o Padrão Oficial continuará salvo):', 'Criar Novo Tema', 'Meu Tema Personalizado')
    $tName = "$tName".Trim()
    if (-not $tName) { return }
    # Reseta para base limpa para o usuário personalizar livremente
    Set-CfgSafe 'fonteCor' 'auto'
    Set-CfgSafe 'modo' 'escuro'
    Set-CfgSafe 'forma' 'squircle'
    Set-CfgSafe 'temaIcones' $false
    Set-CfgSafe 'aplicarDestaque' $false
    Set-CfgSafe 'musicMonet' $false
    Save-Config; Sync-Switches; Refresh-All
    # Salva na pasta de temas do usuário
    $themesDir = 'C:\ProgramData\MonetIconPack\temas'
    New-Item -ItemType Directory -Force $themesDir | Out-Null
    $safe = ($tName -replace '[^\w\- ]', '').Trim()
    if ($safe) {
        $script:cfg | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $themesDir "$safe.json") -Encoding UTF8
        Update-Themes
    }
    Show-AppliedStatus "Novo tema '$tName' criado! Personalize como quiser."
})
$ui.SwWEMusic.Add_Click({
    $on = [bool]$ui.SwWEMusic.IsChecked
    Set-CfgSafe 'weAudioAtivo' $on
    Save-Config
    if (-not $script:weDir) { $script:weDir = Resolve-WallpaperEngineDir }
    $exe = if ($script:weExe -and (Test-Path $script:weExe)) { $script:weExe } elseif ($script:weDir) {
        @('wallpaper64.exe','wallpaper32.exe') | ForEach-Object { Join-Path $script:weDir $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1
    } else { $null }
    if ($exe) {
        $cmd = if ($on) { 'unmute' } else { 'mute' }
        Start-Process -FilePath $exe -ArgumentList "-control $cmd" -WindowStyle Hidden
    }
    Show-AppliedStatus $(if ($on) { 'Som do papel de parede ativado' } else { 'Som do papel de parede silenciado' })
})

$ui.SwAutoLyricsCC.Add_Click({     Sync-AutoLyricsCC ([bool]$ui.SwAutoLyricsCC.IsChecked) })
$ui.SwDepsAutoLyricsCC.Add_Click({ Sync-AutoLyricsCC ([bool]$ui.SwDepsAutoLyricsCC.IsChecked) })
$ui.BtnOpenLiveCaptions.Add_Click({ Set-Status (Invoke-LuminaDependencyAction 'live_captions') })
$ui.BtnDepsLiveCaptions.Add_Click({ Set-Status (Invoke-LuminaDependencyAction 'live_captions') })

function Set-CfgSafe([string]$key, $val) {
    if ($script:cfg -is [System.Collections.IDictionary]) { $script:cfg[$key] = $val }
    else { $script:cfg | Add-Member -NotePropertyName $key -NotePropertyValue $val -Force }
}

# Animação de Aurora de fundo estilo HyperOS 4 (blindada contra exceções, 0% CPU fora da aba Sobre)
$script:hyperPhase = 0.0
$script:hyperTimer = New-Object Windows.Threading.DispatcherTimer
$script:hyperTimer.Interval = [TimeSpan]::FromMilliseconds(50)
$script:hyperTimer.Add_Tick({
    try {
        if (-not $ui.PageDeps -or $ui.PageDeps.Visibility -ne 'Visible') { return }
        $script:hyperPhase = [double]$script:hyperPhase + 0.032
        $t = [double]$script:hyperPhase
        $aw = [double]$ui.HyperHeroCard.ActualWidth
        $w = if ($aw -gt 520.0) { $aw } else { 520.0 }
        [Windows.Controls.Canvas]::SetLeft($ui.HyperOrb1, [double](($w * 0.08) + 75.0 * [Math]::Cos($t)))
        [Windows.Controls.Canvas]::SetTop($ui.HyperOrb1,  [double](-95.0 + 34.0 * [Math]::Sin($t * 0.8)))
        $ui.HyperOrb1.Opacity = [double](0.24 + 0.16 * [Math]::Sin($t * 0.65))

        [Windows.Controls.Canvas]::SetLeft($ui.HyperOrb2, [double](($w * 0.56) + 85.0 * [Math]::Sin($t * 0.85)))
        [Windows.Controls.Canvas]::SetTop($ui.HyperOrb2,  [double](5.0 + 36.0 * [Math]::Cos($t * 0.7)))
        $ui.HyperOrb2.Opacity = [double](0.22 + 0.16 * [Math]::Cos($t * 0.55 + 1.1))

        [Windows.Controls.Canvas]::SetLeft($ui.HyperOrb3, [double](($w * 0.30) + 60.0 * [Math]::Cos($t * 1.1)))
        [Windows.Controls.Canvas]::SetTop($ui.HyperOrb3,  [double](-70.0 + 28.0 * [Math]::Sin($t * 1.05)))
        $ui.HyperOrb3.Opacity = [double](0.20 + 0.15 * [Math]::Sin($t * 0.80 + 2.3))

        if ($ui.HyperOrb4) {
            [Windows.Controls.Canvas]::SetLeft($ui.HyperOrb4, [double](($w * 0.42) + 70.0 * [Math]::Sin($t * 0.95 + 1.5)))
            [Windows.Controls.Canvas]::SetTop($ui.HyperOrb4,  [double](25.0 + 30.0 * [Math]::Cos($t * 0.88 + 0.8)))
            $ui.HyperOrb4.Opacity = [double](0.16 + 0.14 * [Math]::Cos($t * 0.72 + 3.4))
        }
    } catch {}
})

function Invoke-HyperPulseCheck {
    try {
        $ease = New-Object Windows.Media.Animation.CubicEase; $ease.EasingMode = 'EaseOut'
        $ax = New-Object Windows.Media.Animation.DoubleAnimation(1.0, 1.16, [Windows.Duration]([TimeSpan]::FromMilliseconds(220)))
        $ax.AutoReverse = $true; $ax.EasingFunction = $ease
        $ay = New-Object Windows.Media.Animation.DoubleAnimation(1.0, 1.16, [Windows.Duration]([TimeSpan]::FromMilliseconds(220)))
        $ay.AutoReverse = $true; $ay.EasingFunction = $ease
        $ui.HyperLogoScale.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $ax)
        $ui.HyperLogoScale.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $ay)
    } catch {}
    Run-LuminaUpdateCheck
}
$ui.HyperHeroCard.Add_MouseLeftButtonDown({ Invoke-HyperPulseCheck })

function Update-DepsTab {
    if (-not $script:hyperTimer.IsEnabled) { $script:hyperTimer.Start() }
    $ui.TxtUpdBadge.Text   = "v$($script:LuminaVersion)"
    $ui.TxtUpdCurrent.Text = "· created by lzteamproject · Windows 11"
    $ccOn = if ($null -ne $cfg.autoLyricsFallback) { [bool]$cfg.autoLyricsFallback } else { $true }
    $ui.SwAutoLyricsCC.IsChecked     = $ccOn
    $ui.SwDepsAutoLyricsCC.IsChecked = $ccOn

    # Popula cards Bento de hardware do dispositivo (cacheado, instantâneo)
    $hw = Get-LuminaHardwareSpecs
    $ui.TxtHwOs.Text   = $hw.Os
    $ui.TxtHwCpu.Text  = $hw.Cpu
    $ui.TxtHwGpu.Text  = $hw.Gpu
    $ui.TxtHwRam.Text  = $hw.Ram
    $ui.TxtHwDisk.Text = $hw.Disk
    $ui.TxtHwMon.Text  = $hw.Monitor

    if (-not $ui.TxtGithubRepo.Text) {
        $defRepo = Get-LuminaDefaultRepo
        if ($defRepo) {
            $ui.TxtGithubRepo.Text = $defRepo
            $ui.TxtGithubRepoHint.Visibility = 'Collapsed'
        }
    }

    $deps = @(Get-LuminaDependenciesStatus)
    $missing = @($deps | Where-Object { -not $_.Installed -and $_.Id -ne 'lively' }).Count
    if ($missing -gt 0) {
        $ui.TxtHyperUpdateCue.Text = "Atualizações · $missing dependência(s) pendente(s) · Clique para verificar"
    } else {
        $ui.TxtHyperUpdateCue.Text = 'Atualizações · Clique para verificar novas versões e dependências'
    }

    $ui.DepsListPanel.Children.Clear()
    foreach ($dep in $deps) {
        $card = New-Object Windows.Controls.Border
        $card.CornerRadius = New-Object Windows.CornerRadius(16)
        $card.Background = $win.Resources['Surface']
        $card.Padding = New-Object Windows.Thickness(14,10,14,10)
        $card.Margin = New-Object Windows.Thickness(0,0,0,8)

        $g = New-Object Windows.Controls.Grid
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = New-Object Windows.GridLength(1, [Windows.GridUnitType]::Star)
        $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = [Windows.GridLength]::Auto
        [void]$g.ColumnDefinitions.Add($c1); [void]$g.ColumnDefinitions.Add($c2)

        $sp = New-Object Windows.Controls.StackPanel
        $topRow = New-Object Windows.Controls.StackPanel; $topRow.Orientation = 'Horizontal'
        $title = New-Object Windows.Controls.TextBlock
        $title.Text = $dep.Name; $title.FontSize = 13.5; $title.FontWeight = 'SemiBold'; $title.Foreground = $win.Resources['OnSurface']; $title.VerticalAlignment = 'Center'
        [void]$topRow.Children.Add($title)

        $badge = New-Object Windows.Controls.Border
        $badge.CornerRadius = New-Object Windows.CornerRadius(9); $badge.Padding = New-Object Windows.Thickness(8,2,8,2); $badge.Margin = New-Object Windows.Thickness(8,0,0,0)
        $badge.Background = if ($dep.Installed) { $win.Resources['SecondaryContainer'] } else { $win.Resources['SurfaceHigh'] }
        $bt = New-Object Windows.Controls.TextBlock
        $bt.Text = $dep.Status; $bt.FontSize = 11; $bt.FontWeight = 'SemiBold'
        $bt.Foreground = if ($dep.Installed) { $win.Resources['OnSecondaryContainer'] } else { $win.Resources['OnSurfaceVar'] }
        $badge.Child = $bt
        [void]$topRow.Children.Add($badge)
        [void]$sp.Children.Add($topRow)

        $desc = New-Object Windows.Controls.TextBlock
        $desc.Text = $dep.Desc; $desc.FontSize = 12; $desc.Foreground = $win.Resources['OnSurfaceVar']; $desc.Margin = New-Object Windows.Thickness(0,3,12,0); $desc.TextWrapping = 'Wrap'
        [void]$sp.Children.Add($desc)
        [void]$g.Children.Add($sp)

        $btn = New-Object Windows.Controls.Button
        $btn.Style = if ($dep.Installed) { $win.Resources['PillTonal'] } else { $win.Resources['Pill'] }
        $btn.Content = $dep.ActionLabel; $btn.VerticalAlignment = 'Center'; $btn.Tag = $dep.Id
        [Windows.Controls.Grid]::SetColumn($btn, 1)
        $btn.Add_Click({
            $msg = Invoke-LuminaDependencyAction $this.Tag
            if ($msg) { Show-AppliedStatus $msg }
        })
        [void]$g.Children.Add($btn)

        $card.Child = $g
        [void]$ui.DepsListPanel.Children.Add($card)
    }
}

$ui.TxtGithubRepo.Add_TextChanged({
    $ui.TxtGithubRepoHint.Visibility = if ($ui.TxtGithubRepo.Text) { 'Collapsed' } else { 'Visible' }
})
$ui.BtnDepsRefresh.Add_Click({ Update-DepsTab; Show-AppliedStatus 'Status atualizado' })
$ui.BtnOpenReleases.Add_Click({
    $slug = "$($ui.TxtGithubRepo.Text)".Trim()
    if ($slug -match '^[^/]+/[^/]+$') { Start-Process "https://github.com/$slug/releases" }
    else { Start-Process 'https://github.com/' }
})
$script:updCheckRunning = $false
function Run-LuminaUpdateCheck {
    if ($script:updCheckRunning) { return }
    try {
        $slug = "$($ui.TxtGithubRepo.Text)".Trim()
        if (-not $slug) { $slug = Get-LuminaDefaultRepo; if ($slug) { $ui.TxtGithubRepo.Text = $slug } }
        if ($slug) { Set-CfgSafe 'githubRepo' $slug; Save-Config }
        $script:updCheckRunning = $true
        $ui.TxtHyperUpdateCue.Text = 'Verificando atualizações e dependências…'
        Show-ApplyingStatus 'Verificando GitHub…'

        $depScript = Join-Path $PSScriptRoot 'deps-updater.ps1'
        $psJob = [PowerShell]::Create()
        [void]$psJob.AddScript({
            param($p, $s)
            . $p
            Get-LuminaLatestRelease $s
        }).AddArgument($depScript).AddArgument($slug)
        $handle = $psJob.BeginInvoke()

        $ut = New-Object Windows.Threading.DispatcherTimer
        $ut.Interval = [TimeSpan]::FromMilliseconds(90)
        $ut.Tag = [pscustomobject]@{ PS = $psJob; Handle = $handle }
        $ut.Add_Tick({
            $c = $this.Tag
            if (-not $c.Handle.IsCompleted) { return }
            $this.Stop()
            $script:updCheckRunning = $false
            $res = $null
            try { $res = $c.PS.EndInvoke($c.Handle) | Select-Object -First 1 } catch {
                $res = [pscustomobject]@{ Ok = $false; Error = $_.Exception.Message }
            }
            try { $c.PS.Dispose() } catch {}
            $ui.UpdResultBox.Visibility = 'Visible'
            if (-not $res -or -not $res.Ok) {
                $script:latestRelInfo = $null
                $ui.BtnInstallUpdate.Visibility = 'Collapsed'
                $ui.TxtHyperUpdateCue.Text = 'Atualizações · Clique para tentar novamente'
                $ui.TxtUpdStatus.Text = "Não foi possível verificar: $(if ($res) { $res.Error } else { 'Sem resposta' })"
                $ui.TxtUpdNotes.Text  = 'Verifique sua conexão com a internet ou o repositório configurado.'
                Show-AppliedStatus 'Verificação concluída'
                return
            }
            $script:latestRelInfo = $res
            $depsNow = @(Get-LuminaDependenciesStatus)
            $missList = @($depsNow | Where-Object { -not $_.Installed -and $_.Id -ne 'lively' } | ForEach-Object { $_.Name })
            $depSummary = if ($missList.Count -gt 0) { "`nDependências faltando ($($missList.Count)): $($missList -join ', ')" } else { "`n✓ Todas as dependências principais estão prontas!" }
            if ($res.HasUpdate) {
                $ui.TxtHyperUpdateCue.Text = "Nova atualização $($res.LatestTag) disponível!"
                $ui.TxtUpdStatus.Text = "Nova versão disponível: $($res.LatestTag) ($($res.AssetSizeMB) MB)!"
                $ui.TxtUpdNotes.Text  = (if ($res.Notes) { $res.Notes } else { 'Nova atualização pronta para instalar.' }) + $depSummary
                $ui.BtnInstallUpdate.Visibility = if ($res.AssetUrl) { 'Visible' } else { 'Collapsed' }
                Show-AppliedStatus "Atualização $($res.LatestTag) disponível!"
            } else {
                $ui.TxtHyperUpdateCue.Text = "✓ Tudo em dia ($($res.LatestTag))$(if ($missList.Count -gt 0) { " · $($missList.Count) pendente(s)" })"
                $ui.TxtUpdStatus.Text = "Você já está na versão mais recente ($($res.LatestTag))."
                $ui.TxtUpdNotes.Text  = (if ($res.Notes) { $res.Notes } else { 'Nenhuma atualização pendente.' }) + $depSummary
                $ui.BtnInstallUpdate.Visibility = 'Collapsed'
                Show-AppliedStatus 'Tudo atualizado'
            }
        })
        $ut.Start()
    } catch {
        $script:updCheckRunning = $false
        $ui.UpdResultBox.Visibility = 'Visible'
        $ui.TxtUpdStatus.Text = "Erro ao verificar atualizações: $($_.Exception.Message)"
        $ui.TxtHyperUpdateCue.Text = 'Atualizações · Clique para tentar novamente'
        Show-AppliedStatus 'Erro na verificação'
    }
}
$ui.BtnCheckUpdate.Add_Click({ Run-LuminaUpdateCheck })
$ui.BtnInstallUpdate.Add_Click({
    if (-not $script:latestRelInfo -or -not $script:latestRelInfo.AssetUrl) { return }
    $rel = $script:latestRelInfo
    $ui.BtnInstallUpdate.IsEnabled = $false
    $ui.BtnInstallUpdate.Content   = "Baixando $($rel.LatestTag)…"
    $ui.TxtUpdStatus.Text = "Baixando instalador $($rel.LatestTag) em segundo plano… O Lumina Studio será atualizado e reaberto automaticamente."
    Show-ApplyingStatus "Baixando $($rel.LatestTag)…"

    $depScript = Join-Path $PSScriptRoot 'deps-updater.ps1'
    $psJob = [PowerShell]::Create()
    [void]$psJob.AddScript({
        param($p, $url, $name)
        . $p
        Start-LuminaSelfUpdate $url $name
    }).AddArgument($depScript).AddArgument($rel.AssetUrl).AddArgument($rel.AssetName)
    $handle = $psJob.BeginInvoke()

    $it = New-Object Windows.Threading.DispatcherTimer
    $it.Interval = [TimeSpan]::FromMilliseconds(120)
    $it.Tag = [pscustomobject]@{ PS = $psJob; Handle = $handle; TagVer = $rel.LatestTag }
    $it.Add_Tick({
        $c = $this.Tag
        if (-not $c.Handle.IsCompleted) { return }
        $this.Stop()
        $r = $null
        try { $r = $c.PS.EndInvoke($c.Handle) | Select-Object -First 1 } catch { $r = [pscustomobject]@{ Ok = $false; Error = $_.Exception.Message } }
        try { $c.PS.Dispose() } catch {}
        $ui.BtnInstallUpdate.IsEnabled = $true
        $ui.BtnInstallUpdate.Content   = 'Baixar e Atualizar Agora'
        if ($r -and $r.Ok) {
            $ui.TxtUpdStatus.Text = "Instalador $($c.TagVer) iniciado! Fechando para concluir a atualização automática…"
            Show-AppliedStatus 'Atualizando…'
            $win.Close()
        } else {
            $ui.TxtUpdStatus.Text = "Erro ao baixar atualização: $(if ($r) { $r.Error } else { 'Falha desconhecida' })"
            Show-AppliedStatus 'Falha no download'
        }
    })
    $it.Start()
})

# Refresh-All ultrarrápido: só redesenha tema + prévia + aba atualmente visível (zero travamento de HD/imagem!)
function Refresh-All {
    Update-Theme
    Update-Preview
    Update-ResponsiveLayout
    if ($ui.TabWall.IsChecked)   { Update-WallPerf; Update-WEWinConfig }
    if ($ui.TabColor.IsChecked)  { Update-Swatches; Update-Chips }
    if ($ui.TabIcons.IsChecked)  { Update-Shapes; Update-DockPanel }
    if ($ui.TabUi.IsChecked)     { Update-Chips; Update-Auto }
    if ($ui.TabAudio.IsChecked)  { Update-AudioTab }
    if ($ui.TabCare.IsChecked)   { Update-CareTabAsync }
    if ($ui.TabFont.IsChecked)   { Update-Cursors }
    if ($ui.TabThemes.IsChecked) { Update-Themes; Update-Backups }
}

# ---------------- Layout 100% Responsivo / Adaptável ----------------
function Update-ResponsiveLayout {
    $w = $win.ActualWidth
    if ($w -le 0) { $w = $win.Width }
    $railPref = Cur 'estiloRail' 'auto'
    $compactRail = ($railPref -eq 'compacta') -or ($railPref -eq 'auto' -and $w -lt 820)
    if ($compactRail) {
        $ui.ColRail.Width = New-Object Windows.GridLength 74
        $ui.RailBrandTitle.Visibility = 'Collapsed'
        $ui.RailBrandSub.Visibility = 'Collapsed'
        $ui.RailFooter.Visibility = 'Collapsed'
        if ($ui.GlobalSearchBox) { $ui.GlobalSearchBox.Visibility = 'Collapsed'; $ui.GlobalSearchPopup.Visibility = 'Collapsed' }
        foreach ($gName in @('RailGrp1','RailGrp2','RailGrp3')) { if ($ui[$gName]) { $ui[$gName].Visibility = 'Collapsed' } }
    } elseif ($railPref -eq 'auto' -and $w -lt 1040) {
        $ui.ColRail.Width = New-Object Windows.GridLength 196
        $ui.RailBrandTitle.Visibility = 'Visible'
        $ui.RailBrandSub.Visibility = 'Visible'
        $ui.RailFooter.Visibility = 'Visible'
        if ($ui.GlobalSearchBox) { $ui.GlobalSearchBox.Visibility = 'Visible' }
        foreach ($gName in @('RailGrp1','RailGrp2','RailGrp3')) { if ($ui[$gName]) { $ui[$gName].Visibility = 'Visible' } }
    } else {
        $ui.ColRail.Width = New-Object Windows.GridLength 232
        $ui.RailBrandTitle.Visibility = 'Visible'
        $ui.RailBrandSub.Visibility = 'Visible'
        $ui.RailFooter.Visibility = 'Visible'
        if ($ui.GlobalSearchBox) { $ui.GlobalSearchBox.Visibility = 'Visible' }
        foreach ($gName in @('RailGrp1','RailGrp2','RailGrp3')) { if ($ui[$gName]) { $ui[$gName].Visibility = 'Visible' } }
    }
    if ($w -lt 820) {
        $ui.HeroGrid.Columns = 1; $ui.UiSwitchesGrid.Columns = 1; $ui.UiAppsGrid.Columns = 1; $ui.CareGrid1.Columns = 1; $ui.CareGrid2.Columns = 1; if ($ui.AboutHwGrid) { $ui.AboutHwGrid.Columns = 1 }
    } elseif ($w -lt 1040) {
        $ui.HeroGrid.Columns = 2; $ui.UiSwitchesGrid.Columns = 2; $ui.UiAppsGrid.Columns = 2; $ui.CareGrid1.Columns = 1; $ui.CareGrid2.Columns = 1; if ($ui.AboutHwGrid) { $ui.AboutHwGrid.Columns = 2 }
    } else {
        $ui.HeroGrid.Columns = 2; $ui.UiSwitchesGrid.Columns = 2; $ui.UiAppsGrid.Columns = 3; $ui.CareGrid1.Columns = 2; $ui.CareGrid2.Columns = 2; if ($ui.AboutHwGrid) { $ui.AboutHwGrid.Columns = 3 }
    }

    # Moldagem fluida de altura/largura para qualquer monitor (1366x768, 1920x1080, 125%/150% DPI e Ultrawide)
    $h = $win.ActualHeight
    if ($h -le 0) { $h = $win.Height }
    $heroOffset = if ($ui.HeroPreviewCard -and $ui.HeroPreviewCard.Visibility -eq 'Visible') { if ($h -lt 760) { 330 } else { 385 } } else { 225 }
    $availH = [Math]::Max(260, [int]($h - $heroOffset))
    if ($ui.WhModList)          { $ui.WhModList.Height = $availH }
    if ($ui.WhSimpleScroll)     { $ui.WhSimpleScroll.Height = [Math]::Max(150, $availH - 235) }
    if ($ui.WhSettingList)      { $ui.WhSettingList.Height  = [Math]::Max(140, $availH - 265) }
    if ($ui.WhThemeScroll)      { $ui.WhThemeScroll.MaxHeight = [Math]::Max(280, $availH - 80) }
    if ($ui.WhCatalogScroll)    { $ui.WhCatalogScroll.MaxHeight    = [Math]::Max(280, $availH - 20) }
    if ($ui.WhCatDetailsScroll) { $ui.WhCatDetailsScroll.MaxHeight = [Math]::Max(260, $availH - 40) }

    # Adapta largura do painel de detalhes do Catálogo e card PulseLyrics em telas menores (16:9 / notebooks)
    if ($script:whCatPaneOpen -and $ui.WhCatPaneCol) {
        $paneW = if ($w -lt 980) { 270 } elseif ($w -lt 1200) { 315 } else { 352 }
        $ui.WhCatPaneCol.Width = New-Object Windows.GridLength($paneW)
    }
    if ($ui.KineticPerfCard -and $ui.KineticPerfCard.Visibility -eq 'Visible') {
        $pulseW = if ($w -lt 980) { 215 } else { 272 }
        $ui.PulseCardCol.Width = New-Object Windows.GridLength($pulseW)
    }

    # Ajusta largura dos cards de wallpaper e temas para preencher toda a largura útil da janela
    $railW = $ui.ColRail.Width.Value
    $contentW = [Math]::Max(380, ($w - $railW - 96))
    if ($ui.WEList -and $ui.WEList.Children.Count -gt 0) {
        $cols = [Math]::Max(2, [int][Math]::Floor($contentW / 196))
        $cw = [Math]::Floor(($contentW - ($cols * 12)) / $cols)
        if ($cw -ge 150 -and $cw -le 280) {
            foreach ($ch in $ui.WEList.Children) { if ($ch -is [Windows.Controls.Border]) { $ch.Width = $cw } }
        }
    }
    if ($ui.WhThemeChipList -and $ui.WhThemeChipList.Children.Count -gt 0) {
        $colsT = [Math]::Max(2, [int][Math]::Floor(($contentW - 36) / 214))
        $cwt = [Math]::Floor(($contentW - 36 - ($colsT * 10)) / $colsT)
        if ($cwt -ge 165 -and $cwt -le 290) {
            foreach ($ch in $ui.WhThemeChipList.Children) { if ($ch -is [Windows.Controls.Border]) { $ch.Width = $cwt } }
        }
    }
}
$win.Add_SizeChanged({ Update-ResponsiveLayout })
$win.Add_StateChanged({ Update-ResponsiveLayout })

# Adapta o tamanho inicial da janela à resolução/DPI real do monitor do usuário (nunca corta em 1366x768 ou 1080p @ 125%)
try {
    $wa = [Windows.SystemParameters]::WorkArea
    $win.Width  = [Math]::Min(1180, [Math]::Max(680, [int]($wa.Width * 0.90)))
    $win.Height = [Math]::Min(830,  [Math]::Max(540, [int]($wa.Height * 0.88)))
    $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    if ($ui.BtnKineticBg -and $scr) {
        $ui.BtnKineticBg.Content = "Trocar fundo (auto $($scr.Width)×$($scr.Height))"
    }
} catch {}

$script:whPromptDlg = $null
function Test-WindhawkRunningAndPrompt {
    try {
        if ($ui.SwWhAlert) { $ui.SwWhAlert.IsChecked = ($script:cfg.ignorarAlertaWindhawk -ne $true) }
        if ($script:cfg.ignorarAlertaWindhawk -eq $true) { return }
        Resolve-WindhawkPaths
        $whExe = if ($script:WhExe -and (Test-Path $script:WhExe)) { $script:WhExe } else { 'C:\Program Files\Windhawk\windhawk.exe' }
        $whSvc = Get-Service -Name 'Windhawk' -ErrorAction SilentlyContinue
        if (-not (Test-Path $whExe) -and -not $whSvc) { return }
        $procRunning = [bool](Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue)
        $svcRunning  = ($whSvc -and $whSvc.Status -eq 'Running')
        if ($procRunning -or $svcRunning) { return }

        $dlg = New-Object Windows.Window
        $dlg.Title = 'Lumina Studio — Windhawk fechado'
        $dlg.Width = 470; $dlg.Height = 275; $dlg.ResizeMode = 'NoResize'
        $dlg.WindowStartupLocation = 'CenterOwner'; $dlg.Owner = $win
        foreach ($rk in $win.Resources.Keys) { try { $dlg.Resources[$rk] = $win.Resources[$rk] } catch {} }
        $dlg.Background = $win.Resources['Bg']; $dlg.Foreground = $win.Resources['OnSurface']
        $dlg.FontFamily = New-Object Windows.Media.FontFamily 'Segoe UI Variable Text, Segoe UI'

        $root = New-Object Windows.Controls.StackPanel; $root.Margin = Th '22,18,22,18'
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = 'O Windhawk está fechado'; $t1.FontSize = 18; $t1.FontWeight = 'SemiBold'; $t1.Foreground = $win.Resources['Primary']
        $t2 = New-Object Windows.Controls.TextBlock
        $t2.Text = 'Para aproveitar todos os temas visuais, a dock personalizada e os seus mods com a melhor experiência no Lumina Studio, recomendamos iniciar o Windhawk agora.'
        $t2.FontSize = 13; $t2.Foreground = $win.Resources['OnSurface']; $t2.TextWrapping = 'Wrap'; $t2.Margin = Th '0,10,0,14'

        $cbDont = New-Object Windows.Controls.CheckBox
        $cbDont.Content = 'Não me lembrar novamente'; $cbDont.Foreground = $win.Resources['OnSurfaceVar']; $cbDont.FontSize = 12.5; $cbDont.Margin = Th '0,0,0,18'

        $btnRow = New-Object Windows.Controls.StackPanel; $btnRow.Orientation = 'Horizontal'; $btnRow.HorizontalAlignment = 'Right'
        $bKeep = New-Object Windows.Controls.Button; $bKeep.Content = 'Manter fechado'; $bKeep.Style = $dlg.Resources['PillTonal']; $bKeep.Margin = Th '0,0,10,0'
        $bStart = New-Object Windows.Controls.Button; $bStart.Content = 'Iniciar Windhawk agora'; $bStart.Style = $dlg.Resources['Pill']
        [void]$btnRow.Children.Add($bKeep); [void]$btnRow.Children.Add($bStart)

        [void]$root.Children.Add($t1); [void]$root.Children.Add($t2); [void]$root.Children.Add($cbDont); [void]$root.Children.Add($btnRow)
        $dlg.Content = $root

        $script:whPromptState = @{ dlg = $dlg; cb = $cbDont; whExe = $whExe }
        $bKeep.Add_Click({
            if ($script:whPromptState.cb.IsChecked) {
                Set-CfgSafe 'ignorarAlertaWindhawk' $true; Save-Config
                if ($ui.SwWhAlert) { $ui.SwWhAlert.IsChecked = $false }
            }
            $script:whPromptState.dlg.Close()
        })
        $bStart.Add_Click({
            if ($script:whPromptState.cb.IsChecked) {
                Set-CfgSafe 'ignorarAlertaWindhawk' $true; Save-Config
                if ($ui.SwWhAlert) { $ui.SwWhAlert.IsChecked = $false }
            }
            try { Start-Service -Name 'Windhawk' -ErrorAction SilentlyContinue } catch {}
            if (Test-Path $script:whPromptState.whExe) {
                try { Start-Process $script:whPromptState.whExe -ArgumentList '-tray-only' } catch {}
            }
            $script:whPromptState.dlg.Close()
            Set-Status 'Windhawk iniciado! Seus mods e temas já estão ativos.'
        })
        [void]$dlg.ShowDialog()
    } catch {}
}

if ($ui.SwWhAlert) {
    $ui.SwWhAlert.IsChecked = ($script:cfg.ignorarAlertaWindhawk -ne $true)
    $ui.SwWhAlert.Add_Click({
        Set-CfgSafe 'ignorarAlertaWindhawk' (-not [bool]$ui.SwWhAlert.IsChecked)
        Save-Config
        Set-Status $(if ($ui.SwWhAlert.IsChecked) { 'Alerta de Windhawk fechado ativado.' } else { 'Alerta de Windhawk fechado silenciado.' })
    })
}

function Test-FirstRunYtmExtensionPrompt {
    try {
        Ensure-KineticBridgeRunning
        if ($script:cfg.extPromptedOnce -eq $true) { return }
        # Se a extensão já conectou à Bridge alguma vez (tem title em /state), marca como concluído automaticamente!
        try {
            $stObj = Invoke-RestMethod -Uri 'http://127.0.0.1:38372/state' -TimeoutSec 2 -ErrorAction Stop
            if ($stObj -and $stObj.title) {
                Set-CfgSafe 'extPromptedOnce' $true; Save-Config
                return
            }
        } catch {}

        $dlg = New-Object Windows.Window
        $dlg.Title = 'Lumina Studio — Ativar Extensão YouTube Music'
        $dlg.Width = 490; $dlg.Height = 275; $dlg.ResizeMode = 'NoResize'
        $dlg.WindowStartupLocation = 'CenterOwner'; $dlg.Owner = $win
        foreach ($rk in $win.Resources.Keys) { try { $dlg.Resources[$rk] = $win.Resources[$rk] } catch {} }
        $dlg.Background = $win.Resources['Bg']; $dlg.Foreground = $win.Resources['OnSurface']
        $dlg.FontFamily = New-Object Windows.Media.FontFamily 'Segoe UI Variable Text, Segoe UI'

        $root = New-Object Windows.Controls.StackPanel; $root.Margin = Th '22,18,22,18'
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = 'Conectar YouTube Music ao PulseLyrics'; $t1.FontSize = 17.5; $t1.FontWeight = 'SemiBold'; $t1.Foreground = $win.Resources['Primary']
        $t2 = New-Object Windows.Controls.TextBlock
        $t2.Text = 'O serviço PulseLyrics Bridge (.exe) já está instalado e rodando automaticamente! Deseja ativar agora a extensão oficial no seu navegador? (Funciona 100% sozinha — não precisa do Better Lyrics).'
        $t2.FontSize = 12.5; $t2.Foreground = $win.Resources['OnSurface']; $t2.TextWrapping = 'Wrap'; $t2.Margin = Th '0,10,0,14'

        $cbDont = New-Object Windows.Controls.CheckBox
        $cbDont.Content = 'Não mostrar novamente'; $cbDont.IsChecked = $true; $cbDont.Foreground = $win.Resources['OnSurfaceVar']; $cbDont.FontSize = 12.5; $cbDont.Margin = Th '0,0,0,18'

        $btnRow = New-Object Windows.Controls.StackPanel; $btnRow.Orientation = 'Horizontal'; $btnRow.HorizontalAlignment = 'Right'
        $bLater = New-Object Windows.Controls.Button; $bLater.Content = 'Depois'; $bLater.Style = $dlg.Resources['PillTonal']; $bLater.Margin = Th '0,0,10,0'
        $bNow   = New-Object Windows.Controls.Button; $bNow.Content = 'Ativar no Navegador agora'; $bNow.Style = $dlg.Resources['Pill']
        [void]$btnRow.Children.Add($bLater); [void]$btnRow.Children.Add($bNow)

        [void]$root.Children.Add($t1); [void]$root.Children.Add($t2); [void]$root.Children.Add($cbDont); [void]$root.Children.Add($btnRow)
        $dlg.Content = $root

        $script:extPromptState = @{ dlg = $dlg; cb = $cbDont; openWiz = $false }
        $bLater.Add_Click({
            if ($script:extPromptState.cb.IsChecked) { Set-CfgSafe 'extPromptedOnce' $true; Save-Config }
            $script:extPromptState.dlg.Close()
        })
        $bNow.Add_Click({
            Set-CfgSafe 'extPromptedOnce' $true; Save-Config
            $script:extPromptState.openWiz = $true
            $script:extPromptState.dlg.Close()
        })
        [void]$dlg.ShowDialog()
        if ($script:extPromptState.openWiz) { Show-LuminaExtensionWizard }
    } catch {}
}

$task = try { $sch = New-Object -ComObject Schedule.Service; $sch.Connect(); $sch.GetFolder('\').GetTask('Monet Icon Pack') } catch { $null }
Update-Theme
$script:lastWinActivateTick = 0
$win.Add_Activated({
    $nowTick = [Environment]::TickCount
    if (($nowTick - $script:lastWinActivateTick) -lt 1500) { return }
    $script:lastWinActivateTick = $nowTick
    try {
        # 1) Detecta troca de papel de parede feita diretamente dentro do Wallpaper Engine
        if ($script:cfg.fontePapel -notin @('windows', 'estatico')) {
            $liveWE = Get-WECurrent
            if ($liveWE -and $liveWE -ne $script:curWE) {
                $script:curWE = $liveWE
                if ($ui.PageWall.Visibility -eq 'Visible') { Update-WallPerf }
            }
        }
        # 2) Detecta mods instalados/removidos diretamente no aplicativo oficial do Windhawk
        if (-not $script:whSyncRunning -and $ui.PageWindhawk.Visibility -eq 'Visible') {
            $catChanged = $false
            if ($script:whCatalogCache -and $script:whCatalogCache.Count -gt 0) {
                $catChanged = [bool](Sync-WindhawkCatalogInstalledState $script:whCatalogCache)
            }
            $insSet = Get-WindhawkInstalledIdsSet
            if ($catChanged -or ($script:whModsCache -and $insSet.Count -ne $script:whModsCache.Count)) {
                Update-WindhawkTab
                if ($script:whSubTab -eq 'catalog') { Update-WindhawkCatalog }
            }
        }
    } catch {}
})
# ---------------- Novos Controles dos 4 Blocos (Busca Ctrl+K, Mini-Player, Modo Limpo, Filtros, Lista de Jogos, Teste L/R, Atalhos) ----------------
# 1) Busca Global (Ctrl+K)
$script:globalSearchIdx = @(Get-LuminaGlobalSearchIndex)
$ui.TxtGlobalSearch.Add_TextChanged({
    $q = "$($ui.TxtGlobalSearch.Text)".Trim()
    $ui.TxtGlobalSearchHint.Visibility = if ($q) { 'Collapsed' } else { 'Visible' }
    $ui.GlobalSearchList.Children.Clear()
    if (-not $q) { $ui.GlobalSearchPopup.Visibility = 'Collapsed'; return }
    $matches = @($script:globalSearchIdx | Where-Object { ($_.title -like "*$q*") -or ($_.keys -like "*$q*") } | Select-Object -First 7)
    if ($matches.Count -eq 0) { $ui.GlobalSearchPopup.Visibility = 'Collapsed'; return }
    foreach ($it in $matches) {
        $b = New-Object Windows.Controls.Border; $b.CornerRadius = [Windows.CornerRadius]::new(10); $b.Padding = Th '8,6'; $b.Margin = Th '0,1'; $b.Cursor = $hand; $b.Background = [Windows.Media.Brushes]::Transparent; $b.Tag = $it.tab
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $it.title; $tb.FontSize = 11.5; $tb.Foreground = $win.Resources['OnSurface']; $tb.TextTrimming = 'CharacterEllipsis'
        $b.Child = $tb
        $b.Add_MouseEnter({ $this.Background = $win.Resources['SecondaryContainer'] })
        $b.Add_MouseLeave({ $this.Background = [Windows.Media.Brushes]::Transparent })
        $b.Add_MouseLeftButtonDown({
            $tabName = [string]$this.Tag
            if ($ui[$tabName]) { $ui[$tabName].IsChecked = $true }
            $ui.TxtGlobalSearch.Text = ''
            $ui.GlobalSearchPopup.Visibility = 'Collapsed'
        })
        [void]$ui.GlobalSearchList.Children.Add($b)
    }
    $ui.GlobalSearchPopup.Visibility = 'Visible'
})

# 2) Modo Apresentação / Limpo (1 clique)
$ui.BtnPresentationMode.Add_Click({
    $on = Toggle-LuminaPresentationMode $script:weExe
    $ui.BtnPresentationMode.Content = if ($on) { '✦ Sair do Modo Limpo' } else { '🎬 Modo Limpo' }
    $ui.BtnPresentationMode.Style   = if ($on) { $win.Resources['Pill'] } else { $win.Resources['PillTonal'] }
    Show-AppliedStatus $(if ($on) { 'Modo Limpo ativado (ícones ocultos + WE silenciado)' } else { 'Modo Limpo desativado (tudo restaurado)' })
})

# 3) Mini-Player "Tocando Agora" ao vivo (Bridge 38372, assíncrono a cada 3.5s)
$ui.BtnNowPlayingPulse.Add_Click({ $ui.TabWall.IsChecked = $true; Show-PulseLyricsAllSettingsDialog })
$script:npPollBusy = $false
$script:npTimer = New-Object Windows.Threading.DispatcherTimer
$script:npTimer.Interval = [TimeSpan]::FromMilliseconds(3500)
$script:npTimer.Add_Tick({
    if ($script:npPollBusy -or -not $win.IsActive -or $ui.HeroPreviewCard.Visibility -ne 'Visible') { return }
    $script:npPollBusy = $true
    $psNp = [PowerShell]::Create()
    [void]$psNp.AddScript({
        try { Invoke-RestMethod -Uri 'http://127.0.0.1:38372/state' -TimeoutSec 1 -ErrorAction Stop } catch { $null }
    })
    $hNp = $psNp.BeginInvoke()
    $nt = New-Object Windows.Threading.DispatcherTimer; $nt.Interval = [TimeSpan]::FromMilliseconds(120)
    $nt.Tag = [pscustomobject]@{ PS = $psNp; Handle = $hNp }
    $nt.Add_Tick({
        $c = $this.Tag; if (-not $c.Handle.IsCompleted) { return }
        $this.Stop(); $script:npPollBusy = $false
        $st = $null
        try { $st = $c.PS.EndInvoke($c.Handle) | Select-Object -First 1 } catch {}
        try { $c.PS.Dispose() } catch {}
        if ($st -and $st.title) {
            $art = if ($st.artist) { " — $($st.artist)" } else { '' }
            $ui.TxtNowPlayingTrack.Text = "$($st.title)$art"
            $ui.TxtNowPlayingSub.Text   = if ($st.playing) { '▶ Tocando agora · PulseLyrics sincronizado' } else { '❚❚ Pausado · YouTube Music' }
            $ui.NowPlayingStrip.Visibility = 'Visible'
        } else {
            $ui.NowPlayingStrip.Visibility = 'Collapsed'
        }
    })
    $nt.Start()
})
$script:npTimer.Start()

# 4) Busca, Filtros (Todos / Favoritos / WE / Imagens) e Rotação Automática de Papéis de Parede
$script:wallFilterMode = 'all'
function Apply-WallListFilter {
    $q = "$($ui.TxtWallSearch.Text)".Trim()
    $favArr = @(); if ($script:cfg.wallFavoritos) { $favArr = @($script:cfg.wallFavoritos) }
    $showWE = $script:wallFilterMode -in @('all','fav','we')
    $showSt = $script:wallFilterMode -in @('all','fav','static')
    foreach ($ch in $ui.WEList.Children) {
        if ($ch -isnot [Windows.Controls.Border] -or -not $ch.Tag) { continue }
        $path = [string]$ch.Tag.path
        $title = try { $ch.Child.Children[1].Children[0].Text } catch { '' }
        $ok = $showWE -and (-not $q -or $title -like "*$q*") -and ($script:wallFilterMode -ne 'fav' -or ($favArr -contains $path))
        $ch.Visibility = if ($ok) { 'Visible' } else { 'Collapsed' }
    }
    foreach ($ch in $ui.StaticList.Children) {
        if ($ch -isnot [Windows.Controls.Border] -or -not $ch.Tag) { continue }
        $path = [string]$ch.Tag.path
        $title = try { $ch.Child.Children[1].Children[0].Text } catch { '' }
        $ok = $showSt -and (-not $q -or $title -like "*$q*") -and ($script:wallFilterMode -ne 'fav' -or ($favArr -contains $path))
        $ch.Visibility = if ($ok) { 'Visible' } else { 'Collapsed' }
    }
}
function Set-WallFilterMode([string]$m) {
    $script:wallFilterMode = $m
    $pill = $win.Resources['Pill']; $tonal = $win.Resources['PillTonal']
    $ui.BtnWallFiltAll.Style    = if ($m -eq 'all')    { $pill } else { $tonal }
    $ui.BtnWallFiltFav.Style    = if ($m -eq 'fav')    { $pill } else { $tonal }
    $ui.BtnWallFiltWE.Style     = if ($m -eq 'we')     { $pill } else { $tonal }
    $ui.BtnWallFiltStatic.Style = if ($m -eq 'static') { $pill } else { $tonal }
    Apply-WallListFilter
}
$ui.TxtWallSearch.Add_TextChanged({
    $ui.TxtWallSearchHint.Visibility = if ($ui.TxtWallSearch.Text) { 'Collapsed' } else { 'Visible' }
    Apply-WallListFilter
})
$ui.BtnWallFiltAll.Add_Click({    Set-WallFilterMode 'all' })
$ui.BtnWallFiltFav.Add_Click({    Set-WallFilterMode 'fav' })
$ui.BtnWallFiltWE.Add_Click({     Set-WallFilterMode 'we' })
$ui.BtnWallFiltStatic.Add_Click({ Set-WallFilterMode 'static' })

function Update-WallRotateUi {
    $ui.SwWallRotate.IsChecked = ($script:cfg.wallRotacao -eq $true)
    $ui.WallRotateIntList.Children.Clear()
    $curInt = if ($script:cfg.wallRotacaoMin) { [int]$script:cfg.wallRotacaoMin } else { 30 }
    foreach ($mins in @(15, 30, 60, 120)) {
        $lbl = if ($mins -lt 60) { "A cada $mins min" } else { "A cada $($mins/60)h" }
        $ch = New-Chip $lbl ($curInt -eq $mins) @{ kind = 'none' }
        $ch.Tag = $mins
        $ch.Add_MouseLeftButtonUp({
            Set-CfgSafe 'wallRotacaoMin' ([int]$this.Tag)
            Save-Config; Update-WallRotateUi
            Show-AppliedStatus "Rotação configurada para cada $($this.Tag) min"
        })
        [void]$ui.WallRotateIntList.Children.Add($ch)
    }
}
$ui.SwWallRotate.Add_Click({
    Set-CfgSafe 'wallRotacao' ([bool]$ui.SwWallRotate.IsChecked)
    if (-not $script:cfg.wallRotacaoMin) { Set-CfgSafe 'wallRotacaoMin' 30 }
    Save-Config; Update-WallRotateUi
    Show-AppliedStatus $(if ($ui.SwWallRotate.IsChecked) { 'Rotação automática de favoritos ativada!' } else { 'Rotação automática desativada' })
})
Update-WallRotateUi

# 5) Gerenciador da Lista de Jogos (Modo Jogo Automático)
function Update-GameListUi {
    $ui.GameListWrap.Children.Clear()
    $extras = @(); if ($script:cfg.jogosExtras) { $extras = @($script:cfg.jogosExtras) }
    $baseChip = New-Chip '✓ D3D Fullscreen (Qualquer jogo em tela cheia)' $true @{ kind = 'none' }
    [void]$ui.GameListWrap.Children.Add($baseChip)
    foreach ($g in $extras) {
        if (-not $g) { continue }
        $c = New-Chip "🎮 $g" $false @{ kind = 'none' }
        $c.Tag = $g
        $c.Add_MouseRightButtonUp({
            $rm = [string]$this.Tag
            $nl = @($script:cfg.jogosExtras | Where-Object { $_ -ne $rm })
            Set-CfgSafe 'jogosExtras' $nl; Save-Config; Update-GameListUi
            Show-AppliedStatus "Jogo '$rm' removido da lista"
        })
        [void]$ui.GameListWrap.Children.Add($c)
    }
}
$ui.BtnAddGameExe.Add_Click({
    $ofd = New-Object System.Windows.Forms.OpenFileDialog
    $ofd.Title = 'Selecionar executável do jogo (.exe)'; $ofd.Filter = 'Executáveis (*.exe)|*.exe'
    if ($ofd.ShowDialog() -ne 'OK') { return }
    $pname = [IO.Path]::GetFileNameWithoutExtension($ofd.FileName)
    $nl = @($script:cfg.jogosExtras) + $pname | Where-Object { $_ } | Select-Object -Unique
    Set-CfgSafe 'jogosExtras' @($nl); Save-Config; Update-GameListUi
    Show-AppliedStatus "Jogo '$pname' adicionado ao Modo Jogo!"
})
$ui.BtnAddGameName.Add_Click({
    Add-Type -AssemblyName Microsoft.VisualBasic
    $pname = [Microsoft.VisualBasic.Interaction]::InputBox('Nome do processo do jogo (sem .exe, ex: EldenRing):', 'Adicionar Jogo', '')
    $pname = ($pname -replace '\.exe$', '').Trim()
    if (-not $pname) { return }
    $nl = @($script:cfg.jogosExtras) + $pname | Where-Object { $_ } | Select-Object -Unique
    Set-CfgSafe 'jogosExtras' @($nl); Save-Config; Update-GameListUi
    Show-AppliedStatus "Jogo '$pname' adicionado ao Modo Jogo!"
})
Update-GameListUi

# 6) Som e Áudio FX: Teste Estéreo L/R + Sub-Grave & Salvar Preset Próprio
$ui.BtnFxTestStereo.Add_Click({
    if (Invoke-LuminaStereoBassTest) { Show-AppliedStatus '🔊 Tocando teste: Esquerda → Direita → Sub-Grave 72Hz → Estéreo' }
    else { Show-AppliedStatus 'Não foi possível reproduzir o áudio de teste' }
})
$ui.BtnFxSavePreset.Add_Click({
    Add-Type -AssemblyName Microsoft.VisualBasic
    $pName = [Microsoft.VisualBasic.Interaction]::InputBox('Nome do seu preset de Áudio FX:', 'Salvar Preset de EQ', 'Meu EQ')
    $pName = "$pName".Trim(); if (-not $pName) { return }
    $fx = Get-AudioFxState
    $key = 'custom_' + (($pName.ToLowerInvariant()) -replace '[^a-z0-9]', '_')
    $script:AudioFxPresets[$key] = @{ label = "★ $pName"; eq = @($fx.eq); bass = [double]$fx.bass; clarity = [double]$fx.clarity; surround = [int]$fx.surround; tube = [int]$fx.tube }
    $customDir = Join-Path $base 'presets\audio-custom'
    New-Item -ItemType Directory -Force $customDir | Out-Null
    $script:AudioFxPresets[$key] | ConvertTo-Json | Set-Content (Join-Path $customDir "$key.json") -Encoding UTF8
    $fx.preset = $key; Save-Config; Update-AudioTab
    Show-AppliedStatus "Preset de Áudio '$pName' salvo!"
})
# Carrega presets customizados de Áudio FX salvos pelo usuário
try {
    $cAudDir = Join-Path $base 'presets\audio-custom'
    if (Test-Path $cAudDir) {
        Get-ChildItem $cAudDir -Filter '*.json' -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                $j = Get-Content $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
                $script:AudioFxPresets[$_.BaseName] = @{ label = "$($j.label)"; eq = @($j.eq); bass = [double]$j.bass; clarity = [double]$j.clarity; surround = [int]$j.surround; tube = [int]$j.tube }
            } catch {}
        }
    }
} catch {}

# 7) Atalhos de Teclado Globais (Ctrl+K, Ctrl+R, Ctrl+D, F5)
$win.Add_PreviewKeyDown({
    param($s, $e)
    $ctrl = ([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control) -eq [Windows.Input.ModifierKeys]::Control
    if ($ctrl -and $e.Key -eq [Windows.Input.Key]::K) {
        $e.Handled = $true
        if ($ui.GlobalSearchBox.Visibility -ne 'Visible') { $ui.GlobalSearchBox.Visibility = 'Visible' }
        $ui.TxtGlobalSearch.Focus() | Out-Null; $ui.TxtGlobalSearch.SelectAll()
    } elseif ($ctrl -and $e.Key -eq [Windows.Input.Key]::R) {
        $e.Handled = $true
        $script:cfg.forceReapply = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); Save-Config
        Show-AppliedStatus 'Reaplicação disparada (Ctrl+R)'
    } elseif ($ctrl -and $e.Key -eq [Windows.Input.Key]::D) {
        $e.Handled = $true
        $ui.SwDark.IsChecked = (-not $ui.SwDark.IsChecked)
        $script:cfg.modo = if ($ui.SwDark.IsChecked) { 'escuro' } else { 'claro' }
        Save-Config; Refresh-All
    } elseif ($ctrl -and $e.Key -eq [Windows.Input.Key]::Z) {
        $e.Handled = $true
        Invoke-LuminaUndo
    } elseif ($e.Key -eq [Windows.Input.Key]::F5) {
        $e.Handled = $true
        Refresh-All; Show-AppliedStatus 'Aba atualizada (F5)'
    } elseif ($e.Key -eq [Windows.Input.Key]::Escape -and $ui.GlobalSearchPopup.Visibility -eq 'Visible') {
        $ui.TxtGlobalSearch.Text = ''; $ui.GlobalSearchPopup.Visibility = 'Collapsed'
    }
})

# ---------------- Handlers v1.1.0 (Desfazer Ctrl+Z, Modos de Contexto, Teste PulseLyrics, Galeria Wallhaven 4K, Lock Screen, Voz FX, Mixer por App, Perfis .lumina) ----------------
$script:inUndoApply = $false
function Invoke-LuminaUndo {
    if (-not $script:undoStack -or $script:undoStack.Count -lt 2) { Show-AppliedStatus 'Nada para desfazer'; return }
    try {
        $script:undoStack.RemoveAt($script:undoStack.Count - 1)
        $prevJson = $script:undoStack[$script:undoStack.Count - 1]
        $obj = $prevJson | ConvertFrom-Json
        $h = [ordered]@{}
        foreach ($p in $obj.PSObject.Properties) { $h[$p.Name] = $p.Value }
        $script:inUndoApply = $true
        $script:cfg = $h
        $ui.SwDark.IsChecked = ($cfg.modo -eq 'escuro'); $ui.SwAccent.IsChecked = [bool]$cfg.aplicarDestaque; $ui.SwThemed.IsChecked = [bool]$cfg.temaIcones
        Sync-Switches; Save-Config; Refresh-All
        $cnt = [Math]::Max(0, $script:undoStack.Count - 1)
        $ui.BtnUndo.IsEnabled = ($cnt -gt 0)
        $ui.BtnUndo.Content = if ($cnt -gt 0) { "↶ Desfazer ($cnt)" } else { '↶ Desfazer' }
        Show-AppliedStatus 'Alteração desfeita (Ctrl+Z)'
    } catch {} finally { $script:inUndoApply = $false }
}
$ui.BtnUndo.Add_Click({ Invoke-LuminaUndo })

# Atualiza status vivo no TopCommandBar
function Update-TopLiveStatus {
    $whOk = [bool](Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue) -or ((Get-Service -Name 'Windhawk' -ErrorAction SilentlyContinue).Status -eq 'Running')
    $brOk = [bool](Get-Process -Name 'KineticLyricsBridge' -ErrorAction SilentlyContinue)
    $whS = if ($whOk) { '● Windhawk' } else { '○ Windhawk' }
    $brS = if ($brOk) { '● Bridge 38372' } else { '○ Bridge' }
    $ui.TxtTopLiveStatus.Text = "Lumina Studio v1.1.0  ·  $whS  ·  $brS  ·  SMTC Universal"
}

# Modos de Contexto em 1 Clique (Trabalho / Cinema / Gamer / Noite)
function Apply-ContextPreset([string]$mode) {
    switch ($mode) {
        'work' {
            $script:cfg.modo = 'claro'; $script:cfg.estiloCor = 'suave'; $script:cfg.contraste = 'medio'
            $fx = Get-AudioFxState; $fx.preset = 'voice'; $fx.eq = @($script:AudioFxPresets['voice'].eq); $fx.bass = 0; $fx.clarity = 3
            [void](Apply-AudioFxDsp $fx)
            Show-AppliedStatus '💼 Modo Trabalho aplicado (Tema Claro + EQ Voz)'
        }
        'cinema' {
            $script:cfg.modo = 'escuro'; $script:cfg.estiloCor = 'tonal'; $script:cfg.estiloVidro = 'fosco'
            $fx = Get-AudioFxState; $fx.preset = 'dolby_cinema'; $fx.eq = @($script:AudioFxPresets['dolby_cinema'].eq); $fx.spatialMode = 'dolby3d'
            [void](Apply-AudioFxDsp $fx)
            [void](Send-KineticLiveConfig @{ perfprofile = 'balanced'; beatmode = 'cinema' })
            Show-AppliedStatus '🎬 Modo Cinema aplicado (Escuro + Dolby 3D)'
        }
        'gamer' {
            $script:cfg.modo = 'escuro'; $script:cfg.estiloCor = 'vibrante'
            $fx = Get-AudioFxState; $fx.preset = 'gaming'; $fx.eq = @($script:AudioFxPresets['gaming'].eq); $fx.spatialMode = 'gaming360'
            [void](Apply-AudioFxDsp $fx)
            [void](Send-KineticLiveConfig @{ perfprofile = 'ultralight' })
            Show-AppliedStatus '🎮 Modo Gamer aplicado (EQ FPS 360° + PulseLyrics Ultra-Light)'
        }
        'night' {
            $script:cfg.modo = 'escuro'; $script:cfg.estiloCor = 'suave'; $script:cfg.fonteCor = 'manual'; $script:cfg.seedHue = 225; $script:cfg.seedChroma = 0.25
            $fx = Get-AudioFxState; $fx.preset = 'lofi'; $fx.eq = @($script:AudioFxPresets['lofi'].eq); $fx.tube = 45
            [void](Apply-AudioFxDsp $fx)
            [void](Send-KineticLiveConfig @{ colorpal = 'lavender'; beatmode = 'cinema' })
            Show-AppliedStatus '🌙 Modo Noite aplicado (Escuro Suave + Lo-Fi)'
        }
    }
    $ui.SwDark.IsChecked = ($script:cfg.modo -eq 'escuro')
    Save-Config; Refresh-All
}
$ui.BtnCtxWork.Add_Click({   Apply-ContextPreset 'work' })
$ui.BtnCtxCinema.Add_Click({ Apply-ContextPreset 'cinema' })
$ui.BtnCtxGamer.Add_Click({  Apply-ContextPreset 'gamer' })
$ui.BtnCtxNight.Add_Click({  Apply-ContextPreset 'night' })

# Botões de Teste ao Vivo no Estúdio PulseLyrics (Batida + Palavra FX)
$ui.BtnPulseTestBeat.Add_Click({
    Ensure-KineticBridgeRunning
    [void](Invoke-LuminaStereoBassTest)
    Show-AppliedStatus '⚡ Pulso Sub-Grave 72Hz enviado para testar o Beat Shake!'
})
$script:testWordIdx = 0
$ui.BtnPulseTestWord.Add_Click({
    Ensure-KineticBridgeRunning
    $samples = @(
        @{ title = 'PulseLyrics FX Demo'; artist = 'Lumina Studio'; lrc = "[00:00.00]I love you spinning down in the fire`n[00:03.20]Dancing under stars and rain boom`n[00:06.40]Amor girar cair fogo chuva estrela" }
        @{ title = 'Word Kinetic Showcase'; artist = 'Lumina Studio'; lrc = "[00:00.00]Heart and love rising up to the sky`n[00:03.00]Thunder boom ice snow music dance`n[00:06.00]Coração voar raio gelo música" }
    )
    $s = $samples[$script:testWordIdx % $samples.Count]; $script:testWordIdx++
    try {
        $body = [ordered]@{ source = 'lumina-demo'; playing = $true; title = $s.title; artist = $s.artist; currentTime = 0.2; duration = 12; liveLrc = $s.lrc; liveSource = 'demo'; timestamp = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() } | ConvertTo-Json -Compress
        Invoke-RestMethod -Uri 'http://127.0.0.1:38372/state' -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 2 | Out-Null
        Show-AppliedStatus '✨ Palavras FX (love ♥ · fire · rain · spin) enviadas ao PulseLyrics!'
    } catch { Show-AppliedStatus 'Inicie a Bridge para testar palavras ao vivo' }
})

# Galeria Online 4K / Ultrawide (Wallhaven API — 100% assíncrono)
$script:whGalCat = 'all'
$script:whGalBusy = $false
function Load-WallhavenGalleryAsync {
    if ($script:whGalBusy) { return }
    $script:whGalBusy = $true
    $q = "$($ui.TxtWhGalleryQuery.Text)".Trim()
    $cat = $script:whGalCat
    $ui.TxtWhGalleryInfo.Text = 'Buscando papéis de parede 4K/Ultrawide no Wallhaven…'
    $ui.WallhavenGrid.Children.Clear()
    $galScript = Join-Path $PSScriptRoot 'wallhaven-gallery.ps1'
    $psG = [PowerShell]::Create()
    [void]$psG.AddScript({
        param($p, $qv, $cv)
        . $p
        Search-WallhavenWallpapers -query $qv -category $cv -ratio 'auto'
    }).AddArgument($galScript).AddArgument($q).AddArgument($cat)
    $hG = $psG.BeginInvoke()

    $gt = New-Object Windows.Threading.DispatcherTimer; $gt.Interval = [TimeSpan]::FromMilliseconds(100)
    $gt.Tag = [pscustomobject]@{ PS = $psG; Handle = $hG }
    $gt.Add_Tick({
        $c = $this.Tag; if (-not $c.Handle.IsCompleted) { return }
        $this.Stop(); $script:whGalBusy = $false
        $items = @()
        try { $items = @($c.PS.EndInvoke($c.Handle)) } catch {}
        try { $c.PS.Dispose() } catch {}
        if ($items.Count -eq 0) {
            $ui.TxtWhGalleryInfo.Text = 'Nenhum wallpaper encontrado ou sem conexão com Wallhaven.'
            return
        }
        $ui.TxtWhGalleryInfo.Text = "Encontrados $($items.Count) papéis de parede na proporção do seu monitor · Clique em Windows ou Idle para baixar e aplicar"
        foreach ($it in $items) {
            $card = New-Object Windows.Controls.Border; $card.Width = 196; $card.Margin = Th '0,0,10,10'; $card.CornerRadius = [Windows.CornerRadius]::new(16); $card.Background = $win.Resources['Surface']; $card.BorderBrush = $win.Resources['Outline']; $card.BorderThickness = Th 1; $card.Padding = Th 6
            $sp = New-Object Windows.Controls.StackPanel
            $imgB = New-Object Windows.Controls.Border; $imgB.Height = 102; $imgB.CornerRadius = [Windows.CornerRadius]::new(11); $imgB.Background = Brush (Col '#12131A'); $imgB.ClipToBounds = $true
            $im = New-Object Windows.Controls.Image; $im.Stretch = 'UniformToFill'; [Windows.Media.RenderOptions]::SetBitmapScalingMode($im, 'HighQuality')
            try { $im.Source = Get-WhPreviewBitmap $it.ThumbUrl 240 } catch {}
            $imgB.Child = $im; [void]$sp.Children.Add($imgB)
            $resT = New-Object Windows.Controls.TextBlock; $resT.Text = "$($it.Resolution) · $($it.Category)"; $resT.FontSize = 10.5; $resT.Foreground = $win.Resources['OnSurfaceVar']; $resT.Margin = Th '4,5,4,4'
            [void]$sp.Children.Add($resT)
            $row = New-Object Windows.Controls.StackPanel; $row.Orientation = 'Horizontal'
            $bWin = New-Object Windows.Controls.Button; $bWin.Style = $win.Resources['Pill']; $bWin.Content = 'Windows'; $bWin.Padding = Th '10,3'; $bWin.FontSize = 11; $bWin.Margin = Th '0,0,5,0'; $bWin.Tag = $it
            $bWin.Add_Click({
                $d = $this.Tag; Show-ApplyingStatus "Baixando $($d.Id)…"
                $fp = Download-WallhavenImage $d.FullUrl $d.Id
                if ($fp) { Set-StaticWallpaper $fp; Show-AppliedStatus "Wallpaper $($d.Id) aplicado!" }
            })
            $bIdle = New-Object Windows.Controls.Button; $bIdle.Style = $win.Resources['PillTonal']; $bIdle.Content = 'Idle Pulse'; $bIdle.Padding = Th '10,3'; $bIdle.FontSize = 11; $bIdle.Tag = $it
            $bIdle.Add_Click({
                $d = $this.Tag; Show-ApplyingStatus "Baixando $($d.Id) para PulseLyrics…"
                $fp = Download-WallhavenImage $d.FullUrl $d.Id
                if ($fp) {
                    $opt = Optimize-WallpaperForMonitor $fp
                    [void](Send-KineticLiveConfig @{ clockstyle = 'mond'; idlebgmode = 'image'; idlebgfile = $opt })
                    Show-AppliedStatus "Fundo Idle do PulseLyrics atualizado!"
                }
            })
            [void]$row.Children.Add($bWin); [void]$row.Children.Add($bIdle)
            [void]$sp.Children.Add($row)
            $card.Child = $sp
            [void]$ui.WallhavenGrid.Children.Add($card)
        }
    })
    $gt.Start()
}
$ui.TxtWhGalleryQuery.Add_TextChanged({ $ui.TxtWhGalleryHint.Visibility = if ($ui.TxtWhGalleryQuery.Text) { 'Collapsed' } else { 'Visible' } })
$ui.BtnWhGalleryLoad.Add_Click({ Load-WallhavenGalleryAsync })
function Set-WhGalCat([string]$c) {
    $script:whGalCat = $c; $p = $win.Resources['Pill']; $t = $win.Resources['PillTonal']
    $ui.BtnWhGalAll.Style     = if ($c -eq 'all')     { $p } else { $t }
    $ui.BtnWhGalAnime.Style   = if ($c -eq 'anime')   { $p } else { $t }
    $ui.BtnWhGalMinimal.Style = if ($c -eq 'minimal') { $p } else { $t }
    Load-WallhavenGalleryAsync
}
$ui.BtnWhGalAll.Add_Click({     Set-WhGalCat 'all' })
$ui.BtnWhGalAnime.Add_Click({   Set-WhGalCat 'anime' })
$ui.BtnWhGalMinimal.Add_Click({ Set-WhGalCat 'minimal' })

# Customizador da Tela de Bloqueio (Lock Screen)
if ($cfg.lockScreenImg) { $ui.TxtLockImgStatus.Text = "Imagem personalizada: $(Split-Path $cfg.lockScreenImg -Leaf)" }
$ui.BtnLockPickImg.Add_Click({
    $ofd = New-Object System.Windows.Forms.OpenFileDialog
    $ofd.Title = 'Escolher imagem da Tela de Bloqueio'; $ofd.Filter = 'Imagens|*.jpg;*.jpeg;*.png;*.bmp'
    if ($ofd.ShowDialog() -ne 'OK') { return }
    Set-CfgSafe 'lockScreenImg' $ofd.FileName; Save-Config
    $ui.TxtLockImgStatus.Text = "Imagem personalizada: $(Split-Path $ofd.FileName -Leaf)"
    try {
        $regLock = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
        $psCmd = "New-Item -Path '$regLock' -Force | Out-Null; Set-ItemProperty -Path '$regLock' -Name LockScreenImagePath -Value '$($ofd.FileName)' -Type String; Set-ItemProperty -Path '$regLock' -Name LockScreenImageStatus -Value 1 -Type DWord"
        Start-Process "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command `"$psCmd`"" -Verb RunAs -WindowStyle Hidden
        Show-AppliedStatus 'Imagem da Tela de Bloqueio aplicada!'
    } catch { Show-AppliedStatus 'Salvo (permissão de administrador necessária para aplicar no Lock Screen)' }
})
$ui.BtnLockResetImg.Add_Click({
    Set-CfgSafe 'lockScreenImg' ''; Save-Config
    $ui.TxtLockImgStatus.Text = 'Usando imagem padrão / sincronizada com o papel de parede'
    Show-AppliedStatus 'Tela de Bloqueio sincronizada com o papel de parede'
})

# Microfone & Voz FX + Mixer de Volume por Aplicativo
function Update-MicVoiceAndMixer {
    $ui.MicVoicePresetList.Children.Clear()
    $curMic = if ($script:cfg.micVoicePreset) { "$($script:cfg.micVoicePreset)" } else { 'off' }
    if ($script:MicVoicePresets.Contains($curMic)) { $ui.TxtMicVoiceDesc.Text = $script:MicVoicePresets[$curMic].desc }
    foreach ($k in $script:MicVoicePresets.Keys) {
        $ch = New-Chip $script:MicVoicePresets[$k].label ($curMic -eq $k) @{ kind = 'none' }
        $ch.Tag = $k
        $ch.Add_MouseLeftButtonUp({
            $pk = [string]$this.Tag
            Set-CfgSafe 'micVoicePreset' $pk; Save-Config
            $r = Apply-MicVoiceFx $pk 0.0
            Update-MicVoiceAndMixer
            Show-AppliedStatus $r.Message
        })
        [void]$ui.MicVoicePresetList.Children.Add($ch)
    }

    $ui.AppMixerList.Children.Clear()
    $sessions = @(Get-AudioAppSessions)
    if ($sessions.Count -eq 0) {
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Nenhum aplicativo reproduzindo áudio no momento. Toque algo no YouTube Music, Spotify ou Discord e clique em Atualizar.'; $tb.FontSize = 12; $tb.Foreground = $win.Resources['OnSurfaceVar']; $tb.TextWrapping = 'Wrap'
        [void]$ui.AppMixerList.Children.Add($tb)
        return
    }
    foreach ($s in $sessions) {
        $row = New-Object Windows.Controls.Grid; $row.Margin = Th '0,0,0,8'
        $c0 = New-Object Windows.Controls.ColumnDefinition; $c0.Width = New-Object Windows.GridLength 170
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = New-Object Windows.GridLength(1, [Windows.GridUnitType]::Star)
        $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = New-Object Windows.GridLength 46
        [void]$row.ColumnDefinitions.Add($c0); [void]$row.ColumnDefinitions.Add($c1); [void]$row.ColumnDefinitions.Add($c2)
        $nm = New-Object Windows.Controls.TextBlock; $nm.Text = $s.Name; $nm.FontSize = 12.5; $nm.FontWeight = 'SemiBold'; $nm.Foreground = $win.Resources['OnSurface']; $nm.VerticalAlignment = 'Center'; $nm.TextTrimming = 'CharacterEllipsis'
        $sl = New-Object Windows.Controls.Slider; $sl.Minimum = 0; $sl.Maximum = 100; $sl.Value = $s.VolumePct; $sl.VerticalAlignment = 'Center'; $sl.Margin = Th '10,0,10,0'
        $vl = New-Object Windows.Controls.TextBlock; $vl.Text = "$($s.VolumePct)%"; $vl.FontSize = 12; $vl.FontWeight = 'SemiBold'; $vl.Foreground = $win.Resources['Primary']; $vl.HorizontalAlignment = 'Right'; $vl.VerticalAlignment = 'Center'
        $sl.Tag = @{ pid = $s.Pid; lbl = $vl }
        $sl.Add_ValueChanged({
            $d = $this.Tag; $v = [int][Math]::Round($this.Value)
            $d.lbl.Text = "$v%"
            [void](Set-AudioAppVolume $d.pid $v)
        })
        [Windows.Controls.Grid]::SetColumn($nm, 0); [void]$row.Children.Add($nm)
        [Windows.Controls.Grid]::SetColumn($sl, 1); [void]$row.Children.Add($sl)
        [Windows.Controls.Grid]::SetColumn($vl, 2); [void]$row.Children.Add($vl)
        [void]$ui.AppMixerList.Children.Add($row)
    }
}
$ui.BtnOpenMicProps.Add_Click({ Start-Process 'mmsys.cpl' -ArgumentList ',1' })
$ui.BtnMixerRefresh.Add_Click({ Update-MicVoiceAndMixer; Show-AppliedStatus 'Mixer atualizado' })
Update-MicVoiceAndMixer

# 4 Perfis .lumina Curados Prontos (1 Clique)
$ui.BtnProfOled.Add_Click({
    Apply-Theme @{ modo = 'escuro'; fonteCor = 'manual'; seedHue = 220; seedChroma = 0.08; estiloCor = 'mono'; contraste = 'medio'; cantos = 'menor'; forma = 'quadrado'; estiloVidro = 'fosco' }
    Show-AppliedStatus '🌌 Perfil OLED Minimal aplicado!'
})
$ui.BtnProfAnime.Add_Click({
    Apply-Theme @{ modo = 'escuro'; fonteCor = 'manual'; seedHue = 325; seedChroma = 0.72; estiloCor = 'suave'; contraste = 'padrao'; cantos = 'maximo'; forma = 'gota'; estiloVidro = 'fosco' }
    [void](Send-KineticLiveConfig @{ colorpal = 'lavender'; beatmode = 'strobe' })
    Show-AppliedStatus '🌸 Perfil Anime Pastel aplicado!'
})
$ui.BtnProfCyber.Add_Click({
    Apply-Theme @{ modo = 'escuro'; fonteCor = 'manual'; seedHue = 195; seedChroma = 1.0; estiloCor = 'vibrante'; contraste = 'medio'; cantos = 'padrao'; forma = 'squircle'; estiloVidro = 'cristal' }
    [void](Send-KineticLiveConfig @{ colorpal = 'vivid'; beatmode = 'hyper' })
    Show-AppliedStatus '🧊 Perfil Cyber Glass aplicado!'
})
$ui.BtnProfMac.Add_Click({
    Apply-Theme @{ modo = 'claro'; fonteCor = 'auto'; estiloCor = 'tonal'; contraste = 'padrao'; cantos = 'maior'; forma = 'arredondado'; estiloVidro = 'fosco'; temaIcones = $false }
    Show-AppliedStatus '🍎 Perfil macOS Clean aplicado!'
})

$win.Add_ContentRendered({
    if ($script:splashWin) { try { $script:splashWin.Close(); $script:splashWin = $null } catch {} }
    Update-TopLiveStatus
    Update-ResponsiveLayout; Refresh-All; Load-Walls
    $win.Dispatcher.BeginInvoke([Action]{
        Test-WindhawkRunningAndPrompt
        Test-FirstRunYtmExtensionPrompt
    }, [Windows.Threading.DispatcherPriority]::Background) | Out-Null
})
if (-not $task) { Show-AppliedStatus 'Atenção: sincronização não instalada' }
$win.Dispatcher.Add_UnhandledException({
    param($s, $e)
    try {
        $errLog = Join-Path $cache 'ui-errors.log'
        New-Item -ItemType Directory -Force $cache | Out-Null
        if ((Test-Path $errLog) -and (Get-Item $errLog).Length -gt 131072) {
            Remove-Item $errLog -Force -ErrorAction SilentlyContinue
        }
        $ex = $e.Exception
        $entry = "[{0:yyyy-MM-dd HH:mm:ss}] {1}: {2}`r`n{3}`r`n---" -f (Get-Date), $ex.GetType().Name, $ex.Message, $ex.StackTrace
        Add-Content -Path $errLog -Value $entry -Encoding UTF8 -ErrorAction SilentlyContinue
    } catch {}
    $e.Handled = $true
})
[void]$win.ShowDialog()
