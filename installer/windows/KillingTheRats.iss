; Inno Setup script for KillingTheRats (Phase 9).
;
;   iscc /DAppVersion=0.9.0 /DSourceDir=..\..\app\build\windows\x64\runner\Release KillingTheRats.iss
;
; Per-user install (no administrator rights): the app and hs-agent run as the
; normal user, and %LOCALAPPDATA%\KillingTheRats belongs to that same user, so
; the uninstaller can clean it up. build.ps1 signs the files before this runs
; and signs the resulting setup .exe (SignTool below does the uninstaller).

#ifndef AppVersion
  #define AppVersion "0.9.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\app\build\windows\x64\runner\Release"
#endif

[Setup]
AppId={{7C1F4B2E-6E7B-4C1D-9B8A-4B5F0A8E2D31}
AppName=KillingTheRats
AppVersion={#AppVersion}
AppVerName=KillingTheRats {#AppVersion}
AppPublisher=KillingTheRats
DefaultDirName={localappdata}\Programs\KillingTheRats
DefaultGroupName=KillingTheRats
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputBaseFilename=KillingTheRats-{#AppVersion}-setup
OutputDir=..\..\build\installer
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\killingtherats.exe
UninstallDisplayName=KillingTheRats
CloseApplications=yes
RestartApplications=no
LicenseFile=..\..\LICENSE
#ifdef SignTool
SignTool={#SignTool}
SignedUninstaller=yes
#endif

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "dutch"; MessagesFile: "compiler:Languages\Dutch.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; Everything flutter build windows produced: the app, Flutter, plugins,
; hs_core_ffi.dll + hs-agent.exe + freshclam.exe + ClamAV/OpenSSL/YARA DLLs,
; and data\rules\yara with its MANIFEST.sha256.
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\KillingTheRats"; Filename: "{app}\killingtherats.exe"
Name: "{autodesktop}\KillingTheRats"; Filename: "{app}\killingtherats.exe"; Tasks: desktopicon

[Registry]
; Protection starts at login without the window; the app keeps these in
; sync with Settings → Start at login. Removed on uninstall.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "KillingTheRatsAgent"; ValueData: """{app}\hs-agent.exe"""; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "nl.killingtherats.killingtherats"; Flags: uninsdeletevalue dontcreatekey

[Run]
Filename: "{app}\hs-agent.exe"; Flags: nowait runhidden
Filename: "{app}\killingtherats.exe"; Description: "{cm:LaunchProgram,KillingTheRats}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; Stop protection and the app before their files are removed.
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM hs-agent.exe"; Flags: runhidden; RunOnceId: "StopAgent"
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM killingtherats.exe"; Flags: runhidden; RunOnceId: "StopApp"

[Code]
var
  KeepData: Boolean;

function InitializeUninstall(): Boolean;
begin
  KeepData := True;
  if not UninstallSilent() then
    KeepData := MsgBox('Keep quarantined files and scan history?' + #13#10#13#10 +
      'Choose Yes if you might reinstall KillingTheRats later. Choose No to remove everything.',
      mbConfirmation, MB_YESNO) = IDYES;
  Result := True;
end;

{ Deletes %LOCALAPPDATA%\KillingTheRats, or everything in it except the
  quarantine vault and the history database (same rule as the macOS
  uninstaller, lib/services/uninstall_service.dart). }
procedure RemoveData();
var
  Root: String;
  FindRec: TFindRec;
  Name: String;
begin
  Root := ExpandConstant('{localappdata}\KillingTheRats');
  if not DirExists(Root) then Exit;
  if not KeepData then
  begin
    DelTree(Root, True, True, True);
    Exit;
  end;
  if FindFirst(Root + '\*', FindRec) then
  begin
    try
      repeat
        Name := FindRec.Name;
        if (Name <> '.') and (Name <> '..') and (Name <> 'quarantine') and
           (Name <> 'killingtherats.sqlite') and (Name <> 'killingtherats.sqlite-wal') and
           (Name <> 'killingtherats.sqlite-shm') then
        begin
          if FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY <> 0 then
            DelTree(Root + '\' + Name, True, True, True)
          else
            DeleteFile(Root + '\' + Name);
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then RemoveData();
end;
