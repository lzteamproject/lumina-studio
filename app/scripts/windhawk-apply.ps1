# Helper elevado (UAC) para aplicar alterações, instalar e desinstalar mods do Windhawk pelo Lumina Studio.
$ErrorActionPreference = 'Stop'
try {
    Add-Type -Name Win32Hide -Namespace Lumina -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow(); [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);' -ErrorAction SilentlyContinue
    $cw = [Lumina.Win32Hide]::GetConsoleWindow()
    if ($cw -ne [IntPtr]::Zero) { [void][Lumina.Win32Hide]::ShowWindow($cw, 0) }
} catch {}
$actFile  = 'C:\ProgramData\MonetIconPack\cache\wh-action.json'
$resFile  = 'C:\ProgramData\MonetIconPack\cache\wh-action-result.txt'
$progFile = 'C:\ProgramData\MonetIconPack\cache\wh-progress.txt'
function Set-WhProg([int]$pct, [string]$lbl) { try { Set-Content $progFile "$pct|$lbl" -Encoding UTF8 } catch {} }
if (-not (Test-Path $actFile)) { exit 0 }

$act = Get-Content $actFile -Raw -Encoding UTF8 | ConvertFrom-Json
$now = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

# Detecta caminhos do Windhawk (padrão Program Files/ProgramData ou portátil via windhawk.ini)
$whRoot   = 'C:\Program Files\Windhawk'
$dataDir  = 'C:\ProgramData\Windhawk'
$modsRoot = 'HKLM:\SOFTWARE\Windhawk\Engine\Mods'
$engReg   = 'HKLM:\SOFTWARE\Windhawk\Engine\Settings'
foreach ($cand in @('C:\Program Files\Windhawk', "$env:LOCALAPPDATA\Programs\Windhawk", "$env:LOCALAPPDATA\Windhawk")) {
    if (Test-Path (Join-Path $cand 'windhawk.exe')) { $whRoot = $cand; break }
}
$whProc = Get-Process windhawk -ErrorAction SilentlyContinue | Select-Object -First 1
if ($whProc -and $whProc.Path) { $whRoot = Split-Path $whProc.Path }
$iniPath = Join-Path $whRoot 'windhawk.ini'
if (Test-Path $iniPath) {
    $iniRaw = Get-Content $iniPath -Raw -ErrorAction SilentlyContinue
    $mData = [regex]::Match($iniRaw, '(?im)^\s*AppDataPath\s*=\s*(.+)$')
    $mReg  = [regex]::Match($iniRaw, '(?im)^\s*RegistryKey\s*=\s*(.+)$')
    if ($mData.Success) {
        $dp = [Environment]::ExpandEnvironmentVariables($mData.Groups[1].Value.Trim().Trim('"'))
        if (-not [IO.Path]::IsPathRooted($dp)) { $dp = [IO.Path]::GetFullPath((Join-Path $whRoot $dp)) }
        if (Test-Path $dp) { $dataDir = $dp }
    }
    if ($mReg.Success) {
        $rk = $mReg.Groups[1].Value.Trim().Trim('"') -replace '^HKEY_LOCAL_MACHINE\\','HKLM:\' -replace '^HKLM\\','HKLM:\' -replace '^HKEY_CURRENT_USER\\','HKCU:\' -replace '^HKCU\\','HKCU:\'
        if (Test-Path "$rk\Engine") {
            $modsRoot = "$rk\Engine\Mods"
            $engReg   = "$rk\Engine\Settings"
        }
    }
}

try {
    switch ("$($act.op)") {
        'toggle' {
            $mp = "$modsRoot\$($act.mod)"
            if (Test-Path $mp) {
                $dis = if ($act.enable) { 0 } else { 1 }
                Set-ItemProperty -Path $mp -Name Disabled -Value $dis -Type DWord
                Set-ItemProperty -Path $mp -Name SettingsChangeTime -Value $now -Type DWord
            }
        }
        'setTheme' {
            $mod = "$($act.mod)"; $theme = "$($act.theme)"
            $sk = "$modsRoot\$mod\Settings"
            if (Test-Path $sk) {
                Set-ItemProperty -Path $sk -Name theme -Value $theme -Type String
                Set-ItemProperty -Path "$modsRoot\$mod" -Name SettingsChangeTime -Value $now -Type DWord
                if ($mod -eq 'windows-11-start-menu-styler') { Set-Content 'C:\ProgramData\MonetIconPack\menu-tema-base.txt' $theme -Encoding UTF8 }
                if ($mod -eq 'windows-11-notification-center-styler') { Set-Content 'C:\ProgramData\MonetIconPack\notif-tema-base.txt' $theme -Encoding UTF8 }
            }
        }
        'setSetting' {
            $mod = "$($act.mod)"; $k = "$($act.key)"; $v = "$($act.value)"; $kind = "$($act.kind)"
            $sk = "$modsRoot\$mod\Settings"
            if (-not (Test-Path $sk) -and (Test-Path "$modsRoot\$mod")) { New-Item -Path $sk -Force | Out-Null }
            if (Test-Path $sk) {
                if ($kind -eq 'DWord' -and $v -match '^-?\d+$') { Set-ItemProperty -Path $sk -Name $k -Value ([int]$v) -Type DWord }
                else { Set-ItemProperty -Path $sk -Name $k -Value $v -Type String }
                Set-ItemProperty -Path "$modsRoot\$mod" -Name SettingsChangeTime -Value $now -Type DWord
            }
        }
        'addExclude' {
            $proc = "$($act.proc)".Trim()
            if ($proc) {
                $cur = (Get-ItemProperty $engReg -Name Exclude -ErrorAction SilentlyContinue).Exclude
                $arr = @(); if ($cur) { $arr = @($cur -split '\|' | Where-Object { $_ -and $_.Trim() -ne '' }) }
                $merged = @($arr + $proc | Select-Object -Unique)
                Set-ItemProperty -Path $engReg -Name Exclude -Value ($merged -join '|') -Type String
            }
        }
        'removeExclude' {
            $proc = "$($act.proc)".Trim()
            $cur = (Get-ItemProperty $engReg -Name Exclude -ErrorAction SilentlyContinue).Exclude
            if ($cur) {
                $arr = @($cur -split '\|' | Where-Object { $_ -and $_ -ne $proc })
                Set-ItemProperty -Path $engReg -Name Exclude -Value ($arr -join '|') -Type String
            }
        }
        'installMod' {
            $modId = "$($act.mod)".Trim()
            if (-not $modId -or $modId -notmatch '^[a-zA-Z0-9_-]+$') { throw 'ID de mod inválido.' }
            $srcDir = Join-Path $dataDir 'ModsSource'
            $dllDir = Join-Path $dataDir 'Engine\Mods\64'
            New-Item -ItemType Directory -Force $srcDir, $dllDir | Out-Null
            $srcPath = Join-Path $srcDir "$modId.wh.cpp"

            # 1. Baixa o código-fonte oficial .wh.cpp do repositório Windhawk
            Set-WhProg 15 'Baixando…'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $url = "https://raw.githubusercontent.com/ramensoftware/windhawk-mods/main/mods/$modId.wh.cpp"
            Invoke-WebRequest -Uri $url -OutFile $srcPath -UseBasicParsing -TimeoutSec 30

            # 2. Lê metadados (@version, @include, @exclude, @architecture, @compilerOptions)
            Set-WhProg 35 'Preparando…'
            $lines = [IO.File]::ReadAllLines($srcPath)
            $ver = '1.0'; $inc = @(); $exc = @(); $arch = ''; $compOpts = ''
            foreach ($l in $lines) {
                if ($l -match '//\s*==/WindhawkMod==') { break }
                if ($l -match '^//\s*@version\s+(.+)$')         { $ver = $Matches[1].Trim() }
                elseif ($l -match '^//\s*@include\s+(.+)$')     { $inc += $Matches[1].Trim() }
                elseif ($l -match '^//\s*@exclude\s+(.+)$')     { $exc += $Matches[1].Trim() }
                elseif ($l -match '^//\s*@architecture\s+(.+)$'){ $arch = $Matches[1].Trim() }
                elseif ($l -match '^//\s*@compilerOptions\s+(.+)$'){ $compOpts = $Matches[1].Trim() }
            }
            if ($inc.Count -eq 0) { $inc = @('*') }

            # 3. Localiza compilador clang++ e windhawk.lib da instalação do Windhawk
            $clang = Join-Path $whRoot 'Compiler\bin\clang++.exe'
            $engVerDir = Get-ChildItem (Join-Path $whRoot 'Engine') -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
            $whLib   = if ($engVerDir) { Join-Path $engVerDir.FullName '64\windhawk.lib' } else { '' }
            $whLib32 = if ($engVerDir) { Join-Path $engVerDir.FullName '32\windhawk.lib' } else { '' }
            if (-not (Test-Path $clang) -or -not (Test-Path $whLib)) {
                throw "Compilador do Windhawk não encontrado em $whRoot."
            }
            $clangBin = Split-Path $clang
            if ($env:PATH -notlike "*$clangBin*") { $env:PATH = "$clangBin;$env:PATH" }

            $rand = Get-Random -Minimum 100000 -Maximum 999999
            $dllName = "${modId}_${ver}_${rand}.dll"
            $dllPath = Join-Path $dllDir $dllName

            Set-WhProg 55 'Compilando…'
            $cArgs = @(
                '-x', 'c++', '-std=c++23', '-target', 'x86_64-w64-mingw32',
                '-DUNICODE', '-D_UNICODE', '-DWINVER=0x0A00', '-D_WIN32_WINNT=0x0A00',
                '-D_WIN32_IE=0x0A00', '-DNTDDI_VERSION=0x0A000008', '-D__USE_MINGW_ANSI_STDIO=0',
                '-DWH_MOD', "-DWH_MOD_ID=L\`"$modId\`"", "-DWH_MOD_VERSION=L\`"$ver\`"",
                '-include', 'windhawk_api.h',
                '-Wno-pragma-pack', '-Wno-pragma-system-header-outside-header',
                '-O2', '-shared', $srcPath, '-x', 'none', $whLib, '-o', $dllPath
            )
            $extra = @()
            if ($compOpts) {
                $extra = @($compOpts -split '\s+' | Where-Object { $_ })
                $cArgs += $extra
            }

            $errOut = & $clang @cArgs 2>&1
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path $dllPath)) {
                throw "Falha ao compilar mod '$modId': $(($errOut | Select-Object -First 3) -join ' ')"
            }

            # Compila também DLL 32-bit quando o mod suporta processos 32-bit
            $need32 = ([string]::IsNullOrWhiteSpace($arch) -or ($arch -split '\s+' -contains 'x86'))
            if ($need32 -and $whLib32 -and (Test-Path $whLib32)) {
                $dll32Dir = Join-Path $dataDir 'Engine\Mods\32'
                New-Item -ItemType Directory -Force $dll32Dir | Out-Null
                $dll32Path = Join-Path $dll32Dir $dllName
                $cArgs32 = @(
                    '-x', 'c++', '-std=c++23', '-target', 'i686-w64-mingw32',
                    '-DUNICODE', '-D_UNICODE', '-DWINVER=0x0A00', '-D_WIN32_WINNT=0x0A00',
                    '-D_WIN32_IE=0x0A00', '-DNTDDI_VERSION=0x0A000008', '-D__USE_MINGW_ANSI_STDIO=0',
                    '-DWH_MOD', "-DWH_MOD_ID=L\`"$modId\`"", "-DWH_MOD_VERSION=L\`"$ver\`"",
                    '-include', 'windhawk_api.h',
                    '-Wno-pragma-pack', '-Wno-pragma-system-header-outside-header',
                    '-O2', '-shared', $srcPath, '-x', 'none', $whLib32, '-o', $dll32Path
                ) + $extra
                $null = & $clang @cArgs32 2>&1
            }

            # 4. Registra o mod no Registro do Windhawk
            Set-WhProg 90 'Registrando…'
            $mp = "$modsRoot\$modId"
            New-Item -Path $mp -Force | Out-Null
            New-Item -Path "$mp\Settings" -Force | Out-Null
            Set-ItemProperty -Path $mp -Name LibraryFileName    -Value $dllName -Type String
            Set-ItemProperty -Path $mp -Name Disabled           -Value 0 -Type DWord
            Set-ItemProperty -Path $mp -Name Include            -Value ($inc -join '|') -Type String
            Set-ItemProperty -Path $mp -Name Exclude            -Value ($exc -join '|') -Type String
            if (-not [string]::IsNullOrWhiteSpace($arch)) {
                Set-ItemProperty -Path $mp -Name Architecture   -Value $arch -Type String
            }
            Set-ItemProperty -Path $mp -Name Version            -Value $ver -Type String
            Set-ItemProperty -Path $mp -Name SettingsChangeTime -Value $now -Type DWord
            Set-WhProg 100 'Instalado ✓'
            Set-Content $resFile "OK:$modId" -Encoding UTF8
        }
        'uninstallMod' {
            $modId = "$($act.mod)".Trim()
            if ($modId -and $modId -match '^[a-zA-Z0-9_-]+$') {
                $mp = "$modsRoot\$modId"
                if (Test-Path $mp) { Remove-Item -Path $mp -Recurse -Force -ErrorAction SilentlyContinue }
                Remove-Item (Join-Path $dataDir "ModsSource\$modId.wh.cpp") -Force -ErrorAction SilentlyContinue
                Get-ChildItem (Join-Path $dataDir 'Engine\Mods\64') -Filter "${modId}_*.dll" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
                Get-ChildItem (Join-Path $dataDir 'Engine\Mods\32') -Filter "${modId}_*.dll" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
                Set-Content $resFile "OK:removed:$modId" -Encoding UTF8
            }
        }
    }
    if (-not (Test-Path $resFile)) { Set-Content $resFile 'OK' -Encoding UTF8 }
} catch {
    Set-Content $resFile ("ERR:" + $_.Exception.Message) -Encoding UTF8
} finally {
    Remove-Item $actFile -Force -ErrorAction SilentlyContinue
}
