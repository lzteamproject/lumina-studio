<#
.SYNOPSIS
    Conecta no GitHub, cria o repositório público e publica a Release v1.0.0 com o instalador .exe.
#>
param(
    [string]$RepoName = 'lumina-studio',
    [string]$Version  = 'v1.0.0'
)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$git = (Get-Command git -ErrorAction SilentlyContinue).Source
if (-not $git) { $git = 'C:\Program Files\Git\cmd\git.exe' }

$gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
if (-not $gh) {
    $gh = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter 'gh.exe' -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $gh) { throw 'GitHub CLI (gh.exe) não encontrado.' }

# 1. Login no GitHub (abre o navegador se ainda não estiver logado)
& $gh auth status 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host 'Abrindo login do GitHub no navegador...'
    & $gh auth login --hostname github.com --git-protocol https --web
    if ($LASTEXITCODE -ne 0) { throw 'Login no GitHub cancelado ou falhou.' }
}

# 2. Configura nome/e-mail real da conta GitHub no Git local
$ghUser = (& $gh api user --jq '.login').Trim()
if ($ghUser) {
    & $git config user.name $ghUser
    & $git config user.email "$ghUser@users.noreply.github.com"
}

# 3. Garante que o .exe está compilado
$exe = Get-ChildItem (Join-Path $PSScriptRoot 'dist') -Filter '*.exe' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $exe) {
    powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'build.ps1')
    $exe = Get-ChildItem (Join-Path $PSScriptRoot 'dist') -Filter '*.exe' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
}

# 4. Cria repositório público e faz push
$remotes = @(& $git remote 2>$null)
$hasOrigin = ($remotes -contains 'origin')
if (-not $hasOrigin) {
    Write-Host "Criando repositório público '$RepoName' no GitHub..."
    & $gh repo create $RepoName --public --source . --remote origin --description "Lumina Studio — Suite Material You 3 (Monet) para Windows 11 com instalador 1-clique, Windhawk Hub com previews oficiais, Áudio FX, Assistência e PulseLyrics." --push
} else {
    & $git push -u origin main
}

# 5. Publica Release v1.0.0 com o instalador .exe + extensão oficial .zip + SHA256SUMS.txt anexados
$extZip = Get-ChildItem (Join-Path $PSScriptRoot 'dist') -Filter 'PulseLyrics-YTM-Extension-*.zip' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
$shaTxt = Join-Path $PSScriptRoot 'dist\SHA256SUMS.txt'
$assets = @($exe.FullName)
if ($extZip) { $assets += $extZip.FullName }
if (Test-Path $shaTxt) { $assets += $shaTxt }
Write-Host "Publicando Release $Version com $($assets.Count) arquivo(s)..."
& $gh release create $Version @assets `
    --title "Lumina Studio $Version (by lzteamproject)" `
    --notes "Instalador oficial 1-clique do Lumina Studio por lzteamproject — Engine Monet (Material You 3), Windhawk Hub com previews oficiais e Catálogo integrado, PulseLyrics + Extensão YouTube Music oficial (.zip), Áudio FX e Microsoft PC Manager. Inclui SHA256SUMS.txt para verificação de autenticidade."

Write-Host "`nTudo publicado! Abra seu repositório:"
& $gh repo view --web
