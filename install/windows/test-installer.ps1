# Install RexxHTTP for Education with its Windows installer, in silent mode,
# check that the site works, uninstall it, and check that nothing is left.
#
#   test-installer.ps1 -Installer PATH -Mode service|user [-Root PATH] [-ModOrx]
#
# -Mode service needs an elevated session (the installer then installs
# Apache as a Windows service); -Mode user passes /USER, so that it can be
# run from the same session. -ModOrx passes /MODORX, and checks that
# RexxHTTP is served by mod_orx. ooRexx must be installed.
#
# It is what the "Windows installer" workflow runs; it can be run by hand on
# a machine that can be spared. Every failed check is reported, and the
# script ends with the number of failures as its exit code. On GitHub
# Actions the failures are also written as annotations.

param(
  [Parameter(Mandatory)] [string] $Installer,
  [Parameter(Mandatory)] [ValidateSet('service', 'user')] [string] $Mode,
  [string] $Root = '',
  [switch] $ModOrx
)

$ErrorActionPreference = 'Continue'
$script:failures = 0
$name = 'RexxHTTP for Education'

function Note([string] $text) { Write-Host "    $text" }

function Check([string] $what, [bool] $ok, [string] $detail = '') {
  if ($ok) {
    Write-Host "ok    $what"
  } else {
    $script:failures++
    Write-Host "FAIL  $what"
    if ($detail) { Write-Host $detail }
    if ($env:GITHUB_ACTIONS) {
      $message = "$what`n$detail".Trim() -replace '%', '%25' -replace "`r", '' -replace "`n", '%0A'
      Write-Host "::error title=Installer ($Mode)::$message"
    }
  }
}

# Apache's error log: logs\error.log, or logs\error_log, as this Apache names it.
function ErrorLog() {
  if (Test-Path -LiteralPath "$Root\logs\error.log") { return "$Root\logs\error.log" }
  return "$Root\logs\error_log"
}

function Tail([string] $path, [int] $lines = 60) {
  if (Test-Path -LiteralPath $path) { return (Get-Content -LiteralPath $path -Tail $lines) -join "`n" }
  $dir = Split-Path -Parent $path
  $there = (Get-ChildItem -LiteralPath $dir -ErrorAction SilentlyContinue | ForEach-Object { $_.Name }) -join ', '
  return "($path does not exist; its directory has: $there)"
}

# The body of a page, or '' when the server does not answer.
function Page([string] $url) {
  $body = & curl.exe -s --max-time 30 --noproxy localhost $url 2>$null
  if ($LASTEXITCODE -ne 0) { return '' }
  return ($body -join "`n")
}

function Status([string] $url) {
  return (& curl.exe -s -o NUL -w '%{http_code}' --max-time 30 --noproxy localhost $url 2>$null)
}

function WaitFor([scriptblock] $condition, [int] $seconds = 60) {
  for ($i = 0; $i -lt $seconds; $i++) {
    if (& $condition) { return $true }
    Start-Sleep -Seconds 1
  }
  return $false
}

# --- Where things are expected -------------------------------------------------

if ($Mode -eq 'service') {
  if (-not $Root) { $Root = "$env:SystemDrive\Apache24" }
  $startMenu = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\$name"
  $regKey = "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$name"
} else {
  if (-not $Root) { $Root = "$env:USERPROFILE\Apache24" }
  $startMenu = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\$name"
  $regKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$name"
}
$installLog = "$env:TEMP\rexxhttp-education-install.log"
$uninstallLog = "$env:TEMP\rexxhttp-education-uninstall.log"
Remove-Item -LiteralPath $installLog, $uninstallLog -ErrorAction SilentlyContinue

Write-Host "=== Installing ($Mode$(if ($ModOrx) { ', mod_orx' })) into $Root"

# /D= goes last, and takes no quotes even when the path has blanks.
$arguments = @('/S')
if ($Mode -eq 'user') { $arguments += '/USER' }
if ($ModOrx) { $arguments += '/MODORX' }
$arguments += "/D=$Root"
# Not Start-Process -Wait: that also waits for every process the installer
# leaves running, and Apache is one.
$process = Start-Process -FilePath $Installer -ArgumentList $arguments -PassThru
$null = $process.Handle
if (-not $process.WaitForExit(300000)) {
  $running = (Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'rexx|rxapi|httpd|cmd|curl|tar|setup|powershell|Au_' } |
              ForEach-Object { "$($_.ProcessId) <- $($_.ParentProcessId)  $($_.CommandLine)" }) -join "`n"
  Check 'the installer ends within five minutes' $false "Processes:`n$running`n`n$(Tail $installLog)"
  $process.Kill()
  $process.WaitForExit()
}
Write-Host "--- install.rex said:"
Write-Host (Tail $installLog 200)
Write-Host "---"
Check "the installer ends with 0 (it ended with $($process.ExitCode))" ($process.ExitCode -eq 0) (Tail $installLog)

# --- The site ------------------------------------------------------------------

$shortcut = "$Root\$name.url"
$url = ''
if (Test-Path -LiteralPath $shortcut) {
  $line = Get-Content -LiteralPath $shortcut | Where-Object { $_ -like 'URL=*' } | Select-Object -First 1
  if ($line) { $url = $line.Substring(4) }
}
Check "the Internet shortcut names the site ($url)" ($url -like 'http://localhost*/')
if (-not $url) { $url = 'http://localhost/' }
$port = ([Uri] $url).Port

$home_ = Page $url
Check 'the home page answers and mentions RexxHTTP' ($home_ -match 'RexxHTTP') (Tail (ErrorLog) 30)

$source = Page "${url}home-page.rex"
Check 'the source viewer shows home-page.rex' ($source -match 'home-page\.rex') (Tail (ErrorLog) 30)
Check 'and highlights it with the Rexx Parser' ($source -match 'rx-[a-z]') "First characters of the page:`n$($source.Substring(0, [Math]::Min(600, $source.Length)))"

Check 'the examples index answers (200)' ((Status "${url}examples/") -eq '200')
Check 'readme.md is served (200)' ((Status "${url}readme.md") -eq '200')
Check 'the book is there, in HTML (200)' ((Status "${url}book/index.html") -eq '200')
Check 'install/ is not served (404)' ((Status "${url}install/install.rex") -eq '404')
Check 'tomcat/ is not served (404)' ((Status "${url}tomcat/readme.md") -eq '404')
Check 'the server root has no .git' (-not (Test-Path -LiteralPath "$Root\htdocs\.git"))

# --- What the installer leaves on the machine ------------------------------------

Check 'the uninstaller is in the server root' (Test-Path -LiteralPath "$Root\uninstall-rexxhttp-education.exe")
Check 'the Start menu has the site' (Test-Path -LiteralPath "$startMenu\$name.lnk")
Check 'the Start menu has the uninstaller' (Test-Path -LiteralPath "$startMenu\Uninstall.lnk")
Check 'Windows lists it among the installed apps' (Test-Path -LiteralPath $regKey)

$listening = @(Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue |
               ForEach-Object { $_.LocalAddress } | Sort-Object -Unique)
Note "port $port is listened on at: $($listening -join ', ')"

if ($Mode -eq 'service') {
  $service = Get-Service -Name 'Apache2.4' -ErrorAction SilentlyContinue
  Check 'Apache is a running Windows service' ($service -and $service.Status -eq 'Running')
} else {
  Check 'Apache listens on 127.0.0.1 only' (($listening.Count -eq 1) -and ($listening[0] -eq '127.0.0.1')) "It listens on: $($listening -join ', ')"
  Check 'no Windows service was registered' (-not (Get-Service -Name 'Apache2.4' -ErrorAction SilentlyContinue))
  foreach ($launcher in 'start.cmd', 'stop.cmd', 'open.cmd') {
    Check "$launcher is in the server root" (Test-Path -LiteralPath "$Root\$launcher")
  }
  Check 'the Start menu can start and stop the server' ((Test-Path -LiteralPath "$startMenu\Start the server.lnk") -and (Test-Path -LiteralPath "$startMenu\Stop the server.lnk"))

  & cmd.exe /c "`"$Root\stop.cmd`""
  $down = WaitFor { (Page $url) -eq '' } 20
  Check 'stop.cmd stops the server' $down
  & cmd.exe /c "`"$Root\start.cmd`""
  $up = WaitFor { (Page $url) -match 'RexxHTTP' } 30
  $again = Page $url
  Check 'start.cmd starts it again' $up "Status $(Status $url). The page begins:`n$($again.Substring(0, [Math]::Min(400, $again.Length)))`n$(Tail (ErrorLog) 30)"
}

# A rexxlet that says which process ran it. As a CGI, every request is a new
# process; under mod_orx, a small pool of host processes serves them all.
$hello = "$Root\htdocs\hello"
New-Item -ItemType Directory -Force -Path $hello | Out-Null
Set-Content -LiteralPath "$hello\pid.rxl" -Value 'Say SysQueryProcess("PID")' -Encoding ascii
$answers = @(1..12 | ForEach-Object { (Page "${url}hello/pid.rxl").Trim() })
$numbers = @($answers | Where-Object { $_ -match '^[0-9]+$' })
Check 'a rexxlet answers 12 times with its process id' ($numbers.Count -eq 12) "The first answer:`n$($answers[0].Substring(0, [Math]::Min(400, $answers[0].Length)))`n$(Tail (ErrorLog) 20)"
$pids = @($numbers | Sort-Object -Unique)
$hostExe = "$Root\bin\oorexx-host.exe"
if ($ModOrx) {
  $hosts = @(Get-Process -Name oorexx-host -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $hostExe })
  Check "mod_orx's host is running from the server root ($($hosts.Count) processes)" ($hosts.Count -gt 0) (Tail (ErrorLog) 30)
  Check 'the module is in modules\' (Test-Path -LiteralPath "$Root\modules\mod_orx.so")
  Check "rexxlets run in mod_orx's pool (12 requests, $($pids.Count) processes)" (($pids.Count -ge 1) -and ($pids.Count -le 8)) "Answers: $($pids -join ', ')"
} else {
  Check "rexxlets run as CGIs (12 requests, $($pids.Count) processes)" ($pids.Count -eq 12) "Answers: $($pids -join ', ')"
}
Remove-Item -Recurse -Force -LiteralPath $hello -ErrorAction SilentlyContinue

Write-Host "--- Apache's error log:"
Write-Host (Tail (ErrorLog) 40)
Write-Host "---"

# --- Uninstalling --------------------------------------------------------------

Write-Host "=== Uninstalling"
$uninstaller = "$Root\uninstall-rexxhttp-education.exe"
if (Test-Path -LiteralPath $uninstaller) {
  # The uninstaller copies itself to the temporary directory, starts the copy
  # and ends at once: what tells that it has finished is the directory going.
  $process = Start-Process -FilePath $uninstaller -ArgumentList '/S' -PassThru
  $null = $process.WaitForExit(120000)
  $gone = WaitFor { -not (Test-Path -LiteralPath $Root) } 120
  Write-Host "--- uninstall.rex said:"
  Write-Host (Tail $uninstallLog 100)
  Write-Host "---"
  $left = ''
  if (-not $gone) { $left = (Get-ChildItem -LiteralPath $Root -Recurse -Force -ErrorAction SilentlyContinue | Select-Object -First 20 -ExpandProperty FullName) -join "`n" }
  Check 'the server root is gone' $gone "Still there:`n$left`n$(Tail $uninstallLog)"
} else {
  Check 'the uninstaller can be run' $false "$uninstaller does not exist"
}

Check 'the site no longer answers' ((Page $url) -eq '')
Check 'the Start menu entries are gone' (-not (Test-Path -LiteralPath $startMenu))
Check 'Windows no longer lists it' (-not (Test-Path -LiteralPath $regKey))
Check 'no Apache service is left' (-not (Get-Service -Name 'Apache2.4' -ErrorAction SilentlyContinue))
if ($Mode -eq 'service') {
  Check 'nothing is left under ProgramData' (-not (Test-Path -LiteralPath "$env:ProgramData\rexxhttp"))
}
$stray = @(Get-Process -Name httpd -ErrorAction SilentlyContinue)
Check 'no httpd.exe is left running' ($stray.Count -eq 0)
$strayHosts = @(Get-Process -Name oorexx-host -ErrorAction SilentlyContinue)
Check 'no oorexx-host.exe is left running' ($strayHosts.Count -eq 0)

Write-Host ''
if ($script:failures -eq 0) {
  Write-Host "=== All checks passed ($Mode)."
  if ($env:GITHUB_ACTIONS) { Write-Host "::notice title=Installer ($Mode)::All checks passed, at $url" }
} else {
  Write-Host "=== $script:failures check(s) failed ($Mode)."
}
exit $script:failures
