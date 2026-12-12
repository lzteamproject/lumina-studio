# Instala o icon pack Monet + app "Papel de parede e estilo". Rodar como administrador.
#  - copia os scripts para C:\ProgramData\MonetIconPack\scripts (pasta permanente)
#  - cria a tarefa agendada "Monet Icon Pack" (inicia no logon, escondida)
#  - cria o atalho "Papel de parede e estilo" no menu Iniciar
#  - já inicia o vigia agora
# Opções:  -Modo claro|escuro   (grava no config.json)
#          -Remover             (tira a tarefa e o atalho; os ícones atuais continuam na barra)

param([switch]$Remover, [ValidateSet('', 'claro', 'escuro')][string]$Modo = '')

$ErrorActionPreference = 'Stop'
$base = 'C:\ProgramData\MonetIconPack'
New-Item -ItemType Directory -Force $base | Out-Null
Start-Transcript -Path "$base\instalar.log" -Force | Out-Null
$taskName = 'Monet Icon Pack'
$dest = "$base\scripts"
$lnk  = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Papel de parede e estilo.lnk"

Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*\scripts\monet-sync.ps1*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

if ($Remover) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Remove-Item $lnk -Force -ErrorAction SilentlyContinue
    Write-Host 'Sincronização e atalho removidos (os ícones atuais continuam na barra).'
    Stop-Transcript | Out-Null
    return
}

New-Item -ItemType Directory -Force $dest | Out-Null
foreach ($f in 'monet-core.cs', 'monet-paleta.ps1', 'janelas.ps1', 'volume.ps1', 'estilo.ico', 'explorador.ps1', 'pastas.ps1', 'apps-monet.ps1', 'bloqueio.ps1', 'sons.ps1', 'fonte.ps1', 'cursores.ps1', 'monet-iconpack.ps1', 'icones-squircle.ps1', 'menu-iniciar.ps1', 'notificacoes.ps1', 'monet-sync.ps1', 'estilo.ps1', 'instalar-monet-sync.ps1') {
    $from = Join-Path $PSScriptRoot $f
    if ((Resolve-Path $from).Path -ne (Join-Path $dest $f)) { $to = Join-Path $dest $f; if ((Test-Path $to) -and (Get-FileHash $from).Hash -eq (Get-FileHash $to).Hash) { continue }; try { Copy-Item $from $dest -Force -ErrorAction Stop } catch { Write-Warning "$f em uso, mantido: $($_.Exception.Message)" } }
}

# O app roda sem administrador: precisa poder gravar o config.json
& icacls.exe $base /grant '*S-1-5-32-545:(OI)(CI)M' /T /Q | Out-Null

# Configuração
$cfgPath = "$base\config.json"
$cfg = if (Test-Path $cfgPath) { Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json } else {
    [pscustomobject]@{ modo = 'claro'; fonteCor = 'auto'; seedHue = $null; seedChroma = 1.0; forma = 'squircle'
                       temaIcones = $true; aplicarDestaque = $false; fontePapel = 'we'; weArquivo = ''; imagensExtras = @() } }
if ($Modo) { $cfg.modo = $Modo }
$cfg | ConvertTo-Json -Depth 4 | Set-Content $cfgPath -Encoding UTF8

# Atalho no menu Iniciar
$ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$sh = New-Object -ComObject WScript.Shell
$s = $sh.CreateShortcut($lnk)
$s.TargetPath = "$env:WINDIR\System32\conhost.exe"
$s.Arguments  = "--headless `"$ps`" -STA -NoProfile -ExecutionPolicy Bypass -File `"$dest\estilo.ps1`""
$s.IconLocation = "$dest\estilo.ico,0"
$s.Description = 'Papel de parede, cores e ícones (estilo Android)'
$s.Save()
# mesmo ID que o app usa: a barra mostra o ícone do app (não o do PowerShell) e o "fixar" funciona direito
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class LnkId {
    [ComImport, Guid("00021401-0000-0000-C000-000000000046")] class ShellLink { }
    [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("0000010b-0000-0000-C000-000000000046")]
    interface IPersistFile { void GetClassID(out Guid c); [PreserveSig] int IsDirty(); void Load([MarshalAs(UnmanagedType.LPWStr)] string f, int m); void Save([MarshalAs(UnmanagedType.LPWStr)] string f, bool r); void SaveCompleted(string f); void GetCurFile(out IntPtr f); }
    [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99")]
    interface IPropertyStore { void GetCount(out uint c); void GetAt(uint i, out PROPERTYKEY k); void GetValue(ref PROPERTYKEY k, out PROPVARIANT v); void SetValue(ref PROPERTYKEY k, ref PROPVARIANT v); void Commit(); }
    [StructLayout(LayoutKind.Sequential, Pack = 4)] public struct PROPERTYKEY { public Guid fmtid; public uint pid; }
    [StructLayout(LayoutKind.Sequential)] public struct PROPVARIANT { public ushort vt; ushort r1, r2, r3; public IntPtr p; IntPtr p2; }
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
[LnkId]::Set($lnk, 'MonetIconPack.PapelDeParedeEstilo')

# Tarefa do vigia
$taskArgs = "--headless `"$ps`" -NoProfile -ExecutionPolicy Bypass -File `"$dest\monet-sync.ps1`""
$action    = New-ScheduledTaskAction -Execute "$env:WINDIR\System32\conhost.exe" -Argument $taskArgs
$trigger   = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Highest
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -Priority 7
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal `
    -Settings $settings -Description 'Sincroniza o icon pack Monet da barra com a cor de destaque / papel de parede.' -Force | Out-Null

# Aplica já
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\monet-iconpack.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\icones-squircle.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\menu-iniciar.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\notificacoes.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\janelas.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\volume.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\explorador.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\pastas.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\apps-monet.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\bloqueio.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\sons.ps1" | Out-Null
& $ps -NoProfile -ExecutionPolicy Bypass -File "$dest\fonte.ps1" | Out-Null
Start-ScheduledTask -TaskName $taskName
Write-Host "Instalado. Scripts em $dest; registro em $base\sync.log"
Stop-Transcript | Out-Null
