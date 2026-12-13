#!/usr/bin/env rexx
/******************************************************************************/
/* macports-to-homebrew.rex -- move what was installed with MacPorts to       */
/* Homebrew, and set MacPorts aside, so that the two do not get in each       */
/* other's way (on an Intel Mac Homebrew builds from source, and MacPorts'    */
/* tools in /opt/local can confuse those builds). The Mac installer offers it */
/* on an Intel Mac when it finds MacPorts; it can also be run by itself, on   */
/* any Mac.                                                                   */
/*                                                                            */
/*   rexx macports-to-homebrew.rex [--yes]                                    */
/*   rexx macports-to-homebrew.rex --undo [/opt/local.moved-...]              */
/*   rexx macports-to-homebrew.rex --delete [--yes]                           */
/*                                                                            */
/* It shows a plan and asks before changing anything (--yes: does not ask):   */
/*   1. for each port you asked for (port echo requested), the Homebrew       */
/*      formula of the same name, or of a known other name, if there is one;  */
/*      it installs those with brew, and lists the ports that have none;      */
/*   2. it sets MacPorts aside instead of deleting it: it stops MacPorts'     */
/*      launchd services and moves /opt/local, and their files, to            */
/*      /opt/local.moved-YYYYMMDD-HHMMSS. --undo puts them back.              */
/* Moving /opt/local needs sudo. What it installed with brew stays.           */
/*                                                                            */
/* --undo needs the folder only if there is more than one. --delete deletes   */
/* for good what this tool set aside, finding it by itself, and what else     */
/* MacPorts leaves outside /opt/local (the list of MacPorts' guide,           */
/* "Uninstalling MacPorts": its application folder, its Tcl files, receipts,  */
/* ~/.macports, the macports user and group), and the lines MacPorts'         */
/* installer added to the shell's profile (a copy of the profile is kept).    */
/* It shows a plan and asks first (no is the default; --yes: does not ask),   */
/* and refuses while MacPorts is in /opt/local, in use.                       */
/*                                                                            */
/* Josep Maria Blasco with Claude, 12 Dec 2026, at Rony G. Flatscher's        */
/* request; --delete and --undo without the folder on 13 Dec 2026, at his     */
/* request too. Apache License 2.0.                                           */
/******************************************************************************/

  Parse Arg args
  yes  = WordPos("--yes", args) > 0
  undo = WordPos("--undo", args)
  If undo > 0 Then Return Undo(Word(args, undo + 1))
  If WordPos("--delete", args) > 0 Then Return Delete(yes)

  port = "/opt/local/bin/port"
  Say
  Say "From MacPorts to Homebrew"
  Say "========================="
  Say
  If \SysIsFile(port) Then Do
    Say "MacPorts is not installed here (no" port"): nothing to do."
    Return 0
  End
  If SysCmd("brew --version >/dev/null 2>&1") \== 0 Then Do
    Say "ERROR: Homebrew (brew) is not installed or not in PATH. Install it"
    Say "from https://brew.sh/ first."
    Return 1
  End
  -- Homebrew runs without MacPorts in the PATH.
  Call DropFromPath "/opt/local"

  -- 1. What was asked for with MacPorts, and its Homebrew formula
  requested = .Array~new
  Do line Over Lines(port "-q echo requested")
    name = line~word(1)
    If name \== "", \requested~hasItem(name) Then requested~append(name)
  End
  toBrew  = .Array~new     -- "port formula" pairs
  noMatch = .Array~new
  Do name Over requested
    formula = FormulaFor(name)
    If formula == "" Then noMatch~append(name)
    Else toBrew~append(name formula)
  End

  stamp  = Date("S")"-"Time("N")~changeStr(":", "")
  aside  = "/opt/local.moved-"stamp
  plists = LaunchDaemons()

  Say "The plan:"
  Say
  If toBrew~items == 0 Then Say "  - nothing to install with Homebrew"
  Else Do
    Say "  - install with Homebrew (brew install):"
    Do pair Over toBrew
      Parse Var pair name formula
      If name == formula Then Say "      " formula
      Else Say "      " formula "(MacPorts:" name")"
    End
  End
  If noMatch~items > 0 Then Do
    Say "  - no Homebrew formula found for these ports; install what you still"
    Say "    need of them yourself:"
    Do name Over noMatch
      Say "      " name
    End
  End
  Say "  - then set MacPorts aside, not delete it (needs sudo):"
  If plists~items > 0 Then
    Say "      stop its" plists~items "launchd service(s)"
  Say "      move /opt/local to" aside
  Say "    To put it back: rexx macports-to-homebrew.rex --undo"
  Say "    To delete it for good, later: rexx macports-to-homebrew.rex --delete"
  Say
  If \yes Then
    If \AskNo("Go ahead?") Then Do
      Say "Nothing was changed."
      Return 1
    End

  -- 2. Install with Homebrew
  failed = .Array~new
  Do pair Over toBrew
    Parse Var pair name formula
    Say
    Say "brew install" formula"..."
    If SysCmd("brew install" formula "2>&1") \== 0 Then failed~append(formula)
  End
  If failed~items > 0 Then Do
    Say
    Say "STOP: brew could not install:" failed~makeString("L", " ")
    Say "MacPorts was left where it is. Nothing else was changed."
    Return 1
  End

  -- 3. Set MacPorts aside
  Say
  Say "Setting MacPorts aside (sudo may ask for your password)..."
  Do plist Over plists
    Call SysCmd "sudo launchctl bootout system" plist ">/dev/null 2>&1"
  End
  If SysCmd("sudo mv /opt/local" aside) \== 0 Then Do
    Say "  ERROR: could not move /opt/local. Its services were stopped; they"
    Say "  come back at the next restart."
    Return 1
  End
  keep = aside"/.moved-launchdaemons"
  If plists~items > 0 Then Do
    Call SysCmd "sudo mkdir -p" keep
    Do plist Over plists
      Call SysCmd "sudo mv" plist keep"/"
    End
  End
  Say "  OK. MacPorts is in" aside"."
  Say
  Say "Done. Your shell may still add /opt/local/bin to the PATH (MacPorts'"
  Say "installer wrote it in your shell profile): it does no harm now that"
  Say "/opt/local is gone, and you can remove those lines."
  Say "To put MacPorts back:      rexx macports-to-homebrew.rex --undo"
  Say "To delete it for good:     rexx macports-to-homebrew.rex --delete"
  Return 0

/******************************************************************************/
/* Undo: put back a MacPorts that this tool set aside.                        */
/******************************************************************************/
Undo: Procedure
  Use Strict Arg aside
  Say
  -- Without the folder: the one this tool set aside, if there is just one.
  If aside == "" Then Do
    asides = Asides()
    Select
      When asides~items == 1 Then aside = asides[1]
      When asides~items == 0 Then Do
        Say "There is no MacPorts set aside by this tool (/opt/local.moved-...):"
        Say "nothing to put back."
        Return 1
      End
      Otherwise
        Say "MacPorts was set aside more than once; say which one to put back:"
        Do a Over asides
          Say "  rexx macports-to-homebrew.rex --undo" a
        End
        Return 1
    End
  End
  If \SysIsFileDirectory(aside) Then Do
    Say "ERROR:" aside "is not a folder. Give the folder that MacPorts was"
    Say "moved to, as the tool said (/opt/local.moved-...)."
    Return 1
  End
  If SysIsFileDirectory("/opt/local") Then Do
    Say "ERROR: /opt/local exists already: nothing was changed."
    Return 1
  End
  keep = aside"/.moved-launchdaemons"
  plists = .Array~new
  If SysIsFileDirectory(keep) Then Do
    Call SysFileTree keep"/*.plist", "found.", "FO"
    Do i = 1 To found.0
      plists~append(found.i)
    End
  End
  Say "Putting MacPorts back (sudo may ask for your password)..."
  If SysCmd("sudo mv" aside "/opt/local") \== 0 Then Do
    Say "  ERROR: could not move" aside "back to /opt/local."
    Return 1
  End
  Do plist Over plists
    name = FileSpec("Name", plist)
    Call SysCmd "sudo mv /opt/local/.moved-launchdaemons/"name,
                "/Library/LaunchDaemons/"
    Call SysCmd "sudo launchctl bootstrap system",
                "/Library/LaunchDaemons/"name ">/dev/null 2>&1"
  End
  Call SysCmd "sudo rmdir /opt/local/.moved-launchdaemons >/dev/null 2>&1"
  Say "  OK. MacPorts is back in /opt/local. What was installed with Homebrew"
  Say "  stays; remove it with brew uninstall if you do not want it."
  Return 0

/******************************************************************************/
/* Delete: delete for good what this tool set aside, and what else MacPorts   */
/* leaves outside /opt/local (MacPorts' guide, "Uninstalling MacPorts"), and  */
/* the lines its installer added to the shell's profile.                     */
/******************************************************************************/
Delete: Procedure
  Use Strict Arg yes
  Say
  Say "Deleting MacPorts for good"
  Say "=========================="
  Say
  -- Only what is no longer in use: a MacPorts in /opt/local is set aside
  -- first, by this tool without --delete.
  If SysIsFileDirectory("/opt/local") Then Do
    Say "MacPorts is still in /opt/local, in use: nothing was changed."
    Say "To move what you installed with it to Homebrew and set it aside, run"
    Say "  rexx macports-to-homebrew.rex"
    Say "and then, when you no longer want it back, --delete."
    Return 1
  End

  asides = Asides()
  home = Value("HOME", , "ENVIRONMENT")
  -- The rest of MacPorts, as its guide lists it (/opt/local apart, and its
  -- launchd files, which this tool keeps in the folder it set aside).
  rest = .Array~new
  Do path Over .Array~of("/Applications/MacPorts", "/Applications/DarwinPorts", -
               "/Library/StartupItems/DarwinPortsStartup", -
               "/Library/Tcl/macports1.0", "/Library/Tcl/darwinports1.0", -
               home"/.macports")
    If SysFileExists(path) Then rest~append(path)
  End
  Do pattern Over .Array~of("/Library/Receipts/MacPorts*.pkg", -
                  "/Library/Receipts/DarwinPorts*.pkg")
    Call SysFileTree pattern, "found.", "BO"
    Do i = 1 To found.0
      rest~append(found.i)
    End
  End
  hasUser  = (SysCmd("dscl . -read /Users/macports >/dev/null 2>&1") == 0)
  hasGroup = (SysCmd("dscl . -read /Groups/macports >/dev/null 2>&1") == 0)
  profiles = .Array~new
  Do name Over .Array~of(".zprofile", ".bash_profile", ".bash_login", ".profile")
    If ProfileBlock(home"/"name)~items > 0 Then profiles~append(home"/"name)
  End

  If asides~items + rest~items + profiles~items == 0, \hasUser, \hasGroup Then Do
    Say "Nothing of MacPorts is left here: nothing to do."
    Return 0
  End

  Say "The plan (needs sudo):"
  Say
  Do a Over asides
    Say "  - delete" a "(MacPorts, set aside by this tool)"
  End
  Do path Over rest
    Say "  - delete" path
  End
  If hasUser  Then Say "  - delete the user macports"
  If hasGroup Then Say "  - delete the group macports"
  Do profile Over profiles
    Say "  - remove MacPorts' lines from" profile -
        "(a copy is kept in" profile".before-macports-delete)"
  End
  Say
  Say "This cannot be undone. What you installed with Homebrew stays."
  Say
  If \yes Then
    If \AskNo("Delete it?") Then Do
      Say "Nothing was changed."
      Return 1
    End

  Say
  Say "Deleting (sudo may ask for your password)..."
  failed = 0
  -- The user and group first: MacPorts' guide says so, for System Integrity
  -- Protection (macOS 10.15 and later).
  If hasUser Then
    If SysCmd("sudo dscl . -delete /Users/macports") \== 0 Then failed = 1
  If hasGroup Then
    If SysCmd("sudo dscl . -delete /Groups/macports") \== 0 Then failed = 1
  gone = .Array~new
  Do a Over asides; gone~append(a); End
  Do path Over rest; gone~append(path); End
  Do path Over gone
    If SysCmd("sudo rm -rf" '"'path'"') \== 0 Then Do
      Say "  ERROR: could not delete" path"."
      failed = 1
    End
  End
  Do profile Over profiles
    If \DropProfileBlock(profile) Then Do
      Say "  ERROR: could not change" profile"."
      failed = 1
    End
  End
  -- The installer's receipt in the package database, if there is one.
  Call SysCmd "sudo pkgutil --forget org.macports.MacPorts >/dev/null 2>&1"
  If failed Then Do
    Say "  Not everything could be deleted: see above."
    Return 1
  End
  Say "  OK. MacPorts is gone."
  If profiles~items > 0 Then
    Say "  Open a new Terminal window for the change to your profile to apply."
  Return 0

/******************************************************************************/
/* Asides: the folders this tool set MacPorts aside in, oldest first.          */
/******************************************************************************/
Asides: Procedure
  asides = .Array~new
  Call SysFileTree "/opt/local.moved-*", "found.", "DO"
  Do i = 1 To found.0
    asides~append(found.i)
  End
  Return asides~sort

/******************************************************************************/
/* ProfileBlock: the numbers of the lines that MacPorts' installer added to a */
/* shell profile, each block from its "# MacPorts Installer addition" line to */
/* its "# Finished adapting your ... for use with MacPorts." line. An empty   */
/* array if there are none (or no such file).                                 */
/******************************************************************************/
ProfileBlock: Procedure
  Use Strict Arg file
  numbers = .Array~new
  If \SysIsFile(file) Then Return numbers
  lines = .Stream~new(file)~arrayIn
  inBlock = 0
  Do n = 1 To lines~items
    line = lines[n]
    If line~startsWith("# MacPorts Installer addition") Then inBlock = 1
    If inBlock Then numbers~append(n)
    If inBlock, line~startsWith("# Finished adapting your"), -
       line~pos("MacPorts") > 0 Then inBlock = 0
  End
  -- A block with no end is left alone: what follows it is not known.
  If inBlock Then Return .Array~new
  Return numbers

/******************************************************************************/
/* DropProfileBlock: remove MacPorts' lines from a shell profile, after       */
/* keeping a copy of it in FILE.before-macports-delete. 1 if it was done.     */
/* The new text is written over the file (cat), so that it keeps its owner    */
/* and mode; with sudo if the user cannot, as when MacPorts' installer, which */
/* runs as root, created the file and it belongs to root.                     */
/******************************************************************************/
DropProfileBlock: Procedure
  Use Strict Arg file
  drop = ProfileBlock(file)
  lines = .Stream~new(file)~arrayIn
  If SysCmd("cp -p" '"'file'"' '"'file'.before-macports-delete"') \== 0 Then
    Return 0
  kept = .Array~new
  Do n = 1 To lines~items
    If \drop~hasItem(n) Then kept~append(lines[n])
  End
  out = Lines("mktemp ${TMPDIR:-/tmp}/macports-profile.XXXXXXXX")
  If out~items == 0 Then Return 0
  tmp = out[1]~strip
  s = .Stream~new(tmp)
  If s~open("Write Replace") \== "READY:" Then Return 0
  s~arrayOut(kept)
  s~close
  ok = (SysCmd("(cat" '"'tmp'"' ">" '"'file'"' ") 2>/dev/null") == 0)
  If \ok Then
    ok = (SysCmd("sudo sh -c" "'"'cat "'tmp'" > "'file'"'"'") == 0)
  Call SysCmd "rm -f" '"'tmp'"'
  Return ok

/******************************************************************************/
/* FormulaFor: the Homebrew formula for a port: the same name, or a known     */
/* other name; "" if Homebrew has none.                                       */
/******************************************************************************/
FormulaFor: Procedure
  Use Strict Arg name
  candidates = .Array~of(name)
  Select
    When name~startsWith("python3"), name~length > 7 Then
      candidates~append("python@3."name~substr(8))   -- python312 -> python@3.12
    When name == "openssl3" | name == "openssl" Then
      candidates~append("openssl@3")
    When name == "pkgconfig" Then
      candidates~append("pkgconf")
    When name~startsWith("perl5") Then
      candidates~append("perl")
    Otherwise Nop
  End
  Do candidate Over candidates
    If SysCmd("brew info --formula" candidate ">/dev/null 2>&1") == 0 Then
      Return candidate
  End
  Return ""

/******************************************************************************/
/* LaunchDaemons: MacPorts' launchd service files.                            */
/******************************************************************************/
LaunchDaemons: Procedure
  plists = .Array~new
  Call SysFileTree "/Library/LaunchDaemons/org.macports.*", "found.", "FO"
  Do i = 1 To found.0
    plists~append(found.i)
  End
  Return plists

/******************************************************************************/
/* Lines: run a command, return its standard output as an array of lines.     */
/******************************************************************************/
Lines: Procedure
  Use Strict Arg command
  out = .Array~new
  Address System command With Output Using (out) Error Using (.Array~new)
  Return out

/******************************************************************************/
/* DropFromPath: remove from this process's PATH (and so from every command   */
/* it runs) the entries under a directory.                                    */
/******************************************************************************/
DropFromPath: Procedure
  Use Strict Arg dir
  kept = ""
  rest = Value("PATH", , "ENVIRONMENT")
  Do While rest \== ""
    Parse Var rest entry ":" rest
    If entry == dir | entry~startsWith(dir"/") Then Iterate
    If kept == "" Then kept = entry
    Else kept = kept":"entry
  End
  Call Value "PATH", kept, "ENVIRONMENT"
  Return

::Requires "../InstallHelpers.cls"
