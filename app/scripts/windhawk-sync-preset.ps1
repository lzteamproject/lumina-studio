#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Baixa, compila (64-bit e 32-bit em paralelo multi-core), registra e aplica as configurações
    exatas de todos os 62 mods do perfil padrão do Lumina Studio no Windhawk (padrão ou portátil).
    Oculta automaticamente qualquer janela preta do PowerShell e reporta progresso em tempo real.
#>
param(
    [string]$BaseDir = 'C:\ProgramData\MonetIconPack',
    [switch]$NoGui,
    [switch]$ForceRecompile
)

# Oculta imediatamente o console preto do PowerShell quando chamado via UAC (-Verb RunAs)
try {
    Add-Type -Name WinConsoleHide -Namespace Lumina -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow(); [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);' -ErrorAction SilentlyContinue
    $cw = [Lumina.WinConsoleHide]::GetConsoleWindow()
    if ($cw -ne [IntPtr]::Zero) { [void][Lumina.WinConsoleHide]::ShowWindow($cw, 0) }
} catch {}

$ErrorActionPreference = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$cacheDir = Join-Path $BaseDir 'cache'
New-Item -ItemType Directory -Force $cacheDir | Out-Null
$progFile = Join-Path $cacheDir 'wh-sync-progress.txt'
$resFile  = Join-Path $cacheDir 'wh-sync-result.txt'
$logFile  = Join-Path $cacheDir 'wh-sync.log'

function Set-SyncProg([int]$pct, [string]$msg) {
    try { [IO.File]::WriteAllText($progFile, "$pct|$msg", [Text.UTF8Encoding]::new($false)) } catch {}
}
function Write-SyncLog([string]$msg) {
    try { Add-Content -Path $logFile -Value ("{0:HH:mm:ss}  {1}" -f (Get-Date), $msg) -Encoding UTF8 } catch {}
}

Remove-Item $resFile -Force -ErrorAction SilentlyContinue
Set-SyncProg 4 'Verificando catálogo de mods padrão…'
Write-SyncLog '=== Iniciando windhawk-sync-preset ==='

# 1. Garante mods-curados.json (usa local ou baixa automaticamente do GitHub oficial se faltar!)
$curatedJson = Join-Path $BaseDir 'windhawk\mods-curados.json'
if (-not (Test-Path $curatedJson) -or (Get-Item $curatedJson).Length -lt 1000) {
    try {
        Set-SyncProg 6 'Baixando perfil oficial de 62 mods do GitHub…'
        New-Item -ItemType Directory -Force (Split-Path $curatedJson) | Out-Null
        $wc0 = New-Object System.Net.WebClient
        $wc0.Headers.Add('User-Agent', 'LuminaStudio/1.1.0')
        $wc0.DownloadFile('https://raw.githubusercontent.com/lzteamproject/lumina-studio/main/windhawk/mods-curados.json', $curatedJson)
        $wc0.Dispose()
    } catch {
        Write-SyncLog "Falha ao baixar mods-curados.json: $($_.Exception.Message)"
    }
}
if (-not (Test-Path $curatedJson)) {
    [IO.File]::WriteAllText($resFile, 'ERR:Arquivo mods-curados.json não encontrado.', [Text.UTF8Encoding]::new($false))
    exit 1
}

function Get-WingetExe {
    $w = (Get-Command winget -ErrorAction SilentlyContinue).Source
    if ($w) { return $w }
    $resolved = Get-ChildItem "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($resolved) { return $resolved.FullName }
    return $null
}

# 2. Localiza Windhawk (instalação padrão em Program Files ou portátil via processo/LocalAppData)
function Find-WindhawkInstall {
    $cands = @()
    $rp = Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($rp -and $rp.Path) { $cands += (Split-Path $rp.Path) }
    foreach ($uk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Windhawk', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Windhawk', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Windhawk')) {
        $il = (Get-ItemProperty $uk -Name InstallLocation -ErrorAction SilentlyContinue).InstallLocation
        if ($il) { $cands += $il.Trim('"') }
    }
    $cands += @(
        'C:\Program Files\Windhawk',
        'C:\Program Files (x86)\Windhawk',
        "$env:LOCALAPPDATA\Programs\Windhawk",
        "$env:LOCALAPPDATA\Windhawk"
    )
    foreach ($dir in ($cands | Select-Object -Unique)) {
        if ($dir -and (Test-Path (Join-Path $dir 'Compiler\bin\clang++.exe'))) { return $dir }
    }
    return $null
}

$whRoot = Find-WindhawkInstall
if (-not $whRoot) {
    Set-SyncProg 8 'Instalando Windhawk…'
    $winget = Get-WingetExe
    if ($winget) {
        & $winget install --id RamenSoftware.Windhawk -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
    }
    $whRoot = Find-WindhawkInstall
}
if (-not $whRoot) {
    Set-SyncProg 10 'Baixando instalador oficial do Windhawk…'
    try {
        $whSetup = Join-Path $cacheDir 'windhawk_setup.exe'
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'LuminaStudio/1.1.0')
        $wc.DownloadFile('https://ramensoftware.com/downloads/windhawk_setup.exe', $whSetup)
        $wc.Dispose()
        if ((Test-Path $whSetup) -and (Get-Item $whSetup).Length -gt 1MB) {
            Start-Process -FilePath $whSetup -ArgumentList '/S' -Wait
        }
    } catch { Write-SyncLog "Erro download Windhawk: $($_.Exception.Message)" }
    $whRoot = Find-WindhawkInstall
}

if (-not $whRoot) {
    [IO.File]::WriteAllText($resFile, 'ERR:Compilador do Windhawk não encontrado. Instale o Windhawk e tente novamente.', [Text.UTF8Encoding]::new($false))
    exit 1
}

$whExe = Join-Path $whRoot 'windhawk.exe'
$clang = Join-Path $whRoot 'Compiler\bin\clang++.exe'
$engVerDir = Get-ChildItem (Join-Path $whRoot 'Engine') -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
if (-not $engVerDir) {
    [IO.File]::WriteAllText($resFile, 'ERR:Pasta Engine do Windhawk não encontrada.', [Text.UTF8Encoding]::new($false))
    exit 1
}
$lib64 = Join-Path $engVerDir.FullName '64\windhawk.lib'
$lib32 = Join-Path $engVerDir.FullName '32\windhawk.lib'

# Detecta pasta de dados e registro do Windhawk via windhawk.ini (suporta padrão e portátil!)
$appDataRoot = 'C:\ProgramData\Windhawk'
$regRoot     = 'HKLM:\SOFTWARE\Windhawk'
$iniFile     = Join-Path $whRoot 'windhawk.ini'
if (Test-Path $iniFile) {
    try {
        $iniRaw = Get-Content -Raw $iniFile -Encoding UTF8
        if ($iniRaw -match '(?m)^AppDataPath=(.+)$') {
            $ad = [Environment]::ExpandEnvironmentVariables($Matches[1].Trim())
            if (-not [IO.Path]::IsPathRooted($ad)) { $ad = [IO.Path]::GetFullPath((Join-Path $whRoot $ad)) }
            if ($ad) { $appDataRoot = $ad }
        }
        if ($iniRaw -match '(?m)^RegistryKey=(.+)$') {
            $rk = $Matches[1].Trim() -replace '^HKEY_CURRENT_USER', 'HKCU:' -replace '^HKCU\\', 'HKCU:\' -replace '^HKEY_LOCAL_MACHINE', 'HKLM:' -replace '^HKLM\\', 'HKLM:\'
            if ($rk -match '^HK(CU|LM):') { $regRoot = $rk }
        }
    } catch {}
}

$srcDir   = Join-Path $appDataRoot 'ModsSource'
$dll64Dir = Join-Path $appDataRoot 'Engine\Mods\64'
$dll32Dir = Join-Path $appDataRoot 'Engine\Mods\32'
New-Item -ItemType Directory -Force $srcDir, $dll64Dir, $dll32Dir | Out-Null

$modsRoot    = Join-Path $regRoot 'Engine\Mods'
$engSettings = Join-Path $regRoot 'Engine\Settings'
if (-not (Test-Path $modsRoot))    { New-Item -Path $modsRoot -Force | Out-Null }
if (-not (Test-Path $engSettings)) { New-Item -Path $engSettings -Force | Out-Null }

Write-SyncLog "Windhawk detectado: Root=$whRoot | Data=$appDataRoot | Reg=$regRoot"

$mods = @(Get-Content -Raw $curatedJson -Encoding UTF8 | ConvertFrom-Json)

# 3. Identifica quais mods precisam ser baixados e compilados
$toCompile = New-Object System.Collections.Generic.List[object]
foreach ($m in $mods) {
    $id = "$($m.id)".Trim()
    if (-not $id) { continue }
    $mp = Join-Path $modsRoot $id
    $needBuild = $true
    if (-not $ForceRecompile -and (Test-Path $mp)) {
        $existingDll = (Get-ItemProperty $mp -Name LibraryFileName -ErrorAction SilentlyContinue).LibraryFileName
        if ($existingDll -and (Test-Path (Join-Path $dll64Dir $existingDll))) {
            $needBuild = $false
        }
    }
    if ($needBuild) { $toCompile.Add($m) }
}

Write-SyncLog "Total no preset: $($mods.Count) | Faltando compilar: $($toCompile.Count)"

# 4. Compila em paralelo multi-core (com escape \" correto para o clang++ no PS 5.1 e PATH do Compiler\bin!)
$compiledResults = @{}
$failedCount = 0
if ($toCompile.Count -gt 0) {
    $win = $null; $pBar = $null; $lblStatus = $null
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
            $lblStatus.Text = "Baixando e compilando $($toCompile.Count) mods oficiais..."; $lblStatus.FontSize = 12.5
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
        $env:PATH = "$(Split-Path $clang);$env:PATH"
        $srcPath = Join-Path $srcDir "$modId.wh.cpp"
        try {
            if (-not (Test-Path $srcPath) -or (Get-Item $srcPath).Length -lt 100) {
                $wc = New-Object System.Net.WebClient
                $wc.Headers.Add('User-Agent', 'LuminaStudio/1.1.0')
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
                '-DWH_MOD', "-DWH_MOD_ID=L\`"$modId\`"", "-DWH_MOD_VERSION=L\`"$ver\`"",
                '-include', 'windhawk_api.h',
                '-Wno-pragma-pack', '-Wno-pragma-system-header-outside-header',
                '-O2', '-shared', $srcPath, '-x', 'none', $lib64, '-o', $dll64Path
            ) + $extra

            $err64 = & $clang @cArgs64 2>&1
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path $dll64Path)) {
                return [pscustomobject]@{ Ok = $false; Id = $modId; Error = ($err64 | Select-Object -First 3) -join ' ' }
            }

            $need32 = ([string]::IsNullOrWhiteSpace($arch) -or ($arch -split '\s+' -contains 'x86'))
            if ($need32 -and (Test-Path $lib32)) {
                $dll32Path = Join-Path $dll32Dir $dllName
                $cArgs32 = @(
                    '-x', 'c++', '-std=c++23', '-target', 'i686-w64-mingw32',
                    '-DUNICODE', '-D_UNICODE', '-DWINVER=0x0A00', '-D_WIN32_WINNT=0x0A00',
                    '-D_WIN32_IE=0x0A00', '-DNTDDI_VERSION=0x0A000008', '-D__USE_MINGW_ANSI_STDIO=0',
                    '-DWH_MOD', "-DWH_MOD_ID=L\`"$modId\`"", "-DWH_MOD_VERSION=L\`"$ver\`"",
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
                $pct = [int](10 + (78.0 * $doneCount / $jobs.Count))
                Set-SyncProg $pct "Mod $doneCount/$($jobs.Count)"
                try {
                    $res = $j.PS.EndInvoke($j.Handle) | Select-Object -First 1
                    if ($res -and $res.Ok) {
                        $compiledResults[$j.Id] = $res
                        Write-SyncLog "OK: $($j.Id) -> $($res.DllName)"
                    } else {
                        $failedCount++
                        Write-SyncLog "FALHA: $($j.Id) -> $($res.Error)"
                    }
                } catch {
                    $failedCount++
                    Write-SyncLog "EXCECAO: $($j.Id) -> $($_.Exception.Message)"
                }
                $j.PS.Dispose()
                if ($win) {
                    $pBar.Value = $doneCount
                    $lblStatus.Text = "Instalado ($doneCount de $($jobs.Count)): $($j.Id)"
                    [System.Windows.Forms.Application]::DoEvents()
                }
            }
        }
        if ($win) { [System.Windows.Forms.Application]::DoEvents() }
        Start-Sleep -Milliseconds 85
    }
    $pool.Close(); $pool.Dispose()
}

Set-SyncProg 90 'Aplicando micro-ajustes…'

# 5. Aplica registro + estado ativo/inativo + TODAS as Settings dos 62 mods!
$now = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$appliedCount = 0
foreach ($m in $mods) {
    $id = "$($m.id)".Trim()
    if (-not $id) { continue }
    $mp = Join-Path $modsRoot $id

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
        $appliedCount++
        $disInt = if ($m.disabled -eq $true) { 1 } else { 0 }
        Set-ItemProperty -Path $mp -Name Disabled           -Value $disInt -Type DWord
        Set-ItemProperty -Path $mp -Name SettingsChangeTime -Value $now -Type DWord

        $setKey = Join-Path $mp 'Settings'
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

# 6. Configura Engine Global (Include dwm.exe + Exclusões) + Permissões UWP
Set-SyncProg 96 'Ativando temas…'
try {
    & icacls.exe $BaseDir /grant '*S-1-5-32-545:(OI)(CI)M' /grant '*S-1-15-2-1:(OI)(CI)(RX)' /grant '*S-1-15-2-2:(OI)(CI)(RX)' /T /Q | Out-Null
    if (Test-Path $appDataRoot) {
        & icacls.exe $appDataRoot /grant '*S-1-15-2-1:(OI)(CI)(RX)' /grant '*S-1-15-2-2:(OI)(CI)(RX)' /T /Q | Out-Null
    }
    $curInc = (Get-ItemProperty $engSettings -Name Include -ErrorAction SilentlyContinue).Include
    if (-not $curInc -or $curInc -notmatch 'dwm\.exe') {
        $newInc = if ($curInc) { "$curInc|dwm.exe" } else { 'dwm.exe' }
        Set-ItemProperty -Path $engSettings -Name Include -Value $newInc -Type String
    }
    $curExc = (Get-ItemProperty $engSettings -Name Exclude -ErrorAction SilentlyContinue).Exclude
    if (-not $curExc) {
        $defExc = 'wallpaper32.exe|wallpaper64.exe|webwallpaper32.exe|webwallpaper64.exe|ui32.exe|launcher.exe|KineticLyricsBridge.exe|obs64.exe|EasyAntiCheat.exe|EasyAntiCheat_EOS.exe|BEService.exe|vgc.exe|vgtray.exe'
        Set-ItemProperty -Path $engSettings -Name Exclude -Value $defExc -Type String
    }
} catch {}

# 7. Inicia / Reinicia o Windhawk + Shell XAML
try {
    $svc = Get-Service -Name 'Windhawk' -ErrorAction SilentlyContinue
    if ($svc) {
        if ($svc.Status -eq 'Running') { Restart-Service -Name 'Windhawk' -Force -ErrorAction SilentlyContinue }
        else { Start-Service -Name 'Windhawk' -ErrorAction SilentlyContinue }
    } elseif (Test-Path $whExe) {
        Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 400
        Start-Process -FilePath $whExe -ArgumentList '-tray-only' -ErrorAction SilentlyContinue
    }
    if ((Test-Path $whExe) -and -not (Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath $whExe -ArgumentList '-tray-only' -ErrorAction SilentlyContinue
    }
    foreach ($xh in @('StartMenuExperienceHost','ShellExperienceHost','SearchHost')) {
        Get-Process -Name $xh -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }
} catch {}

if ($win) { try { $win.Close() } catch {} }
Set-SyncProg 100 'Concluído ✓'
[IO.File]::WriteAllText($resFile, "OK:$appliedCount|$failedCount", [Text.UTF8Encoding]::new($false))
Write-SyncLog "Concluído! Aplicados=$appliedCount | Falhas=$failedCount"
