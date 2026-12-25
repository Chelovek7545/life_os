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
#ifndef InstallerAppId
  #define InstallerAppId "{{E858C68F-BB7A-46D1-8CDE-C3667803EE64}"
#endif
#ifndef ShortcutName
  #define ShortcutName "Pulse"
#endif

[Setup]
; Keep this ID unchanged across releases.
AppId={#InstallerAppId}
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
Name: "{autoprograms}\{#ShortcutName}"; Filename: "{app}\Pulse.exe"; WorkingDir: "{app}"
Name: "{autodesktop}\{#ShortcutName}"; Filename: "{app}\Pulse.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\Pulse.exe"; Description: "{cm:LaunchProgram,Pulse}"; Flags: nowait postinstall skipifsilent; Check: not IsUpdateInstall
Filename: "{app}\Pulse.exe"; Flags: nowait; Check: IsUpdateInstall

; No deletion rules for databases, preferences, vaults or user-created files.

[Code]
function OpenProcess(Access: Cardinal; Inherit: Boolean; ProcessId: Cardinal): THandle;
  external 'OpenProcess@kernel32.dll stdcall';
function WaitForSingleObject(Handle: THandle; Milliseconds: Cardinal): Cardinal;
  external 'WaitForSingleObject@kernel32.dll stdcall';
function CloseHandle(Handle: THandle): Boolean;
  external 'CloseHandle@kernel32.dll stdcall';

function IsUpdateInstall: Boolean;
begin
  Result := ExpandConstant('{param:PULSEUPDATE|0}') = '1';
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ProcessId: Cardinal;
  ProcessHandle: THandle;
begin
  Result := '';
  ProcessId := StrToIntDef(ExpandConstant('{param:WAITPID|0}'), 0);
  if IsUpdateInstall and (ProcessId <> 0) then begin
    ProcessHandle := OpenProcess($00100000, False, ProcessId);
    if ProcessHandle <> 0 then begin
      try
        if WaitForSingleObject(ProcessHandle, 120000) <> 0 then
          Result := 'Pulse is still saving data. Close Pulse and retry the update.';
      finally
        CloseHandle(ProcessHandle);
      end;
    end;
  end;
end;
