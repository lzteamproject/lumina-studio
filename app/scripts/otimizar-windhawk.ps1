# Otimização segura do Windhawk + reinício do vigia Monet Icon Pack (smart-diff OKLCH).
# Executar como Administrador (UAC). Todos os mods desativados continuam instalados e podem ser reativados em 1 clique.

$ErrorActionPreference = 'Stop'
$log = 'C:\ProgramData\MonetIconPack\windhawk-otimizacao.log'
Start-Transcript -Path $log -Force | Out-Null

$nowUnix = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

# 1) Exclusões globais de processos (evita injeção de mods [*] em jogos, anti-cheats, Wallpaper Engine e gravadores)
$engSet = 'HKLM:\SOFTWARE\Windhawk\Engine\Settings'
$curExc = (Get-ItemProperty $engSet -Name Exclude -ErrorAction SilentlyContinue).Exclude
$toAdd = @(
    'wallpaper32.exe', 'wallpaper64.exe', 'webwallpaper32.exe', 'webwallpaper64.exe', 'ui32.exe', 'launcher.exe',
    'KineticLyricsBridge.exe', 'obs64.exe',
    'AWayOut.exe', 'BeamNG.drive.exe', 'BeamNG.drive.x64.exe', 'ForzaHorizon6.exe',
    'FortniteClient-Win64-Shipping.exe', 'TslGame.exe', 'SkyrimSE.exe', 'Phasmophobia.exe',
    'TOTClient-Win64-Shipping.exe', 'Bodycam-Win64-Shipping.exe',
    'RiotClientServices.exe', 'VALORANT-Win64-Shipping.exe',
    'EasyAntiCheat.exe', 'EasyAntiCheat_EOS.exe', 'BEService.exe', 'vgc.exe', 'vgtray.exe'
)
$existing = @()
if ($curExc) { $existing = @($curExc -split '\|' | Where-Object { $_ -and $_.Trim() -ne '' }) }
$merged = @($existing + $toAdd | Select-Object -Unique)
Set-ItemProperty -Path $engSet -Name Exclude -Value ($merged -join '|') -Type String
Write-Host "Exclusoes globais gravadas ($($merged.Count) processos)."

# 2) Desliga FlyoutsEffects no translucent-windows (para nao disputar menus com translucent-flyouts-controller)
$twMod = 'HKLM:\SOFTWARE\Windhawk\Engine\Mods\translucent-windows'
if (Test-Path "$twMod\Settings") {
    Set-ItemProperty -Path "$twMod\Settings" -Name FlyoutsEffects -Value 0 -Type DWord
    Set-ItemProperty -Path $twMod -Name SettingsChangeTime -Value $nowUnix -Type DWord
    Write-Host "translucent-windows: FlyoutsEffects = 0"
}

# 3) Desativa 4 mods redundantes/conflitantes comprovados (continuam instalados)
$toDisable = @(
    'accent-color-sync',               # configurado para OpenGlass (nao instalado) e compete com Monet
    'nilesoft-shell-animator',         # Nilesoft Shell nao esta instalado
    'notepad-dark-mode',               # redundante com notepad-pro + modo escuro nativo do Win11
    'file-explorer-content-animation'  # conflita/redundante com gpu-accelerated-explorer-view
)
foreach ($m in $toDisable) {
    $mp = "HKLM:\SOFTWARE\Windhawk\Engine\Mods\$m"
    if (Test-Path $mp) {
        Set-ItemProperty -Path $mp -Name Disabled -Value 1 -Type DWord
        Set-ItemProperty -Path $mp -Name SettingsChangeTime -Value $nowUnix -Type DWord
        Write-Host "Desativado mod: $m"
    }
}

# 4) Reinicia o vigia Monet Icon Pack para carregar o novo monet-sync.ps1 (diff inteligente) + OKLCH + elastic pill
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like '*\scripts\monet-sync.ps1*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Milliseconds 600
try {
    Start-ScheduledTask -TaskName 'Monet Icon Pack'
    Write-Host "Tarefa agendada 'Monet Icon Pack' reiniciada."
} catch {
    Write-Warning "Nao foi possivel reiniciar a tarefa agendada: $($_.Exception.Message)"
}

Write-Host "OK_WINDHAWK_OTIMIZADO"
Stop-Transcript | Out-Null
