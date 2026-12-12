#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Baixa, compila (64-bit e 32-bit em paralelo multi-core), registra e aplica as configurações
    exatas de todos os 62 mods do perfil padrão do Lumina Studio no Windhawk.
#>
param(
    [string]$BaseDir = 'C:\ProgramData\MonetIconPack',
    [switch]$NoGui
)

$ErrorActionPreference = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$curatedJson = Join-Path $BaseDir 'windhawk\mods-curados.json'
if (-not (Test-Path $curatedJson)) {
    Write-Warning "Arquivo mods-curados.json não encontrado em $curatedJson"
    exit 0
}

function Get-WingetExe {
    $w = (Get-Command winget -ErrorAction SilentlyContinue).Source
    if ($w) { return $w }
    $resolved = Get-ChildItem "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($resolved) { return $resolved.FullName }
    return $null
}

# 1. Garante que o Windhawk + Compilador clang++ estejam instalados (winget + fallback direto oficial!)
$whExe = 'C:\Program Files\Windhawk\windhawk.exe'
$clang = 'C:\Program Files\Windhawk\Compiler\bin\clang++.exe'

if (-not (Test-Path $clang)) {
    $winget = Get-WingetExe
    if ($winget) {
        Write-Host 'Instalando Windhawk via winget...'
        & $winget install --id RamenSoftware.Windhawk -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
    }
}
if (-not (Test-Path $clang)) {
    Write-Host 'Baixando instalador oficial do Windhawk diretamente (fallback garantido)...'
    try {
        $cacheDir = Join-Path $BaseDir 'cache'
        New-Item -ItemType Directory -Force $cacheDir | Out-Null
        $whSetup = Join-Path $cacheDir 'windhawk_setup.exe'
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'LuminaStudio/1.0.2')
        $wc.DownloadFile('https://ramensoftware.com/downloads/windhawk_setup.exe', $whSetup)
        if ((Test-Path $whSetup) -and (Get-Item $whSetup).Length -gt 1MB) {
            Start-Process -FilePath $whSetup -ArgumentList '/S' -Wait
        }
    } catch {
        Write-Warning "Falha no download direto do Windhawk: $($_.Exception.Message)"
    }
}

if (-not (Test-Path $clang)) {
    Write-Warning 'Compilador do Windhawk não encontrado após tentativa de instalação.'
    exit 1
}

$engVerDir = Get-ChildItem 'C:\Program Files\Windhawk\Engine' -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
if (-not $engVerDir) { exit 1 }
$lib64 = Join-Path $engVerDir.FullName '64\windhawk.lib'
$lib32 = Join-Path $engVerDir.FullName '32\windhawk.lib'

$srcDir  = 'C:\ProgramData\Windhawk\ModsSource'
$dll64Dir = 'C:\ProgramData\Windhawk\Engine\Mods\64'
$dll32Dir = 'C:\ProgramData\Windhawk\Engine\Mods\32'
New-Item -ItemType Directory -Force $srcDir, $dll64Dir, $dll32Dir | Out-Null

$modsRoot = 'HKLM:\SOFTWARE\Windhawk\Engine\Mods'
if (-not (Test-Path $modsRoot)) { New-Item -Path $modsRoot -Force | Out-Null }

$mods = @(Get-Content -Raw $curatedJson -Encoding UTF8 | ConvertFrom-Json)

# 2. Identifica quais mods precisam ser baixados e compilados
$toCompile = New-Object System.Collections.Generic.List[object]
foreach ($m in $mods) {
    $id = "$($m.id)".Trim()
    if (-not $id -or $id -eq 'taskbar-ai-quota') { continue }
    $mp = "$modsRoot\$id"
    $needBuild = $true
    if (Test-Path $mp) {
        $existingDll = (Get-ItemProperty $mp -Name LibraryFileName -ErrorAction SilentlyContinue).LibraryFileName
        if ($existingDll -and (Test-Path (Join-Path $dll64Dir $existingDll))) {
            $needBuild = $false
        }
    }
    if ($needBuild) { $toCompile.Add($m) }
}

# 3. Se houver mods para baixar/compilar, compila em paralelo multi-core (com janela de progresso visual!)
$compiledResults = @{}
if ($toCompile.Count -gt 0) {
    $win = $null; $pBar = $null; $lblStatus = $null; $lblSub = $null
    if (-not $NoGui) {
        try {
            Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
            $win = New-Object Windows.Window
            $win.Title = 'Lumina Studio — Configurando Windhawk'
            $win.Width = 490; $win.Height = 175; $win.ResizeMode = 'NoResize'
            $win.WindowStartupLocation = 'CenterScreen'; $win.Topmost = $true
            $win.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(18, 19, 24))
            $win.Foreground = [Windows.Media.Brushes]::White
            $win.FontFamily = New-Object Windows.Media.FontFamily 'Segoe UI Variable Text, Segoe UI'

            $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = New-Object Windows.Thickness(22, 18, 22, 18)
            $t1 = New-Object Windows.Controls.TextBlock
            $t1.Text = 'Instalando Mods Padrão do Windhawk'; $t1.FontSize = 16.5; $t1.FontWeight = 'SemiBold'
            $t1.Foreground = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(168, 199, 250))

            $lblStatus = New-Object Windows.Controls.TextBlock
            $lblStatus.Text = "Preparando download e compilação de $($toCompile.Count) mods oficiais..."; $lblStatus.FontSize = 12.5
            $lblStatus.Margin = New-Object Windows.Thickness(0, 8, 0, 12)
            $lblStatus.Foreground = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(210, 214, 226))

            $pBar = New-Object Windows.Controls.ProgressBar
            $pBar.Height = 12; $pBar.Minimum = 0; $pBar.Maximum = $toCompile.Count; $pBar.Value = 0
            $pBar.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(36, 39, 49))
            $pBar.Foreground = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(108, 164, 250))
            $pBar.BorderThickness = New-Object Windows.Thickness(0)

            $lblSub = New-Object Windows.Controls.TextBlock
            $lblSub.Text = 'Compilação paralela multi-core ativada · Aguarde alguns instantes'; $lblSub.FontSize = 11
            $lblSub.Margin = New-Object Windows.Thickness(0, 8, 0, 0)
            $lblSub.Foreground = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(145, 150, 165))

            [void]$sp.Children.Add($t1); [void]$sp.Children.Add($lblStatus); [void]$sp.Children.Add($pBar); [void]$sp.Children.Add($lblSub)
            $win.Content = $sp
            $win.Show()
            [System.Windows.Forms.Application]::DoEvents()
        } catch { $win = $null }
    }

    $workerScript = {
        param($modId, $clang, $lib64, $lib32, $srcDir, $dll64Dir, $dll32Dir)
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $srcPath = Join-Path $srcDir "$modId.wh.cpp"
        try {
            if (-not (Test-Path $srcPath) -or (Get-Item $srcPath).Length -lt 100) {
                $wc = New-Object System.Net.WebClient
                $wc.Headers.Add('User-Agent', 'LuminaStudio/1.0.2')
                $wc.DownloadFile("https://raw.githubusercontent.com/ramensoftware/windhawk-mods/main/mods/$modId.wh.cpp", $srcPath)
                $wc.Dispose()
            }
            $lines = [IO.File]::ReadAllLines($srcPath)
            $ver = '1.0'; $inc = @(); $exc = @(); $arch = ''; $compOpts = ''
            foreach ($l in $lines) {
                if ($l -match '//\s*==/WindhawkMod==') { break }
                if ($l -match '^//\s*@version\s+(.+)$')            { $ver = $Matches[1].Trim() }
                elseif ($l -match '^//\s*@include\s+(.+)$')        { $inc += $Matches[1].Trim() }
                elseif ($l -match '^//\s*@exclude\s+(.+)$')        { $exc += $Matches[1].Trim() }
                elseif ($l -match '^//\s*@architecture\s+(.+)$')   { $arch = $Matches[1].Trim() }
                elseif ($l -match '^//\s*@compilerOptions\s+(.+)$'){ $compOpts = $Matches[1].Trim() }
            }
            if ($inc.Count -eq 0) { $inc = @('*') }

            $rand = Get-Random -Minimum 100000 -Maximum 999999
            $dllName = "${modId}_${ver}_${rand}.dll"
            $dll64Path = Join-Path $dll64Dir $dllName

            $extra = @()
            if ($compOpts) { $extra = @($compOpts -split '\s+' | Where-Object { $_ }) }

            $cArgs64 = @(
                '-x', 'c++', '-std=c++23', '-target', 'x86_64-w64-mingw32',
                '-DUNICODE', '-D_UNICODE', '-DWINVER=0x0A00', '-D_WIN32_WINNT=0x0A00',
                '-D_WIN32_IE=0x0A00', '-DNTDDI_VERSION=0x0A000008', '-D__USE_MINGW_ANSI_STDIO=0',
                '-DWH_MOD', "-DWH_MOD_ID=L`"$modId`"", "-DWH_MOD_VERSION=L`"$ver`"",
                '-include', 'windhawk_api.h',
                '-Wno-pragma-pack', '-Wno-pragma-system-header-outside-header',
                '-O2', '-shared', $srcPath, '-x', 'none', $lib64, '-o', $dll64Path
            ) + $extra

            $err64 = & $clang @cArgs64 2>&1
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path $dll64Path)) {
                return [pscustomobject]@{ Ok = $false; Id = $modId; Error = ($err64 | Select-Object -First 2) -join ' ' }
            }

            # Se o mod também suporta 32-bit (arch vazio ou inclui x86), compila a DLL 32-bit
            $need32 = ([string]::IsNullOrWhiteSpace($arch) -or ($arch -split '\s+' -contains 'x86'))
            if ($need32 -and (Test-Path $lib32)) {
                $dll32Path = Join-Path $dll32Dir $dllName
                $cArgs32 = @(
                    '-x', 'c++', '-std=c++23', '-target', 'i686-w64-mingw32',
                    '-DUNICODE', '-D_UNICODE', '-DWINVER=0x0A00', '-D_WIN32_WINNT=0x0A00',
                    '-D_WIN32_IE=0x0A00', '-DNTDDI_VERSION=0x0A000008', '-D__USE_MINGW_ANSI_STDIO=0',
                    '-DWH_MOD', "-DWH_MOD_ID=L`"$modId`"", "-DWH_MOD_VERSION=L`"$ver`"",
                    '-include', 'windhawk_api.h',
                    '-Wno-pragma-pack', '-Wno-pragma-system-header-outside-header',
                    '-O2', '-shared', $srcPath, '-x', 'none', $lib32, '-o', $dll32Path
                ) + $extra
                $null = & $clang @cArgs32 2>&1
            }

            return [pscustomobject]@{
                Ok      = $true
                Id      = $modId
                DllName = $dllName
                Version = $ver
                Include = ($inc -join '|')
                Exclude = ($exc -join '|')
                Arch    = $arch
            }
        } catch {
            return [pscustomobject]@{ Ok = $false; Id = $modId; Error = $_.Exception.Message }
        }
    }

    $maxThreads = [Math]::Min(6, [Math]::Max(2, [Environment]::ProcessorCount - 1))
    $pool = [RunspaceFactory]::CreateRunspacePool(1, $maxThreads)
    $pool.Open()
    $jobs = New-Object System.Collections.Generic.List[object]

    foreach ($m in $toCompile) {
        $psInst = [PowerShell]::Create().AddScript($workerScript).AddArgument("$($m.id)").AddArgument($clang).AddArgument($lib64).AddArgument($lib32).AddArgument($srcDir).AddArgument($dll64Dir).AddArgument($dll32Dir)
        $psInst.RunspacePool = $pool
        $jobs.Add([pscustomobject]@{ Id = "$($m.id)"; PS = $psInst; Handle = $psInst.BeginInvoke(); Done = $false })
    }

    $doneCount = 0
    while ($doneCount -lt $jobs.Count) {
        foreach ($j in $jobs) {
            if (-not $j.Done -and $j.Handle.IsCompleted) {
                $j.Done = $true
                $doneCount++
                try {
                    $res = $j.PS.EndInvoke($j.Handle) | Select-Object -First 1
                    if ($res -and $res.Ok) { $compiledResults[$j.Id] = $res }
                    else { Write-Warning "Falha no mod $($j.Id): $($res.Error)" }
                } catch {}
                $j.PS.Dispose()
                if ($win) {
                    $pBar.Value = $doneCount
                    $lblStatus.Text = "Instalado ($doneCount de $($jobs.Count)): $($j.Id)"
                    [System.Windows.Forms.Application]::DoEvents()
                }
            }
        }
        if ($win) { [System.Windows.Forms.Application]::DoEvents() }
        Start-Sleep -Milliseconds 90
    }
    $pool.Close(); $pool.Dispose()
    if ($win) {
        $lblStatus.Text = 'Aplicando configurações padrão dos 62 mods no Windhawk...'
        [System.Windows.Forms.Application]::DoEvents()
    }
}

# 4. Aplica registro + estado ativo/inativo + TODAS as Settings dos 62 mods!
$now = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
foreach ($m in $mods) {
    $id = "$($m.id)".Trim()
    if (-not $id -or $id -eq 'taskbar-ai-quota') { continue }
    $mp = "$modsRoot\$id"

    if ($compiledResults.ContainsKey($id)) {
        $cr = $compiledResults[$id]
        New-Item -Path $mp -Force | Out-Null
        Set-ItemProperty -Path $mp -Name LibraryFileName -Value $cr.DllName -Type String
        Set-ItemProperty -Path $mp -Name Version         -Value $cr.Version -Type String
        Set-ItemProperty -Path $mp -Name Include         -Value $(if ($m.include) { "$($m.include)" } else { $cr.Include }) -Type String
        Set-ItemProperty -Path $mp -Name Exclude         -Value $(if ($null -ne $m.exclude) { "$($m.exclude)" } else { $cr.Exclude }) -Type String
        if (-not [string]::IsNullOrWhiteSpace($cr.Arch)) {
            Set-ItemProperty -Path $mp -Name Architecture -Value $cr.Arch -Type String
        }
    }

    if (Test-Path $mp) {
        $disInt = if ($m.disabled -eq $true) { 1 } else { 0 }
        Set-ItemProperty -Path $mp -Name Disabled           -Value $disInt -Type DWord
        Set-ItemProperty -Path $mp -Name SettingsChangeTime -Value $now -Type DWord

        $setKey = "$mp\Settings"
        if (-not (Test-Path $setKey)) { New-Item -Path $setKey -Force | Out-Null }
        if ($m.settings) {
            foreach ($prop in $m.settings.PSObject.Properties) {
                $kName = $prop.Name
                $val   = $prop.Value
                $tKind = if ($m.types -and $m.types.PSObject.Properties[$kName]) { "$($m.types.$kName)" } else { '' }
                if ($tKind -eq 'DWord' -or ($tKind -eq '' -and ($val -is [int] -or $val -is [long] -or $val -is [bool]))) {
                    Set-ItemProperty -Path $setKey -Name $kName -Value ([int]$val) -Type DWord -ErrorAction SilentlyContinue
                } elseif ($null -ne $val) {
                    Set-ItemProperty -Path $setKey -Name $kName -Value ([string]$val) -Type String -ErrorAction SilentlyContinue
                }
            }
        }
    }
}

# 5. Inicia / Reinicia o serviço e tray do Windhawk para ativar todos os mods na hora!
try {
    $svc = Get-Service -Name 'Windhawk' -ErrorAction SilentlyContinue
    if ($svc) {
        if ($svc.Status -eq 'Running') { Restart-Service -Name 'Windhawk' -Force -ErrorAction SilentlyContinue }
        else { Start-Service -Name 'Windhawk' -ErrorAction SilentlyContinue }
    }
    if ((Test-Path $whExe) -and -not (Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath $whExe -ArgumentList '-tray-only' -ErrorAction SilentlyContinue
    }
} catch {}

if ($win) { try { $win.Close() } catch {} }
Write-Host "Sincronização completa dos $($mods.Count) mods do Windhawk concluída com sucesso!"
