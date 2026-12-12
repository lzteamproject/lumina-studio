#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Desinstalação limpa do Lumina Studio.
    Remove tarefa agendada, encerra processos e restaura o visual padrão do Windows.
#>
param(
    [string]$BaseDir = 'C:\ProgramData\MonetIconPack'
)

$ErrorActionPreference = 'Continue'
Write-Host '=== Desinstalando Lumina Studio ==='

# 1. Encerrar processos do app e vigia
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like '*MonetIconPack*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

Get-Process -Name 'KineticLyricsBridge' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

# 2. Remover tarefa agendada
Unregister-ScheduledTask -TaskName 'Monet Icon Pack' -Confirm:$false -ErrorAction SilentlyContinue

# 3. Remover atalhos
$lnkStart = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Lumina Studio.lnk"
$lnkOld   = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Papel de parede e estilo.lnk"
$publicDesktop = [Environment]::GetFolderPath('CommonDesktopDirectory')
Remove-Item $lnkStart -Force -ErrorAction SilentlyContinue
Remove-Item $lnkOld -Force -ErrorAction SilentlyContinue
if ($publicDesktop) {
    Remove-Item (Join-Path $publicDesktop 'Lumina Studio.lnk') -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $publicDesktop 'Papel de parede e estilo.lnk') -Force -ErrorAction SilentlyContinue
}

# 4. Restaurar backup pré-instalação do Windhawk, se existir
$latestBk = Get-ChildItem (Join-Path $BaseDir 'backups') -Directory -Filter 'pre-install-*' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($latestBk) {
    $regFile = Join-Path $latestBk.FullName 'windhawk-backup.reg'
    if (Test-Path $regFile) {
        & reg.exe import $regFile 2>$null | Out-Null
    }
}

# 5. Reiniciar hosts de interface para devolver o visual limpo
foreach ($proc in 'StartMenuExperienceHost', 'SearchHost') {
    Get-Process -Name $proc -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

Write-Host 'Desinstalação concluída.'
