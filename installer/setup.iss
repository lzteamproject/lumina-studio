; Lumina Studio — Instalador Oficial (Inno Setup 6)
#define MyAppName "Lumina Studio"
#define MyAppVersion "1.0.2"
#define MyAppPublisher "lzteamproject"
#define MyAppURL "https://github.com/lzteamproject/lumina-studio"

[Setup]
AppId={{8F9B3A12-5C41-4D88-9F02-E8A7C6B14D90}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
VersionInfoCompany={#MyAppPublisher}
VersionInfoCopyright=Copyright (C) 2026 lzteamproject
VersionInfoDescription=Lumina Studio — Suite Material You 3 para Windows 11
VersionInfoProductName={#MyAppName}
VersionInfoProductVersion={#MyAppVersion}
DefaultDirName={commonappdata}\MonetIconPack
DisableDirPage=yes
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=LuminaStudio-Setup-v{#MyAppVersion}
SetupIconFile=..\app\scripts\estilo.ico
UninstallDisplayIcon={app}\scripts\estilo.ico
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.22000

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Types]
Name: "full"; Description: "Instalação Completa (Recomendado)"
Name: "visual"; Description: "Apenas Visual (App + Monet + Windhawk)"
Name: "custom"; Description: "Personalizada"; Flags: iscustom

[Components]
Name: "core"; Description: "Lumina Studio + Engine Monet (App, Temas, Sons e Cursores)"; Types: full visual custom; Flags: fixed
Name: "windhawk"; Description: "Perfil Windhawk (Dock flutuante, Menu Iniciar, Pesquisa, Notificações e Configurações)"; Types: full visual
Name: "kinetic"; Description: "PulseLyrics + Bridge (instala automático se houver Wallpaper Engine)"; Types: full
Name: "audiofx"; Description: "Áudio FX — Instalar Equalizer APO via winget"; Types: full
Name: "pcmanager"; Description: "Assistência do Dispositivo — Instalar Microsoft PC Manager via winget"; Types: full

[Tasks]
Name: "desktopicon"; Description: "Criar atalho na Área de Trabalho"; GroupDescription: "Atalhos adicionais:"

[Files]
; App core scripts
Source: "..\app\scripts\*"; DestDir: "{app}\scripts"; Flags: ignoreversion recursesubdirs createallsubdirs; Components: core
; Presets
Source: "..\app\presets\*"; DestDir: "{app}\presets"; Flags: ignoreversion recursesubdirs createallsubdirs; Components: core
; Assets (Sons e Cursores)
Source: "..\app\assets\sons\*"; DestDir: "{app}\sons"; Flags: ignoreversion recursesubdirs createallsubdirs; Components: core
Source: "..\app\assets\cursores\*"; DestDir: "{app}\cursores"; Flags: ignoreversion recursesubdirs createallsubdirs; Components: core
; Windhawk curated preset
Source: "..\windhawk\*"; DestDir: "{app}\windhawk"; Flags: ignoreversion recursesubdirs createallsubdirs; Components: windhawk
; Kinetic Lyrics YTM + Bridge
Source: "..\extras\kinetic-lyrics-ytm\*"; DestDir: "{app}\extras\kinetic-lyrics-ytm"; Flags: ignoreversion recursesubdirs createallsubdirs; Components: kinetic
Source: "..\extras\kinetic-lyrics-bridge\*"; DestDir: "{app}\extras\kinetic-lyrics-bridge"; Flags: ignoreversion recursesubdirs createallsubdirs; Components: kinetic
; Post-install / Uninstall helper scripts
Source: "install-post.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion; Components: core
Source: "uninstall-post.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion; Components: core

[Code]
function GetPostInstallArgs(Param: String): String;
var
  Args: String;
begin
  Args := '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\installer\install-post.ps1') + '" -BaseDir "' + ExpandConstant('{app}') + '"';
  if WizardIsComponentSelected('windhawk') then
    Args := Args + ' -InstallWindhawk';
  if WizardIsComponentSelected('kinetic') then
    Args := Args + ' -InstallKineticLyrics';
  if WizardIsComponentSelected('audiofx') then
    Args := Args + ' -InstallAudioFx';
  if WizardIsComponentSelected('pcmanager') then
    Args := Args + ' -InstallPcManager';
  if WizardIsTaskSelected('desktopicon') then
    Args := Args + ' -DesktopShortcut';
  Result := Args;
end;

[Run]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "{code:GetPostInstallArgs}"; StatusMsg: "Configurando tema Monet, Windhawk e integrações..."; Flags: runhidden waituntilterminated
Filename: "{sys}\conhost.exe"; Parameters: "--headless ""{sys}\WindowsPowerShell\v1.0\powershell.exe"" -STA -NoProfile -ExecutionPolicy Bypass -File ""{app}\scripts\estilo.ps1"""; Description: "Abrir Lumina Studio agora"; Flags: nowait postinstall skipifsilent runasoriginaluser

[UninstallRun]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\installer\uninstall-post.ps1"" -BaseDir ""{app}"""; RunOnceId: "LuminaStudioUninstall"; Flags: runhidden waituntilterminated
