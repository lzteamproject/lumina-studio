# Troca a fonte de toda a interface do Windows (Segoe UI / Segoe UI Variable) por outra.
# Método: desregistra as Segoe UI em HKLM\...\Fonts e aponta FontSubstitutes para a fonte escolhida.
# Os arquivos originais não são tocados; os valores originais ficam em fonte-original.json (e .reg).
# config.json: fonte ('' = padrão do Windows). Precisa sair e entrar de novo na conta para valer em tudo.
# Rodar como administrador.

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'monet-paleta.ps1')
Start-Transcript -Path (Join-Path $PSScriptRoot 'fonte.log') -Force | Out-Null

$cfg = Get-MonetConfig
$alvo = "$($cfg.fonte)".Trim()
$estadoFile = Join-Path $script:MonetBase 'fonte-aplicada.txt'
$origFile = Join-Path $script:MonetBase 'fonte-original.json'
$fontsKey = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
$subKey = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\FontSubstitutes'
$segoes = 'Segoe UI', 'Segoe UI Variable', 'Segoe UI Variable Display', 'Segoe UI Variable Text', 'Segoe UI Variable Small',
          'Segoe UI Light', 'Segoe UI Semilight', 'Segoe UI Semibold', 'Segoe UI Black'

$aplicada = if (Test-Path $estadoFile) { (Get-Content $estadoFile -Raw).Trim() } else { '' }
if ($alvo -eq $aplicada) { Write-Host "Fonte: sem mudança ($(if ($alvo) { $alvo } else { 'padrão' }))."; Stop-Transcript | Out-Null; return }

# instala para todos os usuários as fontes que o app deixou em ...\fontes (a substituição precisa delas no sistema)
$stage = Join-Path $script:MonetBase 'fontes'
if (Test-Path $stage) {
    Add-Type -AssemblyName PresentationCore
    $fk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($fontsKey, $true)
    foreach ($f in Get-ChildItem $stage -File | Where-Object { $_.Extension -in '.ttf', '.otf', '.ttc' }) {
        $dst = Join-Path "$env:WINDIR\Fonts" $f.Name
        if (-not (Test-Path $dst)) { Copy-Item -LiteralPath $f.FullName $dst }
        $gt = New-Object Windows.Media.GlyphTypeface ([Uri]$dst)
        $en = [Globalization.CultureInfo]::GetCultureInfo('en-US')
        $fam = $gt.Win32FamilyNames[$en]; if (-not $fam) { $fam = @($gt.Win32FamilyNames.Values)[0] }
        $face = $gt.FaceNames[$en]; $full = if ($face -and $face -ne 'Regular') { "$fam $face" } else { $fam }
        $kind = if ($f.Extension -ieq '.otf') { 'OpenType' } else { 'TrueType' }
        $fk.SetValue("$full ($kind)", $f.Name)
    }
    $fk.Close()
}

$fk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($fontsKey, $true)
$sk = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($subKey, $true)
$ehSegoe = { param($n) $b = ($n -replace '\s*\((TrueType|OpenType)\)$', ''); $b -match '^Segoe UI( Variable| Light| Semilight| Semibold| Black| Bold| Italic|$)' -and $b -notmatch 'Emoji|Symbol|Historic' }

# guarda os originais uma vez (valores e um .reg de segurança)
if (-not (Test-Path $origFile)) {
    $o = [ordered]@{ fonts = [ordered]@{}; subs = [ordered]@{} }
    foreach ($n in $fk.GetValueNames()) { if (& $ehSegoe $n) { $o.fonts[$n] = $fk.GetValue($n) } }
    foreach ($n in $segoes) { $o.subs[$n] = $sk.GetValue($n) }
    $o | ConvertTo-Json -Depth 4 | Set-Content $origFile -Encoding UTF8
    & reg.exe export "HKLM\$fontsKey" (Join-Path $script:MonetBase 'fontes-original.reg') /y | Out-Null
}
$o = Get-Content $origFile -Raw -Encoding UTF8 | ConvertFrom-Json

if (-not $alvo) {
    foreach ($p in $o.fonts.PSObject.Properties) { $fk.SetValue($p.Name, [string]$p.Value) }
    foreach ($p in $o.subs.PSObject.Properties) { if ($p.Value) { $sk.SetValue($p.Name, [string]$p.Value) } else { $sk.DeleteValue($p.Name, $false) } }
    $msg = 'Fonte: Segoe UI restaurada.'
} else {
    Add-Type -AssemblyName PresentationCore
    $existe = [Windows.Media.Fonts]::SystemFontFamilies | Where-Object { $_.Source -ieq $alvo }
    if (-not $existe) { Write-Host "Fonte '$alvo' não está instalada; nada mudou."; $fk.Close(); $sk.Close(); Stop-Transcript | Out-Null; return }
    foreach ($p in $o.fonts.PSObject.Properties) { $fk.SetValue($p.Name, '') }
    foreach ($n in $segoes) { $sk.SetValue($n, $alvo) }
    $msg = "Fonte: interface trocada para '$alvo' (vale por completo depois de sair e entrar na conta)."
}
$fk.Close(); $sk.Close()
Set-Content $estadoFile $alvo -Encoding UTF8
# avisa os programas abertos que as fontes mudaram
Add-Type -Namespace MonetFont -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern System.IntPtr SendMessageTimeout(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l, uint f, uint t, out System.IntPtr r);' -ErrorAction SilentlyContinue
$r = [IntPtr]::Zero; [void][MonetFont.Native]::SendMessageTimeout([IntPtr]0xffff, 0x001D, [IntPtr]::Zero, [IntPtr]::Zero, 2, 1000, [ref]$r)
Write-Host $msg
Stop-Transcript | Out-Null
