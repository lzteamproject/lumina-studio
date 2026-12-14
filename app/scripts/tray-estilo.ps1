# Menu Rápido na Bandeja (Quick Switcher) do "Papel de parede e estilo".
# Ícone discreto perto do relógio para trocar Claro/Escuro, Monet pela Música, Perfil do Kinetic Lyrics e Temas em 1 clique.

$ErrorActionPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

$mutex = New-Object System.Threading.Mutex($false, 'Local\MonetEstiloTrayQuickSwitcher')
if (-not $mutex.WaitOne(0)) { exit }

$base    = 'C:\ProgramData\MonetIconPack'
$cfgPath = Join-Path $base 'config.json'
$temasDir = Join-Path $base 'temas'
$scripts = $PSScriptRoot
$ps      = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"

. (Join-Path $scripts 'estilo-helpers.ps1')
. (Join-Path $scripts 'lumina-ux.ps1')

function Read-Cfg {
    if (Test-Path $cfgPath) { return (Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json) }
    return [pscustomobject]@{ modo = 'escuro'; fonteCor = 'auto' }
}
function Save-Cfg($c) { $c | ConvertTo-Json -Depth 5 | Set-Content $cfgPath -Encoding UTF8 }

$ni = New-Object System.Windows.Forms.NotifyIcon
$icoPath = Join-Path $scripts 'estilo.ico'
$ni.Icon = if (Test-Path $icoPath) { New-Object System.Drawing.Icon($icoPath) } else { [System.Drawing.SystemIcons]::Application }
$ni.Text = 'Lumina Studio (Quick Switcher)'
$ni.Visible = $true

$menu = New-Object System.Windows.Forms.ContextMenuStrip

function Build-Menu {
    $menu.Items.Clear()
    $c = Read-Cfg

    $miOpen = New-Object System.Windows.Forms.ToolStripMenuItem('Abrir Lumina Studio')
    $miOpen.Font = New-Object System.Drawing.Font($miOpen.Font, [System.Drawing.FontStyle]::Bold)
    $miOpen.Add_Click({
        Start-Process "$env:WINDIR\System32\conhost.exe" -ArgumentList "--headless `"$ps`" -STA -NoProfile -ExecutionPolicy Bypass -File `"$scripts\estilo.ps1`""
    })
    [void]$menu.Items.Add($miOpen)
    [void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))

    $modoLbl = if ($c.modo -eq 'escuro') { 'Mudar para Tema Claro' } else { 'Mudar para Tema Escuro' }
    $miDark = New-Object System.Windows.Forms.ToolStripMenuItem($modoLbl)
    $miDark.Add_Click({
        $x = Read-Cfg; $x.modo = if ($x.modo -eq 'escuro') { 'claro' } else { 'escuro' }; Save-Cfg $x
    })
    [void]$menu.Items.Add($miDark)

    $miMusic = New-Object System.Windows.Forms.ToolStripMenuItem('Monet pela Música (YTM)')
    $miMusic.Checked = ($c.fonteCor -eq 'musica')
    $miMusic.Add_Click({
        $x = Read-Cfg; $x.fonteCor = if ($x.fonteCor -eq 'musica') { 'auto' } else { 'musica' }; Save-Cfg $x
    })
    [void]$menu.Items.Add($miMusic)

    $miPres = New-Object System.Windows.Forms.ToolStripMenuItem($(if ($script:presentationModeOn) { 'Sair do Modo Limpo / Apresentação' } else { 'Ativar Modo Limpo / Apresentação' }))
    $miPres.Add_Click({
        $weDir = Resolve-WallpaperEngineDir
        $weExe = if ($weDir) { @('wallpaper64.exe','wallpaper32.exe') | ForEach-Object { Join-Path $weDir $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1 } else { '' }
        [void](Toggle-LuminaPresentationMode $weExe)
    })
    [void]$menu.Items.Add($miPres)

    $miWePause = New-Object System.Windows.Forms.ToolStripMenuItem('Pausar / Retomar Wallpaper Engine')
    $miWePause.Add_Click({
        $weDir = Resolve-WallpaperEngineDir
        $weExe = if ($weDir) { @('wallpaper64.exe','wallpaper32.exe') | ForEach-Object { Join-Path $weDir $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1 } else { '' }
        if ($weExe) {
            $script:trayWePaused = -not $script:trayWePaused
            $cmd = if ($script:trayWePaused) { 'pause' } else { 'play' }
            Start-Process -FilePath $weExe -ArgumentList "-control $cmd" -WindowStyle Hidden
        }
    })
    [void]$menu.Items.Add($miWePause)

    $miReap = New-Object System.Windows.Forms.ToolStripMenuItem('Reaplicar tema agora')
    $miReap.Add_Click({
        $x = Read-Cfg
        $x | Add-Member -NotePropertyName forceReapply -NotePropertyValue ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -Force
        Save-Cfg $x
    })
    [void]$menu.Items.Add($miReap)

    # Perfil Kinetic Lyrics
    $miPerf = New-Object System.Windows.Forms.ToolStripMenuItem('Perfil do Kinetic Lyrics')
    foreach ($p in @(
        @{ k = 'ultralight'; l = 'Ultra-Light (30 FPS)' },
        @{ k = 'balanced';   l = 'Balanced (60 FPS)' },
        @{ k = 'recording';  l = 'Recording Ultra' }
    )) {
        $sub = New-Object System.Windows.Forms.ToolStripMenuItem($p.l)
        $sub.Tag = $p.k
        $sub.Add_Click({
            $prof = $this.Tag
            try { Invoke-RestMethod -Uri 'http://127.0.0.1:38372/profile' -Method Post -ContentType 'application/json' -Body "{`"profile`":`"$prof`"}" -TimeoutSec 2 | Out-Null } catch { }
            [void](Send-KineticLiveConfig @{ perfprofile = $prof } -PersistOnly)
        })
        [void]$miPerf.DropDownItems.Add($sub)
    }
    [void]$menu.Items.Add($miPerf)

    # Temas salvos
    if (Test-Path $temasDir) {
        $tFiles = Get-ChildItem $temasDir -Filter '*.json' -ErrorAction SilentlyContinue
        if ($tFiles) {
            $miThemes = New-Object System.Windows.Forms.ToolStripMenuItem('Meus temas')
            foreach ($tf in $tFiles) {
                $ti = New-Object System.Windows.Forms.ToolStripMenuItem($tf.BaseName)
                $ti.Tag = $tf.FullName
                $ti.Add_Click({
                    try {
                        $j = Get-Content $this.Tag -Raw -Encoding UTF8 | ConvertFrom-Json
                        $x = Read-Cfg
                        foreach ($pp in $j.PSObject.Properties) { $x | Add-Member -NotePropertyName $pp.Name -NotePropertyValue $pp.Value -Force }
                        Save-Cfg $x
                    } catch { }
                })
                [void]$miThemes.DropDownItems.Add($ti)
            }
            [void]$menu.Items.Add($miThemes)
        }
    }

    [void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
    $miBak = New-Object System.Windows.Forms.ToolStripMenuItem('Criar backup rápido no HD (H:)')
    $miBak.Add_Click({
        try {
            $dst = New-SeparateBackupContainer 'RapidoTray'
            $ni.ShowBalloonTip(3000, 'Backup criado', "Salvo em $dst", [System.Windows.Forms.ToolTipIcon]::Info)
        } catch { }
    })
    [void]$menu.Items.Add($miBak)

    $miExit = New-Object System.Windows.Forms.ToolStripMenuItem('Fechar ícone da bandeja')
    $miExit.Add_Click({
        $ni.Visible = $false; $ni.Dispose(); [System.Windows.Forms.Application]::Exit()
    })
    [void]$menu.Items.Add($miExit)
}

$menu.Add_Opening({ Build-Menu })
$ni.ContextMenuStrip = $menu
$ni.Add_DoubleClick({
    Start-Process "$env:WINDIR\System32\conhost.exe" -ArgumentList "--headless `"$ps`" -STA -NoProfile -ExecutionPolicy Bypass -File `"$scripts\estilo.ps1`""
})

[System.Windows.Forms.Application]::Run()
