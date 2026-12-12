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
/*   rexx macports-to-homebrew.rex --undo /opt/local.moved-...                */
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
/* Josep Maria Blasco with Claude, 12 Dec 2026, at Rony G. Flatscher's        */
/* request. Apache License 2.0.                                               */
/******************************************************************************/

  Parse Arg args
  yes  = WordPos("--yes", args) > 0
  undo = WordPos("--undo", args)
  If undo > 0 Then Return Undo(Word(args, undo + 1))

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
  Say "    To put it back: rexx macports-to-homebrew.rex --undo" aside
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
  Say "To put MacPorts back: rexx macports-to-homebrew.rex --undo" aside
  Return 0

/******************************************************************************/
/* Undo: put back a MacPorts that this tool set aside.                        */
/******************************************************************************/
Undo: Procedure
  Use Strict Arg aside
  Say
  If aside == "" | \SysIsFileDirectory(aside) Then Do
    Say "ERROR: give the folder that MacPorts was moved to, as the tool said"
    Say "(/opt/local.moved-...)."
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
