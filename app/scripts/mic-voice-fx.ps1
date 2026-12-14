# Microfone & Voz FX (Equalizer APO — Stage: capture) + Mixer de Volume por Aplicativo (Windows CoreAudio COM)

$script:MicFxFile = 'C:\Program Files\EqualizerAPO\config\lumina-mic-fx.txt'
$script:MicVoicePresets = [ordered]@{
    off         = @{ label = 'Natural (Desligado)';          desc = 'Sem filtros no microfone — áudio original limpo.' }
    podcast     = @{ label = '🎙️ Podcast / Broadcast';       desc = 'Voz encorpada de estúdio: remove ruído grave (<85Hz), realça presença vocal e brilho.' }
    denoise     = @{ label = '🔇 Anti-Ruído (Limpo)';         desc = 'Corta zumbidos de ventoinha/ar-condicionado (<115Hz) e melhora nitidez da fala.' }
    studio_deep = @{ label = '🎬 Voz Grave / Studio';         desc = 'Reforça graves vocais (115Hz–220Hz), reduz nasalidade e dá acabamento cinematográfico.' }
    walkie      = @{ label = '📻 Walkie-Talkie / Rádio';      desc = 'Efeito clássico de rádio comunicador (banda telefônica 400Hz–2.8kHz).' }
    robot       = @{ label = '🤖 Robô / Metálico';            desc = 'Ressonância harmônica estilo voz cibernética / sintética.' }
}

function Apply-MicVoiceFx([string]$preset = 'off', [double]$gainDb = 0.0) {
    $cfgDir = 'C:\Program Files\EqualizerAPO\config'
    if (-not (Test-Path $cfgDir)) {
        return [pscustomobject]@{ Ok = $false; Message = 'Equalizer APO não instalado. Instale-o acima para usar Voz FX.' }
    }
    $ic = [Globalization.CultureInfo]::InvariantCulture
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('# Lumina Studio — Microfone & Voz FX (somente dispositivos de entrada/captura)')
    $lines.Add('Stage: capture')
    if ($preset -eq 'off') {
        $lines.Add('# Desativado')
    } else {
        if ([Math]::Abs($gainDb) -ge 0.2) {
            $lines.Add('Preamp: ' + $gainDb.ToString('0.0', $ic) + ' dB')
        }
        switch ($preset) {
            'podcast' {
                $lines.Add('Filter: ON HP Fc 85 Hz')
                $lines.Add('Filter: ON PK Fc 160 Hz Gain 3.0 dB Q 1.1')
                $lines.Add('Filter: ON PK Fc 480 Hz Gain -2.5 dB Q 1.4')
                $lines.Add('Filter: ON PK Fc 3200 Hz Gain 3.5 dB Q 1.2')
                $lines.Add('Filter: ON HSC Fc 9500 Hz Gain 2.5 dB')
            }
            'denoise' {
                $lines.Add('Filter: ON HP Fc 115 Hz')
                $lines.Add('Filter: ON PK Fc 250 Hz Gain -2.0 dB Q 1.5')
                $lines.Add('Filter: ON PK Fc 2600 Hz Gain 2.8 dB Q 1.3')
                $lines.Add('Filter: ON LP Fc 11500 Hz')
            }
            'studio_deep' {
                $lines.Add('Filter: ON HP Fc 65 Hz')
                $lines.Add('Filter: ON PK Fc 115 Hz Gain 5.0 dB Q 1.0')
                $lines.Add('Filter: ON PK Fc 220 Hz Gain 2.5 dB Q 1.1')
                $lines.Add('Filter: ON PK Fc 550 Hz Gain -3.5 dB Q 1.5')
                $lines.Add('Filter: ON PK Fc 5800 Hz Gain 2.5 dB Q 1.2')
            }
            'walkie' {
                $lines.Add('Filter: ON HP Fc 420 Hz')
                $lines.Add('Filter: ON LP Fc 2750 Hz')
                $lines.Add('Filter: ON PK Fc 1450 Hz Gain 6.5 dB Q 1.4')
            }
            'robot' {
                $lines.Add('Filter: ON HP Fc 180 Hz')
                $lines.Add('Filter: ON PK Fc 320 Hz Gain 7.5 dB Q 5.0')
                $lines.Add('Filter: ON PK Fc 640 Hz Gain -6.0 dB Q 4.5')
                $lines.Add('Filter: ON PK Fc 1280 Hz Gain 7.5 dB Q 5.0')
                $lines.Add('Filter: ON PK Fc 2560 Hz Gain 6.0 dB Q 4.5')
                $lines.Add('Filter: ON LP Fc 5200 Hz')
            }
        }
    }
    try {
        [IO.File]::WriteAllText($script:MicFxFile, ($lines -join "`r`n") + "`r`n", [Text.UTF8Encoding]::new($false))
        $mainCfg = Join-Path $cfgDir 'config.txt'
        if (Test-Path $mainCfg) {
            $mc = [IO.File]::ReadAllText($mainCfg)
            if ($mc -notmatch 'Include:\s*lumina-mic-fx\.txt') {
                [IO.File]::AppendAllText($mainCfg, "`r`nInclude: lumina-mic-fx.txt`r`n", [Text.UTF8Encoding]::new($false))
            }
        }
        $lbl = if ($script:MicVoicePresets.Contains($preset)) { $script:MicVoicePresets[$preset].label } else { $preset }
        return [pscustomobject]@{ Ok = $true; Message = "Voz FX aplicado: $lbl (habilite seu microfone no Configurador do Equalizer APO se ainda não ativou)." }
    } catch {
        return [pscustomobject]@{ Ok = $false; Message = "Erro ao gravar filtro de microfone: $($_.Exception.Message)" }
    }
}

# ---------------- Mixer de Volume por Aplicativo (Windows CoreAudio COM) ----------------
if (-not ('LuminaAppMixer' -as [type])) {
    try {
        Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;

public class LuminaAudioSessionInfo {
    public int Pid { get; set; }
    public string Name { get; set; }
    public int VolumePct { get; set; }
    public bool Muted { get; set; }
}

public static class LuminaAppMixer {
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumerator {}
    [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator {
        int NotImpl1();
        [PreserveSig] int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice ppDevice);
    }
    [Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice {
        [PreserveSig] int Activate(ref Guid iid, int dwClsCtx, IntPtr pActivationParams, [MarshalAs(UnmanagedType.IUnknown)] out object ppInterface);
    }
    [Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionManager2 {
        int NotImpl1(); int NotImpl2();
        [PreserveSig] int GetSessionEnumerator(out IAudioSessionEnumerator SessionEnum);
    }
    [Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionEnumerator {
        [PreserveSig] int GetCount(out int SessionCount);
        [PreserveSig] int GetSession(int SessionCount, out IAudioSessionControl2 Session);
    }
    [Guid("bfb7ff88-7239-4fc9-8fa2-07c950be9c6d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionControl2 {
        int NotImpl0(); int NotImpl1(); int NotImpl2(); int NotImpl3(); int NotImpl4(); int NotImpl5(); int NotImpl6(); int NotImpl7(); int NotImpl8();
        int NotImpl9(); int NotImpl10();
        [PreserveSig] int GetProcessId(out uint pRetVal);
        [PreserveSig] int IsSystemSoundsSession();
    }
    [Guid("87CE5498-68D6-44E5-9215-6DA47EF883D8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface ISimpleAudioVolume {
        [PreserveSig] int SetMasterVolume(float fLevel, ref Guid EventContext);
        [PreserveSig] int GetMasterVolume(out float pfLevel);
        [PreserveSig] int SetMute(bool bMute, ref Guid EventContext);
        [PreserveSig] int GetMute(out bool pbMute);
    }

    private static IAudioSessionEnumerator GetEnum() {
        var en = (IMMDeviceEnumerator)(new MMDeviceEnumerator());
        IMMDevice dev;
        if (en.GetDefaultAudioEndpoint(0, 1, out dev) != 0 || dev == null) return null;
        Guid iid = typeof(IAudioSessionManager2).GUID;
        object o;
        if (dev.Activate(ref iid, 23, IntPtr.Zero, out o) != 0 || o == null) return null;
        var mgr = (IAudioSessionManager2)o;
        IAudioSessionEnumerator se;
        mgr.GetSessionEnumerator(out se);
        return se;
    }

    public static List<LuminaAudioSessionInfo> GetSessions() {
        var list = new List<LuminaAudioSessionInfo>();
        var seen = new HashSet<int>();
        try {
            var se = GetEnum();
            if (se == null) return list;
            int count; se.GetCount(out count);
            for (int i = 0; i < count; i++) {
                IAudioSessionControl2 ctl;
                if (se.GetSession(i, out ctl) != 0 || ctl == null) continue;
                uint pid; ctl.GetProcessId(out pid);
                if (pid == 0 || seen.Contains((int)pid)) continue;
                seen.Add((int)pid);
                string pname = "App #" + pid;
                try {
                    var p = Process.GetProcessById((int)pid);
                    pname = !string.IsNullOrWhiteSpace(p.MainWindowTitle) && p.MainWindowTitle.Length <= 28 ? p.MainWindowTitle : p.ProcessName;
                } catch {}
                var vol = ctl as ISimpleAudioVolume;
                if (vol == null) continue;
                float lv; bool mu;
                vol.GetMasterVolume(out lv); vol.GetMute(out mu);
                list.Add(new LuminaAudioSessionInfo { Pid = (int)pid, Name = pname, VolumePct = (int)Math.Round(lv * 100f), Muted = mu });
            }
        } catch {}
        return list;
    }

    public static bool SetVolume(int targetPid, int pct) {
        try {
            var se = GetEnum();
            if (se == null) return false;
            int count; se.GetCount(out count);
            float f = Math.Max(0f, Math.Min(1f, pct / 100f));
            Guid g = Guid.Empty;
            bool ok = false;
            for (int i = 0; i < count; i++) {
                IAudioSessionControl2 ctl;
                if (se.GetSession(i, out ctl) != 0 || ctl == null) continue;
                uint pid; ctl.GetProcessId(out pid);
                if ((int)pid == targetPid) {
                    var vol = ctl as ISimpleAudioVolume;
                    if (vol != null) { vol.SetMasterVolume(f, ref g); ok = true; }
                }
            }
            return ok;
        } catch { return false; }
    }
}
"@ -ErrorAction SilentlyContinue
    } catch {}
}

function Get-AudioAppSessions {
    try { return @([LuminaAppMixer]::GetSessions()) } catch { return @() }
}
function Set-AudioAppVolume([int]$procId, [int]$pct) {
    try { return [LuminaAppMixer]::SetVolume($procId, $pct) } catch { return $false }
}
