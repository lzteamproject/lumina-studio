#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Pós-instalação automática do Lumina Studio (Suite Material You 3 para Windows 11).
    Executado automaticamente pelo instalador Inno Setup com privilégios de administrador.
#>
param(
    [string]$BaseDir = 'C:\ProgramData\MonetIconPack',
    [switch]$InstallWindhawk,
    [switch]$InstallKineticLyrics,
    [switch]$InstallAudioFx,
    [switch]$InstallPcManager,
    [switch]$DesktopShortcut
)

$ErrorActionPreference = 'Continue'
$logPath = Join-Path $BaseDir 'installer-post.log'
Start-Transcript -Path $logPath -Force | Out-Null

Write-Host "=== Lumina Studio - Pós-Instalação ==="
Write-Host "BaseDir: $BaseDir"

# 1. Ponto de Restauração + Backup pré-instalação
try {
    $bkDir = Join-Path $BaseDir "backups\pre-install-$(Get-Date -Format 'yyyy-MM-dd_HH-mm-ss')"
    New-Item -ItemType Directory -Force $bkDir | Out-Null
    if (Test-Path 'HKLM:\SOFTWARE\Windhawk') {
        & reg.exe export 'HKLM\SOFTWARE\Windhawk' (Join-Path $bkDir 'windhawk-backup.reg') /y 2>$null | Out-Null
    }
    Checkpoint-Computer -Description 'Antes de Lumina Studio' -RestorePointType MODIFY_SETTINGS -ErrorAction SilentlyContinue
} catch {
    Write-Warning "Backup/Ponto de restauração ignorado: $($_.Exception.Message)"
}

# 2. Permissões para o usuário padrão gravar config.json sem UAC
try {
    & icacls.exe $BaseDir /grant '*S-1-5-32-545:(OI)(CI)M' /T /Q | Out-Null
} catch {}

# 3. Configuração inicial (preserva config.json se já existir)
$cfgPath = Join-Path $BaseDir 'config.json'
$defaultCfg = Join-Path $BaseDir 'presets\config.default.json'
if (-not (Test-Path $cfgPath) -and (Test-Path $defaultCfg)) {
    Copy-Item $defaultCfg $cfgPath -Force
}

# 4. Atalho no Menu Iniciar (+ Área de Trabalho opcional) com AppUserModelID próprio
$dest = Join-Path $BaseDir 'scripts'
$ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$lnkStart = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Lumina Studio.lnk"

function New-AppShortcut([string]$Path) {
    $sh = New-Object -ComObject WScript.Shell
    $s = $sh.CreateShortcut($Path)
    $s.TargetPath = "$env:WINDIR\System32\conhost.exe"
    $s.Arguments  = "--headless `"$ps`" -STA -NoProfile -ExecutionPolicy Bypass -File `"$dest\estilo.ps1`""
    $s.IconLocation = "$dest\estilo.ico,0"
    $s.Description = 'Lumina Studio — Suite Material You 3 para Windows 11'
    $s.Save()
}

New-AppShortcut $lnkStart
if ($DesktopShortcut) {
    $publicDesktop = [Environment]::GetFolderPath('CommonDesktopDirectory')
    if ($publicDesktop) {
        New-AppShortcut (Join-Path $publicDesktop 'Lumina Studio.lnk')
    }
}

try {
    Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class LnkIdInstaller {
    [ComImport, Guid("00021401-0000-0000-C000-000000000046")] class ShellLink { }
    [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("0000010b-0000-0000-C000-000000000046")]
    interface IPersistFile { void GetClassID(out Guid c); [PreserveSig] int IsDirty(); void Load([MarshalAs(UnmanagedType.LPWStr)] string f, int m); void Save([MarshalAs(UnmanagedType.LPWStr)] string f, bool r); void SaveCompleted(string f); void GetCurFile(out IntPtr f); }
    [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99")]
    interface IPropertyStore { void GetCount(out uint c); void GetAt(uint i, out PROPERTYKEY k); void GetValue(ref PROPERTYKEY k, out PROPVARIANT v); void SetValue(ref PROPERTYKEY k, ref PROPVARIANT v); void Commit(); }
    [StructLayout(LayoutKind.Sequential, Pack = 4)] public struct PROPERTYKEY { public Guid fmtid; public uint pid; }
    [StructLayout(LayoutKind.Sequential, Pack = 4)] public struct PROPVARIANT { public ushort vt; ushort r1, r2, r3; public IntPtr p; IntPtr p2; }
    public static void Set(string lnk, string id) {
        var o = new ShellLink(); ((IPersistFile)o).Load(lnk, 2);
        var ps = (IPropertyStore)o;
        var key = new PROPERTYKEY { fmtid = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), pid = 5 };
        var v = new PROPVARIANT { vt = 31, p = Marshal.StringToCoTaskMemUni(id) };
        ps.SetValue(ref key, ref v); ps.Commit();
        ((IPersistFile)o).Save(lnk, true);
        Marshal.FreeCoTaskMem(v.p); Marshal.ReleaseComObject(o);
    }
}
"@
    [LnkIdInstaller]::Set($lnkStart, 'MonetIconPack.PapelDeParedeEstilo')
} catch {}

# 5. Parar instância antiga do monet-sync e registrar Tarefa Agendada
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like '*\scripts\monet-sync.ps1*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

$taskName = 'Monet Icon Pack'
$activeUser = (Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).UserName
if (-not $activeUser) { $activeUser = "$env:USERDOMAIN\$env:USERNAME" }

try {
    $taskArgs  = "--headless `"$ps`" -NoProfile -ExecutionPolicy Bypass -File `"$dest\monet-sync.ps1`""
    $action    = New-ScheduledTaskAction -Execute "$env:WINDIR\System32\conhost.exe" -Argument $taskArgs
    $trigger   = New-ScheduledTaskTrigger -AtLogOn -User $activeUser
    $principal = New-ScheduledTaskPrincipal -UserId $activeUser -LogonType Interactive -RunLevel Highest
    $settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                    -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -Priority 7
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal `
        -Settings $settings -Description 'Sincroniza o tema Material You 3 (Monet) do Windows 11.' -Force | Out-Null
} catch {
    Write-Warning "Falha ao registrar tarefa agendada: $($_.Exception.Message)"
}

# Helper para localizar winget mesmo em contexto elevado
function Get-WingetPath {
    $w = (Get-Command winget -ErrorAction SilentlyContinue).Source
    if ($w) { return $w }
    $resolved = Get-ChildItem "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($resolved) { return $resolved.FullName }
    return $null
}
$winget = Get-WingetPath

# 6. Windhawk + Perfil Curado
if ($InstallWindhawk) {
    $whExe = 'C:\Program Files\Windhawk\windhawk.exe'
    if (-not (Test-Path $whExe) -and $winget) {
        Write-Host 'Instalando Windhawk via winget...'
        & $winget install --id RamenSoftware.Windhawk -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
    }
    $curatedJson = Join-Path $BaseDir 'windhawk\mods-curados.json'
    if (Test-Path $curatedJson) {
        Write-Host 'Aplicando configurações curadas dos mods do Windhawk...'
        try {
            $mods = Get-Content $curatedJson -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($m in $mods) {
                $modKey = "HKLM:\SOFTWARE\Windhawk\Engine\Mods\$($m.id)"
                $setKey = "$modKey\Settings"
                if (Test-Path $modKey) {
                    if (-not (Test-Path $setKey)) { New-Item -Path $setKey -Force | Out-Null }
                    if ($m.settings) {
                        foreach ($prop in $m.settings.PSObject.Properties) {
                            $val = $prop.Value
                            if ($val -is [int] -or $val -is [long]) {
                                Set-ItemProperty -Path $setKey -Name $prop.Name -Value ([int]$val) -Type DWord -ErrorAction SilentlyContinue
                            } elseif ($null -ne $val) {
                                Set-ItemProperty -Path $setKey -Name $prop.Name -Value ([string]$val) -Type String -ErrorAction SilentlyContinue
                            }
                        }
                    }
                }
            }
        } catch {
            Write-Warning "Erro ao aplicar perfil Windhawk: $($_.Exception.Message)"
        }
    }
}

# 7. PulseLyrics (detecta Wallpaper Engine automaticamente)
if ($InstallKineticLyrics) {
    $weRoots = @(
        'C:\Program Files (x86)\Steam\steamapps\common\wallpaper_engine\projects\myprojects',
        'C:\Program Files\Steam\steamapps\common\wallpaper_engine\projects\myprojects',
        'D:\SteamLibrary\steamapps\common\wallpaper_engine\projects\myprojects',
        'E:\SteamLibrary\steamapps\common\wallpaper_engine\projects\myprojects'
    )
    $weTarget = $weRoots | Where-Object { Test-Path $_ } | Select-Object -First 1
    $srcWe = Join-Path $BaseDir 'extras\kinetic-lyrics-ytm'
    if ($weTarget -and (Test-Path $srcWe)) {
        Write-Host "Wallpaper Engine detectado em $weTarget — instalando kinetic_lyrics_ytm..."
        $destWe = Join-Path $weTarget 'kinetic_lyrics_ytm'
        New-Item -ItemType Directory -Force $destWe | Out-Null
        Copy-Item "$srcWe\*" $destWe -Recurse -Force
    } else {
        Write-Host 'Wallpaper Engine não detectado — arquivos do Kinetic Lyrics mantidos em extras\ para uso futuro.'
    }
}

# 8. Áudio FX (Equalizer APO)
if ($InstallAudioFx -and $winget) {
    Write-Host 'Instalando Equalizer APO via winget...'
    & $winget install --id jthedering.EqualizerAPO -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
}

# 9. Microsoft PC Manager
if ($InstallPcManager -and $winget) {
    Write-Host 'Instalando Microsoft PC Manager via winget...'
    & $winget install --id Microsoft.PCManager -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
}

# 10. Aplicar módulos Monet iniciais e iniciar o vigia
foreach ($s in 'monet-iconpack.ps1', 'icones-squircle.ps1', 'menu-iniciar.ps1', 'notificacoes.ps1', 'janelas.ps1', 'volume.ps1', 'explorador.ps1', 'pastas.ps1', 'apps-monet.ps1', 'bloqueio.ps1') {
    $sp = Join-Path $dest $s
    if (Test-Path $sp) {
        try { & $ps -NoProfile -ExecutionPolicy Bypass -File $sp | Out-Null } catch {}
    }
}

try { Start-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue } catch {}

Write-Host '=== Pós-instalação concluída com sucesso! ==='
Stop-Transcript | Out-Null
