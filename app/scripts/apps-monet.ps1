# Monet nos apps:
#  - Windows Terminal: esquema "Monet" (fragmento) e usado como padrão de todos os perfis
#  - VS Code / Cursor (se instalados): workbench.colorCustomizations
#  - Brave: cor do tema do navegador (política BrowserThemeColor; o Brave mostra "gerenciado pela organização")
# config.json: appsTerminal, appsBrave, appsCode (bool). Desligado: remove o que foi colocado.
# Rodar como administrador (a política do Brave fica em HKLM).

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
Start-Transcript -Path (Join-Path $PSScriptRoot 'apps-monet.log') -Force | Out-Null

$cfg = Get-MonetConfig
$P = Get-MonetPalette ([double]::NaN) ([double]::NaN) $cfg
$man = Get-Content (Join-Path $script:MonetBase 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$hue = [double]$man.matiz; $escuro = $P.modo -eq 'escuro'
$feito = @()

# ---------------- Windows Terminal ----------------
$wtSettings = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
$frag = "$env:LOCALAPPDATA\Microsoft\Windows Terminal\Fragments\MonetIconPack\monet.json"
function Set-WtDefaultScheme($scheme) {
    if (-not (Test-Path $wtSettings)) { return }
    $bak = Join-Path $script:MonetBase 'terminal-settings-original.json'
    if (-not (Test-Path $bak)) { Copy-Item $wtSettings $bak }
    $t = [IO.File]::ReadAllText($wtSettings)
    $m = [regex]::Match($t, '"defaults"\s*:\s*\{')
    if (-not $m.Success) { return }
    # região do objeto defaults (até a chave que fecha no mesmo nível)
    $depth = 0; $end = -1
    for ($i = $m.Index + $m.Length - 1; $i -lt $t.Length; $i++) { if ($t[$i] -eq '{') { $depth++ } elseif ($t[$i] -eq '}') { $depth--; if ($depth -eq 0) { $end = $i; break } } }
    $body = $t.Substring($m.Index, $end - $m.Index + 1)
    $re = '"colorScheme"\s*:\s*"[^"]*"\s*,?\s*'
    if ($null -eq $scheme) {
        $nb = [regex]::Replace($body, $re, '') -replace ',\s*\}$', "`n        }"
    } elseif ([regex]::IsMatch($body, '"colorScheme"\s*:\s*"')) {
        $nb = [regex]::Replace($body, '"colorScheme"\s*:\s*"[^"]*"', "`"colorScheme`": `"$scheme`"")
    } else {
        $inner = $body.Substring($body.IndexOf('{') + 1).TrimEnd('}').Trim()
        $nb = if ($inner) { $body.Substring(0, $body.IndexOf('{') + 1) + "`n            `"colorScheme`": `"$scheme`"," + $body.Substring($body.IndexOf('{') + 1) }
              else { $body.Substring(0, $body.IndexOf('{') + 1) + "`n            `"colorScheme`": `"$scheme`"`n        }" }
    }
    if ($nb -ne $body) { [IO.File]::WriteAllText($wtSettings, $t.Substring(0, $m.Index) + $nb + $t.Substring($end + 1), (New-Object Text.UTF8Encoding $false)) }
}
if (Test-Path $wtSettings) {
    if ($cfg.appsTerminal -eq $false) {
        Remove-Item $frag -Force -ErrorAction SilentlyContinue; Set-WtDefaultScheme $null; $feito += 'Terminal: removido'
    } else {
        # 16 cores ANSI no tom Monet (mesma luminosidade, matizes clássicos puxados para a cor do tema)
        $L = if ($escuro) { 0.70 } else { 0.40 }; $LB = if ($escuro) { 0.80 } else { 0.32 }; $S = if ($escuro) { 0.55 } else { 0.60 }
        function A($h, $l = $L, $s = $S) { ConvertTo-MonetHex (($h + 360) % 360) $s $l }
        $tint = { param($h) $h + 0.12 * ((($hue - $h + 540) % 360) - 180) }   # puxa 12% para o matiz do tema
        $sch = [ordered]@{
            name = 'Monet'
            background = $P.surface; foreground = $P.onSurface; cursorColor = $P.primary; selectionBackground = $P.secCont
            black = $P.high; red = (A (& $tint 5)); green = (A (& $tint 130)); yellow = (A (& $tint 48)); blue = (A (& $tint 215))
            purple = (A (& $tint 285)); cyan = (A (& $tint 185)); white = $P.ink
            brightBlack = $P.outline; brightRed = (A (& $tint 5) $LB); brightGreen = (A (& $tint 130) $LB); brightYellow = (A (& $tint 48) $LB)
            brightBlue = (A (& $tint 215) $LB); brightPurple = (A (& $tint 285) $LB); brightCyan = (A (& $tint 185) $LB); brightWhite = $P.onSurface
        }
        New-Item -ItemType Directory -Force (Split-Path $frag) | Out-Null
        @{ schemes = @($sch) } | ConvertTo-Json -Depth 4 | Set-Content $frag -Encoding UTF8
        Set-WtDefaultScheme 'Monet'; $feito += 'Terminal'
    }
}

# ---------------- VS Code / Cursor ----------------
foreach ($cs in "$env:APPDATA\Code\User\settings.json", "$env:APPDATA\Cursor\User\settings.json") {
    if (-not (Test-Path $cs)) { continue }
    $t = [IO.File]::ReadAllText($cs)
    $t = [regex]::Replace($t, '(?s),?\s*"workbench\.colorCustomizations"\s*:\s*\{[^{}]*"//monet"[^{}]*\}', '')
    if ($cfg.appsCode -ne $false) {
        $cc = "`"workbench.colorCustomizations`": { `"//monet`": `"gerado pelo Papel de parede e estilo`", `"focusBorder`": `"$($P.primary)`", `"button.background`": `"$($P.primary)`", `"button.foreground`": `"$($P.onPrimary)`", `"activityBarBadge.background`": `"$($P.primary)`", `"statusBar.background`": `"$($P.cont)`", `"titleBar.activeBackground`": `"$($P.surface)`", `"sideBar.background`": `"$($P.surface)`", `"editor.background`": `"$($P.surface)`", `"activityBar.background`": `"$($P.surface)`", `"tab.activeBorderTop`": `"$($P.primary)`", `"progressBar.background`": `"$($P.primary)`" }"
        $t = $t.TrimEnd(); $t = $t.Substring(0, $t.LastIndexOf('}')).TrimEnd()
        $t = if ($t.EndsWith('{')) { "$t`n    $cc`n}" } else { "$t,`n    $cc`n}" }
    }
    [IO.File]::WriteAllText($cs, $t, (New-Object Text.UTF8Encoding $false)); $feito += (Split-Path (Split-Path (Split-Path $cs)) -Leaf)
}

# ---------------- Brave ----------------
$pol = 'SOFTWARE\Policies\BraveSoftware\Brave'
if (Test-Path "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser") {
    $k = [Microsoft.Win32.Registry]::LocalMachine.CreateSubKey($pol)
    if ($cfg.appsBrave -eq $false) { $k.DeleteValue('BrowserThemeColor', $false); $feito += 'Brave: removido' }
    else { $k.SetValue('BrowserThemeColor', $P.primary); $feito += 'Brave' }
    $k.Close()
}
Write-Host "Apps: $($feito -join ', ') (primária $($P.primary))."
Stop-Transcript | Out-Null
