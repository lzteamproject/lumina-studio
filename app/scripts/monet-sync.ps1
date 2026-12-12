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
}
'@

$weConfig = @('C:\Program Files (x86)\Steam\steamapps\common\wallpaper_engine') +
            (Get-PSDrive -PSProvider FileSystem | ForEach-Object { Join-Path $_.Root 'SteamLibrary\steamapps\common\wallpaper_engine' }) |
            ForEach-Object { Join-Path $_ 'config.json' } | Where-Object { Test-Path $_ } | Select-Object -First 1

$watch = New-Object MonetWatch(@(
    'Software\Microsoft\Windows\DWM',
    'Software\Microsoft\Windows\CurrentVersion\Explorer\Accent',
    'Control Panel\Desktop'
), @($weConfig, 'C:\ProgramData\MonetIconPack\config.json'))

$ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$script:lastKey = $null
$script:modSigs = @{}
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
        Run-IfChanged 'osd'    "$(& $c osdExpressive)|$(& $c tamanhoOsd)|$(& $c animacao)|$(& $c forceReapply)" 'volume.ps1'    $ran
        Run-IfChanged 'exp'    "$palSig|$cantos|$(& $c explorerExpressive)|$(& $c aplicarDestaque)"      'explorador.ps1'      $ran
        Run-IfChanged 'extras' "$palSig|$cantos|$(& $c extrasExpressive)|$(& $c aplicarDestaque)"        'extras-monet.ps1'    $ran
        Run-IfChanged 'pastas' "$palSig|$(& $c pastasMonet)"                                             'pastas.ps1'          $ran
        Run-IfChanged 'apps'   "$palSig|$(& $c appsTerminal)|$(& $c appsBrave)|$(& $c appsCode)"          'apps-monet.ps1'      $ran
        Run-IfChanged 'bloq'   "$palSig|$($m.fonte)|$(& $c bloqueioMonet)|$(& $c fontePapel)"            'bloqueio.ps1'        $ran
        $sonsCustomJson = if ($cfgObj -and $cfgObj.sonsCustom) { ($cfgObj.sonsCustom | ConvertTo-Json -Compress) } else { '' }
        Run-IfChanged 'sons'   "$(& $c sonsMonet)|$(& $c pacoteSom)|$sonsCustomJson|$(& $c forceReapply)" 'sons.ps1'            $ran
        Run-IfChanged 'fonte'  "$(& $c fonte)|$(& $c forceReapply)"                                      'fonte.ps1'           $ran

        $sw.Stop()
        if ($ran.Count -gt 0) {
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
    $runningGame = Get-Process -ErrorAction SilentlyContinue | Where-Object { $script:GameProcs -contains $_.ProcessName } | Select-Object -First 1
    if ($runningGame -and -not $script:inGameMode) {
        $script:inGameMode = $true
        try {
            if ($weConfig -and (Test-Path $weConfig)) {
                $m = [regex]::Match([IO.File]::ReadAllText($weConfig), '"perfprofile"\s*:\s*"([^"]+)"')
                if ($m.Success) { $script:savedGameProfile = $m.Groups[1].Value }
            }
            Invoke-RestMethod -Uri 'http://127.0.0.1:38372/profile' -Method Post -ContentType 'application/json' -Body '{"profile":"ultralight"}' -TimeoutSec 2 | Out-Null
            Write-Log "Modo Jogo ATIVADO ($($runningGame.ProcessName)): Kinetic Lyrics -> ultralight"
        } catch { }
    } elseif (-not $runningGame -and $script:inGameMode) {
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

$tick = 0
while ($true) {
    $c = Get-CfgObj
    $waitMs = if ($c -and $c.fonteCor -eq 'musica') { 4000 } else { 15000 }
    if ($watch.Wait($waitMs) -eq -1) {
        $tick++
        Ensure-BridgeAlive
        Check-MusicMonet
        if ($waitMs -eq 15000 -or ($tick % 4 -eq 0)) { Check-GameMode }
        if (($waitMs -eq 15000 -and ($tick % 4 -eq 0)) -or ($waitMs -eq 4000 -and ($tick % 15 -eq 0))) { Set-AutoTheme }
        continue
    }
    while ($watch.Wait(1500) -ne -1) { }
    Update-Pack
}
