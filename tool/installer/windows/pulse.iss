; Compile through tool/ci/build_windows_installer.ps1.
#ifndef AppVersion
  #error AppVersion must be supplied
#endif
#ifndef BuildNumber
  #error BuildNumber must be supplied
#endif
#ifndef SourceDirectory
  #error SourceDirectory must be supplied
#endif
#ifndef OutputDirectory
  #error OutputDirectory must be supplied
#endif

[Setup]
; Keep this ID unchanged across releases.
AppId={{E858C68F-BB7A-46D1-8CDE-C3667803EE64}
AppName=Pulse
AppVersion={#AppVersion}
AppVerName=Pulse {#AppVersion}
VersionInfoVersion={#AppVersion}.{#BuildNumber}
DefaultDirName={localappdata}\Programs\Pulse
DefaultGroupName=Pulse
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#OutputDirectory}
OutputBaseFilename=Pulse-{#AppVersion}-windows-x64-Setup
SetupIconFile=..\..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\Pulse.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
; Users must save their work and close Pulse before replacing locked files.
CloseApplications=no
RestartApplications=no
UsePreviousAppDir=yes
UsePreviousTasks=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; Includes the same Flutter bundle and app-local VC++ runtime as the ZIP.
Source: "{#SourceDirectory}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Pulse"; Filename: "{app}\Pulse.exe"; WorkingDir: "{app}"
Name: "{autodesktop}\Pulse"; Filename: "{app}\Pulse.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\Pulse.exe"; Description: "{cm:LaunchProgram,Pulse}"; Flags: nowait postinstall skipifsilent

; No deletion rules for databases, preferences, vaults or user-created files.
