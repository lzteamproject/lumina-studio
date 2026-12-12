# Lumina Studio — Biblioteca de Sons Online (Repositórios da Internet)
# Baixa pacotes completos de sons .wav para Windows de repositórios públicos (ORelio/Sound-Manager-Schemes)
# ou por URL direta (.wav / .zip / .ths), extrai localmente e aplica via sons.ps1.

$script:SoundOnlineDir   = 'C:\ProgramData\MonetIconPack\sons\online'
$script:SoundRepoCache   = 'C:\ProgramData\MonetIconPack\cache\sound-repo-cache.json'
$script:SoundRepoBaseRaw = 'https://raw.githubusercontent.com/ORelio/Sound-Manager-Schemes/master/'
$script:SoundRepoApiTree = 'https://api.github.com/repos/ORelio/Sound-Manager-Schemes/git/trees/master?recursive=1'

function Get-InstalledOnlineSoundPacks {
    if (-not (Test-Path $script:SoundOnlineDir)) { return @() }
    @(Get-ChildItem $script:SoundOnlineDir -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        $wavs = @(Get-ChildItem $_.FullName -Filter '*.wav' -Recurse -ErrorAction SilentlyContinue)
        [pscustomobject]@{
            Id       = $_.Name
            Name     = ($_.Name -replace '-', ' ')
            Category = 'Baixados'
            Path     = $_.FullName
            WavCount = $wavs.Count
            Installed = $true
        }
    })
}

function Get-OnlineSoundCatalog([switch]$ForceRefresh) {
    $cacheDir = Split-Path $script:SoundRepoCache
    if (-not (Test-Path $cacheDir)) { New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null }

    $rawList = @()
    $useCache = (-not $ForceRefresh) -and (Test-Path $script:SoundRepoCache) -and (((Get-Date) - (Get-Item $script:SoundRepoCache).LastWriteTime).TotalHours -lt 48)
    if ($useCache) {
        try { $rawList = @(Get-Content -Raw $script:SoundRepoCache -Encoding UTF8 | ConvertFrom-Json) } catch { $rawList = @() }
    }

    if ($rawList.Count -eq 0) {
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $wc = New-Object System.Net.WebClient
            $wc.Headers.Add('User-Agent', 'LuminaStudio/1.0.1')
            $json = $wc.DownloadString($script:SoundRepoApiTree) | ConvertFrom-Json
            $items = New-Object System.Collections.Generic.List[object]
            foreach ($node in @($json.tree)) {
                if ($node.type -eq 'blob' -and $node.path -like '*.ths') {
                    $parts = $node.path -split '/'
                    $cat   = if ($parts.Count -ge 2) { $parts[0] } else { 'Outros' }
                    $file  = $parts[-1]
                    $id    = [IO.Path]::GetFileNameWithoutExtension($file)
                    $label = ($id -replace '-', ' ' -replace '_', ' ')
                    $items.Add([pscustomobject]@{
                        Id       = $id
                        Name     = $label
                        Category = $cat
                        RepoPath = $node.path
                        Url      = $script:SoundRepoBaseRaw + ([Uri]::EscapeUriString($node.path))
                    })
                }
            }
            $rawList = $items.ToArray()
            if ($rawList.Count -gt 0) {
                $rawList | ConvertTo-Json -Depth 3 | Set-Content $script:SoundRepoCache -Encoding UTF8
            }
        } catch {
            # Fallback curado caso a API do GitHub esteja offline ou limitada
            $rawList = @(
                [pscustomobject]@{ Id='Discord';        Name='Discord';         Category='Abstract';      RepoPath='Abstract/Discord.ths';         Url=$script:SoundRepoBaseRaw+'Abstract/Discord.ths' }
                [pscustomobject]@{ Id='Crystal-Sounds'; Name='Crystal Sounds';  Category='Abstract';      RepoPath='Abstract/Crystal-Sounds.ths';  Url=$script:SoundRepoBaseRaw+'Abstract/Crystal-Sounds.ths' }
                [pscustomobject]@{ Id='Elegant';        Name='Elegant';         Category='Abstract';      RepoPath='Abstract/Elegant.ths';         Url=$script:SoundRepoBaseRaw+'Abstract/Elegant.ths' }
                [pscustomobject]@{ Id='Windows-11';     Name='Windows 11';      Category='Windows';       RepoPath='Windows/Windows-11.ths';       Url=$script:SoundRepoBaseRaw+'Windows/Windows-11.ths' }
                [pscustomobject]@{ Id='Windows-7';      Name='Windows 7';       Category='Windows';       RepoPath='Windows/Windows-7.ths';        Url=$script:SoundRepoBaseRaw+'Windows/Windows-7.ths' }
                [pscustomobject]@{ Id='Windows-XP';     Name='Windows XP';      Category='Windows';       RepoPath='Windows/Windows-XP.ths';       Url=$script:SoundRepoBaseRaw+'Windows/Windows-XP.ths' }
                [pscustomobject]@{ Id='Among-Us';       Name='Among Us';        Category='Games';         RepoPath='Games/Among-Us.ths';           Url=$script:SoundRepoBaseRaw+'Games/Among-Us.ths' }
                [pscustomobject]@{ Id='Arcade';         Name='Arcade';          Category='Games';         RepoPath='Games/Arcade.ths';             Url=$script:SoundRepoBaseRaw+'Games/Arcade.ths' }
                [pscustomobject]@{ Id='AnimeSounds';    Name='Anime Sounds';    Category='Entertainment'; RepoPath='Entertainment/AnimeSounds.ths';Url=$script:SoundRepoBaseRaw+'Entertainment/AnimeSounds.ths' }
            )
        }
    }

    $installedIds = @{}
    foreach ($ins in (Get-InstalledOnlineSoundPacks)) { $installedIds[$ins.Id.ToLower()] = $true }
    foreach ($it in $rawList) {
        $isIns = $installedIds.ContainsKey("$($it.Id)".ToLower())
        if ($it.PSObject.Properties['Installed']) { $it.Installed = $isIns }
        else { $it | Add-Member -NotePropertyName Installed -NotePropertyValue $isIns -Force }
    }
    $rawList
}

function Install-OnlineSoundPack([string]$url, [string]$packId) {
    $safeId = ($packId -replace '[^A-Za-z0-9_-]', '-').Trim('-')
    if (-not $safeId) { $safeId = 'pack-' + (Get-Date -Format 'HHmmss') }
    $destDir = Join-Path $script:SoundOnlineDir $safeId
    if (-not (Test-Path $script:SoundOnlineDir)) { New-Item -ItemType Directory -Path $script:SoundOnlineDir -Force | Out-Null }

    $tmp = Join-Path 'C:\ProgramData\MonetIconPack\cache' ("snd-$safeId" + [IO.Path]::GetExtension(($url -split '\?')[0]))
    if ([string]::IsNullOrWhiteSpace([IO.Path]::GetExtension($tmp))) { $tmp += '.zip' }

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'LuminaStudio/1.0.1')
        $wc.DownloadFile($url, $tmp)

        if (Test-Path $destDir) { Remove-Item $destDir -Recurse -Force -ErrorAction SilentlyContinue }
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null

        if ($tmp -like '*.wav') {
            Copy-Item $tmp (Join-Path $destDir 'Default.wav') -Force
        } else {
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            [IO.Compression.ZipFile]::ExtractToDirectory($tmp, $destDir)
        }
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue

        $wavCount = @(Get-ChildItem $destDir -Filter '*.wav' -Recurse -ErrorAction SilentlyContinue).Count
        if ($wavCount -eq 0) {
            return [pscustomobject]@{ Ok = $false; Message = 'O arquivo baixado não contém arquivos .wav compatíveis com o Windows.' }
        }
        return [pscustomobject]@{ Ok = $true; Id = $safeId; WavCount = $wavCount; Message = "Pacote '$safeId' baixado ($wavCount sons .wav)!" }
    } catch {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        return [pscustomobject]@{ Ok = $false; Message = "Erro ao baixar: $($_.Exception.Message)" }
    }
}

function Play-OnlineSoundPreview([string]$packId) {
    $dir = Join-Path $script:SoundOnlineDir $packId
    if (-not (Test-Path $dir)) { return $false }
    $wav = @(Get-ChildItem $dir -Filter '*.wav' -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.BaseName -match 'Balloon|Information|Default|Notification' } | Select-Object -First 1)
    if (-not $wav) { $wav = @(Get-ChildItem $dir -Filter '*.wav' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1) }
    if ($wav) {
        try {
            $sp = New-Object System.Media.SoundPlayer $wav[0].FullName
            $sp.Play()
            return $true
        } catch {}
    }
    return $false
}
