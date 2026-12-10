; RexxHTTP for Education: the installer for Windows (NSIS 3)
; ===========================================================
;
; This file is part of the RexxHTTP for Education package
; [See https://rexx.epbcn.com/rexxhttp-education/]
;
; Copyright (c) 2006-2026 Josep Maria Blasco <josep.maria.blasco@epbcn.com>
;
; License: Apache License 2.0 (https://www.apache.org/licenses/LICENSE-2.0)
;
; A wizard around the Rexx installer. The wizard carries the package and an
; Apache (Apache Lounge's Win64 build), checks that the machine has ooRexx
; and the Visual C++ runtime, and offers to fetch what is missing. The work
; itself (unpacking Apache, configuring it, deploying RexxHTTP and the sample
; site, starting Apache, asking it for the home page) is done by
; install.rex, exactly as when it is run by hand; what it prints is shown in
; the wizard. Uninstalling runs uninstall.rex in the same way.
;
; How it is started decides what it does:
;
;   - started normally, it installs for the current user only, with no
;     administrator rights: under the user's profile, with no Windows
;     service, Apache answering on this machine only (install.rex --user);
;   - started as an administrator, it installs for the machine: Apache as a
;     Windows service (install.rex with no --user).
;
; Command line (all optional):
;
;   /S        Silent: no wizard. The exit code is 0 when all went well.
;   /USER     Install for the current user even when started as an
;             administrator.
;   /PORT=N   The port Apache listens on. By default, 80 if it is free, or
;             else the first free port of 8080 to 8089.
;   /MODORX   Serve RexxHTTP through mod_orx (install.rex --mod-orx), when
;             this installer carries it. With the wizard, a check box.
;   /D=PATH   Where to install (the last argument, with no quotes even when
;             the path has blanks). By default, C:\Apache24 for the machine
;             and %USERPROFILE%\Apache24 for the current user.
;
; In silent mode, what install.rex prints goes to
; %TEMP%\rexxhttp-education-install.log (and, when uninstalling, to
; %TEMP%\rexxhttp-education-uninstall.log).
;
; Exit codes in silent mode: 0, installed; 2, stopped before starting
; (not a 64-bit Windows, the directory exists, already installed); 3, ooRexx
; is missing or too old; 4, the Visual C++ runtime is missing and could not
; be installed; 5, install.rex failed (see the log).
;
; To build it, see build.sh, which passes these on makensis's command line:
;
;   PKGDIR          the package, unpacked
;   APACHE_ZIP      Apache Lounge's Win64 ZIP
;   APACHE_VERSION  its version, for the texts
;   VERSION         the version of this installer, as YYYY.MM.DD or, for a
;                   second release on the same day, YYYY.MM.DD.N
;   FILEVERSION     the same with four numbers, as Windows wants it
;   OUTFILE         the installer to write
;   MODORX          defined when the package carries mod_orx's binaries
;                   (install/windows/mod_orx): the wizard then offers it

!ifndef PKGDIR
  !error "PKGDIR is not defined: build this installer with build.sh"
!endif
!ifndef APACHE_ZIP
  !error "APACHE_ZIP is not defined: build this installer with build.sh"
!endif
!ifndef APACHE_VERSION
  !define APACHE_VERSION "2.4"
!endif
!ifndef VERSION
  !define VERSION "0.0.0"
!endif
!ifndef FILEVERSION
  !define FILEVERSION "${VERSION}.0"
!endif
!ifndef OUTFILE
  !define OUTFILE "rexxhttp-education-setup.exe"
!endif

!define NAME        "RexxHTTP for Education"
!define HOMEPAGE    "https://rexx.epbcn.com/rexxhttp-education/"
!define REGKEY      "Software\Microsoft\Windows\CurrentVersion\Uninstall\RexxHTTP for Education"
!define UNINSTALLER "uninstall-rexxhttp-education.exe"
; Our own corner of the server root: the Rexx uninstaller and install.ini.
!define OWNDIR      "rexxhttp-education"

; What the machine must have, and where to get it.
!define OOREXX_NEEDS "5.3.0 r13934"
!define OOREXX_URL   "https://sourceforge.net/projects/oorexx/files/oorexx/5.3.0beta/"
!define VCREDIST_URL "https://aka.ms/vc14/vc_redist.x64.exe"
!define VCREDIST_KEY "SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\X64"
; The oldest Visual C++ 14 runtime that is accepted, as its minor version.
!ifndef VCREDIST_MIN_MINOR
  !define VCREDIST_MIN_MINOR 40
!endif

Unicode true
ManifestDPIAware true
SetCompressor /SOLID lzma
; Never ask for elevation: whether the installer was started as an
; administrator is what chooses between the two kinds of installation.
RequestExecutionLevel user

Name "${NAME}"
OutFile "${OUTFILE}"
InstallDir ""
ShowInstDetails show
ShowUninstDetails show
BrandingText "${NAME} ${VERSION}"

VIProductVersion "${FILEVERSION}"
VIAddVersionKey "ProductName"     "${NAME}"
VIAddVersionKey "FileDescription" "${NAME} installer"
VIAddVersionKey "FileVersion"     "${VERSION}"
VIAddVersionKey "ProductVersion"  "${VERSION}"
VIAddVersionKey "LegalCopyright"  "(c) 2006-2026 Josep Maria Blasco. Apache License 2.0."
VIAddVersionKey "Comments"        "Carries Apache httpd ${APACHE_VERSION} (Apache Lounge, Win64)."

!include "MUI2.nsh"
!include "nsDialogs.nsh"
!include "LogicLib.nsh"
!include "x64.nsh"
!include "FileFunc.nsh"
!include "TextFunc.nsh"

Var Mode          ; "user" or "service"
Var PortArg       ; what --port gets: a number, or "auto"
Var WelcomeText
Var RexxDir       ; ooRexx's directory, when rexx.exe is not on our PATH
Var RexxOK        ; 1 when ooRexx is there and recent enough
Var RexxFound     ; what the check printed (the version), or ""
Var VCOK          ; 1 when the Visual C++ runtime is there and recent enough
Var VCFound       ; its version, or ""
Var RexxArgs      ; scratch: the arguments of the Rexx program to run
Var RexxLog       ; scratch: where its output goes in silent mode
Var CanRemove     ; uninstaller: 1 when $INSTDIR is one of our installations
Var ModOrx        ; 1 to serve RexxHTTP through mod_orx (install.rex --mod-orx)
!ifdef MODORX
Var ModOrxBox     ; its check box, on the "Options" page
!endif

; Controls of the "Checking your computer" page.
Var RexxStatus
Var RexxButton
Var VCStatus
Var VCButton

;------------------------------------------------------------------------------
; Pages
;------------------------------------------------------------------------------

!define MUI_ABORTWARNING

!define MUI_WELCOMEPAGE_TITLE "Welcome to ${NAME}"
!define MUI_WELCOMEPAGE_TEXT  "$WelcomeText"
!insertmacro MUI_PAGE_WELCOME

!insertmacro MUI_PAGE_LICENSE "${PKGDIR}/LICENSE"

Page custom ChecksPage ChecksLeave

!ifdef MODORX
Page custom OptionsPage OptionsLeave
!endif

!define MUI_PAGE_CUSTOMFUNCTION_LEAVE DirectoryLeave
!insertmacro MUI_PAGE_DIRECTORY

!insertmacro MUI_PAGE_INSTFILES

!define MUI_FINISHPAGE_TITLE "${NAME} is running"
!define MUI_FINISHPAGE_TEXT  "Apache, RexxHTTP and the sample site are installed, and the site has answered.$\r$\n$\r$\nYou will find ${NAME} in the Start menu: the site, the book, the folder with the pages and, to remove everything, the uninstaller."
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "Open the sample site in my browser"
!define MUI_FINISHPAGE_RUN_FUNCTION OpenSite
!define MUI_FINISHPAGE_LINK "${HOMEPAGE}"
!define MUI_FINISHPAGE_LINK_LOCATION "${HOMEPAGE}"
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"

;------------------------------------------------------------------------------
; What the installer and the uninstaller share
;------------------------------------------------------------------------------

; Is this process running as an administrator? Leaves "1" or "0" in $0.
!macro IsAdmin
  UserInfo::GetAccountType
  Pop $0
  ${If} $0 == "Admin"
    StrCpy $0 1
  ${Else}
    StrCpy $0 0
  ${EndIf}
!macroend

; Where ooRexx's installer says it put ooRexx (the REXX_HOME variable, read
; from the registry: this process's own environment dates from before an
; ooRexx installed while the wizard was open). "" when it does not say.
!macro FindRexxHome
  ReadRegStr $RexxDir HKLM "SYSTEM\CurrentControlSet\Control\Session Manager\Environment" "REXX_HOME"
  ${If} $RexxDir == ""
    ReadRegStr $RexxDir HKCU "Environment" "REXX_HOME"
  ${EndIf}
  ${If} $RexxDir != ""
    ; No trailing backslash, and it must really hold rexx.exe.
    StrCpy $0 $RexxDir "" -1
    ${If} $0 == "\"
      StrCpy $RexxDir $RexxDir -1
    ${EndIf}
    ${IfNot} ${FileExists} "$RexxDir\rexx.exe"
      StrCpy $RexxDir ""
    ${EndIf}
  ${EndIf}
!macroend

; Run "rexx $RexxArgs" and leave its exit code in $0 ("error" when rexx could
; not be started). With the wizard, what it prints is shown as it comes; in
; silent mode it goes to the file $RexxLog. When rexx.exe is not on our PATH
; but ooRexx's directory is known, that directory is put in front of the PATH
; of the command, so that Apache, started from it, finds rexx too.
!macro RunRexx
  ${If} $RexxDir != ""
    StrCpy $1 'set "PATH=$RexxDir;%PATH%" && '
  ${Else}
    StrCpy $1 ""
  ${EndIf}
  ${If} ${Silent}
    nsExec::Exec 'cmd /c "$1rexx.exe $RexxArgs > "$RexxLog" 2>&1"'
  ${Else}
    nsExec::ExecToLog /OEM 'cmd /c "$1rexx.exe $RexxArgs"'
  ${EndIf}
  Pop $0
!macroend

;------------------------------------------------------------------------------
; The checks: ooRexx and the Visual C++ runtime
;------------------------------------------------------------------------------

; Sets $RexxOK and $RexxFound (and $RexxDir, when rexx.exe had to be looked
; for). check-rexx.rex prints the version and ends with 0 when it will do.
Function CheckRexx
  StrCpy $RexxOK 0
  StrCpy $RexxFound ""
  StrCpy $RexxDir ""
  nsExec::ExecToStack /OEM '"rexx.exe" "$PLUGINSDIR\check-rexx.rex"'
  Pop $0
  Pop $1
  ${If} $0 == "error"
    ; Not on our PATH. Installed a moment ago, perhaps.
    !insertmacro FindRexxHome
    ${If} $RexxDir == ""
      Return
    ${EndIf}
    nsExec::ExecToStack /OEM '"$RexxDir\rexx.exe" "$PLUGINSDIR\check-rexx.rex"'
    Pop $0
    Pop $1
    ${If} $0 == "error"
      StrCpy $RexxDir ""
      Return
    ${EndIf}
  ${EndIf}
  ${TrimNewLines} $1 $1
  StrCpy $RexxFound $1 40
  ${If} $0 == 0
    StrCpy $RexxOK 1
  ${EndIf}
FunctionEnd

; Sets $VCOK and $VCFound, from what the runtime's installer leaves in the
; registry.
Function CheckVC
  StrCpy $VCOK 0
  StrCpy $VCFound ""
  ReadRegDWORD $0 HKLM "${VCREDIST_KEY}" "Installed"
  ${If} $0 != 1
    Return
  ${EndIf}
  ReadRegDWORD $1 HKLM "${VCREDIST_KEY}" "Major"
  ReadRegDWORD $2 HKLM "${VCREDIST_KEY}" "Minor"
  ReadRegDWORD $3 HKLM "${VCREDIST_KEY}" "Bld"
  StrCpy $VCFound "$1.$2.$3"
  ${If} $1 > 14
    StrCpy $VCOK 1
  ${ElseIf} $1 == 14
  ${AndIf} $2 >= ${VCREDIST_MIN_MINOR}
    StrCpy $VCOK 1
  ${EndIf}
FunctionEnd

; Download the Visual C++ runtime from Microsoft and run its installer, which
; asks Windows for elevation by itself. $R9 holds its options: /passive (a
; progress bar, no questions) or /quiet.
Function InstallVC
  nsExec::Exec 'curl.exe -sSfL --retry 2 -o "$PLUGINSDIR\vc_redist.x64.exe" "${VCREDIST_URL}"'
  Pop $0
  ${If} $0 != 0
    StrCpy $0 "download"
    Return
  ${EndIf}
  ClearErrors
  ExecWait '"$PLUGINSDIR\vc_redist.x64.exe" /install $R9 /norestart' $0
  ${If} ${Errors}
    StrCpy $0 "run"
  ${EndIf}
FunctionEnd

;------------------------------------------------------------------------------
; .onInit
;------------------------------------------------------------------------------

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "${NAME} needs a 64-bit Windows." /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}
  SetRegView 64
  InitPluginsDir

  ; Which kind of installation: for the machine when we are running as an
  ; administrator, for the current user otherwise or when /USER says so.
  !insertmacro IsAdmin
  ${If} $0 == 1
    StrCpy $Mode "service"
  ${Else}
    StrCpy $Mode "user"
  ${EndIf}
  ${GetParameters} $R0
  ClearErrors
  ${GetOptions} $R0 "/USER" $R1
  ${IfNot} ${Errors}
    StrCpy $Mode "user"
  ${EndIf}
  ClearErrors
  ${GetOptions} $R0 "/PORT=" $PortArg
  ${If} ${Errors}
  ${OrIf} $PortArg == ""
    StrCpy $PortArg "auto"
  ${EndIf}
  StrCpy $ModOrx 0
  !ifdef MODORX
    ClearErrors
    ${GetOptions} $R0 "/MODORX" $R1
    ${IfNot} ${Errors}
      StrCpy $ModOrx 1
    ${EndIf}
  !endif

  ${If} $Mode == "service"
    SetShellVarContext all
    ${If} $INSTDIR == ""
      ReadEnvStr $0 SystemDrive
      StrCpy $INSTDIR "$0\Apache24"
    ${EndIf}
    StrCpy $WelcomeText "This will set up, on this computer, everything that is needed to write web pages in Rexx: the Apache web server (${APACHE_VERSION}), RexxHTTP and a sample site that shows its own source.$\r$\n$\r$\nYou have started this installer as an administrator, so it will install for every user of this computer: Apache will run as a Windows service and start with Windows.$\r$\n$\r$\nTo install for yourself only, with no service, close this and start the installer normally.$\r$\n$\r$\nNothing is changed until you press Install."
  ${Else}
    SetShellVarContext current
    ${If} $INSTDIR == ""
      StrCpy $INSTDIR "$PROFILE\Apache24"
    ${EndIf}
    StrCpy $WelcomeText "This will set up, on this computer, everything that is needed to write web pages in Rexx: the Apache web server (${APACHE_VERSION}), RexxHTTP and a sample site that shows its own source.$\r$\n$\r$\nIt will install for you only, and needs no administrator rights: everything goes into one folder of yours, Apache runs only while you want it to, and it answers on this computer only.$\r$\n$\r$\nTo install Apache as a Windows service instead, for every user, close this and start the installer as an administrator.$\r$\n$\r$\nNothing is changed until you press Install."
  ${EndIf}

  ; Already installed? One installation of each kind at most.
  ReadRegStr $0 SHCTX "${REGKEY}" "InstallLocation"
  ${If} $0 != ""
  ${AndIf} ${FileExists} "$0\${UNINSTALLER}"
    MessageBox MB_ICONINFORMATION "${NAME} is already installed, in $0.$\r$\n$\r$\nTo install it again, remove it first: Start menu, ${NAME}, Uninstall." /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}

  ; The two checks. The wizard shows them on a page of their own; silent
  ; mode settles them here.
  File "/oname=$PLUGINSDIR\check-rexx.rex"     "${PKGDIR}/install/check-rexx.rex"
  File "/oname=$PLUGINSDIR\InstallHelpers.cls" "${PKGDIR}/install/InstallHelpers.cls"
  Call CheckRexx
  Call CheckVC
  ${If} ${Silent}
    ${If} $RexxOK != 1
      SetErrorLevel 3
      Quit
    ${EndIf}
    ${If} $VCOK != 1
      StrCpy $R9 "/quiet"
      Call InstallVC
      Call CheckVC
      ${If} $VCOK != 1
        SetErrorLevel 4
        Quit
      ${EndIf}
    ${EndIf}
    ${If} ${FileExists} "$INSTDIR\*"
      SetErrorLevel 2
      Quit
    ${EndIf}
  ${EndIf}
FunctionEnd

;------------------------------------------------------------------------------
; The page "Checking your computer"
;------------------------------------------------------------------------------

Function ChecksPage
  !insertmacro MUI_HEADER_TEXT "Checking your computer" "${NAME} needs two things that it does not carry."
  nsDialogs::Create 1018
  Pop $0
  ${If} $0 == error
    Abort
  ${EndIf}

  ${NSD_CreateLabel} 0 0 100% 12u "ooRexx ${OOREXX_NEEDS} or later, the Rexx interpreter"
  Pop $0
  CreateFont $1 "$(^Font)" "$(^FontSize)" 700
  SendMessage $0 ${WM_SETFONT} $1 0
  ${NSD_CreateLabel} 8u 14u 62% 20u ""
  Pop $RexxStatus
  ${NSD_CreateButton} 68% 13u 32% 15u "Get ooRexx..."
  Pop $RexxButton
  ${NSD_OnClick} $RexxButton GetRexxClicked

  ${NSD_CreateLabel} 0 44u 100% 12u "The Microsoft Visual C++ runtime (x64), which Apache needs"
  Pop $0
  SendMessage $0 ${WM_SETFONT} $1 0
  ${NSD_CreateLabel} 8u 58u 62% 20u ""
  Pop $VCStatus
  ${NSD_CreateButton} 68% 57u 32% 15u "Install it now"
  Pop $VCButton
  ${NSD_OnClick} $VCButton InstallVCClicked

  ${NSD_CreateButton} 0 92u 32% 15u "Check again"
  Pop $0
  ${NSD_OnClick} $0 CheckAgainClicked
  ${NSD_CreateLabel} 0 114u 100% 24u "Next becomes available when both are in place. If you install ooRexx now, come back to this window and press Check again."
  Pop $0

  Call ShowChecks
  nsDialogs::Show
FunctionEnd

; Put what the checks found on the page, and let Next through only when both
; are in place.
Function ShowChecks
  ${If} $RexxOK == 1
    ${NSD_SetText} $RexxStatus "Found: ooRexx $RexxFound."
    SetCtlColors $RexxStatus 007000 transparent
    ShowWindow $RexxButton ${SW_HIDE}
  ${ElseIf} $RexxFound != ""
    ${NSD_SetText} $RexxStatus "Too old: this computer has ooRexx $RexxFound."
    SetCtlColors $RexxStatus B00000 transparent
    ShowWindow $RexxButton ${SW_SHOW}
  ${Else}
    ${NSD_SetText} $RexxStatus "Not found."
    SetCtlColors $RexxStatus B00000 transparent
    ShowWindow $RexxButton ${SW_SHOW}
  ${EndIf}

  ${If} $VCOK == 1
    ${NSD_SetText} $VCStatus "Found: version $VCFound."
    SetCtlColors $VCStatus 007000 transparent
    ShowWindow $VCButton ${SW_HIDE}
  ${ElseIf} $VCFound != ""
    ${NSD_SetText} $VCStatus "Too old: this computer has version $VCFound."
    SetCtlColors $VCStatus B00000 transparent
    ShowWindow $VCButton ${SW_SHOW}
  ${Else}
    ${NSD_SetText} $VCStatus "Not found."
    SetCtlColors $VCStatus B00000 transparent
    ShowWindow $VCButton ${SW_SHOW}
  ${EndIf}

  ; A label does not repaint itself in its new colour.
  ShowWindow $RexxStatus ${SW_HIDE}
  ShowWindow $RexxStatus ${SW_SHOW}
  ShowWindow $VCStatus ${SW_HIDE}
  ShowWindow $VCStatus ${SW_SHOW}

  GetDlgItem $0 $HWNDPARENT 1
  ${If} $RexxOK == 1
  ${AndIf} $VCOK == 1
    EnableWindow $0 1
  ${Else}
    EnableWindow $0 0
  ${EndIf}
FunctionEnd

Function GetRexxClicked
  ExecShell "open" "${OOREXX_URL}"
  MessageBox MB_ICONINFORMATION "Your browser is opening the page where ooRexx is published.$\r$\n$\r$\nDownload the installer for Windows (64-bit: its name ends in windows.x86_64.exe), run it, and then come back to this window and press Check again."
FunctionEnd

Function InstallVCClicked
  ${NSD_SetText} $VCStatus "Downloading it from Microsoft and installing it. Windows will ask for permission..."
  SetCtlColors $VCStatus 000000 transparent
  ShowWindow $VCStatus ${SW_HIDE}
  ShowWindow $VCStatus ${SW_SHOW}
  EnableWindow $VCButton 0
  StrCpy $R9 "/passive"
  Call InstallVC
  EnableWindow $VCButton 1
  ${If} $0 == "download"
    MessageBox MB_ICONEXCLAMATION "The runtime could not be downloaded. Your browser will now open Microsoft's address for it: run what it downloads, and then press Check again."
    ExecShell "open" "${VCREDIST_URL}"
  ${EndIf}
  Call CheckVC
  Call ShowChecks
  ${If} $VCOK != 1
  ${AndIf} $0 != "download"
    MessageBox MB_ICONEXCLAMATION "The Visual C++ runtime was not installed. Installing it needs an administrator: if you are not one, ask whoever looks after this computer to install it (${VCREDIST_URL}), and then press Check again."
  ${EndIf}
FunctionEnd

Function CheckAgainClicked
  Call CheckRexx
  Call CheckVC
  Call ShowChecks
FunctionEnd

Function ChecksLeave
  ${If} $RexxOK != 1
  ${OrIf} $VCOK != 1
    Abort
  ${EndIf}
FunctionEnd

; The Rexx installer only installs into a directory that does not exist yet.
Function DirectoryLeave
  ${If} ${FileExists} "$INSTDIR\*"
    MessageBox MB_ICONEXCLAMATION "$INSTDIR already exists.$\r$\n$\r$\n${NAME} installs its own Apache into a new folder, and does not touch one that is already there. Please choose another folder."
    Abort
  ${EndIf}
FunctionEnd

!ifdef MODORX
; The options: for now, whether RexxHTTP runs through mod_orx. Off by
; default, while mod_orx is in beta.
Function OptionsPage
  !insertmacro MUI_HEADER_TEXT "Options" "How Apache runs your Rexx programs."
  nsDialogs::Create 1018
  Pop $0
  ${If} $0 == error
    Abort
  ${EndIf}
  ${NSD_CreateCheckbox} 0 0 100% 12u "Serve RexxHTTP through mod_orx (faster; beta)"
  Pop $ModOrxBox
  ${If} $ModOrx == 1
    ${NSD_Check} $ModOrxBox
  ${EndIf}
  ${NSD_CreateLabel} 12u 18u 95% 64u "By default, Apache starts a new ooRexx process for every request (CGI). With mod_orx, an Apache module, a few ooRexx processes stay alive and serve every request: several times faster. The site, the examples and your own programs work in the same way.$\r$\n$\r$\nmod_orx is new, and still in beta. Leave this unchecked if you are not sure."
  Pop $0
  nsDialogs::Show
FunctionEnd

Function OptionsLeave
  ${NSD_GetState} $ModOrxBox $0
  ${If} $0 == ${BST_CHECKED}
    StrCpy $ModOrx 1
  ${Else}
    StrCpy $ModOrx 0
  ${EndIf}
FunctionEnd
!endif

Function OpenSite
  ${If} $Mode == "user"
    ExecShell "open" "$INSTDIR\open.cmd" "" SW_SHOWMINIMIZED
  ${Else}
    ExecShell "open" "$INSTDIR\${NAME}.url"
  ${EndIf}
FunctionEnd

;------------------------------------------------------------------------------
; Installing
;------------------------------------------------------------------------------

Section "Install"
  ; The package and Apache's ZIP go to the temporary directory: install.rex
  ; creates the server root itself, and refuses one that exists.
  DetailPrint "Unpacking ${NAME} and Apache ${APACHE_VERSION}..."
  SetDetailsPrint none
  SetOutPath "$PLUGINSDIR\pkg"
  File /r "${PKGDIR}/*"
  File "/oname=$PLUGINSDIR\apache.zip" "${APACHE_ZIP}"
  ; Not from inside what is deleted when the installer ends.
  SetOutPath "$TEMP"
  ; install.rex creates the server root, but not the directory it goes in.
  ${GetParent} "$INSTDIR" $0
  CreateDirectory "$0"
  SetDetailsPrint both

  StrCpy $RexxArgs '"$PLUGINSDIR\pkg\install\install.rex" --yes --root "$INSTDIR" --apache-zip "$PLUGINSDIR\apache.zip" --port $PortArg'
  ${If} $Mode == "user"
    StrCpy $RexxArgs "$RexxArgs --user"
  ${EndIf}
  ${If} $ModOrx == 1
    StrCpy $RexxArgs "$RexxArgs --mod-orx"
  ${EndIf}
  StrCpy $RexxLog "$TEMP\rexxhttp-education-install.log"
  !insertmacro RunRexx
  ${If} $0 != 0
    DetailPrint ""
    DetailPrint "The installation did not complete (install.rex ended with $0)."
    SetErrorLevel 5
    MessageBox MB_ICONSTOP "The installation did not complete. What went wrong is in the list behind this message: you can copy it with the right button of the mouse." /SD IDOK
    Abort "The installation did not complete."
  ${EndIf}

  ; Our own corner of the server root: what the uninstaller needs.
  SetDetailsPrint none
  SetOutPath "$INSTDIR\${OWNDIR}\install"
  File "${PKGDIR}/install/uninstall.rex"
  File "${PKGDIR}/install/InstallHelpers.cls"
  File "${PKGDIR}/install/Windows.install.orx"
  File "${PKGDIR}/install/Linux.install.orx"
  File "${PKGDIR}/install/Mac.install.orx"
  SetOutPath "$TEMP"
  WriteINIStr "$INSTDIR\${OWNDIR}\install.ini" "Install" "Mode" "$Mode"
  WriteINIStr "$INSTDIR\${OWNDIR}\install.ini" "Install" "Version" "${VERSION}"
  WriteUninstaller "$INSTDIR\${UNINSTALLER}"
  SetDetailsPrint both

  ; The Start menu.
  DetailPrint "Adding ${NAME} to the Start menu..."
  CreateDirectory "$SMPROGRAMS\${NAME}"
  ${If} $Mode == "user"
    CreateShortCut "$SMPROGRAMS\${NAME}\${NAME}.lnk" "$INSTDIR\open.cmd" "" "$INSTDIR\bin\httpd.exe" 0 SW_SHOWMINIMIZED "" "Open the sample site, starting the server if needed"
    CreateShortCut "$SMPROGRAMS\${NAME}\Start the server.lnk" "$INSTDIR\start.cmd" "" "$INSTDIR\bin\httpd.exe" 0 SW_SHOWMINIMIZED
    CreateShortCut "$SMPROGRAMS\${NAME}\Stop the server.lnk" "$INSTDIR\stop.cmd" "" "$INSTDIR\bin\httpd.exe" 0 SW_SHOWMINIMIZED
  ${Else}
    CreateShortCut "$SMPROGRAMS\${NAME}\${NAME}.lnk" "$INSTDIR\${NAME}.url" "" "$INSTDIR\bin\httpd.exe" 0
  ${EndIf}
  CreateShortCut "$SMPROGRAMS\${NAME}\The book (PDF).lnk" "$INSTDIR\htdocs\rexxhttp-education.pdf"
  CreateShortCut "$SMPROGRAMS\${NAME}\The pages of the site (htdocs).lnk" "$INSTDIR\htdocs"
  CreateShortCut "$SMPROGRAMS\${NAME}\Uninstall.lnk" "$INSTDIR\${UNINSTALLER}"

  ; "Installed apps", in Windows's settings.
  WriteRegStr SHCTX "${REGKEY}" "DisplayName"     "${NAME}"
  WriteRegStr SHCTX "${REGKEY}" "DisplayVersion"  "${VERSION}"
  WriteRegStr SHCTX "${REGKEY}" "Publisher"       "Josep Maria Blasco"
  WriteRegStr SHCTX "${REGKEY}" "URLInfoAbout"    "${HOMEPAGE}"
  WriteRegStr SHCTX "${REGKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr SHCTX "${REGKEY}" "DisplayIcon"     "$INSTDIR\bin\httpd.exe"
  WriteRegStr SHCTX "${REGKEY}" "UninstallString" '"$INSTDIR\${UNINSTALLER}"'
  WriteRegStr SHCTX "${REGKEY}" "QuietUninstallString" '"$INSTDIR\${UNINSTALLER}" /S'
  WriteRegDWORD SHCTX "${REGKEY}" "NoModify" 1
  WriteRegDWORD SHCTX "${REGKEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD SHCTX "${REGKEY}" "EstimatedSize" "$0"

  DetailPrint ""
  DetailPrint "${NAME} is installed in $INSTDIR."
SectionEnd

;------------------------------------------------------------------------------
; Uninstalling
;------------------------------------------------------------------------------

Function un.onInit
  SetRegView 64
  ; Only a directory that holds one of our installations is ever removed.
  StrCpy $CanRemove 0
  ReadINIStr $Mode "$INSTDIR\${OWNDIR}\install.ini" "Install" "Mode"
  ${If} $Mode == "service"
  ${OrIf} $Mode == "user"
    StrCpy $CanRemove 1
  ${Else}
    MessageBox MB_ICONSTOP "There is no installation of ${NAME} in $INSTDIR." /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}

  ${If} $Mode == "service"
    SetShellVarContext all
    ; Removing a Windows service needs an administrator: ask Windows for
    ; elevation, and let the elevated uninstaller do the work.
    !insertmacro IsAdmin
    ${If} $0 != 1
      ${If} ${Silent}
        SetErrorLevel 740
        Quit
      ${EndIf}
      ExecShell "runas" "$INSTDIR\${UNINSTALLER}"
      Quit
    ${EndIf}
  ${Else}
    SetShellVarContext current
  ${EndIf}
FunctionEnd

Section "Uninstall"
  InitPluginsDir
  ; Run the Rexx uninstaller from a copy: the original is inside the tree
  ; that it removes.
  SetDetailsPrint none
  CreateDirectory "$PLUGINSDIR\install"
  CopyFiles /SILENT "$INSTDIR\${OWNDIR}\install\*.*" "$PLUGINSDIR\install"
  SetOutPath "$TEMP"
  SetDetailsPrint both

  !insertmacro FindRexxHome
  nsExec::ExecToStack '"rexx.exe" -v'
  Pop $0
  Pop $1
  ${If} $0 != "error"
    StrCpy $RexxDir ""
  ${EndIf}

  StrCpy $RexxArgs '"$PLUGINSDIR\install\uninstall.rex" --yes --root "$INSTDIR"'
  ${If} $Mode == "user"
    StrCpy $RexxArgs "$RexxArgs --user"
  ${EndIf}
  StrCpy $RexxLog "$TEMP\rexxhttp-education-uninstall.log"
  !insertmacro RunRexx
  ${If} $0 != 0
    ; No ooRexx any more, or the Rexx uninstaller failed: stop Apache
    ; ourselves, so that what is left can be deleted below.
    DetailPrint "uninstall.rex ended with $0: stopping Apache directly."
    ${If} $Mode == "service"
      nsExec::Exec '"$INSTDIR\bin\httpd.exe" -k stop'
      Pop $0
      nsExec::Exec '"$INSTDIR\bin\httpd.exe" -k uninstall'
      Pop $0
    ${Else}
      nsExec::Exec 'cmd /c ""$INSTDIR\stop.cmd""'
      Pop $0
    ${EndIf}
    Sleep 2000
  ${EndIf}

  DetailPrint "Removing ${NAME} from the Start menu..."
  Delete "$SMPROGRAMS\${NAME}\*.lnk"
  RMDir "$SMPROGRAMS\${NAME}"
  DeleteRegKey SHCTX "${REGKEY}"
  ${If} $Mode == "service"
    ; What the Rexx installer keeps outside the server root (it leaves the
    ; directory to the launcher it wrote there, which is not what ran).
    RMDir /r "$APPDATA\rexxhttp"
  ${EndIf}

  ; Whatever is left of the server root. uninstall.rex has removed it whole;
  ; this is for the case where it could not.
  ${If} $CanRemove == 1
    RMDir /r "$INSTDIR"
  ${EndIf}
  ${If} ${FileExists} "$INSTDIR\*"
    DetailPrint "Some files in $INSTDIR are in use and could not be removed."
    SetErrorLevel 6
  ${Else}
    DetailPrint "${NAME} has been removed."
  ${EndIf}
SectionEnd
