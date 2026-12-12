# Motor Audio FX estilo Dolby Atmos / ViPER4Android FX para Windows (Lumina Studio).
# Gera filtros DSP paramétricos reais em tempo real para Equalizer APO (10 bandas + ViPER Bass + Clarity + Surround M/S + Tube Warmth + Auto Anti-Clip).

$script:AudioFxBands   = @(31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000)
$script:AudioFxFile    = 'C:\ProgramData\MonetIconPack\audio-fx.txt'
$script:EqApoConfigDir = 'C:\Program Files\EqualizerAPO\config'

$script:AudioFxPresets = [ordered]@{
    flat         = @{ nome = 'Flat (Neutro)';        eq = @(0,0,0,0,0,0,0,0,0,0);           bass = 0; clarity = 0; surround = 0;  tube = 0;  preamp = 0 }
    dolby_cinema = @{ nome = 'Dolby Cinema';         eq = @(3,4,2,0,-1,1,2,3,4,3);          bass = 4; clarity = 3; surround = 55; tube = 15; preamp = 0 }
    viper_bass   = @{ nome = 'ViPER Bass Monster';   eq = @(6,7,5,2,0,0,1,2,3,2);           bass = 7; clarity = 3; surround = 30; tube = 25; preamp = 0 }
    hifi_v       = @{ nome = 'Música Hi-Fi (V)';     eq = @(4,3,2,0,-1,0,1,3,4,4);          bass = 3; clarity = 4; surround = 35; tube = 10; preamp = 0 }
    gaming_fps   = @{ nome = 'Gaming FPS (Passos)';  eq = @(-3,-2,-1,0,1,2,5,6,4,2);        bass = 0; clarity = 5; surround = 65; tube = 0;  preamp = 0 }
    vocal        = @{ nome = 'Voz / Podcast';        eq = @(-4,-3,-1,1,3,4,3,2,1,0);        bass = 0; clarity = 2; surround = 10; tube = 10; preamp = 0 }
    lofi_warm    = @{ nome = 'Lo-Fi / Valvulado';    eq = @(2,3,4,3,1,0,-1,-2,-3,-4);       bass = 3; clarity = 0; surround = 25; tube = 70; preamp = 0 }
    edm_phonk    = @{ nome = 'EDM / Phonk';          eq = @(5,6,3,0,-1,1,2,4,5,5);          bass = 6; clarity = 4; surround = 45; tube = 15; preamp = 0 }
}

$script:SpatialModes = [ordered]@{
    off      = @{ nome = 'Desligado (Estéreo Puro)';   desc = 'Sem processamento espacial extra' }
    wide     = @{ nome = 'Palco Amplo (Wide Stage)';   desc = 'Expande a ambiência e separação estéreo mantendo L+R balanceados' }
    dolby3d  = @{ nome = 'Dolby Atmos 3D Virtual';     desc = 'Presença espacial aérea + profundidade cinematográfica 360°' }
    dtsx     = @{ nome = 'DTS:X Surround 7.1';         desc = 'Imersão envolvente com foco em camadas espaciais e clareza' }
    hall     = @{ nome = 'Sala de Concerto (Hall)';    desc = 'Calor acústico e reverberação suave de palco ao vivo' }
    fps360   = @{ nome = 'Gaming 360° (Passos 7.1)';   desc = 'Realce direcional de passos, recargas e micro-detalhes em jogos' }
}

function Get-AudioFxEngineStatus {
    $hasEqApo = Test-Path (Join-Path $script:EqApoConfigDir 'config.txt')
    $hasChild = Test-Path 'HKLM:\SOFTWARE\EqualizerAPO\Child APOs'
    $hasDts   = [bool](Get-ChildItem "$env:ProgramFiles\WindowsApps" -Filter 'DTSInc.*' -ErrorAction SilentlyContinue)
    $hasRtk   = [bool](Get-ChildItem "$env:ProgramFiles\WindowsApps" -Filter 'RealtekSemiconductorCorp.*' -ErrorAction SilentlyContinue)
    [pscustomobject]@{
        EqApoInstalled   = $hasEqApo
        DtsInstalled     = $hasDts
        RealtekInstalled = $hasRtk
        StatusText       = if ($hasEqApo -and $hasChild) { 'Equalizer APO ativo em tempo real (recarregamento instantâneo via lumina-fx.txt)' }
                           elseif ($hasEqApo) { 'Equalizer APO instalado — clique em "Configurador APO" e marque seu fone/alto-falante para ativar o DSP' }
                           else { 'Motor DSP Equalizer APO não instalado — clique em "Instalar Motor DSP" para ativar EQ/Bass/Surround em tempo real' }
    }
}

function Get-DefaultAudioFxConfig {
    [ordered]@{
        ativo       = $true
        preset      = 'dolby_cinema'
        eq          = @(3,4,2,0,-1,1,2,3,4,3)
        bass        = 4.0
        clarity     = 3.0
        surround    = 55
        tube        = 15
        preamp      = 0.0
        antiClip    = $true
        spatialMode = 'off'
    }
}

function Apply-AudioFxDsp($fx) {
    if (-not $fx) { $fx = Get-DefaultAudioFxConfig }
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("# Gerado automaticamente pelo Lumina Studio (Audio FX - Dolby/ViPER DSP)")
    $lines.Add("# Atualizado em: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")

    if (-not $fx.ativo) {
        $lines.Add("# Audio FX desativado (bypass)")
        $lines.Add("Preamp: 0 dB")
    } else {
        $eq = @($fx.eq)
        if ($eq.Count -lt 10) { $eq = @(0,0,0,0,0,0,0,0,0,0) }
        $bass = [double]$fx.bass
        $clar = [double]$fx.clarity
        $surr = [int]$fx.surround
        $tube = [int]$fx.tube
        $pre  = [double]$fx.preamp

        # Auto Anti-Clipping suave (evita distorção sem abafar demais o volume)
        if ($fx.antiClip -ne $false) {
            $maxBand = ($eq | Measure-Object -Maximum).Maximum
            $peak = [math]::Max(0.0, [math]::Max($maxBand, [math]::Max($bass, $clar))) + ($tube * 0.02)
            $autoPre = -1.0 * [math]::Round($peak * 0.55, 1)
            $pre = [math]::Min($pre, $autoPre)
        }
        $inv = [Globalization.CultureInfo]::InvariantCulture
        $lines.Add(("Preamp: {0} dB" -f $pre.ToString('0.0', $inv)))

        # 1) 10-Band Parametric EQ (Q = 1.41)
        for ($i = 0; $i -lt 10; $i++) {
            $g = [double]$eq[$i]
            if ([math]::Abs($g) -ge 0.1) {
                $fc = $script:AudioFxBands[$i]
                $lines.Add(("Filter {0}: ON PK Fc {1} Hz Gain {2} dB Q 1.41" -f ($i + 1), $fc, $g.ToString('0.0', $inv)))
            }
        }

        # 2) ViPER Bass Boost (Low-Shelf 80 Hz)
        if ($bass -gt 0.1) {
            $lines.Add(("Filter: ON LSC Fc 80 Hz Gain {0} dB Q 0.71" -f $bass.ToString('0.0', $inv)))
        }

        # 3) Dolby Clarity / Air (High-Shelf 8000 Hz)
        if ($clar -gt 0.1) {
            $lines.Add(("Filter: ON HSC Fc 8000 Hz Gain {0} dB Q 0.71" -f $clar.ToString('0.0', $inv)))
        }

        # 4) Tube Warmth (simulador harmônico quente 240 Hz + roll-off suave 14 kHz)
        if ($tube -gt 0) {
            $tg = [math]::Round(($tube / 100.0) * 3.5, 1)
            $tr = [math]::Round(-1.0 * ($tube / 100.0) * 2.5, 1)
            $lines.Add(("Filter: ON PK Fc 240 Hz Gain {0} dB Q 0.9" -f $tg.ToString('0.0', $inv)))
            $lines.Add(("Filter: ON HSC Fc 14000 Hz Gain {0} dB Q 0.7" -f $tr.ToString('0.0', $inv)))
        }

        # 5) Surround / Palco Estéreo (100% balanceado em todos os canais L+R, sem Copy que silencia fones virtuais/7.1)
        if ($surr -gt 0) {
            $sg1 = [math]::Round(($surr / 100.0) * 2.8, 1)
            $sg2 = [math]::Round(($surr / 100.0) * 3.5, 1)
            $lines.Add("Channel: all")
            $lines.Add(("Filter: ON PK Fc 2800 Hz Gain {0} dB Q 0.8" -f $sg1.ToString('0.0', $inv)))
            $lines.Add(("Filter: ON HSC Fc 10500 Hz Gain {0} dB Q 0.7" -f $sg2.ToString('0.0', $inv)))
        }

        # 6) Modo de Áudio Espacial / Surround 7.1 Virtual (sempre Channel: all — 100% balanceado L+R)
        $spMode = if ($fx.spatialMode) { "$($fx.spatialMode)" } else { 'off' }
        if ($spMode -ne 'off') {
            $lines.Add("# Áudio Espacial / Surround: $spMode")
            $lines.Add("Channel: all")
            switch ($spMode) {
                'wide' {
                    $lines.Add("Filter: ON PK Fc 180 Hz Gain 1.5 dB Q 0.9")
                    $lines.Add("Filter: ON PK Fc 3200 Hz Gain 2.2 dB Q 0.85")
                    $lines.Add("Filter: ON HSC Fc 11000 Hz Gain 2.8 dB Q 0.7")
                }
                'dolby3d' {
                    $lines.Add("Filter: ON LSC Fc 65 Hz Gain 2.5 dB Q 0.71")
                    $lines.Add("Filter: ON PK Fc 1600 Hz Gain 1.4 dB Q 1.0")
                    $lines.Add("Filter: ON PK Fc 4800 Hz Gain 2.6 dB Q 0.9")
                    $lines.Add("Filter: ON HSC Fc 12000 Hz Gain 3.4 dB Q 0.71")
                }
                'dtsx' {
                    $lines.Add("Filter: ON LSC Fc 90 Hz Gain 2.0 dB Q 0.75")
                    $lines.Add("Filter: ON PK Fc 900 Hz Gain -1.0 dB Q 1.1")
                    $lines.Add("Filter: ON PK Fc 3600 Hz Gain 3.0 dB Q 0.85")
                    $lines.Add("Filter: ON HSC Fc 9500 Hz Gain 3.2 dB Q 0.7")
                }
                'hall' {
                    $lines.Add("Filter: ON PK Fc 220 Hz Gain 2.4 dB Q 0.7")
                    $lines.Add("Filter: ON PK Fc 1200 Hz Gain 1.2 dB Q 0.8")
                    $lines.Add("Filter: ON PK Fc 6500 Hz Gain 1.8 dB Q 0.9")
                    $lines.Add("Filter: ON HSC Fc 14500 Hz Gain -1.2 dB Q 0.7")
                }
                'fps360' {
                    $lines.Add("Filter: ON LSC Fc 110 Hz Gain -2.5 dB Q 0.71")
                    $lines.Add("Filter: ON PK Fc 2400 Hz Gain 3.2 dB Q 1.1")
                    $lines.Add("Filter: ON PK Fc 5500 Hz Gain 4.0 dB Q 1.0")
                    $lines.Add("Filter: ON HSC Fc 10000 Hz Gain 2.0 dB Q 0.8")
                }
            }
        }
    }

    $utf8NoBom = [Text.UTF8Encoding]::new($false)
    [IO.File]::WriteAllLines($script:AudioFxFile, $lines, $utf8NoBom)

    # Grava direto dentro de C:\Program Files\EqualizerAPO\config\lumina-fx.txt e limpa config.txt para recarga instantânea!
    $mainCfg = Join-Path $script:EqApoConfigDir 'config.txt'
    if (Test-Path $script:EqApoConfigDir) {
        try {
            $localFx = Join-Path $script:EqApoConfigDir 'lumina-fx.txt'
            [IO.File]::WriteAllLines($localFx, $lines, $utf8NoBom)
            $desiredMain = "# Lumina Studio Audio FX (DSP em tempo real)`r`nInclude: lumina-fx.txt`r`n"
            [IO.File]::WriteAllText($mainCfg, $desiredMain, $utf8NoBom)
        } catch { }
    }
    return $true
}

function Install-EqualizerApoEngine {
    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    Start-Process $ps -ArgumentList "-NoExit -Command `"winget install --id jthedering.EqualizerAPO -e --accept-package-agreements --accept-source-agreements`""
    return 'Instalação do Equalizer APO iniciada via winget.'
}

function Invoke-AudioPluginAction([string]$id) {
    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    switch ($id) {
        'win_spatial' {
            Start-Process 'ms-settings:sound'
            return 'Configurações de Som Espacial do Windows 11 abertas (ative Windows Sonic, Dolby Atmos ou DTS).'
        }
        'hesuvi' {
            $exe = Join-Path $script:EqApoConfigDir 'HeSuVi\HeSuVi.exe'
            if (Test-Path $exe) { Start-Process $exe; return 'HeSuVi 7.1 HRTF aberto!' }
            Start-Process 'https://sourceforge.net/projects/hesuvi/'
            return 'Página oficial do HeSuVi (Surround 7.1 HRTF para Equalizer APO) aberta!'
        }
        'fxsound' {
            $exe = "$env:ProgramFiles\FxSound LLC\FxSound\FxSound.exe"
            if (Test-Path $exe) { Start-Process $exe; return 'FxSound Enhancer aberto!' }
            Start-Process $ps -ArgumentList "-NoExit -Command `"winget install --id FxSound.FxSound -e --accept-package-agreements --accept-source-agreements`""
            return 'Instalação do FxSound Enhancer iniciada via winget.'
        }
        'peace' {
            $exe = Join-Path $script:EqApoConfigDir 'Peace.exe'
            if (Test-Path $exe) { Start-Process $exe; return 'Peace EQ aberto!' }
            Start-Process 'https://sourceforge.net/projects/peace-equalizer-apo-extension/'
            return 'Página oficial do Peace EQ (interface avançada para Equalizer APO) aberta!'
        }
        'dolby_access' {
            Start-Process 'ms-windows-store://pdp/?productid=9N0866FS04W8'
            return 'Dolby Access aberto na Microsoft Store.'
        }
        'dts_unbound' {
            Start-Process 'ms-windows-store://pdp/?productid=9PJ0NKL8MCSJ'
            return 'DTS Sound Unbound aberto na Microsoft Store.'
        }
        default { return 'Plugin desconhecido.' }
    }
}
