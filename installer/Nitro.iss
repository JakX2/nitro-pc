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
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional shortcuts:"; Flags: unchecked

[Files]
; The staging script supplies only approved files, never saves, logs or INIs.
Source: "{#PayloadDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Play Nitro"; Filename: "{app}\nitro.exe"; WorkingDir: "{app}"
Name: "{group}\Nitro Settings"; Filename: "{app}\Nitro Launcher.cmd"; WorkingDir: "{app}"; IconFilename: "{app}\nitro.exe"
Name: "{autodesktop}\Nitro PC"; Filename: "{app}\nitro.exe"; WorkingDir: "{app}"; Tasks: desktopicon
Name: "{group}\Uninstall Nitro PC"; Filename: "{uninstallexe}"

[Run]
Filename: "{app}\Nitro Launcher.cmd"; Description: "Open Nitro settings"; WorkingDir: "{app}"; Flags: postinstall shellexec skipifsilent nowait unchecked

; No UninstallDelete entries. Runtime-created saves, settings, shader
; caches and logs are not installed files and are deliberately retained.
