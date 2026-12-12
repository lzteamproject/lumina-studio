# Icon pack estilo Monet (Android "ícones temáticos") para a barra de tarefas.
#
# De onde vem a cor (nesta ordem):
#   1. Cor escolhida manualmente no app
#   2. Cor de destaque do Windows, se for colorida (e aplicarDestaque estiver desligado)
#   3. Papel de parede atual do Wallpaper Engine (prioriza idlebgfile/bgfile real antes do preview.gif)
#   4. Papel de parede comum do Windows
#
# Uso:  .\monet-iconpack.ps1 [-Modo claro|escuro] [-Refazer]

param(
    [ValidateSet('','claro','escuro')][string]$Modo = '',   # vazio = usa o config.json
    [switch]$Refazer
)

$ErrorActionPreference = 'Stop'
$out   = 'C:\ProgramData\MonetIconPack'
$cache = Join-Path $out 'cache'
New-Item -ItemType Directory -Force $out, $cache | Out-Null

if (-not ('Monet' -as [type])) {
    # compilado uma vez e guardado (evita ~2 s de CPU a cada troca de papel de parede)
    $src = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'monet-core.cs'))
    $md5 = [BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($src))).Replace('-', '').Substring(0, 10)
    $dll = "C:\ProgramData\MonetIconPack\bin\core-$md5.dll"
    if (-not (Test-Path $dll)) {
        New-Item -ItemType Directory -Force (Split-Path $dll) | Out-Null
        Get-ChildItem (Split-Path $dll) -Filter 'core-*.dll' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        try { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition $src -OutputAssembly $dll -OutputType Library } catch { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition $src; $dll = $null }
    }
    if ($dll -and -not ('Monet' -as [type])) { Add-Type -Path $dll }
}

. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
function To-Hex($c) { '#{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B }

# ---------- 1) cor de origem ----------
function Get-WallpaperEngineImage {
    if (-not (Get-Process wallpaper32, wallpaper64 -ErrorAction SilentlyContinue)) { return $null }
    return (Get-WEActiveWallpaperImage)
}

# Configuração do app "Papel de parede e estilo" (config.json)
$cfgPath = Join-Path $out 'config.json'
$cfg = if (Test-Path $cfgPath) { Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }
if (-not $Modo) { $Modo = if ($cfg -and $cfg.modo) { $cfg.modo } else { 'claro' } }

$argb = [Monet]::AccentArgb()
$accent = [System.Drawing.Color]::FromArgb(255, ($argb -shr 16) -band 255, ($argb -shr 8) -band 255, $argb -band 255)
if ($cfg -and $cfg.fonteCor -eq 'manual' -and $null -ne $cfg.seedHue) {
    $hue = [double]$cfg.seedHue; $chroma = if ($null -ne $cfg.seedChroma) { [double]$cfg.seedChroma } else { 1.0 }
    $fonte = "cor escolhida (matiz $hue)"
} elseif ($cfg -and $cfg.fonteCor -eq 'musica') {
    $musicImg = $null; $musicLabel = $null
    try {
        $st = Invoke-RestMethod -Uri 'http://127.0.0.1:38372/state' -TimeoutSec 2 -ErrorAction Stop
        if ($st -and $st.playing -and $st.thumbnail) {
            $urlFile = Join-Path $cache 'ytm-art-url.txt'
            $artFile = Join-Path $cache 'ytm-art.jpg'
            $prevUrl = if (Test-Path $urlFile) { [IO.File]::ReadAllText($urlFile).Trim() } else { '' }
            if ($prevUrl -ne $st.thumbnail -or -not (Test-Path $artFile)) {
                Invoke-WebRequest -Uri $st.thumbnail -OutFile $artFile -UseBasicParsing -TimeoutSec 4 -ErrorAction Stop
                [IO.File]::WriteAllText($urlFile, $st.thumbnail)
            }
            if (Test-Path $artFile) { $musicImg = $artFile; $musicLabel = "Música ($($st.title))" }
        }
    } catch { }
    if ($musicImg) {
        $r = [Monet]::DominantHue($musicImg); $hue = $r[0]
        $chroma = if ($r[1] -lt 0.04) { 0.12 } else { 1.0 }
        $fonte = $musicLabel
    } else {
        $img = Get-WallpaperEngineImage
        if (-not $img) {
            $img = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper
            if (-not (Test-Path $img)) { $img = "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper" }
        }
        $r = [Monet]::DominantHue($img); $hue = $r[0]
        $chroma = if ($r[1] -lt 0.04) { 0.12 } else { 1.0 }
        $fonte = "Música pausada -> papel de parede"
    }
} elseif ($accent.GetSaturation() -gt 0.20 -and $accent.GetBrightness() -gt 0.08 -and $accent.GetBrightness() -lt 0.95 -and -not ($cfg -and $cfg.aplicarDestaque)) {
    $hue = $accent.GetHue(); $chroma = 1.0; $fonte = "cor de destaque $(To-Hex $accent)"
} else {
    $img = Get-WallpaperEngineImage
    if ($cfg -and $cfg.fontePapel -eq 'windows') {
        # o app aplicou um papel de parede estático; se depois um papel do Wallpaper Engine for escolhido, volta a usá-lo
        if ($script:weFile -and $script:weFile -ne $cfg.weArquivo) {
            $cfg.fontePapel = 'we'; $cfg.weArquivo = $script:weFile
            $cfg | ConvertTo-Json | Set-Content $cfgPath -Encoding UTF8
        } else { $img = $null }
    }
    if ($img) { $fonte = "Wallpaper Engine ($img)" }
    else {
        $img = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper
        if (-not (Test-Path $img)) { $img = "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper" }
        $fonte = "papel de parede ($img)"
    }
    $r = [Monet]::DominantHue($img); $hue = $r[0]
    $chroma = if ($r[1] -lt 0.04) { 0.12 } else { 1.0 }   # imagem sem cor -> paleta neutra
}
# paleta compartilhada: respeita o estilo de cor (tonal, vibrante, expressivo, suave, mono) e o contraste
$mcfg = Get-MonetConfig; $mcfg.modo = $Modo
$pal = Get-MonetPalette $hue $chroma $mcfg
$tile = [Drawing.ColorTranslator]::FromHtml($pal.tile); $ink = [Drawing.ColorTranslator]::FromHtml($pal.ink); $soft = [Drawing.ColorTranslator]::FromHtml($pal.soft)
$tag = (To-Hex $tile).Substring(1) + (To-Hex $ink).Substring(1)
Write-Host "Cor: $fonte -> fundo $(To-Hex $tile), desenho $(To-Hex $ink)"
if ($cfg -and $cfg.aplicarDestaque -and $chroma -ge 0.5) {
    if ([Monet]::SetWindowsAccent($hue, $chroma)) { Write-Host 'Cor de destaque do Windows atualizada.' }
}

# ---------- 2) apps da barra e máscaras em cache ----------
$semPlaca = @('Explorador de Arquivos')   # ícones sem "placa" própria

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$root = [Windows.Automation.AutomationElement]::RootElement
$tb = $root.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition([Windows.Automation.AutomationElement]::ClassNameProperty, 'Shell_TrayWnd')))
$apps = foreach ($e in $tb.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) {
    $c = $e.Current
    if ($c.ClassName -notmatch 'TaskListButton' -or $c.AutomationId -notlike 'Appid: *') { continue }
    $name = $c.Name -replace ' fixado$', '' -replace ' ?- \d+ (janelas? em execução|executando o windows)$', ''
    [pscustomobject]@{ Name = $name; Aumid = $c.AutomationId.Substring(7); Id = ($name -replace '[^A-Za-z0-9\-]+', '_') }
}
# mantém também os apps já conhecidos que estão fechados agora
$known = @{}
$manifestPath = Join-Path $out 'manifest.json'
if (Test-Path $manifestPath) {
    foreach ($a in (Get-Content $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json).apps) { if ($a.id) { $known[$a.nome] = $a.id } }
}
foreach ($a in $apps) { $known[$a.Name] = $a.Id }

foreach ($a in $apps) {
    $maskFile = Join-Path $cache "$($a.Id).png"
    if ((Test-Path $maskFile) -and -not $Refazer) { continue }
    $parse = if ($a.Aumid -match '^[A-Za-z]:\\') { $a.Aumid } else { "shell:AppsFolder\$($a.Aumid)" }
    try {
        try { $src = [Monet]::GetIcon($parse, 256) }
        catch {
            $lnk = Get-ChildItem "$env:ProgramData\Microsoft\Windows\Start Menu", "$env:APPDATA\Microsoft\Windows\Start Menu" -Recurse -Filter "$($a.Name)*.lnk" -ErrorAction SilentlyContinue | Select-Object -First 1
            $alt = if ($lnk) { $lnk.FullName } else {
                $key = ($a.Name -split ' ')[0]
                (Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and ($_.ProcessName -like "*$key*" -or $_.Product -like "*$key*") } | Select-Object -First 1).Path
            }
            if (-not $alt) { throw }
            $src = [Monet]::GetIcon($alt, 256)
        }
        $force = if ($semPlaca -contains $a.Name) { 0 } else { -1 }
        $mask = [Monet]::Mask($src, 96, 0.82, $force)
        $mask.Save($maskFile, [System.Drawing.Imaging.ImageFormat]::Png)
        $src.Dispose(); $mask.Dispose()
        Write-Host "  novo ícone: $($a.Name)"
    } catch { Write-Warning "  pulei $($a.Name): $($_.Exception.Message)"; $known.Remove($a.Name) }
}

# ---------- 3) recolore (o nome do arquivo muda junto com a cor, para a barra não usar a imagem antiga) ----------
Get-ChildItem $out -Filter '*.png' | Where-Object { $_.Name -notlike "*_$tag.png" } | Remove-Item -Force -ErrorAction SilentlyContinue
$manifest = [ordered]@{ modo = $Modo; fonte = $fonte; matiz = $hue; chroma = $chroma; fundo = (To-Hex $tile); desenho = (To-Hex $ink); apps = @() }
foreach ($name in ($known.Keys | Sort-Object)) {
    $id = $known[$name]; $maskFile = Join-Path $cache "$id.png"
    if (-not (Test-Path $maskFile)) { continue }
    $file = "${id}_$tag.png"
    $dest = Join-Path $out $file
    if (-not (Test-Path $dest)) { [Monet]::Colorize($maskFile, $dest, $ink, $soft) }
    $manifest.apps += [ordered]@{ nome = $name; id = $id; arquivo = $file }
}
$manifest | ConvertTo-Json -Depth 4 | Set-Content -Path $manifestPath -Encoding UTF8
Write-Host "Pack pronto: $($manifest.apps.Count) ícones."
