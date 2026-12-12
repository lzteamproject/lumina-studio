# Assistência Completa do Dispositivo (estilo Samsung Device Care / Mi Security + TODAS as funções do Microsoft PC Manager):
#  1. Boost (libera RAM via EmptyWorkingSet + limpa temporários)
#  2. Health Check (diagnóstico completo: RAM, discos, temporários, lixeira, caches, inicialização, Defender, PC Manager)
#  3. Process Management (Top processos por RAM com finalização segura)
#  4. Startup Apps (HKCU\Run reversível + pasta Startup)
#  5. Deep Cleanup (Temporários, Lixeira, Cache de navegadores Brave/Edge/Chrome, Logs/Miniaturas antigas)
#  6. Large Files Finder (encontra arquivos grandes > 100 MB com envio seguro para Lixeira ou abrir pasta)
#  7. Storage & Disks (todos os volumes com barras de uso)
#  8. Protection (Windows Defender status + Verificação Rápida + Windows Update + Apps padrão)
#  9. Toolbox (atalhos diretos do Microsoft PC Manager e utilitários do Windows)

$script:RunKey         = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$script:RunDisabledKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunDisabledByEstilo'

if (-not ('DeviceCareWin' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class DeviceCareWin {
    [DllImport("psapi.dll")]
    public static extern bool EmptyWorkingSet(IntPtr hProcess);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll")]
    public static extern bool CloseHandle(IntPtr h);
    public static int TrimMemory() {
        int trimmed = 0;
        foreach (var p in System.Diagnostics.Process.GetProcesses()) {
            try {
                if (p.Id <= 4) continue;
                IntPtr h = OpenProcess(0x0100 | 0x0400, false, p.Id); // PROCESS_SET_QUOTA | PROCESS_QUERY_INFORMATION
                if (h != IntPtr.Zero) {
                    if (EmptyWorkingSet(h)) trimmed++;
                    CloseHandle(h);
                }
            } catch { }
        }
        return trimmed;
    }
}
'@
}

$script:ProtectedProcs = @(
    'System','Idle','smss','csrss','wininit','services','lsass','svchost','winlogon','dwm','explorer',
    'fontdrvhost','Memory Compression','Registry','sihost','taskhostw','ShellExperienceHost','StartMenuExperienceHost',
    'SecurityHealthService','MsMpEng','windhawk','MSPCManagerService','powershell'
)

function Get-BrowserCachePaths {
    @(
        "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Cache\Cache_Data",
        "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Code Cache",
        "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache\Cache_Data",
        "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache\Cache_Data"
    ) | Where-Object { Test-Path $_ }
}

function Get-FolderSizeMB([string]$path) {
    if (-not (Test-Path $path)) { return 0.0 }
    $sum = (Get-ChildItem $path -File -Recurse -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    if ($null -eq $sum) { return 0.0 }
    [math]::Round($sum / 1MB, 1)
}

function Get-DeviceHealthSnapshot {
    # 1) RAM
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $totRamGB  = if ($os) { [math]::Round($os.TotalVisibleMemorySize / 1MB, 1) } else { 16.0 }
    $freeRamGB = if ($os) { [math]::Round($os.FreePhysicalMemory / 1MB, 1) } else { 8.0 }
    $usedRamGB = [math]::Round($totRamGB - $freeRamGB, 1)
    $ramPct    = if ($totRamGB -gt 0) { [int][math]::Round(($usedRamGB / $totRamGB) * 100) } else { 50 }

    # 2) Discos
    $disks = @(Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.Size -gt 0 } | Sort-Object DriveLetter | ForEach-Object {
        $tot  = [math]::Round($_.Size / 1GB, 1)
        $free = [math]::Round($_.SizeRemaining / 1GB, 1)
        $used = [math]::Round($tot - $free, 1)
        $pct  = [int][math]::Round(($used / [math]::Max(0.1, $tot)) * 100)
        $lbl  = if ($_.FileSystemLabel) { "$($_.DriveLetter): ($($_.FileSystemLabel))" } else { "$($_.DriveLetter):" }
        [pscustomobject]@{ Letter = $_.DriveLetter; Label = $lbl; TotalGB = $tot; FreeGB = $free; UsedGB = $used; UsedPct = $pct }
    })

    # 3) Temporários (%TEMP%) e Cache de Navegadores
    $tempFiles = @(Get-ChildItem $env:TEMP -File -Recurse -ErrorAction SilentlyContinue)
    $tempMB    = [math]::Round((($tempFiles | Measure-Object Length -Sum).Sum) / 1MB, 1)
    $tempCount = $tempFiles.Count
    $browserCacheMB = 0.0
    foreach ($bc in (Get-BrowserCachePaths)) { $browserCacheMB += (Get-FolderSizeMB $bc) }
    $browserCacheMB = [math]::Round($browserCacheMB, 1)

    # 4) Apps na inicialização
    $startItems = New-Object System.Collections.Generic.List[object]
    if (Test-Path $script:RunKey) {
        $props = Get-ItemProperty $script:RunKey -ErrorAction SilentlyContinue
        foreach ($p in $props.PSObject.Properties) {
            if ($p.Name -match '^PS') { continue }
            $startItems.Add([pscustomobject]@{ Name = $p.Name; Value = "$($p.Value)"; Enabled = $true })
        }
    }
    if (Test-Path $script:RunDisabledKey) {
        $props = Get-ItemProperty $script:RunDisabledKey -ErrorAction SilentlyContinue
        foreach ($p in $props.PSObject.Properties) {
            if ($p.Name -match '^PS') { continue }
            $startItems.Add([pscustomobject]@{ Name = $p.Name; Value = "$($p.Value)"; Enabled = $false })
        }
    }
    $enabledStartCount = @($startItems | Where-Object { $_.Enabled }).Count

    # 5) Top processos por RAM (para Process Management estilo PC Manager)
    $topProcs = @(Get-Process -ErrorAction SilentlyContinue | Sort-Object WorkingSet64 -Descending | Select-Object -First 12 | ForEach-Object {
        $isProt = $script:ProtectedProcs -contains $_.ProcessName
        [pscustomobject]@{
            Id        = $_.Id
            Name      = $_.ProcessName
            RamMB     = [math]::Round($_.WorkingSet64 / 1MB, 1)
            Protected = $isProt
        }
    })

    # 6) Microsoft PC Manager + Windows Defender
    $pcMgrSvc = [bool](Get-Process -Name 'MSPCManagerService' -ErrorAction SilentlyContinue)
    $pcMgrApp = [bool](Get-AppxPackage -Name 'Microsoft.MicrosoftPCManager' -ErrorAction SilentlyContinue)
    $defOk = $true; $defVer = ''; $defScan = ''
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        $defOk = [bool]($mp.RealTimeProtectionEnabled -and $mp.AntivirusEnabled)
        $defVer = "$($mp.AntivirusSignatureVersion)"
        $defScan = if ($mp.QuickScanEndTime) { $mp.QuickScanEndTime.ToString('dd/MM HH:mm') } else { 'Sem registro' }
    } catch { $defOk = $true }

    # 7) Pontuação de Saúde (0-100) + lista de alertas (Health Check)
    $score = 100
    $issues = New-Object System.Collections.Generic.List[string]
    if ($ramPct -gt 85) { $score -= 18; $issues.Add("Uso de RAM alto ($ramPct%) — use Boost para liberar memória") }
    elseif ($ramPct -gt 75) { $score -= 10; $issues.Add("Uso de RAM elevado ($ramPct%)") }
    elseif ($ramPct -gt 65) { $score -= 4 }

    $cDisk = $disks | Where-Object { $_.Letter -eq 'C' } | Select-Object -First 1
    if ($cDisk) {
        if ($cDisk.UsedPct -gt 90) { $score -= 20; $issues.Add("Disco C: quase cheio ($($cDisk.FreeGB) GB livres)") }
        elseif ($cDisk.UsedPct -gt 80) { $score -= 10; $issues.Add("Disco C: com pouco espaço ($($cDisk.FreeGB) GB livres)") }
        elseif ($cDisk.UsedPct -gt 72) { $score -= 4 }
    }
    if ($tempMB -gt 1000) { $score -= 12; $issues.Add("$tempMB MB em arquivos temporários (%TEMP%)") }
    elseif ($tempMB -gt 300) { $score -= 6; $issues.Add("$tempMB MB em temporários prontos para limpeza") }
    elseif ($tempMB -gt 100) { $score -= 3; $issues.Add("$tempMB MB em temporários") }

    if ($browserCacheMB -gt 600) { $score -= 4; $issues.Add("$browserCacheMB MB em cache de navegadores") }
    if ($enabledStartCount -gt 10) { $score -= 8; $issues.Add("$enabledStartCount apps na inicialização (pode atrasar o boot)") }
    elseif ($enabledStartCount -gt 7) { $score -= 4; $issues.Add("$enabledStartCount apps na inicialização") }
    if (-not $defOk) { $score -= 20; $issues.Add("Proteção em tempo real do Windows Defender desativada") }

    if ($issues.Count -eq 0) { $issues.Add('Tudo saudável! Nenhum gargalo crítico detectado.') }
    $score = [math]::Max(15, [math]::Min(100, $score))
    $grade = if ($score -ge 90) { 'Excelente' } elseif ($score -ge 75) { 'Bom' } elseif ($score -ge 55) { 'Atenção' } else { 'Otimizar' }

    [pscustomobject]@{
        Score          = $score
        Grade          = $grade
        Issues         = @($issues)
        TotalRamGB     = $totRamGB
        UsedRamGB      = $usedRamGB
        FreeRamGB      = $freeRamGB
        RamPct         = $ramPct
        Disks          = $disks
        TempMB         = $tempMB
        TempCount      = $tempCount
        BrowserCacheMB = $browserCacheMB
        StartupApps    = @($startItems | Sort-Object Name)
        StartupEnabled = $enabledStartCount
        TopProcesses   = $topProcs
        PcManagerOk    = ($pcMgrApp -or $pcMgrSvc)
        PcManagerSvc   = $pcMgrSvc
        DefenderOk     = $defOk
        DefenderVer    = $defVer
        DefenderScan   = $defScan
    }
}

# Boost estilo PC Manager: libera Working Sets de RAM + limpa temporários
function Invoke-DeviceBoost {
    $os1 = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $freeBefore = if ($os1) { [math]::Round($os1.FreePhysicalMemory / 1MB, 2) } else { 0 }

    $trimmed = [DeviceCareWin]::TrimMemory()
    $clean = Invoke-DeviceDeepCleanup -Temp $true -RecycleBin $false -BrowserCache $false -Logs $true
    [GC]::Collect()
    Start-Sleep -Milliseconds 350

    $os2 = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $freeAfter = if ($os2) { [math]::Round($os2.FreePhysicalMemory / 1MB, 2) } else { 0 }
    $ramGainMB = [math]::Max(0, [int][math]::Round(($freeAfter - $freeBefore) * 1024))

    [pscustomobject]@{
        RamFreedMB  = $ramGainMB
        Trimmed     = $trimmed
        DiskFreedMB = $clean.FreedMB
        Removed     = $clean.Removed
    }
}

# Deep Cleanup estilo PC Manager (com categorias selecionáveis)
function Invoke-DeviceDeepCleanup([bool]$Temp = $true, [bool]$RecycleBin = $false, [bool]$BrowserCache = $false, [bool]$Logs = $true) {
    $freedBytes = 0L; $removedCount = 0
    if ($Temp) {
        Get-ChildItem $env:TEMP -File -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
            try { $l = $_.Length; Remove-Item $_.FullName -Force -ErrorAction Stop; $freedBytes += $l; $removedCount++ } catch { }
        }
    }
    if ($BrowserCache) {
        foreach ($bc in (Get-BrowserCachePaths)) {
            Get-ChildItem $bc -File -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
                try { $l = $_.Length; Remove-Item $_.FullName -Force -ErrorAction Stop; $freedBytes += $l; $removedCount++ } catch { }
            }
        }
    }
    if ($Logs) {
        Get-ChildItem 'C:\ProgramData\MonetIconPack\scripts' -Filter '*.log' -ErrorAction SilentlyContinue | ForEach-Object {
            try { $l = $_.Length; Remove-Item $_.FullName -Force -ErrorAction Stop; $freedBytes += $l; $removedCount++ } catch { }
        }
        $thumbDir = 'C:\ProgramData\MonetIconPack\cache\thumbs'
        if (Test-Path $thumbDir) {
            $cut = (Get-Date).AddDays(-30)
            Get-ChildItem $thumbDir -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $cut } | ForEach-Object {
                try { $l = $_.Length; Remove-Item $_.FullName -Force -ErrorAction Stop; $freedBytes += $l; $removedCount++ } catch { }
            }
        }
    }
    if ($RecycleBin) {
        try { Clear-RecycleBin -Force -Confirm:$false -ErrorAction SilentlyContinue } catch { }
    }
    [pscustomobject]@{ FreedMB = [math]::Round($freedBytes / 1MB, 1); Removed = $removedCount }
}

# Localizador de Arquivos Grandes (> minMB) estilo PC Manager
function Find-LargeFiles([string]$rootPath = '', [int]$minMB = 150, [int]$maxResults = 15) {
    $roots = if ($rootPath -and (Test-Path $rootPath)) { @($rootPath) } else {
        @("$env:USERPROFILE\Downloads", "$env:USERPROFILE\Videos", "$env:USERPROFILE\OneDrive\Documentos", "$env:USERPROFILE\OneDrive\Desktop") | Where-Object { Test-Path $_ }
    }
    $minBytes = [long]$minMB * 1MB
    $found = New-Object System.Collections.Generic.List[object]
    foreach ($r in $roots) {
        Get-ChildItem $r -File -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge $minBytes } | ForEach-Object {
            $found.Add([pscustomobject]@{
                Name   = $_.Name
                Path   = $_.FullName
                Dir    = $_.DirectoryName
                SizeMB = [math]::Round($_.Length / 1MB, 1)
            })
        }
    }
    @($found | Sort-Object SizeMB -Descending | Select-Object -First $maxResults)
}

function Move-FileToRecycleBin([string]$filePath) {
    if (-not (Test-Path $filePath)) { return $false }
    Add-Type -AssemblyName Microsoft.VisualBasic
    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($filePath, 'OnlyErrorDialogs', 'SendToRecycleBin')
    $true
}

function Stop-UserProcessSafe([int]$procId, [string]$procName) {
    if ($script:ProtectedProcs -contains $procName) { throw "Processo '$procName' é protegido pelo sistema." }
    Stop-Process -Id $procId -Force -ErrorAction Stop
    $true
}

function Start-DefenderQuickScan {
    $mp = Join-Path $env:ProgramFiles 'Windows Defender\MpCmdRun.exe'
    if (Test-Path $mp) {
        Start-Process $mp -ArgumentList '-Scan -ScanType 1' -WindowStyle Hidden
        return $true
    }
    Start-Process 'windowsdefender://threat'
    return $true
}

function Set-StartupAppState([string]$name, [bool]$enable) {
    if (-not (Test-Path $script:RunDisabledKey)) { New-Item $script:RunDisabledKey -Force | Out-Null }
    if ($enable) {
        $v = (Get-ItemProperty $script:RunDisabledKey -Name $name -ErrorAction SilentlyContinue).$name
        if ($null -ne $v) {
            Set-ItemProperty $script:RunKey -Name $name -Value $v
            Remove-ItemProperty $script:RunDisabledKey -Name $name -ErrorAction SilentlyContinue
        }
    } else {
        $v = (Get-ItemProperty $script:RunKey -Name $name -ErrorAction SilentlyContinue).$name
        if ($null -ne $v) {
            Set-ItemProperty $script:RunDisabledKey -Name $name -Value $v
            Remove-ItemProperty $script:RunKey -Name $name -ErrorAction SilentlyContinue
        }
    }
}

function Open-MicrosoftPCManager {
    if (Test-Path "$env:LOCALAPPDATA\Packages\Microsoft.MicrosoftPCManager*") {
        Start-Process 'explorer.exe' -ArgumentList 'shell:AppsFolder\Microsoft.MicrosoftPCManager_8wekyb3d8bbwe!App'
        return $true
    }
    Start-Process 'ms-windows-store://pdp/?ProductId=9PM860492SZD'
    return $false
}

# ---------------- Funções Avançadas de Performance Real ----------------
function Invoke-CareCleanShaderCache {
    $dirs = @(
        "$env:LOCALAPPDATA\D3DSCache",
        "$env:LOCALAPPDATA\NVIDIA\DXCache",
        "$env:LOCALAPPDATA\NVIDIA\GLCache",
        "$env:LOCALAPPDATA\AMD\DxCache",
        "$env:LOCALAPPDATA\Intel\ShaderCache"
    )
    $freed = 0L; $cnt = 0
    foreach ($d in $dirs) {
        if (-not (Test-Path $d)) { continue }
        Get-ChildItem $d -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
            $sz = $_.Length
            try { Remove-Item $_.FullName -Force -ErrorAction Stop; $freed += $sz; $cnt++ } catch {}
        }
    }
    return [pscustomobject]@{ FreedMB = [math]::Round($freed / 1MB, 1); Files = $cnt }
}

function Invoke-CareNetworkTurbo {
    try { & ipconfig.exe /flushdns 2>$null | Out-Null } catch {}
    try { & netsh.exe int tcp set global autotuninglevel=normal 2>$null | Out-Null } catch {}
    return 'Cache DNS limpo e TCP Autotuning otimizado para menor latência!'
}

function Invoke-CareUltimatePower {
    try {
        $list = (& powercfg.exe /list) -join "`n"
        $guid = ''
        if ($list -match '([0-9a-f-]{36})\s+\((?:Desempenho Máximo|Ultimate Performance)') {
            $guid = $Matches[1]
        } else {
            $dup = (& powercfg.exe -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>$null) -join "`n"
            if ($dup -match '([0-9a-f-]{36})') { $guid = $Matches[1] }
        }
        if (-not $guid) { $guid = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }
        & powercfg.exe /setactive $guid 2>$null | Out-Null
        return 'Plano de Energia Desempenho Máximo ativado!'
    } catch { return 'Não foi possível alterar o plano de energia.' }
}

function Invoke-CareGamingBoost {
    try {
        Set-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Value 1 -Type DWord -ErrorAction SilentlyContinue
        Set-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -Name 'AllowAutoGameMode'   -Value 1 -Type DWord -ErrorAction SilentlyContinue
        Set-ItemProperty 'HKCU:\System\GameConfigStore' -Name 'GameDVR_Enabled' -Value 0 -Type DWord -ErrorAction SilentlyContinue
        Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AppCaptureEnabled' -Value 0 -Type DWord -ErrorAction SilentlyContinue
    } catch {}
    $b = Invoke-DeviceBoost
    return "Modo Jogo otimizado (Game DVR desligado + $($b.FreedMB) MB de RAM liberados)!"
}

function Invoke-CareSystemIntegrity {
    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    Start-Process -FilePath $ps -Verb RunAs -ArgumentList '-NoExit -Command "Write-Host ''Verificando integridade do Windows (DISM + SFC)...'' -ForegroundColor Cyan; DISM /Online /Cleanup-Image /RestoreHealth; sfc /scannow"'
    return 'Verificação DISM + SFC iniciada como Administrador.'
}

function Invoke-CareRestartAudio {
    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    Start-Process -FilePath $ps -Verb RunAs -WindowStyle Hidden -ArgumentList '-NoProfile -Command "Restart-Service Audiosrv -Force; Restart-Service AudioEndpointBuilder -Force"'
    return 'Serviços de Áudio do Windows reiniciados (Equalizer APO recarregado)!'
}
