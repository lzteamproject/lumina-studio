# Módulo UX & Funcionalidades Avançadas do Lumina Studio:
#  - Teste Estéreo L/R + Sub-Grave (síntese PCM 44.1 kHz em tempo real)
#  - Modo Apresentação / Limpo (1 clique: oculta ícones do Desktop + silencia WE + ultralight)
#  - Índice da Busca Global (Ctrl+K)
#  - Conjunto dos 62 Mods Padrão Oficial (filtro Windhawk)
#  - Medidores rápidos de CPU / RAM / Disco para Assistência

function Invoke-LuminaStereoBassTest {
    $wavPath = 'C:\ProgramData\MonetIconPack\cache\lumina-stereo-test.wav'
    try {
        New-Item -ItemType Directory -Force (Split-Path $wavPath) | Out-Null
        $sr = 44100; $durSec = 2.4; $numSamples = [int]($sr * $durSec)
        $bytesPerSample = 4 # 16-bit stereo
        $dataSize = $numSamples * $bytesPerSample
        $ms = New-Object System.IO.MemoryStream
        $bw = New-Object System.IO.BinaryWriter($ms)
        # RIFF/WAVE header
        $bw.Write([Text.Encoding]::ASCII.GetBytes('RIFF'))
        $bw.Write([int](36 + $dataSize))
        $bw.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt '))
        $bw.Write([int]16); $bw.Write([int16]1); $bw.Write([int16]2)
        $bw.Write([int]$sr); $bw.Write([int]($sr * $bytesPerSample))
        $bw.Write([int16]$bytesPerSample); $bw.Write([int16]16)
        $bw.Write([Text.Encoding]::ASCII.GetBytes('data'))
        $bw.Write([int]$dataSize)

        $twoPi = [Math]::PI * 2.0
        for ($i = 0; $i -lt $numSamples; $i++) {
            $t = $i / [double]$sr
            $l = 0.0; $r = 0.0
            if ($t -lt 0.60) {
                # 0.0 - 0.6s: Esquerda (440 Hz + 880 Hz)
                $env = [Math]::Sin([Math]::PI * ($t / 0.60))
                $l = (0.55 * [Math]::Sin($twoPi * 440.0 * $t) + 0.25 * [Math]::Sin($twoPi * 880.0 * $t)) * $env
            } elseif ($t -lt 1.20) {
                # 0.6 - 1.2s: Direita (554.37 Hz + 1108.73 Hz)
                $lt = $t - 0.60
                $env = [Math]::Sin([Math]::PI * ($lt / 0.60))
                $r = (0.55 * [Math]::Sin($twoPi * 554.37 * $lt) + 0.25 * [Math]::Sin($twoPi * 1108.73 * $lt)) * $env
            } elseif ($t -lt 1.85) {
                # 1.2 - 1.85s: Sub-Grave balanceado L+R (72 Hz + 144 Hz)
                $lt = $t - 1.20
                $env = [Math]::Sin([Math]::PI * ($lt / 0.65))
                $v = (0.72 * [Math]::Sin($twoPi * 72.0 * $lt) + 0.22 * [Math]::Sin($twoPi * 144.0 * $lt)) * $env
                $l = $v; $r = $v
            } else {
                # 1.85 - 2.4s: Acorde cristalino estéreo L+R (659 Hz + 880 Hz + 1318 Hz)
                $lt = $t - 1.85
                $env = [Math]::Sin([Math]::PI * ($lt / 0.55))
                $v = (0.35 * [Math]::Sin($twoPi * 659.25 * $lt) + 0.25 * [Math]::Sin($twoPi * 880.0 * $lt) + 0.18 * [Math]::Sin($twoPi * 1318.5 * $lt)) * $env
                $l = $v; $r = $v
            }
            $bw.Write([int16]([Math]::Max(-32767, [Math]::Min(32767, [int]($l * 24000)))))
            $bw.Write([int16]([Math]::Max(-32767, [Math]::Min(32767, [int]($r * 24000)))))
        }
        $bw.Flush()
        [IO.File]::WriteAllBytes($wavPath, $ms.ToArray())
        $bw.Dispose(); $ms.Dispose()
        $sp = New-Object System.Media.SoundPlayer($wavPath)
        $sp.Play()
        return $true
    } catch { return $false }
}

if (-not ('LuminaDeskToggle' -as [type])) {
    try {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class LuminaDeskToggle {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string cls, string title);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string title);
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);
    public static bool ToggleDesktopIcons() {
        IntPtr progman = FindWindow("Progman", null);
        IntPtr defView = FindWindowEx(progman, IntPtr.Zero, "SHELLDLL_DefView", null);
        if (defView == IntPtr.Zero) {
            IntPtr worker = IntPtr.Zero;
            while ((worker = FindWindowEx(IntPtr.Zero, worker, "WorkerW", null)) != IntPtr.Zero) {
                defView = FindWindowEx(worker, IntPtr.Zero, "SHELLDLL_DefView", null);
                if (defView != IntPtr.Zero) break;
            }
        }
        if (defView != IntPtr.Zero) {
            SendMessage(defView, 0x0111, (IntPtr)0x7402, IntPtr.Zero);
            return true;
        }
        return false;
    }
}
"@ -ErrorAction SilentlyContinue
    } catch {}
}

$script:presentationModeOn = $false
function Toggle-LuminaPresentationMode([string]$weExePath = '') {
    $script:presentationModeOn = -not $script:presentationModeOn
    try { [void][LuminaDeskToggle]::ToggleDesktopIcons() } catch {}
    if ($weExePath -and (Test-Path $weExePath)) {
        try {
            $cmd = if ($script:presentationModeOn) { 'mute' } else { 'unmute' }
            Start-Process -FilePath $weExePath -ArgumentList "-control $cmd" -WindowStyle Hidden -ErrorAction SilentlyContinue
        } catch {}
    }
    try {
        $prof = if ($script:presentationModeOn) { 'ultralight' } else { 'balanced' }
        Invoke-RestMethod -Uri 'http://127.0.0.1:38372/profile' -Method Post -ContentType 'application/json' -Body "{`"profile`":`"$prof`"}" -TimeoutSec 1 | Out-Null
    } catch {}
    return $script:presentationModeOn
}

function Get-Curated62ModsSet {
    $set = @{}
    $p = 'C:\ProgramData\MonetIconPack\windhawk\mods-curados.json'
    if (Test-Path $p) {
        try {
            (Get-Content -Raw $p -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object {
                if ($_.id) { $set["$($_.id)".ToLowerInvariant()] = $true }
            }
        } catch {}
    }
    return $set
}

function Get-LiveSystemMeters {
    $cpuPct = 0; $ramPct = 0; $diskPct = 0
    $ramStr = ''; $diskStr = ''
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
        if ($os -and $os.TotalVisibleMemorySize -gt 0) {
            $usedKb = $os.TotalVisibleMemorySize - $os.FreePhysicalMemory
            $ramPct = [int][Math]::Round(($usedKb / [double]$os.TotalVisibleMemorySize) * 100)
            $ramStr = "{0:N1} / {1:N1} GB" -f ($usedKb / 1MB), ($os.TotalVisibleMemorySize / 1MB)
        }
        $proc = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($proc -and $null -ne $proc.LoadPercentage) { $cpuPct = [int]$proc.LoadPercentage }
        $drv = Get-PSDrive C -ErrorAction SilentlyContinue
        if ($drv -and ($drv.Used + $drv.Free) -gt 0) {
            $tot = $drv.Used + $drv.Free
            $diskPct = [int][Math]::Round(($drv.Used / [double]$tot) * 100)
            $diskStr = "{0:N0} GB livres" -f ($drv.Free / 1GB)
        }
    } catch {}
    return [pscustomobject]@{
        CpuPct  = [Math]::Max(0, [Math]::Min(100, $cpuPct))
        RamPct  = [Math]::Max(0, [Math]::Min(100, $ramPct))
        DiskPct = [Math]::Max(0, [Math]::Min(100, $diskPct))
        RamStr  = $ramStr
        DiskStr = $diskStr
    }
}

function Get-LuminaGlobalSearchIndex {
    return @(
        @{ title = 'PulseLyrics — Estúdio & Ajustes Finos';    keys = 'pulselyrics lyrics letra fisheye beat shake idle fonte'; tab = 'TabWall' }
        @{ title = 'Papéis de Parede & Rotação Automática';    keys = 'wallpaper papel de parede favorito rotacao dia noite';    tab = 'TabWall' }
        @{ title = 'Wallpaper Engine — FPS & Som';             keys = 'fps wallpaper engine som musica pausa tela cheia';        tab = 'TabWall' }
        @{ title = 'Cores Monet & Cor Personalizada (#HEX)';   keys = 'cor cores monet hex oklch matiz saturacao destaque';      tab = 'TabColor' }
        @{ title = 'Ícones Temáticos, Formato & Dock';         keys = 'icone icones squircle dock barra tarefas pilula vidro';   tab = 'TabIcons' }
        @{ title = 'Menu Iniciar, Pesquisa & Notificações';    keys = 'menu iniciar pesquisa search notificacoes blur vidro';    tab = 'TabUi' }
        @{ title = 'Lista de Jogos (Modo Jogo Automático)';    keys = 'jogo jogos game mode d3d fullscreen valorant gta';        tab = 'TabUi' }
        @{ title = 'Personalizar o App (Prévia, Rail, Anims)'; keys = 'previa rail barra lateral animacao cantos app';           tab = 'TabUi' }
        @{ title = 'Sons da Interface & Biblioteca Online';    keys = 'som sons wav windows macos android biblioteca online';    tab = 'TabAudio' }
        @{ title = 'Áudio FX — Dolby Atmos / ViPER / EQ 10B';  keys = 'audio fx dolby viper eq equalizador bass grave surround'; tab = 'TabAudio' }
        @{ title = 'Áudio Espacial 7.1 & Plugins (HeSuVi)';    keys = 'espacial 7.1 surround hesuvi fxsound peace dts';          tab = 'TabAudio' }
        @{ title = 'Assistência do Dispositivo (PC Manager)';  keys = 'assistencia ram cpu disco boost limpeza processos';       tab = 'TabCare' }
        @{ title = 'Windhawk Hub — Temas, 62 Mods & Catálogo'; keys = 'windhawk mod mods tema catalogo instalar sincronizar';    tab = 'TabWindhawk' }
        @{ title = 'Fonte do Windows & Cursores Animados';     keys = 'fonte font cursor ponteiro mouse';                        tab = 'TabFont' }
        @{ title = 'Temas Salvos, Padrão Oficial & Perfil .lumina'; keys = 'tema temas backup perfil lumina exportar importar';  tab = 'TabThemes' }
        @{ title = 'Correção de Bugs (UWP, DWM, PDB, Shell)';  keys = 'bug bugs corrigir reparar pdb uwp dwm erro nao aplica';   tab = 'TabFix' }
        @{ title = 'Sobre, Hardware, Atualizações & Extensão'; keys = 'sobre update atualizacao github extensao youtube bridge'; tab = 'TabDeps' }
    )
}
