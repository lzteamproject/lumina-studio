# Cursores e fontes personalizados (usado pelo app "Papel de parede e estilo").
# Cursores: aceita .zip/.rar/.7z/pasta/.inf no formato do VSThemes ([install].inf) e também pacotes só com .cur/.ani.
#  O .inf NÃO é executado: só lemos quais arquivos vão em cada cursor (ignora qualquer outra linha, ex.: RunOnce).
#  Instala em C:\ProgramData\MonetIconPack\cursores\<nome> (sem precisar de administrador) e registra o esquema
#  em Configurações do mouse > Ponteiros.
# Fontes: instala .ttf/.otf (soltos ou em .zip) para o usuário na hora; a troca da fonte do sistema é feita
#  pelo script fonte.ps1 (administrador) chamado pelo vigia.

$script:CurDir = 'C:\ProgramData\MonetIconPack\cursores'
# ordem do valor em HKCU\Control Panel\Cursors\Schemes
$script:CurRoles = 'Arrow', 'Help', 'AppStarting', 'Wait', 'Crosshair', 'IBeam', 'NWPen', 'No', 'SizeNS', 'SizeWE',
                   'SizeNWSE', 'SizeNESW', 'SizeAll', 'UpArrow', 'Hand', 'Pin', 'Person'
$script:CurHints = [ordered]@{
    AppStarting = 'working|appstarting|work|background|busy_?bg|progress'
    Wait        = 'busy|wait|loading|load'
    Help        = 'help|question'
    Crosshair   = 'cross|precision|precise'
    IBeam       = '^text$|ibeam|beam|^text[^_a]|select_?text'
    NWPen       = 'handwrit|pen|write'
    No          = 'unavail|^no$|forbid|not_?allowed|block'
    SizeNS      = 'vert|^ns|size_?ns|resize_?v'
    SizeWE      = 'horz|horiz|^we|size_?we|resize_?h'
    SizeNWSE    = 'dgn1|nwse|diag.?1'
    SizeNESW    = 'dgn2|nesw|diag.?2'
    SizeAll     = 'move|sizeall|size_?all'
    UpArrow     = 'alternate|alt_?select|up_?arrow|^up'
    Hand        = 'link|hand'
    Pin         = 'pin|loc'
    Person      = 'person'
    Arrow       = 'arrow|normal|pointer|default|cursor'
}

Add-Type -Namespace MonetCur -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint a, uint b, System.IntPtr c, uint d);' -ErrorAction SilentlyContinue

function Expand-Pack($path) {
    # devolve uma pasta com o conteúdo do pacote
    if (Test-Path -LiteralPath $path -PathType Container) { return $path }
    $ext = [IO.Path]::GetExtension($path).ToLower()
    if ($ext -eq '.inf' -or $ext -eq '.cur' -or $ext -eq '.ani') { return (Split-Path $path) }
    $tmp = Join-Path $env:TEMP ("monet-pack-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Force $tmp | Out-Null
    if ($ext -eq '.zip') {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($path, $tmp)
    } else {
        # .rar/.7z: o tar do Windows 11 (libarchive) abre esses formatos
        $p = Start-Process "$env:WINDIR\System32\tar.exe" -ArgumentList '-xf', "`"$path`"", '-C', "`"$tmp`"" -Wait -PassThru -WindowStyle Hidden
        if ($p.ExitCode -ne 0) { throw "Não consegui abrir '$([IO.Path]::GetFileName($path))'. Extraia o arquivo e escolha a pasta." }
    }
    $tmp
}

function Split-InfLine($line) {
    # separa por vírgula respeitando aspas
    $out = @(); $cur = ''; $q = $false
    foreach ($ch in $line.ToCharArray()) {
        if ($ch -eq '"') { $q = -not $q; continue }
        if ($ch -eq ',' -and -not $q) { $out += $cur.Trim(); $cur = ''; continue }
        $cur += $ch
    }
    $out + $cur.Trim()
}

function Read-CursorInf($inf) {
    # lê nome e arquivo de cada cursor de um install.inf; devolve @{ name; map = @{ role = filename } } ou $null
    $lines = [IO.File]::ReadAllLines($inf, [Text.Encoding]::Default) | ForEach-Object { ($_ -replace '^\s*;.*$', '').Trim() } | Where-Object { $_ }
    $strings = @{}; $sec = ''
    foreach ($l in $lines) {
        if ($l -match '^\[(.+)\]$') { $sec = $Matches[1].ToLower(); continue }
        if ($sec -eq 'strings' -and $l -match '^([^=]+?)\s*=\s*(.*)$') { $strings[$Matches[1].Trim().ToLower()] = $Matches[2].Trim().Trim('"') }
    }
    $expand = {
        param($s)
        for ($i = 0; $i -lt 5; $i++) {
            foreach ($k in $strings.Keys) { $s = [regex]::Replace($s, [regex]::Escape("%$k%"), $strings[$k].Replace('$', '$$'), 'IgnoreCase') }
        }
        [regex]::Replace($s, '%\d+%\\?', '')      # %10% = pasta do Windows: só interessa o nome do arquivo
    }
    $map = @{}; $name = $null
    foreach ($l in $lines) {
        if ($l -notmatch '^HKCU\s*,') { continue }
        $f = Split-InfLine $l
        if ($f.Count -lt 3) { continue }
        $sub = (& $expand $f[1]).Trim('\')
        if ($sub -ieq 'Control Panel\Cursors\Schemes' -and $f.Count -ge 5) {
            $name = & $expand $f[2]
            $vals = (& $expand ($f[4..($f.Count - 1)] -join ',')) -split ','
            for ($i = 0; $i -lt [math]::Min($vals.Count, $script:CurRoles.Count); $i++) {
                $v = $vals[$i].Trim(); if ($v -and $v -notmatch '%') { $map[$script:CurRoles[$i]] = [IO.Path]::GetFileName($v) }
            }
        } elseif ($sub -ieq 'Control Panel\Cursors' -and $f.Count -ge 5) {
            $role = & $expand $f[2]
            $v = (& $expand $f[4]).Trim()
            if (-not $role) { if (-not $name) { $name = $v }; continue }      # valor padrão = nome do esquema
            $r = $script:CurRoles | Where-Object { $_ -ieq $role } | Select-Object -First 1
            if ($r -and $v -and $v -notmatch '%') { $map[$r] = [IO.Path]::GetFileName($v) }
        }
    }
    if (-not $name) { $name = $strings['scheme_name'] }
    if ($map.Count -eq 0) { return $null }
    @{ name = $name; map = $map }
}

function Guess-CursorMap($files) {
    # pacote sem .inf: adivinha pelo nome do arquivo
    $map = @{}
    foreach ($f in $files) {
        $b = $f.BaseName.ToLower() -replace '^\d+[\s._-]*', ''
        foreach ($r in $script:CurHints.Keys) { if (-not $map.ContainsKey($r) -and $b -match $script:CurHints[$r]) { $map[$r] = $f.Name; break } }
    }
    if (-not $map.ContainsKey('Wait') -and $map.ContainsKey('AppStarting')) { $map['Wait'] = $map['AppStarting'] }
    if (-not $map.ContainsKey('AppStarting') -and $map.ContainsKey('Wait')) { $map['AppStarting'] = $map['Wait'] }
    $map
}

function Install-CursorPack($path) {
    $src = Expand-Pack $path
    $files = @(Get-ChildItem -LiteralPath $src -Recurse -File | Where-Object { $_.Extension -in '.cur', '.ani' })
    if ($files.Count -eq 0) { throw 'Nenhum arquivo de cursor (.cur/.ani) encontrado no pacote.' }
    $info = $null
    foreach ($inf in Get-ChildItem -LiteralPath $src -Recurse -Filter *.inf -File) { $info = Read-CursorInf $inf.FullName; if ($info) { $srcDir = $inf.DirectoryName; break } }
    if (-not $info) { $info = @{ name = $null; map = (Guess-CursorMap $files) }; $srcDir = $null }
    if (-not $info.name) { $info.name = [IO.Path]::GetFileNameWithoutExtension(($path -replace '[\\/]$', '')) -replace '_VSTHEMES-ORG$', '' -replace '_[0-9a-f]{8,}$', '' }
    $safe = ($info.name -replace '[\\/:*?"<>|\[\]]', '').Trim(); if (-not $safe) { $safe = 'Cursor' }
    $dest = Join-Path $script:CurDir $safe
    New-Item -ItemType Directory -Force $dest | Out-Null
    $paths = @{}
    foreach ($r in $info.map.Keys) {
        $fn = $info.map[$r]
        $file = $files | Where-Object { $_.Name -ieq $fn -and (-not $srcDir -or $_.DirectoryName -eq $srcDir) } | Select-Object -First 1
        if (-not $file) { $file = $files | Where-Object { $_.Name -ieq $fn } | Select-Object -First 1 }
        if ($file) { Copy-Item -LiteralPath $file.FullName (Join-Path $dest $file.Name) -Force; $paths[$r] = Join-Path $dest $file.Name }
    }
    if ($paths.Count -eq 0) { throw 'O pacote não diz qual arquivo é cada cursor.' }
    # papéis sem arquivo: mantém o que está em uso agora (igual ao instalador .inf faria)
    $cur = Get-ItemProperty 'HKCU:\Control Panel\Cursors'
    $list = foreach ($r in $script:CurRoles) { if ($paths[$r]) { $paths[$r] } else { "$($cur.$r)" } }
    if (-not (Test-Path 'HKCU:\Control Panel\Cursors\Schemes')) { New-Item 'HKCU:\Control Panel\Cursors\Schemes' | Out-Null }   # sem -Force: -Force recria a chave e apaga os outros esquemas
    Set-ItemProperty 'HKCU:\Control Panel\Cursors\Schemes' $info.name ($list -join ',')
    if ($src -like "$env:TEMP\monet-pack-*") { Remove-Item $src -Recurse -Force -ErrorAction SilentlyContinue }
    @{ name = $info.name; count = $paths.Count }
}

function Get-CursorSchemes {
    $k = Get-ItemProperty 'HKCU:\Control Panel\Cursors\Schemes' -ErrorAction SilentlyContinue
    if (-not $k) { return @() }
    @($k.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { $_.Name })
}
function Get-CurrentCursorScheme { (Get-ItemProperty 'HKCU:\Control Panel\Cursors').'(default)' }

function Set-CursorScheme($name) {
    $k = 'HKCU:\Control Panel\Cursors'
    if (-not $name) {
        # padrão do Windows: valores vazios = cursores Aero do sistema
        foreach ($r in $script:CurRoles) { Set-ItemProperty $k $r '' }
        Set-ItemProperty $k '(default)' 'Windows Default'; Set-ItemProperty $k 'Scheme Source' 2 -Type DWord
    } else {
        $vals = ((Get-ItemProperty "$k\Schemes").$name) -split ','
        for ($i = 0; $i -lt $script:CurRoles.Count; $i++) { Set-ItemProperty $k $script:CurRoles[$i] ($(if ($i -lt $vals.Count) { $vals[$i] } else { '' })) }
        Set-ItemProperty $k '(default)' $name; Set-ItemProperty $k 'Scheme Source' 1 -Type DWord
    }
    [void][MonetCur.Native]::SystemParametersInfo(0x57, 0, [IntPtr]::Zero, 3)   # SPI_SETCURSORS, salvar e avisar
}
function Remove-CursorScheme($name) {
    $vals = ((Get-ItemProperty 'HKCU:\Control Panel\Cursors\Schemes').$name) -split ','
    Remove-ItemProperty 'HKCU:\Control Panel\Cursors\Schemes' $name -ErrorAction SilentlyContinue
    $own = $vals | Where-Object { $_ -like "$script:CurDir\*" } | Select-Object -First 1
    if ($own -and (Get-CurrentCursorScheme) -ne $name) { Remove-Item (Split-Path $own) -Recurse -Force -ErrorAction SilentlyContinue }
}

# ---------------- fontes ----------------
$script:FontStage = 'C:\ProgramData\MonetIconPack\fontes'
function Install-FontFiles($path) {
    $src = if ($path -match '\.zip$') { Expand-Pack $path } else { $path }
    $files = if (Test-Path -LiteralPath $src -PathType Container) { @(Get-ChildItem -LiteralPath $src -Recurse -File | Where-Object { $_.Extension -in '.ttf', '.otf', '.ttc' }) } else { @(Get-Item -LiteralPath $src) }
    if ($files.Count -eq 0) { throw 'Nenhuma fonte (.ttf/.otf) encontrada.' }
    Add-Type -AssemblyName PresentationCore
    $userFonts = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"; New-Item -ItemType Directory -Force $userFonts, $script:FontStage | Out-Null
    $fams = @()
    foreach ($f in $files) {
        $gt = New-Object Windows.Media.GlyphTypeface ([Uri]$f.FullName)
        $fam = $gt.Win32FamilyNames[[Globalization.CultureInfo]::GetCultureInfo('en-US')]; if (-not $fam) { $fam = @($gt.Win32FamilyNames.Values)[0] }
        $face = $gt.FaceNames[[Globalization.CultureInfo]::GetCultureInfo('en-US')]
        $full = if ($face -and $face -ne 'Regular') { "$fam $face" } else { $fam }
        $kind = if ($f.Extension -ieq '.otf') { 'OpenType' } else { 'TrueType' }
        $dst = Join-Path $userFonts $f.Name; Copy-Item -LiteralPath $f.FullName $dst -Force
        Copy-Item -LiteralPath $f.FullName (Join-Path $script:FontStage $f.Name) -Force     # o script de administrador instala para todos
        if (-not (Test-Path 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts')) { New-Item 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts' | Out-Null }
        Set-ItemProperty 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts' "$full ($kind)" $dst
        $fams += $fam
    }
    if ($src -like "$env:TEMP\monet-pack-*") { Remove-Item $src -Recurse -Force -ErrorAction SilentlyContinue }
    $fams | Select-Object -Unique
}
