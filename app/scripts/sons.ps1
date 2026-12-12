# Sons da interface do Windows: múltiplos pacotes sintetizados (Material, Pixel, One UI, Glass, Windows, Silencioso)
# + suporte a arquivos .wav personalizados por evento (config.json: pacoteSom, sonsMonet, sonsCustom).

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
Start-Transcript -Path (Join-Path $PSScriptRoot 'sons.log') -Force | Out-Null

$cfg = Get-MonetConfig
$dir = Join-Path $script:MonetBase 'sons'
$apps = 'HKCU:\AppEvents\Schemes\Apps\.Default'
$origFile = Join-Path $script:MonetBase 'sons-original.json'

$C5 = 523.25; $D5 = 587.33; $E5 = 659.25; $F5 = 698.46; $G5 = 783.99; $A5 = 880.0; $B5 = 987.77
$C6 = 1046.5; $D6 = 1174.66; $E6 = 1318.5; $G6 = 1567.98; $G4 = 392.0; $A4 = 440.0; $E4 = 329.63; $C4 = 261.63

$eventNames = @(
    '.Default', 'Notification.Default', 'Notification.Reminder', 'Notification.IM', 'Notification.Mail',
    'SystemAsterisk', 'SystemExclamation', 'SystemHand', 'SystemNotification',
    'DeviceConnect', 'DeviceDisconnect', 'DeviceFail', 'WindowsUAC'
)

function Get-Cur($ev) { $p = "$apps\$ev\.Current"; if (Test-Path $p) { (Get-ItemProperty $p).'(default)' } else { $null } }
if (-not (Test-Path $origFile)) {
    $o = [ordered]@{}; foreach ($ev in $eventNames) { $o[$ev] = Get-Cur $ev }
    $o['__scheme'] = (Get-ItemProperty 'HKCU:\AppEvents\Schemes').'(default)'
    $o | ConvertTo-Json | Set-Content $origFile -Encoding UTF8
}

$pacote = if ($cfg.pacoteSom) { "$($cfg.pacoteSom)" } elseif ($cfg.sonsMonet -eq $false) { 'windows' } else { 'material' }

if ($pacote -eq 'windows' -or ($cfg.sonsMonet -eq $false -and -not $cfg.pacoteSom)) {
    $o = Get-Content $origFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($ev in $eventNames) { $p = "$apps\$ev\.Current"; if (Test-Path $p) { Set-ItemProperty $p '(default)' ([string]$o.$ev) } }
    if ($o.__scheme) { Set-ItemProperty 'HKCU:\AppEvents\Schemes' '(default)' $o.__scheme }
    Write-Host 'Sons: padrão do Windows restaurado.'; Stop-Transcript | Out-Null; return
}

if ($pacote -eq 'mudo') {
    foreach ($ev in $eventNames) {
        $p = "$apps\$ev\.Current"; if (-not (Test-Path $p)) { New-Item $p -Force | Out-Null }
        Set-ItemProperty $p '(default)' ''
    }
    Set-ItemProperty 'HKCU:\AppEvents\Schemes' '(default)' '.None'
    Write-Host 'Sons: modo silencioso aplicado.'; Stop-Transcript | Out-Null; return
}

# Suporte a pacotes baixados da Biblioteca Online (C:\ProgramData\MonetIconPack\sons\online\<nome>)
if ($pacote -like 'online:*') {
    $oName = $pacote.Substring(7)
    $oDir  = Join-Path (Join-Path $dir 'online') $oName
    if (Test-Path $oDir) {
        $wavFiles = @(Get-ChildItem $oDir -Filter '*.wav' -Recurse -ErrorAction SilentlyContinue)
        $byName = @{}
        foreach ($wf in $wavFiles) { $byName[$wf.BaseName.ToLower()] = $wf.FullName }
        $fallback = if ($byName['default']) { $byName['default'] } elseif ($wavFiles.Count -gt 0) { $wavFiles[0].FullName } else { $null }
        $evCandidates = @{
            '.Default'              = @('default','ding','information','balloon')
            'Notification.Default'  = @('balloon','notification','information','default')
            'Notification.Reminder' = @('calendar','balloon','information','default')
            'Notification.IM'       = @('message','balloon','information','default')
            'Notification.Mail'     = @('mail','newmail','balloon','information','default')
            'SystemAsterisk'        = @('information','asterisk','default')
            'SystemExclamation'     = @('warning','exclamation','question','default')
            'SystemHand'            = @('error','critical','hand','warning','default')
            'SystemNotification'    = @('balloon','information','default')
            'DeviceConnect'         = @('deviceconnect','hardwareinsert','connect','information','default')
            'DeviceDisconnect'      = @('devicedisconnect','hardwareremove','disconnect','warning','default')
            'DeviceFail'            = @('devicefail','hardwarefail','error','default')
            'WindowsUAC'            = @('uac','question','warning','default')
        }
        $customMap = @{}
        if ($cfg.sonsCustom) {
            if ($cfg.sonsCustom -is [System.Collections.IDictionary]) { $customMap = $cfg.sonsCustom }
            else { foreach ($pp in $cfg.sonsCustom.PSObject.Properties) { $customMap[$pp.Name] = $pp.Value } }
        }
        foreach ($ev in $eventNames) {
            $chosen = $null
            if ($customMap.ContainsKey($ev) -and $customMap[$ev] -and (Test-Path $customMap[$ev])) {
                $chosen = $customMap[$ev]
            } else {
                foreach ($cand in $evCandidates[$ev]) {
                    if ($byName.ContainsKey($cand)) { $chosen = $byName[$cand]; break }
                }
                if (-not $chosen) { $chosen = $fallback }
            }
            if ($chosen) {
                $p = "$apps\$ev\.Current"; if (-not (Test-Path $p)) { New-Item $p -Force | Out-Null }
                Set-ItemProperty $p '(default)' $chosen
            }
        }
        Set-ItemProperty 'HKCU:\AppEvents\Schemes' '(default)' '.Current'
        Write-Host "Sons: pacote online '$oName' aplicado ($($wavFiles.Count) arquivos .wav)."
        Stop-Transcript | Out-Null; return
    }
}

# Definições musicais por pacote (timbre + notas)
$packDefs = @{
    material = @{
        h2 = 0.28; h3 = 0.08; decay = 5.5
        notes = @{
            '.Default'              = @(@($E5, 0, .35, .5), @($A5, .07, .45, .45))
            'Notification.Default'  = @(@($G5, 0, .5, .45), @($C6, .09, .55, .4), @($E6, .18, .7, .3))
            'Notification.Reminder' = @(@($C6, 0, .5, .4), @($G5, .14, .5, .35), @($C6, .28, .8, .4))
            'Notification.IM'       = @(@($A5, 0, .3, .45), @($E6, .08, .45, .35))
            'Notification.Mail'     = @(@($E5, 0, .35, .4), @($B5, .1, .5, .35))
            'SystemAsterisk'        = @(@($D6, 0, .7, .4))
            'SystemExclamation'     = @(@($B5, 0, .4, .45), @($G5, .12, .6, .45))
            'SystemHand'            = @(@($A4, 0, .45, .5), @($E4, .14, .7, .5))
            'SystemNotification'    = @(@($G5, 0, .45, .4), @($D6, .08, .6, .3))
            'DeviceConnect'         = @(@($C5, 0, .3, .45), @($G5, .09, .5, .45))
            'DeviceDisconnect'      = @(@($G5, 0, .3, .45), @($C5, .09, .5, .45))
            'DeviceFail'            = @(@($E5, 0, .3, .45), @($E4, .1, .6, .45))
            'WindowsUAC'            = @(@($C6, 0, .35, .35), @($G5, .08, .5, .3))
        }
    }
    pixel = @{
        h2 = 0.12; h3 = 0.04; decay = 8.5
        notes = @{
            '.Default'              = @(@($C6, 0, .18, .45))
            'Notification.Default'  = @(@($E5, 0, .22, .4), @($B5, .06, .30, .45))
            'Notification.Reminder' = @(@($G5, 0, .22, .4), @($D6, .08, .30, .4), @($G6, .16, .35, .3))
            'Notification.IM'       = @(@($D6, 0, .18, .42), @($G6, .05, .24, .32))
            'Notification.Mail'     = @(@($C6, 0, .20, .38), @($E6, .07, .28, .35))
            'SystemAsterisk'        = @(@($E6, 0, .25, .35))
            'SystemExclamation'     = @(@($A5, 0, .22, .45), @($F5, .08, .28, .4))
            'SystemHand'            = @(@($E4, 0, .25, .45), @($C4, .09, .35, .45))
            'SystemNotification'    = @(@($B5, 0, .22, .38), @($E6, .06, .28, .32))
            'DeviceConnect'         = @(@($F5, 0, .18, .42), @($C6, .06, .28, .42))
            'DeviceDisconnect'      = @(@($C6, 0, .18, .42), @($F5, .06, .28, .42))
            'DeviceFail'            = @(@($D5, 0, .18, .42), @($A4, .07, .32, .42))
            'WindowsUAC'            = @(@($G5, 0, .20, .38), @($C6, .06, .26, .35))
        }
    }
    oneui = @{
        h2 = 0.36; h3 = 0.14; decay = 4.2
        notes = @{
            '.Default'              = @(@($C5, 0, .45, .42), @($E5, .04, .45, .38), @($G5, .08, .55, .36))
            'Notification.Default'  = @(@($D5, 0, .55, .42), @($A5, .08, .60, .42), @($D6, .16, .75, .35))
            'Notification.Reminder' = @(@($F5, 0, .50, .40), @($A5, .10, .55, .38), @($C6, .20, .80, .40))
            'Notification.IM'       = @(@($G5, 0, .35, .42), @($C6, .07, .48, .38))
            'Notification.Mail'     = @(@($E5, 0, .40, .40), @($G5, .08, .45, .38), @($C6, .16, .60, .35))
            'SystemAsterisk'        = @(@($A5, 0, .60, .38), @($E6, .05, .60, .28))
            'SystemExclamation'     = @(@($G5, 0, .45, .45), @($D5, .11, .60, .42))
            'SystemHand'            = @(@($G4, 0, .50, .48), @($C4, .12, .75, .48))
            'SystemNotification'    = @(@($E5, 0, .45, .40), @($B5, .08, .60, .35))
            'DeviceConnect'         = @(@($C5, 0, .35, .42), @($E5, .06, .40, .40), @($C6, .12, .55, .40))
            'DeviceDisconnect'      = @(@($C6, 0, .35, .42), @($E5, .06, .40, .40), @($C5, .12, .55, .40))
            'DeviceFail'            = @(@($F5, 0, .35, .45), @($G4, .10, .65, .45))
            'WindowsUAC'            = @(@($A5, 0, .40, .38), @($E5, .09, .55, .35))
        }
    }
    glass = @{
        h2 = 0.48; h3 = 0.24; decay = 6.5
        notes = @{
            '.Default'              = @(@($E6, 0, .35, .35), @($G6, .05, .42, .30))
            'Notification.Default'  = @(@($C6, 0, .45, .38), @($G6, .08, .55, .34))
            'Notification.Reminder' = @(@($D6, 0, .40, .36), @($A5, .10, .45, .34), @($E6, .20, .65, .34))
            'Notification.IM'       = @(@($G6, 0, .28, .35))
            'Notification.Mail'     = @(@($E6, 0, .35, .36), @($C6, .09, .45, .34))
            'SystemAsterisk'        = @(@($G6, 0, .45, .32))
            'SystemExclamation'     = @(@($D6, 0, .35, .40), @($A5, .10, .48, .38))
            'SystemHand'            = @(@($A4, 0, .40, .45), @($E4, .12, .58, .45))
            'SystemNotification'    = @(@($C6, 0, .38, .36), @($E6, .07, .50, .32))
            'DeviceConnect'         = @(@($G5, 0, .28, .38), @($D6, .07, .42, .38))
            'DeviceDisconnect'      = @(@($D6, 0, .28, .38), @($G5, .07, .42, .38))
            'DeviceFail'            = @(@($B5, 0, .28, .40), @($E5, .09, .48, .40))
            'WindowsUAC'            = @(@($E6, 0, .32, .36), @($B5, .08, .42, .34))
        }
    }
}

$def = if ($packDefs.ContainsKey($pacote)) { $packDefs[$pacote] } else { $packDefs['material'] }

function Write-Wav($file, $notes, $h2, $h3, $decay) {
    $sr = 44100; $len = ($notes | ForEach-Object { $_[1] + $_[2] } | Measure-Object -Maximum).Maximum + 0.05
    $n = [int]($len * $sr); $buf = New-Object double[] $n
    foreach ($nt in $notes) {
        $f = $nt[0]; $s0 = [int]($nt[1] * $sr); $d = [int]($nt[2] * $sr); $v = $nt[3]
        for ($i = 0; $i -lt $d -and ($s0 + $i) -lt $n; $i++) {
            $t = $i / $sr
            $env = [math]::Min(1.0, $t / 0.005) * [math]::Exp(-$t * $decay / $nt[2])
            $w = [math]::Sin(2 * [math]::PI * $f * $t) + $h2 * [math]::Sin(4 * [math]::PI * $f * $t) * [math]::Exp(-$t * 9) + $h3 * [math]::Sin(6 * [math]::PI * $f * $t) * [math]::Exp(-$t * 14)
            $buf[$s0 + $i] += $w * $env * $v * 0.52
        }
    }
    $ms = New-Object IO.MemoryStream; $bw = New-Object IO.BinaryWriter $ms
    $bw.Write([Text.Encoding]::ASCII.GetBytes('RIFF')); $bw.Write([int](36 + $n * 2)); $bw.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt '))
    $bw.Write([int]16); $bw.Write([int16]1); $bw.Write([int16]1); $bw.Write([int]$sr); $bw.Write([int]($sr * 2)); $bw.Write([int16]2); $bw.Write([int16]16)
    $bw.Write([Text.Encoding]::ASCII.GetBytes('data')); $bw.Write([int]($n * 2))
    foreach ($x in $buf) { $bw.Write([int16]([math]::Max(-32767, [math]::Min(32767, $x * 32767)))) }
    $bw.Flush(); [IO.File]::WriteAllBytes($file, $ms.ToArray())
}

$packDir = Join-Path $dir $pacote
New-Item -ItemType Directory -Force $packDir | Out-Null

$customMap = @{}
if ($cfg.sonsCustom) {
    if ($cfg.sonsCustom -is [System.Collections.IDictionary]) { $customMap = $cfg.sonsCustom }
    else { foreach ($pp in $cfg.sonsCustom.PSObject.Properties) { $customMap[$pp.Name] = $pp.Value } }
}

foreach ($ev in $eventNames) {
    $wav = $null
    if ($customMap.ContainsKey($ev) -and $customMap[$ev] -and (Test-Path $customMap[$ev])) {
        $wav = $customMap[$ev]
    } else {
        $wav = Join-Path $packDir "$($ev.TrimStart('.') -replace '\.', '-').wav"
        if (-not (Test-Path $wav)) { Write-Wav $wav $def.notes[$ev] $def.h2 $def.h3 $def.decay }
    }
    $p = "$apps\$ev\.Current"; if (-not (Test-Path $p)) { New-Item $p -Force | Out-Null }
    Set-ItemProperty $p '(default)' $wav
}
Set-ItemProperty 'HKCU:\AppEvents\Schemes' '(default)' '.Current'
Write-Host "Sons: pacote '$pacote' aplicado ($($eventNames.Count) eventos)."
Stop-Transcript | Out-Null
