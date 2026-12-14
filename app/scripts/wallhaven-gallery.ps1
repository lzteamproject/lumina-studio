# Galeria Online de Wallpapers 4K / Ultrawide (Wallhaven Public API — 100% SFW)

$script:WallhavenDir = 'C:\ProgramData\MonetIconPack\cache\wallhaven'

function Search-WallhavenWallpapers([string]$query = '', [string]$category = 'all', [string]$ratio = 'auto') {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ratioParam = $ratio
    if ($ratioParam -eq 'auto') {
        try {
            Add-Type -AssemblyName System.Windows.Forms -ErrorAction SilentlyContinue
            $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
            $ar = if ($scr.Height -gt 0) { $scr.Width / [double]$scr.Height } else { 1.77 }
            $ratioParam = if ($ar -ge 2.05) { '21x9' } else { '16x9' }
        } catch { $ratioParam = '16x9' }
    }
    $cats = switch ($category) {
        'anime'   { '010' }
        'general' { '100' }
        'minimal' { '100' }
        default   { '110' }
    }
    $qEff = $query.Trim()
    if (-not $qEff -and $category -eq 'minimal') { $qEff = 'minimalist dark' }
    $sort = if ($qEff) { 'relevance' } else { 'toplist' }
    $qs = "categories=$cats&purity=100&sorting=$sort&ratios=$ratioParam&atleast=1920x1080"
    if ($qEff) { $qs += '&q=' + [Uri]::EscapeDataString($qEff) }
    $url = "https://wallhaven.cc/api/v1/search?$qs"

    $wc = New-Object System.Net.WebClient
    $wc.Encoding = [Text.Encoding]::UTF8
    $wc.Headers.Add('User-Agent', 'LuminaStudio/1.1.0')
    try {
        $json = $wc.DownloadString($url) | ConvertFrom-Json
        $out = New-Object System.Collections.Generic.List[object]
        foreach ($it in @($json.data | Select-Object -First 16)) {
            $out.Add([pscustomobject]@{
                Id         = "$($it.id)"
                Resolution = "$($it.resolution)"
                ThumbUrl   = "$($it.thumbs.small)"
                FullUrl    = "$($it.path)"
                Category   = "$($it.category)"
            })
        }
        return $out.ToArray()
    } finally { $wc.Dispose() }
}

function Download-WallhavenImage([string]$fullUrl, [string]$id) {
    if (-not $fullUrl) { return $null }
    New-Item -ItemType Directory -Force $script:WallhavenDir | Out-Null
    $ext = [IO.Path]::GetExtension(($fullUrl -split '\?')[0])
    if (-not $ext) { $ext = '.jpg' }
    $dest = Join-Path $script:WallhavenDir "wallhaven-${id}${ext}"
    if (Test-Path $dest) { return $dest }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $wc = New-Object System.Net.WebClient
    $wc.Headers.Add('User-Agent', 'LuminaStudio/1.1.0')
    try {
        $wc.DownloadFile($fullUrl, $dest)
        return $dest
    } finally { $wc.Dispose() }
}
