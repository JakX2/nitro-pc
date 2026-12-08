; Owner-local Nitro preview. Build via tools/build_installer.py.
#ifndef PayloadDir
  #error PayloadDir must point to a prepared private payload
#endif
[Setup]
AppId={{E982C9C5-1D38-4E9A-980C-5E3E07776F81}
AppName=Need for Speed Nitro PC
AppVersion=0.1.0-preview
AppPublisher=Nitro PC community project
DefaultDirName={localappdata}\Programs\Nitro PC
DefaultGroupName=Nitro PC
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\nitro.exe
OutputBaseFilename=Nitro-PC-Preview-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no
SetupLogging=yes

[Tasks]
Name: "desktopicon"; Description: "Create desktop shortcuts (game and settings)"; GroupDescription: "Additional shortcuts:"; Flags: unchecked

[Files]
; Explicit non-recursive file allowlist: never package disc files, fonts,
; icons, personal data or additional directories, even if present in payload.
Source: "{#PayloadDir}\nitro.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\nitro-pad-capture.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\nitro-disc-import.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\EXTRACTOR-LICENSES.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\symbols.tsv"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\Nitro Launcher.cmd"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\GAME-DATA.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\nitro_launcher.ps1"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\nitro_control_schemes.ps1"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\nitro_custom_bindings.ps1"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\nitro_custom_pad.ps1"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\nitro_pad_capture.ps1"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\NitroKeyCapture.cs"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\nitro_data_import.ps1"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\NitroDataImport.cs"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\nitro_keys_arrows.txt"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\nitro_keys_wasd.txt"; DestDir: "{app}\launcher"; Flags: ignoreversion
Source: "{#PayloadDir}\launcher\nitro_keys_wii_classic.txt"; DestDir: "{app}\launcher"; Flags: ignoreversion

[Dirs]
Name: "{app}\game-data"; Flags: uninsneveruninstall


[Icons]
Name: "{group}\Play Nitro"; Filename: "{app}\nitro.exe"; WorkingDir: "{app}"
Name: "{group}\Nitro Settings"; Filename: "{app}\Nitro Launcher.cmd"; WorkingDir: "{app}"; IconFilename: "{app}\nitro.exe"
Name: "{autodesktop}\Nitro PC"; Filename: "{app}\nitro.exe"; WorkingDir: "{app}"; Tasks: desktopicon
Name: "{autodesktop}\Nitro Settings"; Filename: "{app}\Nitro Launcher.cmd"; WorkingDir: "{app}"; IconFilename: "{app}\nitro.exe"; Tasks: desktopicon
Name: "{group}\Uninstall Nitro PC"; Filename: "{uninstallexe}"

[Run]
Filename: "{app}\Nitro Launcher.cmd"; Parameters: "-ImportData"; Description: "Import your own game data"; WorkingDir: "{app}"; Flags: postinstall shellexec skipifsilent waituntilterminated
Filename: "{app}\Nitro Launcher.cmd"; Description: "Open Nitro settings"; WorkingDir: "{app}"; Flags: postinstall shellexec skipifsilent nowait unchecked

; No UninstallDelete entries. Runtime-created saves, settings, shader
; caches and logs are not installed files and are deliberately retained.
