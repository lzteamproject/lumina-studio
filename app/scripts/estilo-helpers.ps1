# Helpers modulares do app "Papel de parede e estilo":
#  - Cache de miniaturas em disco (abertura instantânea)
#  - Otimizador automático de imagem para resolução nativa do monitor (ex: 3440x1440)
#  - Configurações do Papel de Parede do Windows (Preencher/Ajustar/Esticar/Lado a lado/Centralizar/Estender)
#  - Configurações Globais do Wallpaper Engine (FPS, pausa em tela cheia/maximizado/áudio, qualidade)
#  - Estúdio Kinetic Lyrics (envio ao vivo via Bridge /config + persistência em config.json)
#  - Gerenciador de Backups separados do Lumina Studio (nunca sobrescreve backups anteriores)
#  - Exportar/Importar pacote completo (.zip)

$script:ThumbDir  = 'C:\ProgramData\MonetIconPack\cache\thumbs'
$script:BackupDir = if (Test-Path 'H:\') { 'H:\Backups' } else { 'C:\ProgramData\MonetIconPack\backups' }

# ---------------- 1) Cache de miniaturas ----------------
function Get-CachedThumb([string]$srcPath, [int]$maxW = 260) {
    if (-not $srcPath -or -not (Test-Path $srcPath)) { return $srcPath }
    try {
        New-Item -ItemType Directory -Force $script:ThumbDir | Out-Null
        $fi = Get-Item $srcPath -ErrorAction Stop
        $sig = "$($fi.FullName)|$($fi.Length)|$($fi.LastWriteTimeUtc.Ticks)"
        $md5 = [BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($sig))).Replace('-', '').Substring(0, 14)
        $thumb = Join-Path $script:ThumbDir "$md5.jpg"
        if (Test-Path $thumb) { return $thumb }
        $img = [System.Drawing.Image]::FromFile($srcPath)
        try {
            $w = $img.Width; $h = $img.Height
            if ($w -le $maxW) { return $srcPath }
            $nw = $maxW; $nh = [math]::Max(1, [int][math]::Round($h * ($maxW / [double]$w)))
            $bmp = New-Object System.Drawing.Bitmap($nw, $nh, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
            try {
                $g = [System.Drawing.Graphics]::FromImage($bmp)
                $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $g.DrawImage($img, 0, 0, $nw, $nh)
                $g.Dispose()
                $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' } | Select-Object -First 1
                $ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
                $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]82)
                $bmp.Save($thumb, $codec, $ep)
            } finally { $bmp.Dispose() }
        } finally { $img.Dispose() }
        return $thumb
    } catch { return $srcPath }
}

# ---------------- 2) Otimizar imagem para resolução nativa do monitor ----------------
function Optimize-WallpaperForMonitor([string]$srcPath) {
    if (-not $srcPath -or -not (Test-Path $srcPath)) { return $srcPath }
    $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $tw = $scr.Width; $th = $scr.Height
    $outDir = 'C:\ProgramData\MonetIconPack\cache'
    New-Item -ItemType Directory -Force $outDir | Out-Null
    $baseName = ([IO.Path]::GetFileNameWithoutExtension($srcPath) -replace '[^A-Za-z0-9_-]', '_')
    if ($baseName.Length -gt 24) { $baseName = $baseName.Substring(0, 24) }
    $dest = Join-Path $outDir ("idlebg_${baseName}_${tw}x${th}.jpg")
    $orig = [System.Drawing.Image]::FromFile($srcPath)
    try {
        $scale = [math]::Max($tw / [double]$orig.Width, $th / [double]$orig.Height)
        $sw = [int][math]::Round($tw / $scale); $sh = [int][math]::Round($th / $scale)
        $sx = [int][math]::Floor(($orig.Width - $sw) / 2)
        $sy = [int][math]::Floor(($orig.Height - $sh) / 2)
        $dst = New-Object System.Drawing.Bitmap($tw, $th, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
        try {
            $g = [System.Drawing.Graphics]::FromImage($dst)
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $g.DrawImage($orig, (New-Object System.Drawing.Rectangle(0, 0, $tw, $th)), (New-Object System.Drawing.Rectangle($sx, $sy, $sw, $sh)), [System.Drawing.GraphicsUnit]::Pixel)
            $g.Dispose()
            $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' } | Select-Object -First 1
            $ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
            $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]92)
            $dst.Save($dest, $codec, $ep)
        } finally { $dst.Dispose() }
    } finally { $orig.Dispose() }
    return $dest
}

# ---------------- 3) Configurações do Papel de Parede do Windows ----------------
function Get-WinWallFit {
    $d = Get-ItemProperty 'HKCU:\Control Panel\Desktop' -ErrorAction SilentlyContinue
    $st = "$($d.WallpaperStyle)"; $tl = "$($d.TileWallpaper)"
    if ($tl -eq '1') { return 'tile' }
    switch ($st) {
        '10' { 'fill' }
        '6'  { 'fit' }
        '2'  { 'stretch' }
        '22' { 'span' }
        default { 'center' }
    }
}
function Set-WinWallFit([string]$mode) {
    $st, $tl = switch ($mode) {
        'fill'    { '10', '0' }
        'fit'     { '6',  '0' }
        'stretch' { '2',  '0' }
        'tile'    { '0',  '1' }
        'span'    { '22', '0' }
        default   { '0',  '0' }
    }
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value $st
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name TileWallpaper  -Value $tl
    $wp = (Get-ItemProperty 'HKCU:\Control Panel\Desktop' -ErrorAction SilentlyContinue).WallPaper
    if ($wp -and (Test-Path $wp)) { [void][EstiloWin]::SystemParametersInfo(0x14, 0, $wp, 3) }
}

# ---------------- 4) Configurações Globais do Wallpaper Engine ----------------
$script:pulsePathCache = @{}
function Resolve-WallpaperEngineDir {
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
        foreach ($sub in @('Steam\steamapps\common\wallpaper_engine', 'SteamLibrary\steamapps\common\wallpaper_engine', 'Program Files (x86)\Steam\steamapps\common\wallpaper_engine', 'Games\Steam\steamapps\common\wallpaper_engine', 'Games\SteamLibrary\steamapps\common\wallpaper_engine')) {
            $cands.Add((Join-Path $drv.Root $sub))
        }
    }

    foreach ($d in ($cands | Select-Object -Unique)) {
        if ($d -and ((Test-Path (Join-Path $d 'config.json')) -or (Test-Path (Join-Path $d 'wallpaper64.exe')) -or (Test-Path (Join-Path $d 'wallpaper32.exe')))) {
            return $d
        }
    }
    return $null
}

function Ensure-PulseLyricsInstalled([string]$weDir = '') {
    if (-not $weDir) { $weDir = Resolve-WallpaperEngineDir }
    if (-not $weDir) { return $null }
    $dstDir  = Join-Path $weDir 'projects\myprojects\kinetic_lyrics_ytm'
    $dstProj = Join-Path $dstDir 'project.json'
    if (-not (Test-Path $dstProj)) {
        $srcDir = 'C:\ProgramData\MonetIconPack\extras\kinetic-lyrics-ytm'
        if (Test-Path (Join-Path $srcDir 'project.json')) {
            try {
                New-Item -ItemType Directory -Force $dstDir | Out-Null
                Copy-Item (Join-Path $srcDir '*') $dstDir -Recurse -Force -ErrorAction SilentlyContinue
            } catch {}
        }
    }
    if (Test-Path $dstProj) { return $dstProj }
    return $null
}

function Test-IsPulseLyricsWallpaper([string]$path) {
    if ([string]::IsNullOrWhiteSpace($path)) { return $false }
    $norm = ($path -replace '/', '\').Trim()
    if ($norm -match '(?i)(kinetic[_-]?lyrics|pulselyrics)') { return $true }
    if ($script:pulsePathCache.ContainsKey($norm)) { return [bool]$script:pulsePathCache[$norm] }
    $isPulse = $false
    try {
        $pj = if ($norm -like '*.json') { $norm } elseif (Test-Path $norm -PathType Container) { Join-Path $norm 'project.json' } else { Join-Path (Split-Path $norm) 'project.json' }
        if ($pj -and (Test-Path $pj)) {
            $head = [IO.File]::ReadAllText($pj)
            if ($head -match '(?i)("ytmbridge"|"colorpal"|PulseLyrics|Kinetic Lyrics)') { $isPulse = $true }
        }
    } catch {}
    $script:pulsePathCache[$norm] = $isPulse
    return $isPulse
}

function Get-WEConfigPath {
    $d = Resolve-WallpaperEngineDir
    if ($d) {
        $cfg = Join-Path $d 'config.json'
        if (Test-Path $cfg) { return $cfg }
    }
    return $null
}
function Get-WEGlobalSettings {
    $p = Get-WEConfigPath
    $res = [ordered]@{ fps = 60; fullscreen = 'pause'; maximized = 'pause'; audio = 'run'; preset = 'high' }
    if (-not $p) { return $res }
    try {
        $j = [IO.File]::ReadAllText($p) | ConvertFrom-Json
        foreach ($prop in $j.PSObject.Properties) {
            if ($prop.Name -eq '?installdirectory' -or -not $prop.Value.general.user) { continue }
            $u = $prop.Value.general.user
            if ($null -ne $u.fps) { $res.fps = [int]$u.fps }
            if ($u.playbackfullscreen) { $res.fullscreen = "$($u.playbackfullscreen)" }
            if ($u.playbackmaximized)  { $res.maximized  = "$($u.playbackmaximized)" }
            if ($u.playbackaudio)      { $res.audio      = "$($u.playbackaudio)" }
            if ($u.preset)             { $res.preset     = "$($u.preset)" }
            break
        }
    } catch { }
    $res
}
function Apply-WEGlobalSettings([hashtable]$vals, [switch]$RestartWE) {
    $p = Get-WEConfigPath; if (-not $p) { return $false }
    $weDir = Split-Path $p
    $weExe = @('wallpaper32.exe','wallpaper64.exe') | ForEach-Object { Join-Path $weDir $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($RestartWE) {
        Get-Process wallpaper32, wallpaper64, webwallpaper64 -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 1200
    }
    $raw = [IO.File]::ReadAllText($p)
    if ($null -ne $vals.fps) { $raw = [regex]::Replace($raw, '("fps"\s*:\s*)\d+', "`${1}$([int]$vals.fps)", 1) }
    if ($vals.fullscreen)    { $raw = [regex]::Replace($raw, '("playbackfullscreen"\s*:\s*)"[^"]+"', "`${1}`"$($vals.fullscreen)`"", 1) }
    if ($vals.maximized)     { $raw = [regex]::Replace($raw, '("playbackmaximized"\s*:\s*)"[^"]+"', "`${1}`"$($vals.maximized)`"", 1) }
    if ($vals.audio)         { $raw = [regex]::Replace($raw, '("playbackaudio"\s*:\s*)"[^"]+"', "`${1}`"$($vals.audio)`"", 1) }
    if ($vals.preset)        { $raw = [regex]::Replace($raw, '("preset"\s*:\s*)"[^"]+"', "`${1}`"$($vals.preset)`"", 1) }
    [IO.File]::WriteAllText($p, $raw, [Text.UTF8Encoding]::new($false))
    if ($RestartWE -and $weExe) {
        Start-Process 'explorer.exe' -ArgumentList "`"$weExe`""
    }
    $true
}

# ---------------- 5) Estúdio Kinetic Lyrics (live via Bridge + persistência) ----------------
function Get-KineticStudioProps {
    $p = Get-WEConfigPath
    $res = [ordered]@{ perfprofile = 'balanced'; colorpal = 'lavender'; beatmode = 'strobe'; grainamt = 100; shakeamt = 150; pngscale = 64; idlebgfile = ''; pngfile = '' }
    if (-not $p) { return $res }
    try {
        $j = [IO.File]::ReadAllText($p) | ConvertFrom-Json
        foreach ($prop in $j.PSObject.Properties) {
            if ($prop.Name -eq '?installdirectory' -or -not $prop.Value.wproperties) { continue }
            $kp = $prop.Value.wproperties.PSObject.Properties | Where-Object { $_.Name -match '(?i)(kinetic[_-]?lyrics|pulselyrics)' } | Select-Object -First 1
            if ($kp) {
                $monProp = $kp.Value.PSObject.Properties | Select-Object -First 1
                $m0 = if ($kp.Value.Monitor0) { $kp.Value.Monitor0 } elseif ($monProp) { $monProp.Value } else { $null }
                if ($m0) {
                    foreach ($k in @($res.Keys)) { if ($null -ne $m0.$k) { $res[$k] = $m0.$k } }
                }
                break
            }
        }
    } catch { }
    $res
}
function Ensure-KineticBridgeRunning {
    if (-not (Get-Process -Name 'KineticLyricsBridge' -ErrorAction SilentlyContinue)) {
        $bExe = @(
            'C:\ProgramData\MonetIconPack\extras\kinetic-lyrics-bridge\KineticLyricsBridge.exe',
            (Join-Path (Split-Path $PSScriptRoot) 'extras\kinetic-lyrics-bridge\KineticLyricsBridge.exe')
        ) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
        if ($bExe) {
            Start-Process 'explorer.exe' -ArgumentList "`"$bExe`""
            Start-Sleep -Milliseconds 600
        }
    }
}
function Invoke-WEApplyProperties([hashtable]$props) {
    $p = Get-WEConfigPath; if (-not $p) { return $false }
    $weDir = Split-Path $p
    $running = Get-Process wallpaper64, wallpaper32 -ErrorAction SilentlyContinue | Select-Object -First 1
    $weExe = if ($running -and $running.Path) { $running.Path } else {
        @('wallpaper64.exe','wallpaper32.exe') | ForEach-Object { Join-Path $weDir $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1
    }
    if (-not $weExe) { return $false }
    try {
        $json = ($props | ConvertTo-Json -Compress) -replace '"', '\"'
        Start-Process -FilePath $weExe -ArgumentList "-control applyProperties -properties `"$json`"" -WindowStyle Hidden
        return $true
    } catch { return $false }
}
function Send-KineticLiveConfig([hashtable]$props, [switch]$PersistOnly) {
    $sent = $false
    # 1) Aplica nativamente via CLI oficial do Wallpaper Engine (atualiza wallpaper + UI do WE + config.json)
    if (Invoke-WEApplyProperties $props) { $sent = $true }
    # 2) Também envia ao vivo pela Bridge SSE (garante resposta instantânea)
    if (-not $PersistOnly) {
        try {
            Ensure-KineticBridgeRunning
            $payload = [ordered]@{ type = 'config' }
            foreach ($k in $props.Keys) { $payload[$k] = $props[$k] }
            $json = $payload | ConvertTo-Json -Compress
            Invoke-RestMethod -Uri 'http://127.0.0.1:38372/config' -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 2 | Out-Null
            $sent = $true
        } catch { }
    }
    $sent
}

# ---------------- 6) Gerenciador de Backups Separados ----------------
function Get-BackupContainers {
    if (-not (Test-Path $script:BackupDir)) { return @() }
    Get-ChildItem $script:BackupDir -Directory -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | ForEach-Object {
        $zip = Get-ChildItem $_.FullName -Filter '*.zip' -ErrorAction SilentlyContinue | Select-Object -First 1
        $mb = if ($zip) { [math]::Round($zip.Length / 1MB, 2) } else { 0 }
        [pscustomobject]@{
            Name = $_.Name
            Path = $_.FullName
            Date = $_.LastWriteTime.ToString('dd/MM/yyyy HH:mm')
            SizeMB = $mb
            HasSnap = (Test-Path (Join-Path $_.FullName 'snapshot'))
        }
    }
}
function New-SeparateBackupContainer([string]$label = 'Manual') {
    $safe = ($label -replace '[^A-Za-z0-9_-]', '_').Trim('_')
    if (-not $safe) { $safe = 'Manual' }
    $ts = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
    $root = Join-Path $script:BackupDir "Backup-${safe}-${ts}"
    $snap = Join-Path $root 'snapshot'
    New-Item -ItemType Directory -Force $snap | Out-Null
    Copy-Item 'C:\ProgramData\MonetIconPack' (Join-Path $snap 'MonetIconPack') -Recurse -Force -ErrorAction SilentlyContinue
    $weCfg = Get-WEConfigPath
    if ($weCfg) {
        $weDst = Join-Path $snap 'WallpaperEngine'
        New-Item -ItemType Directory -Force $weDst | Out-Null
        Copy-Item $weCfg (Join-Path $weDst 'config.json') -Force -ErrorAction SilentlyContinue
    }
    $whDst = Join-Path $snap 'Windhawk'
    New-Item -ItemType Directory -Force $whDst | Out-Null
    & reg.exe export 'HKLM\SOFTWARE\Windhawk' (Join-Path $whDst 'windhawk-hklm.reg') /y 2>$null | Out-Null
    Set-Content -Path (Join-Path $root 'LEIA-ME-RESTAURACAO.txt') -Value "Backup separado criado pelo app Papel de parede e estilo em $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ($safe)." -Encoding UTF8
    $zip = Join-Path $root "backup-${safe}-${ts}.zip"
    Compress-Archive -Path "$snap\*" -DestinationPath $zip -CompressionLevel Optimal -Force
    return $root
}
function Restore-BackupContainer([string]$containerPath) {
    $snap = Join-Path $containerPath 'snapshot'
    if (-not (Test-Path $snap)) { throw 'Snapshot não encontrado neste contêiner.' }
    # Sempre cria um backup de segurança separado antes de restaurar!
    [void](New-SeparateBackupContainer 'PreRestauracao')
    $mSrc = Join-Path $snap 'MonetIconPack'
    if (Test-Path (Join-Path $mSrc 'config.json')) {
        Copy-Item (Join-Path $mSrc 'config.json') 'C:\ProgramData\MonetIconPack\config.json' -Force
    }
    $weSrc = Join-Path $snap 'WallpaperEngine\config.json'
    $weDst = Get-WEConfigPath
    if ((Test-Path $weSrc) -and $weDst) {
        Get-Process wallpaper32, wallpaper64, webwallpaper64 -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 1000
        Copy-Item $weSrc $weDst -Force
        $weExe = Join-Path (Split-Path $weDst) 'wallpaper32.exe'
        if (Test-Path $weExe) { Start-Process 'explorer.exe' -ArgumentList "`"$weExe`"" }
    }
    $true
}

# ---------------- 7) Exportar / Importar Perfil Completo (.lumina / .zip) ----------------
function Export-FullThemePackage($cfg, [string[]]$keys, [string]$outZip) {
    $tmp = Join-Path $env:TEMP ("lumina-prof-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Force $tmp | Out-Null
    try {
        # 1) tema.json (compatível com pacotes antigos) + config-full.json (config completo + Áudio FX)
        $d = [ordered]@{}
        foreach ($k in $keys) {
            if ($cfg -is [System.Collections.IDictionary] -and $cfg.Contains($k)) { $d[$k] = $cfg[$k] }
        }
        $d | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $tmp 'tema.json') -Encoding UTF8

        $fullCfg = [ordered]@{}
        if ($cfg -is [System.Collections.IDictionary]) {
            foreach ($k in $cfg.Keys) {
                if ($k -in @('extPromptedOnce','ignorarAlertaWindhawk','imagensExtras')) { continue }
                $v = $cfg[$k]
                if ($v -is [string] -and $v -match 'Users[/\\]') { continue }
                $fullCfg[$k] = $v
            }
        }
        $fullCfg | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $tmp 'config-full.json') -Encoding UTF8

        # 2) Micro-ajustes do PulseLyrics (sem caminhos pessoais)
        try {
            $kp = Get-KineticStudioProps
            if ($kp) {
                $kpClean = [ordered]@{}
                foreach ($pk in $kp.Keys) {
                    if ("$($kp[$pk])" -notmatch 'Users[/\\]') { $kpClean[$pk] = $kp[$pk] }
                }
                $kpClean | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $tmp 'pulse-props.json') -Encoding UTF8
            }
        } catch {}

        # 3) Lista de mods ativos do Windhawk + temas base Menu/Notif
        $whMeta = [ordered]@{
            menuBaseTheme  = if (Test-Path 'C:\ProgramData\MonetIconPack\menu-tema-base.txt') { (Get-Content -Raw 'C:\ProgramData\MonetIconPack\menu-tema-base.txt').Trim() } else { 'Down Aero' }
            notifBaseTheme = if (Test-Path 'C:\ProgramData\MonetIconPack\notif-tema-base.txt') { (Get-Content -Raw 'C:\ProgramData\MonetIconPack\notif-tema-base.txt').Trim() } else { 'Matter' }
            activeMods     = @()
        }
        if (Get-Command Get-WindhawkModsList -ErrorAction SilentlyContinue) {
            try { $whMeta.activeMods = @(Get-WindhawkModsList | Where-Object { $_.Enabled } | ForEach-Object { $_.Id }) } catch {}
        }
        $whMeta | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $tmp 'windhawk-profile.json') -Encoding UTF8

        # 4) Temas salvos do usuário
        $srcTemas = 'C:\ProgramData\MonetIconPack\temas'
        if (Test-Path $srcTemas) {
            $dstTemas = Join-Path $tmp 'temas'
            New-Item -ItemType Directory -Force $dstTemas | Out-Null
            Copy-Item (Join-Path $srcTemas '*.json') $dstTemas -Force -ErrorAction SilentlyContinue
        }

        $cur = if (Get-Command Get-CurrentCursorScheme -ErrorAction SilentlyContinue) { Get-CurrentCursorScheme } else { '' }
        @{ formato = 'LuminaProfile'; versao = '1.0.2'; cursor = $cur; fonte = $cfg.fonte; exportadoEm = (Get-Date -Format 'o') } | ConvertTo-Json | Set-Content (Join-Path $tmp 'meta.json') -Encoding UTF8

        if (Test-Path $outZip) { Remove-Item $outZip -Force }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::CreateFromDirectory($tmp, $outZip, [IO.Compression.CompressionLevel]::Optimal, $false)
    } finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
function Import-FullThemePackage([string]$inZip, [string[]]$keys) {
    $tmp = Join-Path $env:TEMP ("lumina-imp-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Force $tmp | Out-Null
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($inZip, $tmp)
    try {
        $d = [ordered]@{}
        $fullPath = Join-Path $tmp 'config-full.json'
        $temaPath = Join-Path $tmp 'tema.json'
        if (Test-Path $fullPath) {
            $j = Get-Content $fullPath -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) { $d[$p.Name] = $p.Value }
        } elseif (Test-Path $temaPath) {
            $j = Get-Content $temaPath -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) { if ($keys -contains $p.Name) { $d[$p.Name] = $p.Value } }
        } else {
            throw 'Nenhum arquivo config-full.json ou tema.json encontrado no pacote.'
        }

        # Restaura temas salvos incluídos no perfil
        $impTemas = Join-Path $tmp 'temas'
        if (Test-Path $impTemas) {
            $dstTemas = 'C:\ProgramData\MonetIconPack\temas'
            New-Item -ItemType Directory -Force $dstTemas | Out-Null
            Copy-Item (Join-Path $impTemas '*.json') $dstTemas -Force -ErrorAction SilentlyContinue
        }

        # Restaura temas base Menu/Notif
        $whProf = Join-Path $tmp 'windhawk-profile.json'
        if (Test-Path $whProf) {
            try {
                $wp = Get-Content $whProf -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($wp.menuBaseTheme)  { Set-Content 'C:\ProgramData\MonetIconPack\menu-tema-base.txt'  "$($wp.menuBaseTheme)"  -Encoding UTF8 }
                if ($wp.notifBaseTheme) { Set-Content 'C:\ProgramData\MonetIconPack\notif-tema-base.txt' "$($wp.notifBaseTheme)" -Encoding UTF8 }
            } catch {}
        }

        # Restaura micro-ajustes do PulseLyrics ao vivo
        $plProf = Join-Path $tmp 'pulse-props.json'
        if (Test-Path $plProf) {
            try {
                $ppObj = Get-Content $plProf -Raw -Encoding UTF8 | ConvertFrom-Json
                $ppHt = @{}
                foreach ($pr in $ppObj.PSObject.Properties) { $ppHt[$pr.Name] = $pr.Value }
                if ($ppHt.Count -gt 0) { [void](Send-KineticLiveConfig $ppHt) }
            } catch {}
        }
        return $d
    } finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
