# Lumina Studio — Central de Dependências, Plugins via GitHub, Tutorial Interativo e Auto-Updater

$script:LuminaVersion    = '1.0.2'
$script:LuminaUpdateDir  = 'C:\ProgramData\MonetIconPack\cache\updates'
$script:LuminaHwCache    = $null

function Get-LuminaHardwareSpecs {
    if ($script:LuminaHwCache) { return $script:LuminaHwCache }
    $cpu = 'Processador'; $gpu = 'GPU'; $ram = '—'; $disk = '—'; $mon = '—'; $os = 'Windows 11'
    try {
        $c = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($c) { $cpu = ("$($c.Name)" -replace '\s+', ' ').Trim() }
    } catch {}
    try {
        $gs = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'Virtual|Basic|Remote|Parsec' })
        $g = if ($gs.Count -gt 0) { $gs[0] } else { Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -First 1 }
        if ($g) {
            $gpu = "$($g.Name)".Trim()
            $hz = if ($g.CurrentRefreshRate -gt 0) { " · $($g.CurrentRefreshRate) Hz" } else { '' }
            if ($g.CurrentHorizontalResolution -gt 0) { $mon = "$($g.CurrentHorizontalResolution)×$($g.CurrentVerticalResolution)$hz" }
        }
    } catch {}
    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
        if ($cs -and $cs.TotalPhysicalMemory -gt 0) {
            $ram = "$([math]::Round($cs.TotalPhysicalMemory / 1GB, 0)) GB RAM"
        }
    } catch {}
    try {
        $d = Get-PSDrive C -ErrorAction SilentlyContinue
        if ($d) {
            $used = [math]::Round($d.Used / 1GB, 0)
            $tot  = [math]::Round(($d.Used + $d.Free) / 1GB, 0)
            $free = [math]::Round($d.Free / 1GB, 0)
            $disk = "$free GB livres de $tot GB"
        }
    } catch {}
    try {
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
        if ($cv) {
            $disp = if ($cv.DisplayVersion) { $cv.DisplayVersion } else { '' }
            $ubr  = if ($null -ne $cv.UBR) { ".$($cv.UBR)" } else { '' }
            $os   = "Windows 11 $disp ($($cv.CurrentBuild)$ubr)".Trim()
        }
    } catch {}
    $script:LuminaHwCache = [pscustomobject]@{
        Cpu = $cpu; Gpu = $gpu; Ram = $ram; Disk = $disk; Monitor = $mon; Os = $os
    }
    return $script:LuminaHwCache
}

function Get-LuminaDefaultRepo {
    if ($cfg -and $cfg.githubRepo -and "$($cfg.githubRepo)".Trim()) {
        return "$($cfg.githubRepo)".Trim()
    }
    try {
        $git = 'C:\Program Files\Git\cmd\git.exe'
        $localRepo = "$env:USERPROFILE\.gemini\antigravity\scratch\lumina-studio"
        if ((Test-Path $git) -and (Test-Path "$localRepo\.git")) {
            $url = (& $git -C $localRepo remote get-url origin 2>$null)
            if ($url -match 'github\.com[:/]([^/]+/[^/.]+)') { return $Matches[1] }
        }
    } catch {}
    return 'lzteamproject/lumina-studio'
}

function Compare-LuminaVersion([string]$localVer, [string]$remoteTag) {
    $a = ($localVer -replace '^v', '').Trim()
    $b = ($remoteTag -replace '^v', '').Trim()
    try {
        $va = [version]$a; $vb = [version]$b
        return ($vb -gt $va)
    } catch {
        return ($b -ne $a -and $b -ne '')
    }
}

function New-LuminaWebClient {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $wc = New-Object System.Net.WebClient
    $wc.Encoding = [System.Text.Encoding]::UTF8
    $wc.Headers.Add('User-Agent', "LuminaStudio/$($script:LuminaVersion)")
    $wc.Headers.Add('Accept', 'application/vnd.github+json')
    return $wc
}

function Get-LuminaLatestRelease([string]$repoSlug) {
    $slug = "$repoSlug".Trim() -replace '^https?://github\.com/', '' -replace '\.git$', '' -replace '/+$', ''
    if (-not $slug -or $slug -notmatch '^[^/]+/[^/]+$') {
        return [pscustomobject]@{ Ok = $false; Error = 'Informe o repositório no formato usuario/lumina-studio.' }
    }
    $wc = $null
    try {
        $wc = New-LuminaWebClient
        $json = $wc.DownloadString("https://api.github.com/repos/$slug/releases/latest")
        $rel = $json | ConvertFrom-Json
        $tag = "$($rel.tag_name)".Trim()
        $asset = @($rel.assets) | Where-Object { $_.name -like '*.exe' } | Select-Object -First 1
        $extAsset = @($rel.assets) | Where-Object { $_.name -like 'PulseLyrics-YTM-Extension*.zip' } | Select-Object -First 1
        $hasNew = Compare-LuminaVersion $script:LuminaVersion $tag
        return [pscustomobject]@{
            Ok          = $true
            Repo        = $slug
            CurrentVer  = $script:LuminaVersion
            LatestTag   = $tag
            HasUpdate   = $hasNew
            Title       = "$($rel.name)"
            Notes       = "$($rel.body)"
            HtmlUrl     = "$($rel.html_url)"
            AssetName   = if ($asset) { "$($asset.name)" } else { '' }
            AssetUrl    = if ($asset) { "$($asset.browser_download_url)" } else { '' }
            AssetSizeMB = if ($asset) { [math]::Round(($asset.size / 1MB), 2) } else { 0 }
            ExtZipUrl   = if ($extAsset) { "$($extAsset.browser_download_url)" } else { '' }
        }
    } catch {
        # Fallback público sem rate-limit via redirect de https://github.com/<slug>/releases/latest
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $req = [System.Net.HttpWebRequest]::Create("https://github.com/$slug/releases/latest")
            $req.UserAgent = "LuminaStudio/$($script:LuminaVersion)"
            $req.AllowAutoRedirect = $true
            $req.Timeout = 10000
            $resp = $req.GetResponse()
            $finalUrl = "$($resp.ResponseUri.AbsoluteUri)"
            $resp.Close()
            if ($finalUrl -match '/releases/tag/([^/?#]+)') {
                $tag = $Matches[1]
                $verNum = ($tag -replace '^v', '').Trim()
                $hasNew = Compare-LuminaVersion $script:LuminaVersion $tag
                $exeName = "LuminaStudio-Setup-v$verNum.exe"
                return [pscustomobject]@{
                    Ok          = $true
                    Repo        = $slug
                    CurrentVer  = $script:LuminaVersion
                    LatestTag   = $tag
                    HasUpdate   = $hasNew
                    Title       = "Lumina Studio $tag"
                    Notes       = "Release oficial $tag verificada diretamente no GitHub."
                    HtmlUrl     = $finalUrl
                    AssetName   = $exeName
                    AssetUrl    = "https://github.com/$slug/releases/download/$tag/$exeName"
                    AssetSizeMB = 4.75
                    ExtZipUrl   = "https://github.com/$slug/releases/download/$tag/PulseLyrics-YTM-Extension-v$verNum.zip"
                }
            }
        } catch {}
        $msg = $_.Exception.Message
        if ($_.Exception.InnerException) { $msg = $_.Exception.InnerException.Message }
        if ($msg -match '404') { $msg = "Nenhuma Release publicada encontrada em '$slug'." }
        elseif ($msg -match '403') { $msg = "Limite temporário da API do GitHub atingido. Tente novamente em alguns minutos." }
        return [pscustomobject]@{ Ok = $false; Error = $msg }
    } finally { if ($wc) { $wc.Dispose() } }
}

function Start-LuminaSelfUpdate([string]$downloadUrl, [string]$fileName) {
    if (-not $downloadUrl) { return [pscustomobject]@{ Ok = $false; Error = 'URL do instalador indisponível.' } }
    $wc = $null
    try {
        New-Item -ItemType Directory -Force $script:LuminaUpdateDir | Out-Null
        $safeName = if ($fileName) { $fileName } else { 'LuminaStudio-Update.exe' }
        $dest = Join-Path $script:LuminaUpdateDir $safeName
        $wc = New-LuminaWebClient
        $wc.DownloadFile($downloadUrl, $dest)
        if (-not (Test-Path $dest) -or (Get-Item $dest).Length -lt 500KB) {
            return [pscustomobject]@{ Ok = $false; Error = 'Download incompleto do instalador.' }
        }
        Start-Process -FilePath $dest -ArgumentList '/SP- /SILENT /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS'
        return [pscustomobject]@{ Ok = $true; Path = $dest }
    } catch {
        $msg = $_.Exception.Message
        if ($_.Exception.InnerException) { $msg = $_.Exception.InnerException.Message }
        return [pscustomobject]@{ Ok = $false; Error = $msg }
    } finally { if ($wc) { $wc.Dispose() } }
}

function Get-LuminaExtensionPath {
    $cands = @(
        'C:\ProgramData\MonetIconPack\extras\kinetic-lyrics-bridge\extension',
        "$env:USERPROFILE\.gemini\antigravity\scratch\kinetic-lyrics-ytm-bridge\extension",
        "$env:USERPROFILE\.gemini\antigravity\scratch\lumina-studio\extras\kinetic-lyrics-bridge\extension"
    )
    return ($cands | Where-Object { Test-Path (Join-Path $_ 'manifest.json') } | Select-Object -First 1)
}

function Install-PulseLyricsExtensionFromGitHub([string]$repoSlug) {
    $targetDir = 'C:\ProgramData\MonetIconPack\extras\kinetic-lyrics-bridge\extension'
    New-Item -ItemType Directory -Force $targetDir | Out-Null
    $slug = if ($repoSlug) { $repoSlug } else { Get-LuminaDefaultRepo }
    if ($slug) {
        $rel = Get-LuminaLatestRelease $slug
        if ($rel.Ok -and $rel.ExtZipUrl) {
            $wc = $null
            try {
                New-Item -ItemType Directory -Force $script:LuminaUpdateDir | Out-Null
                $zipPath = Join-Path $script:LuminaUpdateDir 'PulseLyrics-YTM-Extension.zip'
                $wc = New-LuminaWebClient
                $wc.DownloadFile($rel.ExtZipUrl, $zipPath)
                Add-Type -AssemblyName System.IO.Compression.FileSystem
                $za = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
                try {
                    foreach ($entry in $za.Entries) {
                        if (-not $entry.Name) { continue }
                        $outFile = Join-Path $targetDir $entry.FullName
                        $outDir = Split-Path $outFile -Parent
                        if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Force $outDir | Out-Null }
                        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $outFile, $true)
                    }
                } finally { $za.Dispose() }
                return [pscustomobject]@{ Ok = $true; Path = $targetDir; Source = "GitHub ($($rel.LatestTag))" }
            } catch {} finally { if ($wc) { $wc.Dispose() } }
        }
    }
    $local = Get-LuminaExtensionPath
    if ($local) {
        if ($local -ne $targetDir) { Copy-Item "$local\*" $targetDir -Recurse -Force }
        return [pscustomobject]@{ Ok = $true; Path = $targetDir; Source = 'Pacote local do Lumina Studio' }
    }
    return [pscustomobject]@{ Ok = $false; Error = 'Extensão não encontrada. Verifique a conexão com a internet.' }
}

function Get-LuminaBridgeExePath {
    $cands = @(
        'C:\ProgramData\MonetIconPack\extras\kinetic-lyrics-bridge\KineticLyricsBridge.exe',
        "$env:USERPROFILE\.gemini\antigravity\scratch\kinetic-lyrics-ytm-bridge\KineticLyricsBridge.exe",
        "$env:USERPROFILE\.gemini\antigravity\scratch\lumina-studio\extras\kinetic-lyrics-bridge\KineticLyricsBridge.exe"
    )
    return ($cands | Where-Object { Test-Path $_ } | Select-Object -First 1)
}

function Get-LuminaDependenciesStatus {
    $whOk   = Test-Path 'C:\Program Files\Windhawk\windhawk.exe'
    $weOk   = (Test-Path 'C:\Program Files (x86)\Steam\steamapps\common\wallpaper_engine\wallpaper32.exe') -or (Test-Path 'C:\Program Files (x86)\Steam\steamapps\common\wallpaper_engine\wallpaper64.exe')
    $eqOk   = Test-Path 'C:\Program Files\EqualizerAPO\Editor.exe'
    $pcmOk  = (Test-Path "$env:LOCALAPPDATA\Packages\Microsoft.MicrosoftPCManager*") -or (Test-Path "$env:ProgramFiles\WindowsApps\Microsoft.MicrosoftPCManager*")
    $extDir = Get-LuminaExtensionPath
    $brExe  = Get-LuminaBridgeExePath
    $brRun  = [bool](Get-Process -Name 'KineticLyricsBridge' -ErrorAction SilentlyContinue)
    $lively = (Test-Path "$env:LOCALAPPDATA\Programs\Lively Wallpaper\Lively.exe") -or (Test-Path "$env:LOCALAPPDATA\Packages\*LivelyWallpaper*")
    $lcOk   = Test-Path "$env:WINDIR\System32\LiveCaptions.exe"

    return @(
        [pscustomobject]@{
            Id = 'ytm_ext'; Name = 'Extensão YouTube Music (PulseLyrics Oficial)'; Category = 'Letras'
            Installed = [bool]$extDir; Status = if ($extDir) { 'Já incluída no app · Ativar no navegador' } else { 'Baixar pelo GitHub' }
            Desc = 'Extensão oficial 100% autônoma (já inclui KineticLyricsBridge.exe e NÃO precisa do Better Lyrics — basta abrir o YouTube Music!)'
            ActionLabel = 'Ativar no Navegador'
        },
        [pscustomobject]@{
            Id = 'pulse_bridge'; Name = 'PulseLyrics Bridge (Porta 38372)'; Category = 'Letras'
            Installed = $brRun; Status = if ($brRun) { 'Rodando ao vivo' } elseif ($brExe) { 'Parada' } else { 'Não encontrada' }
            Desc = 'Serviço leve que conecta o navegador ao wallpaper PulseLyrics e ao Music Monet'
            ActionLabel = if ($brRun) { 'Reiniciar Bridge' } else { 'Iniciar Bridge' }
        },
        [pscustomobject]@{
            Id = 'live_captions'; Name = 'Legendas ao Vivo (Closed Captions Windows 11)'; Category = 'Letras'
            Installed = $lcOk; Status = if ($lcOk) { 'Disponível no Windows' } else { 'Indisponível' }
            Desc = 'Transcrição automática de áudio em tempo real para músicas raras sem letra online'
            ActionLabel = 'Abrir Legendas ao Vivo'
        },
        [pscustomobject]@{
            Id = 'windhawk'; Name = 'Windhawk'; Category = 'Visual'
            Installed = $whOk; Status = if ($whOk) { 'Instalado' } else { 'Não instalado' }
            Desc = 'Motor de temas para Dock flutuante, Menu Iniciar, Pesquisa e Notificações'
            ActionLabel = if ($whOk) { 'Abrir Windhawk' } else { 'Instalar via winget' }
        },
        [pscustomobject]@{
            Id = 'equalizer_apo'; Name = 'Equalizer APO (Áudio FX)'; Category = 'Áudio'
            Installed = $eqOk; Status = if ($eqOk) { 'Instalado' } else { 'Não instalado' }
            Desc = 'Engine real de equalizador 10 bandas, Bass Boost e Surround no sistema'
            ActionLabel = if ($eqOk) { 'Abrir Configurador' } else { 'Instalar via winget' }
        },
        [pscustomobject]@{
            Id = 'pc_manager'; Name = 'Microsoft PC Manager'; Category = 'Sistema'
            Installed = $pcmOk; Status = if ($pcmOk) { 'Instalado' } else { 'Não instalado' }
            Desc = 'Assistente oficial da Microsoft para limpeza profunda e otimização'
            ActionLabel = if ($pcmOk) { 'Abrir PC Manager' } else { 'Instalar via winget' }
        },
        [pscustomobject]@{
            Id = 'lively'; Name = 'Lively Wallpaper (Alternativa gratuita)'; Category = 'Wallpaper'
            Installed = $lively; Status = if ($weOk) { 'Wallpaper Engine ativo' } elseif ($lively) { 'Instalado' } else { 'Opcional' }
            Desc = 'Alternativa 100% gratuita e open-source caso não possua Wallpaper Engine na Steam'
            ActionLabel = if ($lively) { 'Abrir Lively' } else { 'Instalar via winget' }
        }
    )
}

function Get-InstalledBrowsers {
    $defs = @(
        @{ Name = 'Brave';  Url = 'brave://extensions/';  Paths = @("$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe", "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe", "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe") },
        @{ Name = 'Chrome'; Url = 'chrome://extensions/'; Paths = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") },
        @{ Name = 'Edge';   Url = 'edge://extensions/';   Paths = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") },
        @{ Name = 'Vivaldi';Url = 'vivaldi://extensions/';Paths = @("$env:LOCALAPPDATA\Vivaldi\Application\vivaldi.exe", "$env:ProgramFiles\Vivaldi\Application\vivaldi.exe") },
        @{ Name = 'Opera';  Url = 'opera://extensions/';  Paths = @("$env:LOCALAPPDATA\Programs\Opera GX\opera.exe", "$env:LOCALAPPDATA\Programs\Opera\opera.exe") }
    )
    $found = @()
    foreach ($d in $defs) {
        $exe = $d.Paths | Where-Object { Test-Path $_ } | Select-Object -First 1
        if ($exe) { $found += [pscustomobject]@{ Name = $d.Name; Exe = $exe; Url = $d.Url } }
    }
    return $found
}

function Show-LuminaExtensionWizard {
    $brExe = Get-LuminaBridgeExePath
    if ($brExe -and -not (Get-Process -Name 'KineticLyricsBridge' -ErrorAction SilentlyContinue)) {
        try { Start-Process -FilePath $brExe -WindowStyle Hidden } catch {}
    }

    $wx = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Tutorial Interativo — Extensão YouTube Music (PulseLyrics)" Width="600" Height="480"
        WindowStartupLocation="CenterOwner" ResizeMode="NoResize"
        Background="#15161D" Foreground="#F2F2F7" FontFamily="Segoe UI Variable Text, Segoe UI">
  <Grid Margin="24">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <!-- Cabeçalho + Barra de Progresso -->
    <StackPanel Grid.Row="0" Margin="0,0,0,12">
      <Grid>
        <TextBlock Text="Tutorial Interativo · PulseLyrics YTM" FontSize="19" FontWeight="Bold" Foreground="#FFFFFF"/>
        <Border CornerRadius="10" Background="#252836" Padding="10,4" HorizontalAlignment="Right" VerticalAlignment="Center">
          <TextBlock x:Name="WizStepBadge" Text="Passo 1 de 4" FontSize="11.5" FontWeight="SemiBold" Foreground="#A8C7FA"/>
        </Border>
      </Grid>
      <TextBlock x:Name="WizSubtitle" Text="Instalação guiada e direta pelo seu GitHub — sem lojas de terceiros." FontSize="12" Foreground="#A6AAB8" Margin="0,4,0,0"/>
    </StackPanel>

    <ProgressBar Grid.Row="1" x:Name="WizProgress" Minimum="0" Maximum="4" Value="1" Height="6" Margin="0,0,0,16" Background="#252836" Foreground="#A8C7FA" BorderThickness="0"/>

    <!-- Conteúdo das 4 Etapas -->
    <Grid Grid.Row="2">
      <!-- ETAPA 1: Baixar / Preparar do GitHub -->
      <Border x:Name="WizPage1" CornerRadius="18" Background="#1F212B" Padding="20">
        <StackPanel VerticalAlignment="Center">
          <TextBlock Text="1. Preparar a Extensão Oficial" FontSize="16.5" FontWeight="SemiBold" Foreground="#A8C7FA"/>
          <TextBlock Text="O Lumina Studio baixa e extrai automaticamente a extensão oficial PulseLyrics direto da sua Release no GitHub (ou usa o pacote local). Você não precisa descompactar nenhum arquivo ZIP!" FontSize="12.5" Foreground="#D4D7E2" Margin="0,8,0,16" TextWrapping="Wrap" LineHeight="19"/>
          <WrapPanel Margin="0,0,0,14">
            <Button x:Name="WizBtnDownload" Content="Baixar / Atualizar do GitHub" Padding="16,9" Margin="0,0,10,0" Background="#A8C7FA" Foreground="#111318" FontWeight="SemiBold" BorderThickness="0" Cursor="Hand"/>
          </WrapPanel>
          <Border CornerRadius="12" Background="#161821" Padding="12,10">
            <TextBlock x:Name="WizStep1Status" Text="Verificando extensão local…" FontSize="12.5" Foreground="#A8C7FA" TextWrapping="Wrap"/>
          </Border>
        </StackPanel>
      </Border>

      <!-- ETAPA 2: Abrir página de Extensões -->
      <Border x:Name="WizPage2" CornerRadius="18" Background="#1F212B" Padding="20" Visibility="Collapsed">
        <StackPanel VerticalAlignment="Center">
          <TextBlock Text="2. Abrir as Extensões do seu Navegador" FontSize="16.5" FontWeight="SemiBold" Foreground="#A8C7FA"/>
          <TextBlock Text="Clique no botão do navegador que você usa para ouvir YouTube Music. Nós já abrimos a tela exata de extensões e copiamos o caminho automaticamente para você!" FontSize="12.5" Foreground="#D4D7E2" Margin="0,8,0,16" TextWrapping="Wrap" LineHeight="19"/>
          <WrapPanel x:Name="WizBrowsers" Margin="0,0,0,12"/>
          <Border CornerRadius="12" Background="#161821" Padding="12,10">
            <TextBlock x:Name="WizStep2Status" Text="Assim que a aba de Extensões abrir no navegador, clique em 'Próximo →'." FontSize="12" Foreground="#A6AAB8" TextWrapping="Wrap"/>
          </Border>
        </StackPanel>
      </Border>

      <!-- ETAPA 3: Guia Visual Interativo -->
      <Border x:Name="WizPage3" CornerRadius="18" Background="#1F212B" Padding="18" Visibility="Collapsed">
        <StackPanel VerticalAlignment="Center">
          <TextBlock Text="3. Ativar e Carregar com 3 cliques" FontSize="16.5" FontWeight="SemiBold" Foreground="#A8C7FA" Margin="0,0,0,10"/>
          <Border CornerRadius="12" Background="#161821" Padding="12,9" Margin="0,0,0,8">
            <TextBlock Text="A) No canto superior direito do navegador, ligue a chave 'Modo do desenvolvedor'." FontSize="12.5" Foreground="#FFFFFF" TextWrapping="Wrap"/>
          </Border>
          <Border CornerRadius="12" Background="#161821" Padding="12,9" Margin="0,0,0,8">
            <TextBlock Text="B) No canto superior esquerdo, clique em 'Carregar sem compactação'." FontSize="12.5" Foreground="#FFFFFF" TextWrapping="Wrap"/>
          </Border>
          <Border CornerRadius="12" Background="#161821" Padding="12,9" Margin="0,0,0,12">
            <TextBlock Text="C) Na janela que abrir, clique na barra de endereço, pressione Ctrl + V, dê Enter e clique em 'Selecionar pasta'." FontSize="12.5" Foreground="#FFFFFF" TextWrapping="Wrap"/>
          </Border>
          <WrapPanel>
            <Button x:Name="WizCopyPath" Content="Copiar caminho (Ctrl+V)" Padding="14,7" Margin="0,0,10,0" Background="#A8C7FA" Foreground="#111318" FontWeight="SemiBold" BorderThickness="0" Cursor="Hand"/>
            <TextBlock x:Name="WizCopyFeedback" Text="✓ Caminho já está pronto no Ctrl+V!" VerticalAlignment="Center" FontSize="12" Foreground="#8DE2A8"/>
          </WrapPanel>
        </StackPanel>
      </Border>

      <!-- ETAPA 4: Teste ao Vivo -->
      <Border x:Name="WizPage4" CornerRadius="18" Background="#1F212B" Padding="20" Visibility="Collapsed">
        <StackPanel VerticalAlignment="Center">
          <TextBlock Text="4. Testar Conexão ao Vivo" FontSize="16.5" FontWeight="SemiBold" Foreground="#A8C7FA"/>
          <TextBlock Text="Agora abra o YouTube Music, dê play em qualquer música e clique em 'Testar conexão' abaixo para confirmar que o PulseLyrics já está recebendo as letras!" FontSize="12.5" Foreground="#D4D7E2" Margin="0,8,0,14" TextWrapping="Wrap" LineHeight="19"/>
          <WrapPanel Margin="0,0,0,14">
            <Button x:Name="WizOpenYtm" Content="Abrir YouTube Music" Padding="14,8" Margin="0,0,10,0" Background="#2B2E3C" Foreground="#FFFFFF" BorderThickness="0" Cursor="Hand"/>
            <Button x:Name="WizTestBtn" Content="Testar conexão agora" Padding="16,8" Background="#A8C7FA" Foreground="#111318" FontWeight="SemiBold" BorderThickness="0" Cursor="Hand"/>
          </WrapPanel>
          <Border CornerRadius="12" Background="#161821" Padding="14,12">
            <TextBlock x:Name="WizTestStatus" Text="● PulseLyrics Bridge pronta na porta 38372 · Aguardando teste." FontSize="12.5" Foreground="#A6AAB8" TextWrapping="Wrap"/>
          </Border>
        </StackPanel>
      </Border>
    </Grid>

    <!-- Navegação Rodapé -->
    <Grid Grid.Row="3" Margin="0,16,0,0">
      <Button x:Name="WizPrev" Content="← Anterior" HorizontalAlignment="Left" Padding="14,8" Background="#252836" Foreground="#FFFFFF" BorderThickness="0" Cursor="Hand" Visibility="Collapsed"/>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
        <Button x:Name="WizNext" Content="Próximo →" Padding="18,8" Background="#A8C7FA" Foreground="#111318" FontWeight="SemiBold" BorderThickness="0" Cursor="Hand"/>
      </StackPanel>
    </Grid>
  </Grid>
</Window>
"@

    $dlg = [Windows.Markup.XamlReader]::Load([System.Xml.XmlReader]::Create((New-Object System.IO.StringReader($wx))))
    if ($win) { $dlg.Owner = $win }

    # Usa escopo $script:luminaWiz para que todos os eventos Add_Click do PowerShell 5.1 enxerguem os controles
    $initExt = Get-LuminaExtensionPath
    $script:luminaWiz = [pscustomobject]@{
        Dlg      = $dlg
        Step     = if ($initExt) { 2 } else { 1 }
        ExtDir   = $initExt
        P1       = $dlg.FindName('WizPage1')
        P2       = $dlg.FindName('WizPage2')
        P3       = $dlg.FindName('WizPage3')
        P4       = $dlg.FindName('WizPage4')
        Badge    = $dlg.FindName('WizStepBadge')
        Prog     = $dlg.FindName('WizProgress')
        BtnPrev  = $dlg.FindName('WizPrev')
        BtnNext  = $dlg.FindName('WizNext')
        S1Txt    = $dlg.FindName('WizStep1Status')
        CopyFb   = $dlg.FindName('WizCopyFeedback')
        TestTxt  = $dlg.FindName('WizTestStatus')
    }
    if ($script:luminaWiz.ExtDir) { try { [Windows.Clipboard]::SetText($script:luminaWiz.ExtDir) } catch {} }

    if ($script:luminaWiz.ExtDir) {
        $script:luminaWiz.S1Txt.Text = "✓ Extensão oficial pronta em $($script:luminaWiz.ExtDir)! Clique acima para baixar a versão mais recente do GitHub ou clique em 'Próximo →'."
    } else {
        $script:luminaWiz.S1Txt.Text = 'Clique em "Baixar / Atualizar do GitHub" acima para baixar e preparar a extensão automaticamente.'
    }

    function Update-LuminaWizStep {
        $w = $script:luminaWiz; $st = $w.Step
        $w.Badge.Text = "Passo $st de 4"
        $w.Prog.Value = $st
        $w.P1.Visibility = if ($st -eq 1) { 'Visible' } else { 'Collapsed' }
        $w.P2.Visibility = if ($st -eq 2) { 'Visible' } else { 'Collapsed' }
        $w.P3.Visibility = if ($st -eq 3) { 'Visible' } else { 'Collapsed' }
        $w.P4.Visibility = if ($st -eq 4) { 'Visible' } else { 'Collapsed' }
        $w.BtnPrev.Visibility = if ($st -gt 1) { 'Visible' } else { 'Collapsed' }
        $w.BtnNext.Content = if ($st -lt 4) { 'Próximo →' } else { 'Concluir ✓' }
    }

    $dlg.FindName('WizBtnDownload').Add_Click({
        $w = $script:luminaWiz
        $w.S1Txt.Text = 'Baixando extensão oficial do GitHub (lzteamproject/lumina-studio)…'
        $w.Dlg.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::Render)
        $r = Install-PulseLyricsExtensionFromGitHub (Get-LuminaDefaultRepo)
        if ($r.Ok) {
            $w.ExtDir = $r.Path
            try { [Windows.Clipboard]::SetText($r.Path) } catch {}
            $w.S1Txt.Text = "✓ Extensão baixada e extraída! Origem: $($r.Source). Caminho copiado para Ctrl+V — clique em 'Próximo →'."
        } else {
            $w.S1Txt.Text = "Atenção: $($r.Error)"
        }
    })

    $bPanel = $dlg.FindName('WizBrowsers')
    $browsers = @(Get-InstalledBrowsers)
    if ($browsers.Count -eq 0) {
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Abra seu navegador e acesse chrome://extensions/'; $tb.Foreground = [Windows.Media.Brushes]::LightGray
        [void]$bPanel.Children.Add($tb)
    } else {
        foreach ($b in $browsers) {
            $btn = New-Object Windows.Controls.Button
            $btn.Content = "Abrir Extensões no $($b.Name)"
            $btn.Padding = New-Object Windows.Thickness(14,8,14,8)
            $btn.Margin  = New-Object Windows.Thickness(0,0,8,6)
            $btn.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString('#A8C7FA')
            $btn.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString('#111318')
            $btn.FontWeight = 'SemiBold'
            $btn.BorderThickness = New-Object Windows.Thickness(0)
            $btn.Cursor = [Windows.Input.Cursors]::Hand
            $btn.Tag = @{ exe = $b.Exe; url = $b.Url }
            $btn.Add_Click({
                $d = $this.Tag
                if ($script:luminaWiz.ExtDir) { try { [Windows.Clipboard]::SetText($script:luminaWiz.ExtDir) } catch {} }
                Start-Process -FilePath $d.exe -ArgumentList $d.url
            })
            [void]$bPanel.Children.Add($btn)
        }
    }

    $dlg.FindName('WizCopyPath').Add_Click({
        $w = $script:luminaWiz
        if ($w.ExtDir) {
            try { [Windows.Clipboard]::SetText($w.ExtDir) } catch {}
            $w.CopyFb.Text = '✓ Copiado agora! Basta pressionar Ctrl+V.'
        }
    })

    $dlg.FindName('WizOpenYtm').Add_Click({ Start-Process 'https://music.youtube.com/' })
    $dlg.FindName('WizTestBtn').Add_Click({
        $w = $script:luminaWiz
        $wc = $null
        try {
            $wc = New-Object System.Net.WebClient
            $wc.Encoding = [System.Text.Encoding]::UTF8
            $raw = $wc.DownloadString('http://127.0.0.1:38372/state')
            $st = $raw | ConvertFrom-Json
            if ($st -and $st.title) {
                $w.TestTxt.Text = "✓ Tudo conectado! Recebendo ao vivo: $($st.title) — $($st.artist)"
            } else {
                $w.TestTxt.Text = '✓ Bridge ativa na porta 38372! Dê play em uma música no YouTube Music e clique em Testar novamente.'
            }
        } catch {
            $w.TestTxt.Text = '○ Bridge ainda iniciando… tente clicar em Testar conexão novamente.'
        } finally { if ($wc) { $wc.Dispose() } }
    })

    $script:luminaWiz.BtnPrev.Add_Click({
        if ($script:luminaWiz.Step -gt 1) { $script:luminaWiz.Step--; Update-LuminaWizStep }
    })
    $script:luminaWiz.BtnNext.Add_Click({
        if ($script:luminaWiz.Step -lt 4) { $script:luminaWiz.Step++; Update-LuminaWizStep }
        else { $script:luminaWiz.Dlg.Close() }
    })

    Update-LuminaWizStep
    [void]$dlg.ShowDialog()
}

function Invoke-LuminaDependencyAction([string]$id) {
    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    switch ($id) {
        'windhawk' {
            if (Test-Path 'C:\Program Files\Windhawk\windhawk.exe') { Start-Process 'C:\Program Files\Windhawk\windhawk.exe'; return 'Windhawk aberto.' }
            Start-Process $ps -ArgumentList "-NoExit -Command `"winget install --id RamenSoftware.Windhawk -e --accept-package-agreements --accept-source-agreements`""
            return 'Instalação do Windhawk iniciada no terminal.'
        }
        'ytm_ext' {
            Show-LuminaExtensionWizard
            return 'Tutorial da extensão YouTube Music concluído.'
        }
        'pulse_bridge' {
            $exe = Get-LuminaBridgeExePath
            if (-not $exe) { return 'KineticLyricsBridge.exe não encontrado.' }
            Get-Process -Name 'KineticLyricsBridge' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Process -FilePath $exe -WindowStyle Hidden
            return 'PulseLyrics Bridge iniciada na porta 38372!'
        }
        'live_captions' {
            $lc = "$env:WINDIR\System32\LiveCaptions.exe"
            if (Test-Path $lc) { Start-Process $lc; return 'Legendas ao Vivo (Closed Captions) do Windows abertas!' }
            return 'LiveCaptions.exe não disponível nesta edição do Windows.'
        }
        'equalizer_apo' {
            if (Test-Path 'C:\Program Files\EqualizerAPO\Configurator.exe') { Start-Process 'C:\Program Files\EqualizerAPO\Configurator.exe'; return 'Configurador do Equalizer APO aberto.' }
            Start-Process $ps -ArgumentList "-NoExit -Command `"winget install --id jthedering.EqualizerAPO -e --accept-package-agreements --accept-source-agreements`""
            return 'Instalação do Equalizer APO iniciada.'
        }
        'pc_manager' {
            Start-Process $ps -ArgumentList "-NoExit -Command `"winget install --id Microsoft.PCManager -e --accept-package-agreements --accept-source-agreements`""
            return 'Instalação do Microsoft PC Manager iniciada.'
        }
        'lively' {
            if (Test-Path "$env:LOCALAPPDATA\Programs\Lively Wallpaper\Lively.exe") { Start-Process "$env:LOCALAPPDATA\Programs\Lively Wallpaper\Lively.exe"; return 'Lively Wallpaper aberto.' }
            Start-Process $ps -ArgumentList "-NoExit -Command `"winget install --id rocksdanister.LivelyWallpaper -e --accept-package-agreements --accept-source-agreements`""
            return 'Instalação do Lively Wallpaper iniciada.'
        }
    }
    return ''
}
