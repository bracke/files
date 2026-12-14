; Inno Setup script for Files' Windows installer.
;
;   iscc /DAppVersion=0.1.0 /DNumericVersion=0.1.0.0 /DSourceDir=STAGED
;        /DOutputDir=OUT /DOutputName=files-0.1.0-windows-x86_64-setup
;        packaging\windows\files.iss
;
; STAGED is the folder the zip package is made from (bin\files.exe with
; its DLLs, share\, README.md, INSTALL.md, the licences). It is installed as it is, so the
; program keeps finding share\ beside bin\. A user without administrator
; rights can install for themselves alone; the setup asks.
;
; The installer is not signed: Windows SmartScreen warns about it until
; "More info" and "Run anyway" are chosen.

#ifndef AppVersion
  #error AppVersion must be defined
#endif
#ifndef NumericVersion
  #error NumericVersion must be defined
#endif
#ifndef SourceDir
  #error SourceDir must be defined
#endif
#ifndef OutputDir
  #error OutputDir must be defined
#endif
#ifndef OutputName
  #error OutputName must be defined
#endif

[Setup]
; Identifies the application to Windows across versions: never change it.
AppId={{DE7084B4-D7EC-4C7D-95B4-DD74E5417BA8}
AppName=Files
AppVersion={#AppVersion}
AppVerName=Files {#AppVersion}
AppPublisher=Bent Bracke
AppPublisherURL=https://github.com/bracke/files
AppSupportURL=https://github.com/bracke/files/issues
VersionInfoVersion={#NumericVersion}
DefaultDirName={autopf}\Files
DefaultGroupName=Files
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\bin\files.exe
; The setup program's own icon, the one files.exe carries (relative to this
; script).
SetupIconFile=files.ico
OutputDir={#OutputDir}
OutputBaseFilename={#OutputName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Dirs]
; Where files writes its error log (Guikit.Error_Log); made here so the
; shortcut below opens it even before anything has been logged. Kept on
; uninstall: the log is the user's.
Name: "{localappdata}\files"; Flags: uninsneveruninstall

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Files"; Filename: "{app}\bin\files.exe"; WorkingDir: "{app}"
Name: "{autodesktop}\Files"; Filename: "{app}\bin\files.exe"; WorkingDir: "{app}"; Tasks: desktopicon
Name: "{autoprograms}\Files error log"; Filename: "{win}\explorer.exe"; Parameters: """{localappdata}\files"""

[Run]
Filename: "{app}\bin\files.exe"; Description: "{cm:LaunchProgram,Files}"; Flags: nowait postinstall skipifsilent
