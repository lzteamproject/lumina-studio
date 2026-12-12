Start-Transcript C:\ProgramData\MonetIconPack\ngen.log -Force
$ngen = Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'ngen.exe'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing, System.Windows.Forms, System.Xaml, UIAutomationClient, UIAutomationTypes
[AppDomain]::CurrentDomain.GetAssemblies() | Where-Object { $_.Location -and -not $_.IsDynamic -and $_.Location -notlike '*\Temp\*' } | ForEach-Object {
    $n = Split-Path $_.Location -Leaf; & $ngen install $_.Location /nologo /silent | Out-Null; "ok $n"
}
& $ngen executeQueuedItems /nologo /silent | Out-Null
'fim'
Stop-Transcript