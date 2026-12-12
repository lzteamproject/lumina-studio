<#
.SYNOPSIS
    Compila o instalador .exe (PapelDeParedeEstilo-Setup-v1.0.0.exe) usando Inno Setup 6.
#>
$ErrorActionPreference = 'Stop'

$isccCandidates = @(
    (Get-Command iscc -ErrorAction SilentlyContinue).Source,
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
    'C:\Program Files (x86)\Inno Setup 6\ISCC.exe',
    'C:\Program Files\Inno Setup 6\ISCC.exe'
) | Where-Object { $_ -and (Test-Path $_) }

$iscc = $isccCandidates | Select-Object -First 1
if (-not $iscc) {
    throw 'Inno Setup 6 (ISCC.exe) não encontrado. Instale com: winget install JRSoftware.InnoSetup'
}

$iss = Join-Path $PSScriptRoot 'installer\setup.iss'
Write-Host "Compilando $iss com $iscc ..."
& $iscc $iss
if ($LASTEXITCODE -ne 0) {
    throw "ISCC falhou com código $LASTEXITCODE"
}

$exe = Get-ChildItem (Join-Path $PSScriptRoot 'dist') -Filter '*.exe' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($exe) {
    $mb = [math]::Round($exe.Length / 1MB, 2)
    Write-Host "OK! Instalador gerado: $($exe.FullName) ($mb MB)"
}

# Empacota também a extensão oficial PulseLyrics YTM (.zip) para download direto via GitHub Releases
$extSrc = Join-Path $PSScriptRoot 'extras\kinetic-lyrics-bridge\extension'
$extZip = Join-Path $PSScriptRoot 'dist\PulseLyrics-YTM-Extension-v1.0.0.zip'
if (Test-Path $extSrc) {
    Remove-Item $extZip -Force -ErrorAction SilentlyContinue
    Compress-Archive -Path "$extSrc\*" -DestinationPath $extZip -CompressionLevel Optimal
    Write-Host "OK! Extensão oficial empacotada: $extZip ($([math]::Round((Get-Item $extZip).Length / 1KB, 1)) KB)"
}

# Gera arquivo oficial SHA256SUMS.txt (verificação de autenticidade lzteamproject)
$shaPath = Join-Path $PSScriptRoot 'dist\SHA256SUMS.txt'
$shaLines = @("# Lumina Studio — Checksums SHA-256 Oficiais (lzteamproject)", "# Verifique com: Get-FileHash <arquivo> -Algorithm SHA256", "")
Get-ChildItem (Join-Path $PSScriptRoot 'dist') -File | Where-Object { $_.Extension -in '.exe', '.zip' } | Sort-Object Name | ForEach-Object {
    $h = (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $shaLines += "$h  $($_.Name)"
}
$shaLines | Set-Content $shaPath -Encoding UTF8
Write-Host "OK! Assinatura SHA-256 gerada: $shaPath"
