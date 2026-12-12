# Windhawk Hub — leitura de todos os mods, previews oficiais, temas embutidos, Modo Simples/Avançado e exclusões
# (Gravações em HKLM usam elevação padrão do Windows via windhawk-apply.ps1).

$script:WhModsReg     = 'HKLM:\SOFTWARE\Windhawk\Engine\Mods'
$script:WhEngReg      = 'HKLM:\SOFTWARE\Windhawk\Engine\Settings'
$script:WhSrcDir      = 'C:\ProgramData\Windhawk\ModsSource'
$script:WhExe         = 'C:\Program Files\Windhawk\windhawk.exe'
$script:WhActFile     = 'C:\ProgramData\MonetIconPack\cache\wh-action.json'

function Resolve-WindhawkPaths {
    # Detecta instalação padrão (Program Files + HKLM) e portátil/usuário (windhawk.ini / HKCU / LocalAppData)
    $exeCands = @()
    $runProc = Get-Process -Name 'windhawk' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($runProc -and $runProc.Path) { $exeCands += $runProc.Path }
    foreach ($uk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Windhawk', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Windhawk', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Windhawk')) {
        $il = (Get-ItemProperty $uk -Name InstallLocation -ErrorAction SilentlyContinue).InstallLocation
        if ($il) { $exeCands += (Join-Path $il.Trim('"') 'windhawk.exe') }
    }
    $exeCands += @(
        'C:\Program Files\Windhawk\windhawk.exe',
        'C:\Program Files (x86)\Windhawk\windhawk.exe',
        "$env:LOCALAPPDATA\Programs\Windhawk\windhawk.exe",
        "$env:LOCALAPPDATA\Windhawk\windhawk.exe"
    )
    $foundExe = $exeCands | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    if ($foundExe) { $script:WhExe = $foundExe }

    $iniPath = if ($foundExe) { Join-Path (Split-Path $foundExe) 'windhawk.ini' } else { 'C:\Program Files\Windhawk\windhawk.ini' }
    if (Test-Path $iniPath) {
        try {
            $iniRaw = Get-Content -Raw $iniPath -Encoding UTF8
            $whRoot = Split-Path $iniPath
            if ($iniRaw -match '(?m)^AppDataPath=(.+)$') {
                $ad = [Environment]::ExpandEnvironmentVariables($Matches[1].Trim().Trim('"'))
                if (-not [IO.Path]::IsPathRooted($ad)) { $ad = [IO.Path]::GetFullPath((Join-Path $whRoot $ad)) }
                $candSrc = Join-Path $ad 'ModsSource'
                if (Test-Path $candSrc) { $script:WhSrcDir = $candSrc }
            }
            if ($iniRaw -match '(?m)^RegistryKey=(.+)$') {
                $rk = $Matches[1].Trim() -replace '^HKEY_CURRENT_USER', 'HKCU:' -replace '^HKCU\\', 'HKCU:\' -replace '^HKEY_LOCAL_MACHINE', 'HKLM:' -replace '^HKLM\\', 'HKLM:\'
                if ($rk -match '^HK(CU|LM):') {
                    $candMods = Join-Path $rk 'Engine\Mods'
                    if (Test-Path $candMods) {
                        $script:WhModsReg = $candMods
                        $script:WhEngReg  = Join-Path $rk 'Engine\Settings'
                    }
                }
            }
        } catch {}
    }
    if (-not (Test-Path $script:WhModsReg) -and (Test-Path 'HKCU:\Software\Windhawk\Engine\Mods')) {
        $script:WhModsReg = 'HKCU:\Software\Windhawk\Engine\Mods'
        $script:WhEngReg  = 'HKCU:\Software\Windhawk\Engine\Settings'
    }
}
Resolve-WindhawkPaths

function Get-WindhawkInstalledIdsSet {
    Resolve-WindhawkPaths
    $set = @{}
    foreach ($rp in @($script:WhModsReg, 'HKLM:\SOFTWARE\Windhawk\Engine\Mods', 'HKCU:\Software\Windhawk\Engine\Mods')) {
        if ($rp -and (Test-Path $rp)) {
            Get-ChildItem $rp -ErrorAction SilentlyContinue | ForEach-Object { $set[$_.PSChildName.ToLowerInvariant()] = $true }
        }
    }
    $portIniDir = if ($script:WhSrcDir) { Join-Path (Split-Path $script:WhSrcDir) 'Engine\Mods' } else { '' }
    if ($portIniDir -and (Test-Path $portIniDir)) {
        Get-ChildItem $portIniDir -Filter '*.ini' -File -ErrorAction SilentlyContinue | ForEach-Object { $set[$_.BaseName.ToLowerInvariant()] = $true }
    }
    return $set
}

function Sync-WindhawkCatalogInstalledState($catalogItems) {
    if (-not $catalogItems) { return $false }
    $ins = Get-WindhawkInstalledIdsSet
    $changed = $false
    foreach ($it in $catalogItems) {
        if ($it -and $it.Id) {
            $nowIns = $ins.ContainsKey("$($it.Id)".ToLowerInvariant())
            if ([bool]$it.Installed -ne $nowIns) {
                $it.Installed = $nowIns
                $changed = $true
            }
        }
    }
    return $changed
}

function Get-WindhawkModMeta([string]$modId) {
    $src = Join-Path $script:WhSrcDir "$modId.wh.cpp"
    $meta = @{ Name = $modId; Desc = ''; Author = ''; PreviewUrl = '' }
    if (-not (Test-Path $src)) { return $meta }
    try {
        $sr = New-Object IO.StreamReader($src)
        try {
            $inReadme = $false
            for ($i = 0; $i -lt 160 -and -not $sr.EndOfStream; $i++) {
                $l = $sr.ReadLine()
                if (-not $inReadme) {
                    if ($l -match '^//\s*@name\s+(.+)$')            { $meta.Name   = $Matches[1].Trim() }
                    elseif ($l -match '^//\s*@description\s+(.+)$') { $meta.Desc   = $Matches[1].Trim() }
                    elseif ($l -match '^//\s*@author\s+(.+)$')      { $meta.Author = $Matches[1].Trim() }
                    elseif ($l -match '==WindhawkModReadme==')      { $inReadme = $true }
                } else {
                    if ($l -match '==/WindhawkModReadme==') { break }
                    if (-not $meta.PreviewUrl) {
                        $im = [regex]::Match($l, '!\[[^\]]*\]\((https://[^)\s]+\.(?:png|jpg|jpeg|webp))\)', 'IgnoreCase')
                        if ($im.Success) { $meta.PreviewUrl = $im.Groups[1].Value.Trim() }
                    }
                }
            }
        } finally { $sr.Close() }
    } catch {}
    return $meta
}

function Get-WindhawkModsList {
    if (-not (Test-Path $script:WhModsReg)) { return @() }
    @(Get-ChildItem $script:WhModsReg -ErrorAction SilentlyContinue | Sort-Object PSChildName | ForEach-Object {
        $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        $id = $_.PSChildName
        $meta = Get-WindhawkModMeta $id
        [pscustomobject]@{
            Id         = $id
            Name       = $meta.Name
            Desc       = $meta.Desc
            Author     = $meta.Author
            PreviewUrl = $meta.PreviewUrl
            Enabled    = ($p.Disabled -ne 1)
            Version    = if ($p.Version) { "$($p.Version)" } else { '' }
            Include    = if ($p.Include) { "$($p.Include)" } else { '' }
        }
    })
}

function Get-WindhawkStylerMods {
    $friendly = @{
        'windows-11-taskbar-styler'             = 'Barra de Tarefas'
        'windows-11-start-menu-styler'          = 'Menu Iniciar / Pesquisa'
        'windows-11-notification-center-styler' = 'Notificações'
        'windows-11-settings-styler'            = 'Configurações'
        'windows-11-file-explorer-styler'       = 'Explorador de Arquivos'
    }
    $out = [ordered]@{}
    foreach ($k in @('windows-11-taskbar-styler','windows-11-start-menu-styler','windows-11-notification-center-styler','windows-11-settings-styler','windows-11-file-explorer-styler')) {
        if (Test-Path (Join-Path $script:WhSrcDir "$k.wh.cpp")) { $out[$k] = $friendly[$k] }
    }
    # Inclui qualquer outro mod instalado que também tenha temas embutidos (- theme:)
    if (Test-Path $script:WhModsReg) {
        foreach ($item in (Get-ChildItem $script:WhModsReg -ErrorAction SilentlyContinue | Sort-Object PSChildName)) {
            $id = $item.PSChildName
            if ($out.Contains($id)) { continue }
            $src = Join-Path $script:WhSrcDir "$id.wh.cpp"
            if (Test-Path $src) {
                $themes = @(Get-WindhawkBuiltinThemes $id)
                if ($themes.Count -gt 1) {
                    $meta = Get-WindhawkModMeta $id
                    $out[$id] = $meta.Name
                }
            }
        }
    }
    return $out
}

function Get-WindhawkModSettings([string]$modId) {
    $sk = "$script:WhModsReg\$modId\Settings"
    if (-not (Test-Path $sk)) { return @() }
    $rk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("SOFTWARE\Windhawk\Engine\Mods\$modId\Settings")
    if (-not $rk) { return @() }
    try {
        @($rk.GetValueNames() | Where-Object { $_ -notmatch '^(controlStyles|webContentStyles|styleConstants|themeResourceVariables)\[' } | Sort-Object | ForEach-Object {
            [pscustomobject]@{
                Key   = $_
                Value = "$($rk.GetValue($_))"
                Kind  = "$($rk.GetValueKind($_))"
            }
        })
    } finally { $rk.Close() }
}

function Get-WindhawkModSimpleSettings([string]$modId) {
    # Lê o schema amigável de ==WindhawkModSettings== e mescla com os valores atuais do Registro
    $live = @{}
    foreach ($s in (Get-WindhawkModSettings $modId)) { $live[$s.Key] = $s }

    $src = Join-Path $script:WhSrcDir "$modId.wh.cpp"
    $out = New-Object System.Collections.Generic.List[object]
    if (Test-Path $src) {
        $lines = [IO.File]::ReadAllLines($src)
        $inSec = $false; $cur = $null; $inOpts = $false
        foreach ($l in $lines) {
            if (-not $inSec) { if ($l -match '==WindhawkModSettings==') { $inSec = $true }; continue }
            if ($l -match '==/WindhawkModSettings==' -or $l -match '^\*/') { break }
            if ($l -match '^- ([a-zA-Z0-9_]+):\s*(.*)$') {
                if ($cur) { $out.Add($cur) }
                $k = $Matches[1].Trim()
                $def = $Matches[2].Trim()
                $inOpts = $false
                # Ignora arrays complexos de estilo/CSS no modo simples (ficam no Modo Avançado)
                if ($k -in @('controlStyles','webContentStyles','styleConstants','themeResourceVariables','resourceVariables')) {
                    $cur = $null; continue
                }
                $type = 'string'; $kind = 'String'; $defClean = $def.Trim('"')
                if ($def -in @('true','false')) { $type = 'bool'; $kind = 'DWord'; $defClean = if ($def -eq 'true') { '1' } else { '0' } }
                elseif ($def -match '^-?\d+$') { $type = 'int'; $kind = 'DWord' }
                elseif ($def -eq '' -or $def -eq '[]') { $cur = $null; continue }
                $val = if ($live.ContainsKey($k)) { $live[$k].Value } else { $defClean }
                if ($live.ContainsKey($k)) { $kind = $live[$k].Kind }
                $cur = [pscustomobject]@{
                    Key     = $k
                    Label   = ($k -creplace '([a-z])([A-Z])','$1 $2')
                    Desc    = ''
                    Type    = $type
                    Kind    = $kind
                    Value   = "$val"
                    Options = (New-Object System.Collections.Generic.List[object])
                }
                continue
            }
            if (-not $cur) { continue }
            if ($l -match '^\s+\$name:\s*(.+)$') { $cur.Label = $Matches[1].Trim(); $inOpts = $false; continue }
            if ($l -match '^\s+\$description:\s*(.+)$') { $cur.Desc = $Matches[1].Trim(); $inOpts = $false; continue }
            if ($l -match '^\s+\$options:') { $inOpts = $true; $cur.Type = 'select'; continue }
            if ($inOpts) {
                $om = [regex]::Match($l, '^\s+-\s*"?([^":]*)"?\s*:\s*(.+)$')
                if ($om.Success) {
                    $ok = $om.Groups[1].Value.Trim(); $ol = $om.Groups[2].Value.Trim()
                    if ($ol -ne '--' -and $ok -ne '--') {
                        $cur.Options.Add([pscustomobject]@{ Key = $ok; Label = $ol })
                    }
                } elseif ($l -match '^\s+\$') { $inOpts = $false }
            }
        }
        if ($cur) { $out.Add($cur) }
    }

    # Se o mod não tiver schema YAML legível, converte chaves do registro em itens amigáveis
    if ($out.Count -eq 0) {
        foreach ($s in (Get-WindhawkModSettings $modId)) {
            $t = if ($s.Kind -eq 'DWord' -and $s.Value -in @('0','1')) { 'bool' } elseif ($s.Kind -eq 'DWord') { 'int' } else { 'string' }
            $out.Add([pscustomobject]@{
                Key = $s.Key; Label = ($s.Key -creplace '([a-z])([A-Z])','$1 $2'); Desc = ''
                Type = $t; Kind = $s.Kind; Value = $s.Value
                Options = (New-Object System.Collections.Generic.List[object])
            })
        }
    }
    return $out.ToArray()
}

function Get-WindhawkBuiltinThemes([string]$modId) {
    $src = Join-Path $script:WhSrcDir "$modId.wh.cpp"
    if (-not (Test-Path $src)) { return @() }
    $lines = [IO.File]::ReadAllLines($src)

    $previewMap = @{}
    $inReadme = $false; $lastHeading = ''
    foreach ($l in $lines) {
        if ($l -match '==WindhawkModReadme==') { $inReadme = $true; continue }
        if ($inReadme -and $l -match '==/WindhawkModReadme==') { break }
        if (-not $inReadme) { continue }
        if ($l -match '^#+\s+(.+)$') { $lastHeading = $Matches[1].Trim() }
        $imgM = [regex]::Match($l, '!\[([^\]]*)\]\((https://[^)\s]+\.(?:png|jpg|jpeg|webp))\)', 'IgnoreCase')
        if ($imgM.Success) {
            $alt = $imgM.Groups[1].Value.Trim()
            $url = $imgM.Groups[2].Value.Trim()
            if ($alt) {
                $norm = ($alt -replace '[^a-zA-Z0-9]', '').ToLowerInvariant()
                if ($norm -and -not $previewMap.ContainsKey($norm)) { $previewMap[$norm] = $url }
            }
            if ($url -match '/Themes/([^/]+)/') {
                $normDir = ($Matches[1] -replace '[^a-zA-Z0-9]', '').ToLowerInvariant()
                if ($normDir -and -not $previewMap.ContainsKey($normDir)) { $previewMap[$normDir] = $url }
            }
            if ($lastHeading) {
                $normH = ($lastHeading -replace '[^a-zA-Z0-9]', '').ToLowerInvariant()
                if ($normH -and -not $previewMap.ContainsKey($normH)) { $previewMap[$normH] = $url }
            }
        }
    }

    $s1 = $false; $s2 = $false; $s3 = $false
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($l in $lines) {
        if (-not $s1) { if ($l -match '==WindhawkModSettings==') { $s1 = $true }; continue }
        if (-not $s2) { if ($l -match '^- theme:') { $s2 = $true }; continue }
        if (-not $s3) { if ($l -match '^\s+\$options:') { $s3 = $true }; continue }
        if ($l -match '^-' -or $l -match '^\*/' -or $l -match '^\s+\$') { break }
        $lm = [regex]::Match($l, '^\s+-\s*"?([^":]*)"?\s*:\s*(.+)$')
        if ($lm.Success) {
            $key = $lm.Groups[1].Value.Trim()
            $lbl = $lm.Groups[2].Value.Trim()
            if ($lbl -eq '--' -or $key -eq '--') { continue }
            $url = ''
            if ($key) {
                $nk = ($key -replace '[^a-zA-Z0-9]', '').ToLowerInvariant()
                $nl = ($lbl -replace '[^a-zA-Z0-9]', '').ToLowerInvariant()
                if ($previewMap.ContainsKey($nk)) { $url = $previewMap[$nk] }
                elseif ($previewMap.ContainsKey($nl)) { $url = $previewMap[$nl] }
                else {
                    $baseKey = (($key -split '[\(\-]')[0] -replace '[^a-zA-Z0-9]', '').ToLowerInvariant()
                    if ($baseKey -and $previewMap.ContainsKey($baseKey)) { $url = $previewMap[$baseKey] }
                }
            }
            $list.Add([pscustomobject]@{ Key = $key; Label = $lbl; PreviewUrl = $url })
        }
    }
    return $list.ToArray()
}

function Get-WindhawkCurrentTheme([string]$modId) {
    $sk = "$script:WhModsReg\$modId\Settings"
    if (-not (Test-Path $sk)) { return '' }
    $t = (Get-ItemProperty $sk -Name theme -ErrorAction SilentlyContinue).theme
    if (-not $t -and $modId -eq 'windows-11-start-menu-styler' -and (Test-Path 'C:\ProgramData\MonetIconPack\menu-tema-base.txt')) {
        return (Get-Content 'C:\ProgramData\MonetIconPack\menu-tema-base.txt' -Raw).Trim()
    }
    if (-not $t -and $modId -eq 'windows-11-notification-center-styler' -and (Test-Path 'C:\ProgramData\MonetIconPack\notif-tema-base.txt')) {
        return (Get-Content 'C:\ProgramData\MonetIconPack\notif-tema-base.txt' -Raw).Trim()
    }
    "$t"
}

function Get-WindhawkExclusions {
    $raw = (Get-ItemProperty $script:WhEngReg -Name Exclude -ErrorAction SilentlyContinue).Exclude
    if (-not $raw) { return @() }
    @($raw -split '\|' | Where-Object { $_ -and $_.Trim() -ne '' } | Sort-Object -Unique)
}

function Invoke-WindhawkAction([hashtable]$action) {
    $resFile = 'C:\ProgramData\MonetIconPack\cache\wh-action-result.txt'
    Remove-Item $resFile -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force (Split-Path $script:WhActFile) | Out-Null
    $action | ConvertTo-Json -Depth 5 | Set-Content $script:WhActFile -Encoding UTF8
    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $applier = Join-Path $PSScriptRoot 'windhawk-apply.ps1'
    try {
        Start-Process -FilePath $ps -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$applier`"" -Verb RunAs -WindowStyle Hidden -Wait
        if (Test-Path $resFile) {
            $txt = (Get-Content $resFile -Raw -Encoding UTF8).Trim()
            $script:WhLastActionResult = $txt
            return ($txt -like 'OK*')
        }
        return $true
    } catch { return $false }
}

function Start-WindhawkActionAsync([hashtable]$action) {
    $resFile  = 'C:\ProgramData\MonetIconPack\cache\wh-action-result.txt'
    $progFile = 'C:\ProgramData\MonetIconPack\cache\wh-progress.txt'
    Remove-Item $resFile, $progFile -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force (Split-Path $script:WhActFile) | Out-Null
    $action | ConvertTo-Json -Depth 5 | Set-Content $script:WhActFile -Encoding UTF8
    Set-Content $progFile '8|Iniciando…' -Encoding UTF8
    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $applier = Join-Path $PSScriptRoot 'windhawk-apply.ps1'
    try {
        return (Start-Process -FilePath $ps -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$applier`"" -Verb RunAs -WindowStyle Hidden -PassThru)
    } catch { return $null }
}

function Get-WindhawkCatalog([switch]$ForceRefresh) {
    $cachePath = 'C:\ProgramData\MonetIconPack\cache\wh-catalog.json'
    New-Item -ItemType Directory -Force (Split-Path $cachePath) | Out-Null
    $needFetch = $ForceRefresh -or (-not (Test-Path $cachePath)) -or (((Get-Date) - (Get-Item $cachePath).LastWriteTime).TotalHours -gt 24)
    if ($needFetch) {
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri 'https://ramensoftware.github.io/windhawk-mods/catalog.json' -OutFile $cachePath -UseBasicParsing -TimeoutSec 15
        } catch {
            if (-not (Test-Path $cachePath)) { return @() }
        }
    }
    try {
        $raw = [IO.File]::ReadAllText($cachePath) | ConvertFrom-Json
        $installed = Get-WindhawkInstalledIdsSet
        $list = New-Object System.Collections.Generic.List[object]
        foreach ($prop in $raw.mods.PSObject.Properties) {
            $id = $prop.Name
            $m  = $prop.Value.metadata
            $d  = $prop.Value.details
            $list.Add([pscustomobject]@{
                Id        = $id
                Name      = if ($m.name) { "$($m.name)" } else { $id }
                Desc      = if ($m.description) { "$($m.description)" } else { '' }
                Author    = if ($m.author) { "$($m.author)" } else { '' }
                Version   = if ($m.version) { "$($m.version)" } else { '1.0' }
                Users     = if ($d.users) { [int]$d.users } else { 0 }
                Rating    = if ($d.rating) { [math]::Round(([double]$d.rating / 2.0), 1) } else { 0 }
                Installed = $installed.ContainsKey($id.ToLowerInvariant())
            })
        }
        return @($list | Sort-Object Users -Descending)
    } catch { return @() }
}

$script:WhCatDetailsCache = @{}
function Get-WindhawkCatalogModDetails([string]$modId) {
    if ($script:WhCatDetailsCache.ContainsKey($modId)) { return $script:WhCatDetailsCache[$modId] }
    $raw = ''
    $localSrc = Join-Path $script:WhSrcDir "$modId.wh.cpp"
    if (Test-Path $localSrc) {
        try { $raw = [IO.File]::ReadAllText($localSrc) } catch {}
    } else {
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $url = "https://raw.githubusercontent.com/ramensoftware/windhawk-mods/main/mods/$modId.wh.cpp"
            $raw = (Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 8).Content
        } catch {}
    }
    $preview = ''; $incs = @(); $readme = ''
    if ($raw) {
        foreach ($m in [regex]::Matches($raw, '(?m)^//\s*@include\s+(.+)$')) {
            $incs += $m.Groups[1].Value.Trim()
        }
        $rm = [regex]::Match($raw, '(?s)==WindhawkModReadme==\s*(.*?)\s*==/WindhawkModReadme==')
        if ($rm.Success) {
            $body = $rm.Groups[1].Value
            foreach ($im in [regex]::Matches($body, '!\[([^\]]*)\]\((https://[^)\s]+\.(?:png|jpg|jpeg|webp))\)', 'IgnoreCase')) {
                $alt = $im.Groups[1].Value; $u = $im.Groups[2].Value.Trim()
                if ($u -match 'ko-fi|kofi|donate|sponsor|buymeacoffee|shields\.io|badge|qr' -or $alt -match 'ko-fi|donate|sponsor|qr') { continue }
                $preview = $u; break
            }
            # Limpa markdown para exibir "Como funciona" legível para usuários leigos
            $clean = $body -replace '!\[[^\]]*\]\([^)]+\)', ''
            $clean = $clean -replace '\[([^\]]+)\]\([^)]+\)', '$1'
            $clean = $clean -replace '<[^>]+>', ''
            $clean = $clean -replace '(?m)^#+\s*', '• '
            $clean = $clean -replace '\*\*([^*]+)\*\*', '$1'
            $clean = $clean -replace '`([^`]+)`', '$1'
            $clean = ($clean -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' }) -join "`n`n"
            if ($clean.Length -gt 900) { $clean = $clean.Substring(0, 900) + '…' }
            $readme = $clean
        }
    }
    $obj = [pscustomobject]@{
        PreviewUrl = $preview
        Include    = if ($incs.Count -gt 0) { ($incs -join ', ') } else { 'Sistema / Global' }
        HowItWorks = $readme
    }
    $script:WhCatDetailsCache[$modId] = $obj
    return $obj
}

function Open-WindhawkUI {
    if (Test-Path $script:WhExe) { Start-Process $script:WhExe; return $true }
    Start-Process 'https://windhawk.net/'
    return $false
}

function Open-WindhawkCatalog {
    Start-Process 'https://windhawk.net/mods'
}
