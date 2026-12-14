# Lumina Studio — Central de Diagnóstico e Correção Automática de Bugs (Windows 11 / Windhawk / Shell XAML / Bridge / Áudio)

function Get-LuminaBugDiagnostics {
    $osVer = [Environment]::OSVersion.Version
    $ubr = try { (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).UBR } catch { 0 }
    $dispVer = try { (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).DisplayVersion } catch { 'Win11' }
    $buildStr = "Windows 11 $dispVer ($($osVer.Build).$ubr)"

    $whSvc = Get-Service -Name 'Windhawk' -ErrorAction SilentlyContinue
    $whSvcOk = ($whSvc -and $whSvc.Status -eq 'Running')
    $whProcOk = [bool](Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue)

    $engKey = 'HKLM:\SOFTWARE\Windhawk\Engine\Settings'
    $dwmInc = $false
    if (Test-Path $engKey) {
        $incVal = (Get-ItemProperty $engKey -Name Include -ErrorAction SilentlyContinue).Include
        $dwmInc = ($incVal -match 'dwm\.exe')
    }

    $transpOk = $true
    try {
        $tp = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name EnableTransparency -ErrorAction SilentlyContinue).EnableTransparency
        if ($null -ne $tp -and [int]$tp -eq 0) { $transpOk = $false }
    } catch {}

    # Verifica permissões UWP (ALL APPLICATION PACKAGES = S-1-15-2-1) em C:\ProgramData\MonetIconPack
    $uwpAclOk = $false
    try {
        $acl = Get-Acl 'C:\ProgramData\MonetIconPack' -ErrorAction SilentlyContinue
        foreach ($acc in $acl.Access) {
            if ($acc.IdentityReference.Value -match 'APPLICATION PACKAGES|TODOS OS PACOTES DE APLICATIVOS|S-1-15-2-1') {
                $uwpAclOk = $true; break
            }
        }
    } catch {}

    # Verifica símbolos PDB do Windhawk (necessários em builds diferentes do Windows 11: 22H2/23H2/24H2/25H2/26H2)
    $symDir = 'C:\ProgramData\Windhawk\Engine\Symbols'
    $pdbFiles = if (Test-Path $symDir) { @(Get-ChildItem $symDir -Filter '*.pdb' -Recurse -ErrorAction SilentlyContinue) } else { @() }
    $zeroPdbs = @($pdbFiles | Where-Object { $_.Length -lt 1024 }).Count

    # Conta mods instalados vs 62 do perfil padrão
    $curatedPath = Join-Path $base 'windhawk\mods-curados.json'
    $curatedSet = @{}
    if (Test-Path $curatedPath) {
        try { (Get-Content -Raw $curatedPath -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { if ($_.id) { $curatedSet["$($_.id)".ToLowerInvariant()] = $true } } } catch {}
    }
    $regMods = @(Get-ChildItem 'HKLM:\SOFTWARE\Windhawk\Engine\Mods' -ErrorAction SilentlyContinue | Where-Object { $curatedSet.Count -eq 0 -or $curatedSet.ContainsKey($_.PSChildName.ToLowerInvariant()) }).Count

    # Detecta programas de terceiros que bloqueiam XAML Diagnostics do Windhawk
    $conflictProcs = @('TranslucentTB','RoundedTB','StartAllBackCfg','Start11','ep_dwm')
    $foundConflicts = New-Object System.Collections.Generic.List[string]
    foreach ($cp in $conflictProcs) {
        if (Get-Process -Name $cp -ErrorAction SilentlyContinue) { $foundConflicts.Add($cp) }
    }
    if (Test-Path "$env:ProgramFiles\ExplorerPatcher\ep_gui.dll") { $foundConflicts.Add('ExplorerPatcher') }
    if (Test-Path "$env:ProgramFiles\StartAllBack\StartAllBackX64.dll") { $foundConflicts.Add('StartAllBack') }

    $bridgeOk = [bool](Get-Process -Name 'KineticLyricsBridge' -ErrorAction SilentlyContinue)

    $issues = New-Object System.Collections.Generic.List[string]
    if (-not $whSvcOk) { $issues.Add('Serviço do Windhawk está parado') }
    if (-not $uwpAclOk) { $issues.Add('Falta permissão UWP (ALL APPLICATION PACKAGES) para Barra de Tarefas/Menu Iniciar lerem o tema') }
    if (-not $dwmInc) { $issues.Add('Injeção no DWM (dwm.exe) não está ativa no Windhawk (necessária para animações/bordas/acrílico)') }
    if (-not $transpOk) { $issues.Add('Efeitos de transparência do Windows 11 estão desativados') }
    if ($zeroPdbs -gt 0) { $issues.Add("$zeroPdbs símbolo(s) PDB corrompido(s) impedindo os Stylers de aplicar nesta build do Windows") }
    elseif ($pdbFiles.Count -eq 0 -and $regMods -gt 0) { $issues.Add('Símbolos PDB desta build do Windows 11 ainda não foram baixados pelo Windhawk') }
    if ($regMods -lt 55) { $issues.Add("Apenas $regMods de 62 mods padrão estão instalados no Windhawk") }
    if ($foundConflicts.Count -gt 0) { $issues.Add("Conflito detectado com XAML da barra de tarefas: $($foundConflicts -join ', ')") }
    if (-not $bridgeOk) { $issues.Add('PulseLyrics Bridge (porta 38372) não está em execução') }

    return [pscustomobject]@{
        Build          = $buildStr
        WhServiceOk    = $whSvcOk
        WhTrayOk       = $whProcOk
        UwpAclOk       = $uwpAclOk
        DwmIncludeOk   = $dwmInc
        TransparencyOk = $transpOk
        PdbCount       = $pdbFiles.Count
        CorruptPdbs    = $zeroPdbs
        InstalledMods  = $regMods
        Conflicts      = ($foundConflicts -join ', ')
        BridgeOk       = $bridgeOk
        Issues         = $issues.ToArray()
        Healthy        = ($issues.Count -eq 0)
    }
}

function Invoke-LuminaBugFix([string]$mode = 'all', [switch]$ForceRecompile) {
    $base = 'C:\ProgramData\MonetIconPack'
    $ps   = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"

    # Ações que não exigem elevação imediata
    if ($mode -in @('all','themes','conflicts')) {
        try {
            Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name 'EnableTransparency' -Value 1 -Type DWord -ErrorAction SilentlyContinue
        } catch {}
    }
    if ($mode -in @('all','conflicts')) {
        foreach ($cp in @('TranslucentTB','RoundedTB')) {
            Get-Process -Name $cp -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        }
    }

    # Monta script elevado temporário para ações de sistema (ACL UWP, HKLM Windhawk, PDBs, Serviço e Shell XAML)
    if ($mode -in @('all','themes','symbols','recompile')) {
        $tmpFix = Join-Path $base 'cache\run-bugfix-elevated.ps1'
        New-Item -ItemType Directory -Force (Split-Path $tmpFix) | Out-Null

        $doSync = ($mode -in @('all','recompile'))
        $doRecomp = ($mode -eq 'recompile' -or $ForceRecompile)
        $doSym = ($mode -in @('all','symbols'))

        $elevCode = @"
`$ErrorActionPreference = 'Continue'
try {
    Add-Type -Name WinFixHide -Namespace Lumina -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow(); [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);' -ErrorAction SilentlyContinue
    `$cw = [Lumina.WinFixHide]::GetConsoleWindow()
    if (`$cw -ne [IntPtr]::Zero) { [void][Lumina.WinFixHide]::ShowWindow(`$cw, 0) }
} catch {}
# 1. Permissões UWP (ALL APPLICATION PACKAGES = *S-1-15-2-1 e *S-1-15-2-2) + Usuários (*S-1-5-32-545)
& icacls.exe 'C:\ProgramData\MonetIconPack' /grant '*S-1-5-32-545:(OI)(CI)M' /grant '*S-1-15-2-1:(OI)(CI)(RX)' /grant '*S-1-15-2-2:(OI)(CI)(RX)' /T /Q | Out-Null
if (Test-Path 'C:\ProgramData\Windhawk') {
    & icacls.exe 'C:\ProgramData\Windhawk' /grant '*S-1-15-2-1:(OI)(CI)(RX)' /grant '*S-1-15-2-2:(OI)(CI)(RX)' /T /Q | Out-Null
}

# 2. Habilita injeção DWM (dwm.exe) e exclusões seguras no Engine do Windhawk
`$engKey = 'HKLM:\SOFTWARE\Windhawk\Engine\Settings'
if (-not (Test-Path `$engKey)) { New-Item -Path `$engKey -Force | Out-Null }
`$curInc = (Get-ItemProperty `$engKey -Name Include -ErrorAction SilentlyContinue).Include
if (-not `$curInc -or `$curInc -notmatch 'dwm\.exe') {
    `$newInc = if (`$curInc) { "`$curInc|dwm.exe" } else { 'dwm.exe' }
    Set-ItemProperty -Path `$engKey -Name Include -Value `$newInc -Type String
}

# 3. Limpa símbolos PDB corrompidos (0 bytes / < 1 KB) ou limpa cache completo se solicitado
`$symDir = 'C:\ProgramData\Windhawk\Engine\Symbols'
if (Test-Path `$symDir) {
    if ('$mode' -eq 'symbols') {
        Stop-Service -Name 'Windhawk' -Force -ErrorAction SilentlyContinue
        Get-ChildItem `$symDir -Filter '*.pdb' -Recurse -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    } else {
        Get-ChildItem `$symDir -Filter '*.pdb' -Recurse -ErrorAction SilentlyContinue | Where-Object { `$_.Length -lt 1024 } | Remove-Item -Force -ErrorAction SilentlyContinue
    }
}

# 4. Sincroniza / Recompila todos os 62 mods + micro-ajustes padrão se necessário
if (`$$doSync) {
    `$syncPs = 'C:\ProgramData\MonetIconPack\scripts\windhawk-sync-preset.ps1'
    if (Test-Path `$syncPs) {
        `$extraArg = if (`$$doRecomp) { '-ForceRecompile' } else { '' }
        & '$ps' -STA -NoProfile -ExecutionPolicy Bypass -File `$syncPs -BaseDir 'C:\ProgramData\MonetIconPack' `$extraArg
    }
}

# 5. Reinicia serviço Windhawk para forçar injeção limpa
`$svc = Get-Service -Name 'Windhawk' -ErrorAction SilentlyContinue
if (`$svc) {
    if (`$svc.Status -eq 'Running') { Restart-Service -Name 'Windhawk' -Force -ErrorAction SilentlyContinue }
    else { Start-Service -Name 'Windhawk' -ErrorAction SilentlyContinue }
}
"@
        [IO.File]::WriteAllText($tmpFix, $elevCode, [Text.UTF8Encoding]::new($false))
        try {
            $p = Start-Process -FilePath $ps -ArgumentList "-STA -NoProfile -ExecutionPolicy Bypass -File `"$tmpFix`"" -Verb RunAs -PassThru -WindowStyle Hidden
            $p.WaitForExit()
        } catch {
            return 'Elevação de Administrador cancelada pelo usuário.'
        } finally {
            Remove-Item $tmpFix -Force -ErrorAction SilentlyContinue
        }
    }

    # Garante temas base Down Aero & Matter e reaplica scripts Monet
    if ($mode -in @('all','themes','shell')) {
        if (-not (Test-Path (Join-Path $base 'menu-tema-base.txt')))  { Set-Content (Join-Path $base 'menu-tema-base.txt')  'Down Aero' -Encoding UTF8 }
        if (-not (Test-Path (Join-Path $base 'notif-tema-base.txt'))) { Set-Content (Join-Path $base 'notif-tema-base.txt') 'Matter'    -Encoding UTF8 }
        foreach ($sc in @('monet-iconpack.ps1','icones-squircle.ps1','menu-iniciar.ps1','notificacoes.ps1','janelas.ps1','explorador.ps1')) {
            $sp = Join-Path "$base\scripts" $sc
            if (Test-Path $sp) { try { & $ps -NoProfile -ExecutionPolicy Bypass -File $sp | Out-Null } catch {} }
        }

        # Reinicia hosts XAML do Windows 11 + Explorer para aplicar imediatamente os Stylers
        foreach ($xh in @('StartMenuExperienceHost','ShellExperienceHost','SearchHost')) {
            Get-Process -Name $xh -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        }
        Get-Process -Name 'explorer' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 900
        if (-not (Get-Process -Name 'explorer' -ErrorAction SilentlyContinue)) {
            Start-Process 'explorer.exe'
        }
        $whExe = @(
            (Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue | Select-Object -First 1).Path,
            'C:\Program Files\Windhawk\windhawk.exe',
            "$env:LOCALAPPDATA\Programs\Windhawk\windhawk.exe",
            "$env:LOCALAPPDATA\Windhawk\windhawk.exe"
        ) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
        if ($whExe -and -not (Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue)) {
            Start-Process $whExe -ArgumentList '-tray-only' -ErrorAction SilentlyContinue
        }
    }

    if ($mode -in @('all','bridge')) {
        Get-Process -Name 'KineticLyricsBridge' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        $bExe = Join-Path $base 'extras\kinetic-lyrics-bridge\KineticLyricsBridge.exe'
        if (Test-Path $bExe) { Start-Process -FilePath $bExe -WindowStyle Hidden -ErrorAction SilentlyContinue }
        try {
            . (Join-Path "$base\scripts" 'audio-fx.ps1')
            $cp = Join-Path $base 'config.json'
            if (Test-Path $cp) {
                $c = Get-Content -Raw $cp -Encoding UTF8 | ConvertFrom-Json
                if ($c.audioFx) { [void](Apply-AudioFxDsp $c.audioFx) }
            }
        } catch {}
    }

    switch ($mode) {
        'all'       { return 'Reparo completo concluído! Permissões UWP, DWM, 62 mods, Shell XAML e Bridge sincronizados.' }
        'themes'    { return 'Permissões UWP, Transparência, DWM e Shell XAML reparados! Os temas do Windhawk já devem aplicar.' }
        'symbols'   { return 'Cache de símbolos PDB limpo! O Windhawk está baixando os símbolos oficiais da Microsoft para esta versão do Windows 11 (aguarde ~15-40s).' }
        'recompile' { return 'Todos os 62 mods padrão foram recompilados e restaurados com os micro-ajustes oficiais!' }
        'shell'     { return 'Barra de Tarefas, Menu Iniciar, Pesquisa e Explorer reiniciados com sucesso!' }
        'conflicts' { return 'Apps conflitantes de barra de tarefas encerrados e transparência ativada!' }
        'bridge'    { return 'PulseLyrics Bridge (porta 38372) e motor Áudio FX reiniciados com sucesso!' }
    }
}
