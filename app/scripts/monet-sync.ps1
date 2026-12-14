# Vigia do icon pack Monet:
#  - Reage a mudanças na cor de destaque, papel de parede, Wallpaper Engine e config.json (0% CPU parado)
#  - Diff inteligente por módulo (só roda o que mudou)
#  - Monet Reativo à Música (quando fonteCor = 'musica', acompanha capa do YTM via Bridge)
#  - Modo Jogo Inteligente (quando modoJogoAuto = true, coloca Kinetic Lyrics em Ultra-Light enquanto joga)

$ErrorActionPreference = 'Continue'
$here = $PSScriptRoot
$log  = 'C:\ProgramData\MonetIconPack\sync.log'

$mutex = New-Object System.Threading.Mutex($false, 'Global\MonetIconPackSync')
if (-not $mutex.WaitOne(0)) { exit }

function Write-Log($msg) {
    if ((Test-Path $log) -and (Get-Item $log).Length -gt 200KB) { Remove-Item $log -Force }
    Add-Content -Path $log -Value ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $msg) -Encoding UTF8
}

Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Threading;
using System.Runtime.InteropServices;
using Microsoft.Win32;

public class MonetWatch {
    [DllImport("advapi32.dll")]
    static extern int RegNotifyChangeKeyValue(IntPtr hKey, bool subtree, int filter, IntPtr hEvent, bool async);
    RegistryKey[] keys; AutoResetEvent[] evs; System.Collections.Generic.List<FileSystemWatcher> fsws = new System.Collections.Generic.List<FileSystemWatcher>(); AutoResetEvent fileEv = new AutoResetEvent(false);

    public MonetWatch(string[] hkcuPaths, string[] files) {
        keys = new RegistryKey[hkcuPaths.Length]; evs = new AutoResetEvent[hkcuPaths.Length];
        for (int i = 0; i < hkcuPaths.Length; i++) {
            keys[i] = Registry.CurrentUser.OpenSubKey(hkcuPaths[i]);
            evs[i] = new AutoResetEvent(false);
            Arm(i);
        }
        foreach (var file in files) {
            if (string.IsNullOrEmpty(file) || !Directory.Exists(Path.GetDirectoryName(file))) continue;
            var fsw = new FileSystemWatcher(Path.GetDirectoryName(file), Path.GetFileName(file));
            fsw.NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.Size | NotifyFilters.FileName;
            fsw.Changed += (s, e) => fileEv.Set(); fsw.Created += (s, e) => fileEv.Set(); fsw.Renamed += (s, e) => fileEv.Set();
            fsw.EnableRaisingEvents = true; fsws.Add(fsw);
        }
    }
    void Arm(int i) {
        if (keys[i] == null) return;
        RegNotifyChangeKeyValue(keys[i].Handle.DangerousGetHandle(), true, 0x4,
            evs[i].SafeWaitHandle.DangerousGetHandle(), true);
    }
    public int Wait(int timeoutMs) {
        var hs = new WaitHandle[evs.Length + 1];
        for (int i = 0; i < evs.Length; i++) hs[i] = evs[i];
        hs[evs.Length] = fileEv;
        int r = WaitHandle.WaitAny(hs, timeoutMs);
        if (r == WaitHandle.WaitTimeout) return -1;
        if (r < evs.Length) Arm(r);
        return r;
    }

    [DllImport("shell32.dll")]
    private static extern int SHQueryUserNotificationState(out int pquns);
    public static bool IsD3DFullscreen() {
        int state = 0;
        return SHQueryUserNotificationState(out state) == 0 && state == 3;
    }
}
'@

# Detecção universal do Wallpaper Engine (processo ativo, registro da Steam, libraryfolders.vdf e todos os discos)
$weCands = New-Object System.Collections.Generic.List[string]
$weProc = Get-Process wallpaper64, wallpaper32 -ErrorAction SilentlyContinue | Select-Object -First 1
if ($weProc -and $weProc.Path) { $weCands.Add((Split-Path $weProc.Path)) }
foreach ($rk in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')) {
    foreach ($prop in @('SteamPath', 'InstallPath')) {
        $sp = (Get-ItemProperty $rk -Name $prop -ErrorAction SilentlyContinue).$prop
        if ($sp) {
            $spNorm = ($sp -replace '/', '\').TrimEnd('\')
            $weCands.Add((Join-Path $spNorm 'steamapps\common\wallpaper_engine'))
            $vdf = Join-Path $spNorm 'steamapps\libraryfolders.vdf'
            if (Test-Path $vdf) {
                Select-String -Path $vdf -Pattern '"path"\s+"([^"]+)"' -ErrorAction SilentlyContinue | ForEach-Object {
                    $lp = ($_.Matches[0].Groups[1].Value -replace '\\\\', '\').TrimEnd('\')
                    $weCands.Add((Join-Path $lp 'steamapps\common\wallpaper_engine'))
                }
            }
        }
    }
}
$weCands.Add('C:\Program Files (x86)\Steam\steamapps\common\wallpaper_engine')
foreach ($drv in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
    if (-not $drv.Root) { continue }
    foreach ($sub in @('Steam\steamapps\common\wallpaper_engine', 'SteamLibrary\steamapps\common\wallpaper_engine', 'Games\Steam\steamapps\common\wallpaper_engine', 'Games\SteamLibrary\steamapps\common\wallpaper_engine')) {
        $weCands.Add((Join-Path $drv.Root $sub))
    }
}
$weConfig = $weCands | Select-Object -Unique | ForEach-Object { Join-Path $_ 'config.json' } | Where-Object { Test-Path $_ } | Select-Object -First 1

$watch = New-Object MonetWatch(@(
    'Software\Microsoft\Windows\DWM',
    'Software\Microsoft\Windows\CurrentVersion\Explorer\Accent',
    'Control Panel\Desktop'
), @($weConfig, 'C:\ProgramData\MonetIconPack\config.json'))

$ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$script:lastKey = $null
$script:modSigs = @{}
$script:sigsCachePath = 'C:\ProgramData\MonetIconPack\cache\sync-sigs.json'
if ((Test-Path $script:sigsCachePath) -and (Test-Path 'C:\ProgramData\MonetIconPack\manifest.json')) {
    try {
        $savedSigs = Get-Content $script:sigsCachePath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($pr in $savedSigs.PSObject.Properties) { $script:modSigs[$pr.Name] = "$($pr.Value)" }
    } catch { $script:modSigs = @{} }
}
$script:lastMusicThumb = ''
$script:inGameMode = $false
$script:savedGameProfile = 'balanced'

$script:GameProcs = @(
    'AWayOut', 'BeamNG.drive', 'BeamNG.drive.x64', 'ForzaHorizon6',
    'FortniteClient-Win64-Shipping', 'TslGame', 'SkyrimSE', 'Phasmophobia',
    'TOTClient-Win64-Shipping', 'Bodycam-Win64-Shipping', 'VALORANT-Win64-Shipping', 'GTA5', 'GTA6'
)

function Get-CfgObj {
    $cp = 'C:\ProgramData\MonetIconPack\config.json'
    if (Test-Path $cp) { try { return (Get-Content $cp -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { } }
    $null
}

function Get-SourceKey {
    $parts = @()
    try { $d = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\DWM' -ErrorAction Stop; $parts += "$($d.AccentColor)|$($d.ColorizationColor)" } catch { }
    try { $parts += (Get-ItemProperty 'HKCU:\Control Panel\Desktop' -ErrorAction Stop).WallPaper } catch { }
    if ($weConfig -and (Test-Path $weConfig)) {
        $raw = [IO.File]::ReadAllText($weConfig)
        $m = [regex]::Match($raw, '"selectedwallpapers"\s*:\s*\{.*?"file"\s*:\s*"([^"]+)"', 'Singleline')
        $parts += $m.Groups[1].Value
        $mBg = [regex]::Match($raw, '"idlebgfile"\s*:\s*"([^"]+)"')
        if ($mBg.Success) { $parts += $mBg.Groups[1].Value }
    }
    $parts += [bool](Get-Process wallpaper32, wallpaper64 -ErrorAction SilentlyContinue)
    $parts += $script:lastMusicThumb
    if (Test-Path 'C:\ProgramData\MonetIconPack\config.json') { $parts += [IO.File]::ReadAllText('C:\ProgramData\MonetIconPack\config.json') }
    $parts -join '#'
}

function Run-IfChanged($modKey, $sig, $scriptName, [System.Collections.Generic.List[string]]$ran) {
    if ($script:modSigs[$modKey] -eq $sig) { return }
    $sp = Join-Path $here $scriptName
    if (-not (Test-Path $sp)) { return }
    & $ps -NoProfile -ExecutionPolicy Bypass -File $sp | Out-Null
    $script:modSigs[$modKey] = $sig
    $ran.Add($modKey)
}

function Update-Pack {
    try {
        if ($script:inGameMode) { return }   # em jogo: evita mexer no Windhawk/Explorer durante gameplay
        $key = Get-SourceKey
        if ($key -eq $script:lastKey) { return }
        $script:lastKey = $key
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $ran = New-Object System.Collections.Generic.List[string]

        $cfgObj = Get-CfgObj
        $c = { param($n) if ($cfgObj -and $null -ne $cfgObj.$n) { "$($cfgObj.$n)" } else { '' } }

        $srcHead = ($key -split '#')[0..4] -join '#'
        $packInput = "$srcHead|$(& $c modo)|$(& $c fonteCor)|$(& $c seedHue)|$(& $c seedChroma)|$(& $c estiloCor)|$(& $c contraste)|$(& $c aplicarDestaque)|$(& $c fontePapel)|$(& $c forceReapply)"
        if ($script:modSigs['pack'] -ne $packInput) {
            & $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here 'monet-iconpack.ps1') | Out-Null
            $script:modSigs['pack'] = $packInput
            $ran.Add('pack')
        }

        $m = Get-Content 'C:\ProgramData\MonetIconPack\manifest.json' -Raw -Encoding UTF8 | ConvertFrom-Json
        $appsList = ($m.apps | ForEach-Object nome | Sort-Object) -join ','
        $palSig = "$($m.fundo)|$($m.desenho)|$($m.matiz)|$($m.chroma)|$(& $c modo)|$(& $c estiloCor)|$(& $c contraste)|$(& $c forceReapply)"
        $cantos = & $c cantos
        $forma  = & $c forma
        $coresAppsJson = if ($cfgObj -and $cfgObj.coresApps) { ($cfgObj.coresApps | ConvertTo-Json -Compress) } else { '' }

        Run-IfChanged 'dock'   "$palSig|$forma|$(& $c temaIcones)|$(& $c tamanhoDock)|$(& $c estiloPilula)|$(& $c animacaoDock)|$(& $c fpsDock)|$(& $c velocidadeAutoOcultar)|$coresAppsJson|$appsList" 'icones-squircle.ps1' $ran
        Run-IfChanged 'menu'   "$palSig|$forma|$cantos|$(& $c menuExpressive)|$(& $c pesquisaExpressive)|$(& $c estiloPesquisa)|$(& $c hoverPesquisa)|$(& $c ocultarAvisoPesquisa)" 'menu-iniciar.ps1'    $ran
        Run-IfChanged 'notif'  "$palSig|$cantos|$(& $c notifExpressive)"                                 'notificacoes.ps1'    $ran
        Run-IfChanged 'win'    "$palSig|$cantos|$(& $c janelasExpressive)|$(& $c estiloVidro)"           'janelas.ps1'         $ran
        Run-IfChanged 'exp'    "$palSig|$cantos|$(& $c explorerExpressive)|$(& $c aplicarDestaque)"      'explorador.ps1'      $ran
        Run-IfChanged 'extras' "$palSig|$cantos|$(& $c extrasExpressive)|$(& $c aplicarDestaque)"        'extras-monet.ps1'    $ran

        # Módulos independentes executados em paralelo quando alterados (reduz drasticamente o tempo de troca de tema)
        $sonsCustomJson = if ($cfgObj -and $cfgObj.sonsCustom) { ($cfgObj.sonsCustom | ConvertTo-Json -Compress) } else { '' }
        $parSpecs = @(
            @{ k = 'osd';    s = "$(& $c osdExpressive)|$(& $c tamanhoOsd)|$(& $c animacao)|$(& $c forceReapply)"; f = 'volume.ps1' }
            @{ k = 'pastas'; s = "$palSig|$(& $c pastasMonet)";                                                     f = 'pastas.ps1' }
            @{ k = 'apps';   s = "$palSig|$(& $c appsTerminal)|$(& $c appsBrave)|$(& $c appsCode)";                 f = 'apps-monet.ps1' }
            @{ k = 'bloq';   s = "$palSig|$($m.fonte)|$(& $c bloqueioMonet)|$(& $c fontePapel)";                    f = 'bloqueio.ps1' }
            @{ k = 'sons';   s = "$(& $c sonsMonet)|$(& $c pacoteSom)|$sonsCustomJson|$(& $c forceReapply)";        f = 'sons.ps1' }
            @{ k = 'fonte';  s = "$(& $c fonte)|$(& $c forceReapply)";                                              f = 'fonte.ps1' }
        )
        $parProcs = New-Object System.Collections.Generic.List[object]
        foreach ($pspec in $parSpecs) {
            if ($script:modSigs[$pspec.k] -eq $pspec.s) { continue }
            $sp = Join-Path $here $pspec.f
            if (-not (Test-Path $sp)) { continue }
            $pr = Start-Process -FilePath $ps -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$sp`"" -WindowStyle Hidden -PassThru
            $parProcs.Add([pscustomobject]@{ Key = $pspec.k; Sig = $pspec.s; Proc = $pr })
        }
        foreach ($pp in $parProcs) {
            try { $pp.Proc.WaitForExit(30000) | Out-Null } catch {}
            $script:modSigs[$pp.Key] = $pp.Sig
            $ran.Add($pp.Key)
        }

        $sw.Stop()
        if ($ran.Count -gt 0) {
            try {
                New-Item -ItemType Directory -Force (Split-Path $script:sigsCachePath) | Out-Null
                $script:modSigs | ConvertTo-Json -Compress | Set-Content $script:sigsCachePath -Encoding UTF8
            } catch {}
            Write-Log ("aplicado em {0}ms [{1}]: fundo {2}, desenho {3} ({4})" -f $sw.ElapsedMilliseconds, ($ran -join ','), $m.fundo, $m.desenho, $m.fonte)
        }
    } catch { Write-Log "erro: $($_.Exception.Message)" }
}

function Check-MusicMonet {
    $c = Get-CfgObj
    if (-not $c -or $c.fonteCor -ne 'musica') { return }
    try {
        $st = Invoke-RestMethod -Uri 'http://127.0.0.1:38372/state' -TimeoutSec 2 -ErrorAction Stop
        $sig = if ($st -and $st.playing -and $st.thumbnail) { "$($st.thumbnail)" } else { 'paused' }
        if ($sig -ne $script:lastMusicThumb) {
            $script:lastMusicThumb = $sig
            Update-Pack
        }
    } catch { }
}

function Check-GameMode {
    $c = Get-CfgObj
    if ($c -and $c.modoJogoAuto -eq $false) {
        if ($script:inGameMode) {
            $script:inGameMode = $false
            try { Invoke-RestMethod -Uri 'http://127.0.0.1:38372/profile' -Method Post -ContentType 'application/json' -Body "{`"profile`":`"$($script:savedGameProfile)`"}" -TimeoutSec 2 | Out-Null } catch { }
        }
        return
    }
    $allGames = @($script:GameProcs)
    if ($c -and $c.jogosExtras) { $allGames += @($c.jogosExtras) }
    $runningGame = Get-Process -ErrorAction SilentlyContinue | Where-Object { $allGames -contains $_.ProcessName } | Select-Object -First 1
    $isD3D = $false
    if (-not $runningGame) {
        try { $isD3D = [MonetWatch]::IsD3DFullscreen() } catch {}
    }
    $gameActive = [bool]($runningGame -or $isD3D)
    $gameLabel  = if ($runningGame) { $runningGame.ProcessName } else { 'D3D Fullscreen' }
    if ($gameActive -and -not $script:inGameMode) {
        $script:inGameMode = $true
        try {
            if ($weConfig -and (Test-Path $weConfig)) {
                $m = [regex]::Match([IO.File]::ReadAllText($weConfig), '"perfprofile"\s*:\s*"([^"]+)"')
                if ($m.Success) { $script:savedGameProfile = $m.Groups[1].Value }
            }
            Invoke-RestMethod -Uri 'http://127.0.0.1:38372/profile' -Method Post -ContentType 'application/json' -Body '{"profile":"ultralight"}' -TimeoutSec 2 | Out-Null
            Write-Log "Modo Jogo ATIVADO ($gameLabel): Kinetic Lyrics -> ultralight"
        } catch { }
    } elseif (-not $gameActive -and $script:inGameMode) {
        $script:inGameMode = $false
        try {
            Invoke-RestMethod -Uri 'http://127.0.0.1:38372/profile' -Method Post -ContentType 'application/json' -Body "{`"profile`":`"$($script:savedGameProfile)`"}" -TimeoutSec 2 | Out-Null
            Write-Log "Modo Jogo DESATIVADO: Kinetic Lyrics restaurado -> $($script:savedGameProfile)"
        } catch { }
        Update-Pack
    }
}

function Ensure-BridgeAlive {
    try {
        if (-not (Get-Process -Name 'KineticLyricsBridge' -ErrorAction SilentlyContinue)) {
            $bExe = 'C:\ProgramData\MonetIconPack\extras\kinetic-lyrics-bridge\KineticLyricsBridge.exe'
            if (Test-Path $bExe) { Start-Process -FilePath $bExe -WindowStyle Hidden -ErrorAction SilentlyContinue }
        }
    } catch {}
}

Write-Log "vigia iniciado (Wallpaper Engine: $weConfig)"
Ensure-BridgeAlive
Start-Sleep -Seconds 15
Update-Pack

function Set-AutoTheme {
    try {
        $cp = 'C:\ProgramData\MonetIconPack\config.json'
        if (-not (Test-Path $cp)) { return }
        $c = Get-Content $cp -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($c.temaAuto -ne 'horario') { return }
        $he = if ($null -ne $c.horaEscuro) { [double]$c.horaEscuro } else { 19.0 }
        $hc = if ($null -ne $c.horaClaro) { [double]$c.horaClaro } else { 7.0 }
        $now = (Get-Date).Hour + (Get-Date).Minute / 60.0
        $escuro = if ($he -gt $hc) { $now -ge $he -or $now -lt $hc } else { $now -ge $he -and $now -lt $hc }
        $quer = if ($escuro) { 'escuro' } else { 'claro' }
        $p = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
        $luz = [int](-not $escuro)
        if ((Get-ItemProperty $p).AppsUseLightTheme -ne $luz) { Set-ItemProperty $p AppsUseLightTheme $luz -Type DWord; Set-ItemProperty $p SystemUsesLightTheme $luz -Type DWord }
        if ($c.modo -ne $quer) {
            $c | Add-Member -NotePropertyName modo -NotePropertyValue $quer -Force
            $c | ConvertTo-Json -Depth 4 | Set-Content $cp -Encoding UTF8
            Write-Log "tema automático: $quer"
        }
    } catch { Write-Log "tema automático: $($_.Exception.Message)" }
}
Set-AutoTheme

function Check-WallRotation {
    try {
        $c = Get-CfgObj
        if (-not $c -or $c.wallRotacao -ne $true -or -not $c.wallFavoritos) { return }
        $favs = @($c.wallFavoritos | Where-Object { $_ -and (Test-Path $_) })
        if ($favs.Count -lt 2) { return }
        $intMin = if ($c.wallRotacaoMin) { [int]$c.wallRotacaoMin } else { 30 }
        if ($intMin -lt 5) { $intMin = 5 }
        $nowUtc = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        if (-not $script:lastWallRotateUtc) { $script:lastWallRotateUtc = $nowUtc; return }
        if (($nowUtc - $script:lastWallRotateUtc) -lt ($intMin * 60)) { return }
        $script:lastWallRotateUtc = $nowUtc
        $idx = if ($null -ne $script:wallRotateIdx) { ($script:wallRotateIdx + 1) % $favs.Count } else { 0 }
        $script:wallRotateIdx = $idx
        $next = $favs[$idx]
        if ($next -like '*.json') {
            $weDir = if ($weConfig) { Split-Path $weConfig } else { $null }
            $weExe = if ($weDir) { @('wallpaper64.exe','wallpaper32.exe') | ForEach-Object { Join-Path $weDir $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1 } else { $null }
            if ($weExe) { Start-Process -FilePath $weExe -ArgumentList "-control openWallpaper -file `"$next`"" -WindowStyle Hidden }
        } else {
            Add-Type -Name WallRotSpi -Namespace Lumina -MemberDefinition '[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool SystemParametersInfo(int a, int b, string c, int d);' -ErrorAction SilentlyContinue
            [void][Lumina.WallRotSpi]::SystemParametersInfo(0x14, 0, $next, 3)
        }
        Write-Log "Rotação automática de wallpaper: $(Split-Path $next -Leaf)"
    } catch {}
}

# Suporte Universal a Mídia do Windows 11 (SMTC — Spotify, Apple Music, Tidal, Deezer, VLC, etc.)
$script:smtcReady = $false
$script:smtcLrcCache = @{}
$script:smtcLastTrack = ''
$script:smtcLastPushUtc = 0
try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime -ErrorAction Stop
    $null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType=WindowsRuntime]
    $script:winrtAsTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
    $script:smtcReady = ($null -ne $script:winrtAsTask)
} catch {}

function Invoke-WinRTAwait($op, $resType) {
    $t = $script:winrtAsTask.MakeGenericMethod($resType).Invoke($null, @($op))
    if ($t.Wait(1200)) { return $t.Result }
    return $null
}

function Check-SmtcUniversalMedia {
    if (-not $script:smtcReady) { return }
    try {
        # Se a extensão do YouTube Music já estiver transmitindo ao vivo nos últimos 8s, mantém prioridade dela
        try {
            $curSt = Invoke-RestMethod -Uri 'http://127.0.0.1:38372/state' -TimeoutSec 1 -ErrorAction Stop
            if ($curSt -and $curSt.playing -and $curSt.source -ne 'smtc-universal' -and $curSt.timestamp) {
                $ageMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() - [long]$curSt.timestamp
                if ($ageMs -lt 8000) { return }
            }
        } catch {}

        $mgr = Invoke-WinRTAwait ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])
        if (-not $mgr) { return }
        $sess = $mgr.GetCurrentSession()
        if (-not $sess) { return }
        $pb = $sess.GetPlaybackInfo()
        $isPlaying = ($pb -and $pb.PlaybackStatus -eq [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionPlaybackStatus]::Playing)
        if (-not $isPlaying) { return }

        $props = Invoke-WinRTAwait ($sess.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties])
        if (-not $props -or [string]::IsNullOrWhiteSpace($props.Title)) { return }

        $title  = "$($props.Title)".Trim()
        $artist = "$($props.Artist)".Trim()
        $album  = "$($props.AlbumTitle)".Trim()
        $tl     = $sess.GetTimelineProperties()
        $posSec = if ($tl) { [Math]::Round($tl.Position.TotalSeconds, 2) } else { 0 }
        $durSec = if ($tl -and $tl.EndTime.TotalSeconds -gt 0) { [Math]::Round($tl.EndTime.TotalSeconds, 2) } else { 0 }

        $tkKey = "$artist|$title".ToLowerInvariant()
        if (-not $script:smtcLrcCache.ContainsKey($tkKey)) {
            $lrc = ''
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                $u = "https://lrclib.net/api/get?track_name=$([Uri]::EscapeDataString($title))&artist_name=$([Uri]::EscapeDataString($artist))"
                $lr = Invoke-RestMethod -Uri $u -TimeoutSec 3 -ErrorAction Stop
                if ($lr -and $lr.syncedLyrics) { $lrc = "$($lr.syncedLyrics)" }
            } catch {}
            $script:smtcLrcCache[$tkKey] = $lrc
            if ($script:smtcLrcCache.Count -gt 40) { $script:smtcLrcCache.Clear(); $script:smtcLrcCache[$tkKey] = $lrc }
        }

        $payload = [ordered]@{
            source      = 'smtc-universal'
            playing     = $true
            title       = $title
            artist      = $artist
            album       = $album
            currentTime = $posSec
            duration    = $durSec
            timestamp   = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
        }
        if ($script:smtcLrcCache[$tkKey]) {
            $payload['liveLrc']    = $script:smtcLrcCache[$tkKey]
            $payload['liveSource'] = 'lrclib-smtc'
        }
        $json = $payload | ConvertTo-Json -Compress
        Invoke-RestMethod -Uri 'http://127.0.0.1:38372/state' -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($json)) -TimeoutSec 1 | Out-Null
    } catch {}
}

$tick = 0
while ($true) {
    $c = Get-CfgObj
    $waitMs = if ($c -and $c.fonteCor -eq 'musica') { 3000 } else { 4000 }
    if ($watch.Wait($waitMs) -eq -1) {
        $tick++
        Ensure-BridgeAlive
        Check-SmtcUniversalMedia
        Check-MusicMonet
        if ($tick % 3 -eq 0) { Check-GameMode; Check-WallRotation }
        if ($tick % 15 -eq 0) { Set-AutoTheme }
        continue
    }
    while ($watch.Wait(1500) -ne -1) { }
    Update-Pack
}
