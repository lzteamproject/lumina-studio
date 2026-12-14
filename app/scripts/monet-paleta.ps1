# Paleta Monet compartilhada (ícones, menu Iniciar, notificações, menus/janelas e o app).
# Uso:  . (Join-Path $PSScriptRoot 'monet-paleta.ps1');  $P = Get-MonetPalette
# Lê C:\ProgramData\MonetIconPack\manifest.json (matiz/chroma do papel de parede ou da cor escolhida)
# e config.json (modo, estiloCor, contraste, cantos).
# Usa espaço perceptual OKLCH (como HCT do Material You 3) com mapeamento fiel do círculo cromático.

$script:MonetBase = 'C:\ProgramData\MonetIconPack'

# Converte matiz sRGB/HSL (0..360) para ângulo de matiz perceptual OKLCH (0..360)
function Convert-HslHueToOklchHue([double]$h) {
    $h = (($h % 360) + 360) % 360
    # Pontos de ancoragem: Vermelho(0->29), Amarelo(60->105), Verde(120->142), Ciano(180->195), Azul(240->264), Magenta(300->328), Vermelho(360->389)
    $pts = @(
        @(0.0, 29.0), @(60.0, 105.0), @(120.0, 142.0), @(180.0, 195.0),
        @(240.0, 264.0), @(300.0, 328.0), @(360.0, 389.0)
    )
    for ($i = 0; $i -lt $pts.Count - 1; $i++) {
        $x0 = $pts[$i][0]; $x1 = $pts[$i + 1][0]
        if ($h -ge $x0 -and $h -le $x1) {
            $t = ($h - $x0) / ($x1 - $x0)
            return (($pts[$i][1] + ($pts[$i + 1][1] - $pts[$i][1]) * $t) % 360)
        }
    }
    return 29.0
}

function ConvertFrom-OklabToLinearRgb([double]$L, [double]$a, [double]$b) {
    $l_ = $L + 0.3963377774 * $a + 0.2158037573 * $b
    $m_ = $L - 0.1055613458 * $a - 0.0638541728 * $b
    $s_ = $L - 0.0894841775 * $a - 1.2914855480 * $b
    $ll = $l_ * $l_ * $l_; $mm = $m_ * $m_ * $m_; $ss = $s_ * $s_ * $s_
    @(
        ( 4.0767416621 * $ll - 3.3077115913 * $mm + 0.2309699292 * $ss),
        (-1.2684380046 * $ll + 2.6097574011 * $mm - 0.3413193965 * $ss),
        (-0.0041960863 * $ll - 0.7034186147 * $mm + 1.7076147010 * $ss)
    )
}

function ConvertTo-MonetHex([double]$hue, [double]$s, [double]$l) {
    $s = [math]::Max(0.0, [math]::Min(1.0, $s))
    $l = [math]::Max(0.0, [math]::Min(1.0, $l))
    # Luminosidade perceptual OKLab L (mapeamento suave mantendo escuros profundos e claros limpos)
    $L = [math]::Max(0.0, [math]::Min(1.0, [math]::Pow($l, 0.78)))
    # Chroma perceptual proporcional a $s, afinando nos extremos de L
    $okHue = (Convert-HslHueToOklchHue $hue) * [math]::PI / 180.0
    $cosH = [math]::Cos($okHue); $sinH = [math]::Sin($okHue)
    $cMax = 0.22 * $s * (1.0 - [math]::Pow([math]::Abs(2.0 * $L - 1.0), 1.8) * 0.65)

    # Garante que a cor fique dentro do gamut sRGB mantendo L e matiz exatos (busca binária no chroma)
    $lo = 0.0; $hi = $cMax; $rgb = ConvertFrom-OklabToLinearRgb $L ($cMax * $cosH) ($cMax * $sinH)
    if ($rgb[0] -lt 0 -or $rgb[0] -gt 1 -or $rgb[1] -lt 0 -or $rgb[1] -gt 1 -or $rgb[2] -lt 0 -or $rgb[2] -gt 1) {
        for ($it = 0; $it -lt 10; $it++) {
            $mid = ($lo + $hi) * 0.5
            $t = ConvertFrom-OklabToLinearRgb $L ($mid * $cosH) ($mid * $sinH)
            if ($t[0] -ge 0 -and $t[0] -le 1 -and $t[1] -ge 0 -and $t[1] -le 1 -and $t[2] -ge 0 -and $t[2] -le 1) {
                $lo = $mid; $rgb = $t
            } else { $hi = $mid }
        }
        $rgb = ConvertFrom-OklabToLinearRgb $L ($lo * $cosH) ($lo * $sinH)
    }

    $enc = {
        param([double]$v)
        $v = [math]::Max(0.0, [math]::Min(1.0, $v))
        $g = if ($v -le 0.0031308) { 12.92 * $v } else { 1.055 * [math]::Pow($v, 1.0 / 2.4) - 0.055 }
        [int][math]::Round([math]::Max(0.0, [math]::Min(1.0, $g)) * 255.0)
    }
    '#{0:X2}{1:X2}{2:X2}' -f (& $enc $rgb[0]), (& $enc $rgb[1]), (& $enc $rgb[2])
}

function Get-MonetConfig {
    $c = [ordered]@{ modo = 'claro'; estiloCor = 'tonal'; contraste = 'padrao'; cantos = 'padrao'; forma = 'squircle' }
    $p = Join-Path $script:MonetBase 'config.json'
    if (Test-Path $p) { (Get-Content $p -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $c[$_.Name] = $_.Value } }
    $c
}

# Resolve a imagem real do Wallpaper Engine (prioriza idlebgfile/bgfile em wallpapers web antes do preview.gif)
function Get-WEActiveWallpaperImage {
    $cands = New-Object System.Collections.Generic.List[string]
    $proc = Get-Process wallpaper64, wallpaper32 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($proc -and $proc.Path) { $cands.Add((Split-Path $proc.Path)) }
    foreach ($rk in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')) {
        foreach ($prop in @('SteamPath', 'InstallPath')) {
            $sp = (Get-ItemProperty $rk -Name $prop -ErrorAction SilentlyContinue).$prop
            if ($sp) {
                $spNorm = ($sp -replace '/', '\').TrimEnd('\')
                $cands.Add((Join-Path $spNorm 'steamapps\common\wallpaper_engine'))
                $vdf = Join-Path $spNorm 'steamapps\libraryfolders.vdf'
                if (Test-Path $vdf) {
                    Select-String -Path $vdf -Pattern '"path"\s+"([^"]+)"' -ErrorAction SilentlyContinue | ForEach-Object {
                        $lp = ($_.Matches[0].Groups[1].Value -replace '\\\\', '\').TrimEnd('\')
                        $cands.Add((Join-Path $lp 'steamapps\common\wallpaper_engine'))
                    }
                }
            }
        }
    }
    $cands.Add('C:\Program Files (x86)\Steam\steamapps\common\wallpaper_engine')
    foreach ($drv in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        if (-not $drv.Root) { continue }
        foreach ($sub in @('Steam\steamapps\common\wallpaper_engine', 'SteamLibrary\steamapps\common\wallpaper_engine', 'Games\Steam\steamapps\common\wallpaper_engine', 'Games\SteamLibrary\steamapps\common\wallpaper_engine')) {
            $cands.Add((Join-Path $drv.Root $sub))
        }
    }
    $weCfgPath = $cands | Select-Object -Unique | ForEach-Object { Join-Path $_ 'config.json' } | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $weCfgPath) { return $null }
    try {
        $raw = [IO.File]::ReadAllText($weCfgPath)
        $m = [regex]::Match($raw, '"selectedwallpapers"\s*:\s*\{.*?"file"\s*:\s*"([^"]+)"', 'Singleline')
        if (-not $m.Success) { return $null }
        $rawKey = $m.Groups[1].Value
        $file = $rawKey -replace '/', '\'
        $script:weFile = $file

        # 1) Se for wallpaper web com imagem de fundo configurada (ex: idlebgfile ou bgfile), usa a imagem real
        try {
            $j = $raw | ConvertFrom-Json
            foreach ($uProp in $j.PSObject.Properties) {
                if ($uProp.Name -eq '?installdirectory' -or -not $uProp.Value.wproperties) { continue }
                $wpProp = $uProp.Value.wproperties.PSObject.Properties | Where-Object { $_.Name -eq $rawKey } | Select-Object -First 1
                if ($wpProp -and $wpProp.Value.Monitor0) {
                    $m0 = $wpProp.Value.Monitor0
                    foreach ($propName in 'bgfile', 'idlebgfile') {
                        $v = $m0.$propName
                        if ($v) {
                            $cand = "$v" -replace '/', '\'
                            if (Test-Path $cand) { return $cand }
                        }
                    }
                }
            }
        } catch { }

        # 2) Fallback para preview do project.json
        $dir = Split-Path $file
        $pj = Join-Path $dir 'project.json'
        if (Test-Path $pj) {
            $prev = (Get-Content $pj -Raw -Encoding UTF8 | ConvertFrom-Json).preview
            if ($prev -and (Test-Path (Join-Path $dir $prev))) { return Join-Path $dir $prev }
        }
        if ($file -match '\.(jpg|jpeg|png|bmp|gif)$' -and (Test-Path $file)) { return $file }
    } catch { }
    return $null
}

# Fator dos cantos: menor / padrão / maior / máximo
function Get-MonetRadiusScale($cfg) {
    switch ("$($cfg.cantos)") { 'menor' { 0.65 } 'maior' { 1.3 } 'maximo' { 1.6 } default { 1.0 } }
}
function Get-MonetRadius([double]$base, $cfg) { [int][math]::Round($base * (Get-MonetRadiusScale $cfg)) }

# Estilos de cor (como "Estilo" no Android 12-17):
#   tonal       padrão do Material You
#   vibrante    cores mais saturadas
#   expressivo  mistura matizes (secundária/terciária giradas), mais colorido
#   suave       quase pastel, pouca saturação
#   mono        só tons de cinza
function Get-MonetPalette([double]$hue = [double]::NaN, [double]$chroma = [double]::NaN, $cfg = $null) {
    if (-not $cfg) { $cfg = Get-MonetConfig }
    if ([double]::IsNaN($hue)) {
        $hue = 260; $chroma = 1
        $mf = Join-Path $script:MonetBase 'manifest.json'
        if (Test-Path $mf) { $m = Get-Content $mf -Raw -Encoding UTF8 | ConvertFrom-Json; if ($null -ne $m.matiz) { $hue = [double]$m.matiz; $chroma = [double]$m.chroma } }
    }
    $k = $chroma; $h2 = $hue; $h3 = $hue
    switch ("$($cfg.estiloCor)") {
        'vibrante'   { $k = [math]::Min(1.6, $chroma * 1.45) }
        'expressivo' { $k = [math]::Min(1.4, $chroma * 1.2); $h2 = $hue + 50; $h3 = $hue - 60 }
        'suave'      { $k = $chroma * 0.5 }
        'mono'       { $k = 0 }
    }
    # contraste: afasta claros e escuros
    $dc = switch ("$($cfg.contraste)") { 'medio' { 0.05 } 'alto' { 0.10 } default { 0.0 } }
    $H = { param($hh, $s, $l) ConvertTo-MonetHex $hh $s $l }
    if ("$($cfg.modo)" -eq 'escuro') {
        @{
            modo = 'escuro'
            tile      = & $H $h2 (.28*$k) (.24 - $dc);  ink = & $H $hue (.70*$k) (.86 + $dc/2); soft = & $H $hue (.45*$k) .66
            surface   = & $H $hue (.22*$k) (.10 - $dc/2); cont = & $H $hue (.24*$k) (.15 - $dc/2); high = & $H $hue (.22*$k) (.21 - $dc/2)
            primary   = & $H $hue (.72*$k) (.80 + $dc);   onPrimary = & $H $hue (.60*$k) (.17 - $dc)
            secCont   = & $H $h2 (.32*$k) (.28 - $dc);    onSecCont = & $H $h2 (.45*$k) (.90 + $dc/2)
            tertiary  = & $H $h3 (.58*$k) (.76 + $dc)
            onSurface = & $H $hue (.12*$k) (.92 + $dc/2); outline = & $H $hue (.10*$k) .48
        }
    } else {
        @{
            modo = 'claro'
            tile      = & $H $h2 (.55*$k) (.88 + $dc/2); ink = & $H $hue (.45*$k) (.22 - $dc); soft = & $H $hue (.35*$k) .42
            surface   = & $H $hue (.28*$k) (.96 + $dc/3); cont = & $H $hue (.28*$k) .92; high = & $H $hue (.26*$k) .87
            primary   = & $H $hue (.65*$k) (.40 - $dc);   onPrimary = '#FFFFFF'
            secCont   = & $H $h2 (.38*$k) (.85 + $dc/2);  onSecCont = & $H $h2 (.45*$k) (.16 - $dc)
            tertiary  = & $H $h3 (.52*$k) (.42 - $dc)
            onSurface = & $H $hue (.14*$k) (.12 - $dc);   outline = & $H $hue (.10*$k) .55
        }
    }
}
