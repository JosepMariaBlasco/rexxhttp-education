The installers
==============

This directory installs RexxHTTP for Education on a **clean machine**: one
where no web server is running yet. It sets up Apache, deploys RexxHTTP,
plants the sample site and checks that the home page answers.

If the machine already has an Apache (or, on Windows, anything else serving
the web), the installer stops and changes nothing: it will not touch a
server that somebody set up for something else. Installing onto an existing
Apache is done by hand, as the manual's Installation chapter explains.

What you need first
-------------------

- [ooRexx](https://www.oorexx.org/) 5.3.0 r13934 or later. The installer
  checks it and does not install it.
- `curl`, which Windows 10 and 11, macOS and most Linux systems already
  have.
- On Windows, the Visual C++ Redistributable (x64). If it is missing, the
  graphical installer offers to download and install it.
- On macOS, [Homebrew](https://brew.sh/).

Installing on Windows
---------------------

Download
[`rexxhttp-education-setup.exe`](https://github.com/JosepMariaBlasco/rexxhttp-education/releases/latest/download/rexxhttp-education-setup.exe)
and run it. It carries the package
and its own Apache, checks that ooRexx and the Visual C++ runtime are
there, and says yes to everything else for you.

- **Started normally**, it installs for you only, and needs no
  administrator rights: everything goes into `%USERPROFILE%\Apache24`, there
  is no Windows service, and Apache answers on this computer only. The Start
  menu gets entries to open the site (starting Apache if needed), to start
  and stop Apache, and to uninstall.
- **Started as an administrator** ("Run as administrator"), it installs for
  the machine, into `C:\Apache24`: Apache runs as a Windows service and
  starts with Windows.

Its Options page offers to serve RexxHTTP through mod_orx, faster than the
default CGI (see "Faster, with mod_orx" below); it is unchecked by default.

Apache listens on port 80 if it is free, or else on the first free port of
8080 to 8089; the installer tells you the address. To remove everything,
use Uninstall in the Start menu, or "Installed apps" in Windows's settings.

The installer can run unattended: `rexxhttp-education-setup.exe /S`, with
`/USER` (install for the current user even when started as an
administrator), `/PORT=N`, `/MODORX` (serve RexxHTTP through mod_orx) and,
last, `/D=PATH` (where to install). Its
source, and how to build it, are in [`windows/`](windows/); the installer
that is published is built, tested on Windows and attached to a
[release](https://github.com/JosepMariaBlasco/rexxhttp-education/releases)
by the repository's "Windows installer" workflow, when a tag is pushed:
`vYYYY.MM.DD`, or `vYYYY.MM.DD.N` for a second release on the same day.

Installing on Linux and macOS
-----------------------------

Unzip the package, open a terminal in this directory, and type:

```
rexx install.rex
```

On macOS, if that fails because the Terminal does not find `rexx`, or if you
are not sure the Mac has everything, run
[`macos/install.command`](macos/install.command) instead (`sh
macos/install.command`, or a double click in the Finder, which macOS may ask
you to confirm). It says whether Homebrew and ooRexx are there and how to
get what is missing, finds an ooRexx that was dragged to Applications,
offers to remove its quarantine mark and to put it on your `PATH`, and then
runs `install.rex` and opens the site.

The installer says what it is about to do and asks before changing
anything. The options:

| Option | Meaning |
|---|---|
| `--yes` | Answer "yes" to every question. |
| `--port N` | Have Apache listen on port N instead of the default (80 on Linux, 8080 on macOS). |
| `--mod-orx` | Serve RexxHTTP through mod_orx (see below). |
| `--help` | Show the options. |

What it does on each system:

- **Linux** (Debian and Ubuntu, WSL included) — it installs Apache with
  `apt-get`, so it asks for the `sudo` password.
- **macOS** — it installs Homebrew's `httpd`, which listens on port 8080 and
  needs no administrator rights. On an Intel Mac, Homebrew has no ready-made
  packages and builds Apache, and what it needs, from source: it can take an
  hour or more. There the installer first upgrades, in Homebrew, the
  libraries Apache needs that are out of date, and only those: on 11 Dec 2026
  `brew install httpd` left an old `pcre2` as it was and stopped on a missing
  `Cellar/pcre2/10.49`.
- **macOS with MacPorts** — if `/opt/local/bin/port` is there, the installer
  runs Homebrew without `/opt/local` in the `PATH` (MacPorts' `pkg-config` and
  `*-config` scripts can confuse Homebrew's builds). On an Intel Mac it also
  offers, defaulting to no, `macos/macports-to-homebrew.rex`, which can be run
  by itself on any Mac:

  ```
  rexx macos/macports-to-homebrew.rex            # shows a plan, asks
  rexx macos/macports-to-homebrew.rex --undo     # puts MacPorts back
  rexx macos/macports-to-homebrew.rex --delete   # deletes it for good
  ```

  It finds the Homebrew formula for each port asked for (`port echo
  requested`: the same name, or a known other one, such as `python312` →
  `python@3.12` or `pkgconfig` → `pkgconf`), lists the ports that have none,
  installs the others with `brew`, and then sets MacPorts aside rather than
  delete it: its launchd services are stopped and `/opt/local` is moved to
  `/opt/local.moved-YYYYMMDD-HHMMSS` (this needs `sudo`). `--undo` moves it
  back; what was installed with Homebrew stays. `--delete` deletes it for
  good, when it is no longer wanted back: it finds the folder by itself, and
  deletes too what MacPorts leaves elsewhere (the list of MacPorts' guide:
  `/Applications/MacPorts`, its Tcl files, `~/.macports`, the `macports`
  user and group) and the lines MacPorts' installer added to your shell's
  profile (keeping a copy of it). It shows what it will delete and asks
  first, and refuses while MacPorts is still in `/opt/local`.

When it ends, it tells you the address of the site: `http://localhost/`,
or `http://localhost:8080/` on macOS.

### Faster, with mod_orx

By default, Apache runs RexxHTTP as a CGI: a new ooRexx process for every
request. With `--mod-orx`, the installer serves it through
[mod_orx](https://github.com/JosepMariaBlasco/mod_orx) instead, an Apache
module that keeps a small pool of ooRexx processes alive and hands each
request to one of them: several times faster, and the site, the examples
and your own rexxlets work as before. mod_orx is in beta.

```
rexx install.rex --mod-orx
```

On Windows, the graphical installer carries mod_orx already built: check
the box on its Options page (or pass `/MODORX`). ooRexx's folder is put on
the `PATH` that Apache runs with (in `start.cmd`, or in the environment of
the Apache service), because mod_orx needs ooRexx's `rexx.dll`.

On Linux, mod_orx is built on your machine, from the package's copy of it
(`../mod_orx/`), against your Apache and your ooRexx (whose API headers come
with ooRexx's packages). For that the installer also installs Apache's
development files and a compiler (`apache2-dev`, `g++`, `make`); the
uninstall removes mod_orx and those packages again, except the ones that
were already there. To go back to the CGI without uninstalling:
`sudo a2dismod orx` and restart Apache (`sudo a2enmod orx` to come back).

On macOS, too, mod_orx is built on your Mac, from the same copy, with the
`apxs` of Homebrew's Apache and Apple's Command Line Tools (Homebrew needs
them, so they are there already; if not, `xcode-select --install`). Nothing
else is installed for it. The module and its host go to their own folder,
`lib/rexxhttp-mod_orx` under Homebrew's prefix (`brew --prefix`), and the
uninstall removes it. `install.command` takes `--mod-orx` too.

The same `install.rex` is what the graphical installer runs on Windows, and
it can be run there by hand, from a console, with a Win64 ZIP of Apache
downloaded from [Apache Lounge](https://www.apachelounge.com/download/):

| Option | Meaning |
|---|---|
| `--apache-zip PATH` | The Apache ZIP to install. |
| `--zip-url URL` | The address of the Apache ZIP, to download it instead. |
| `--user` | Install under your home directory, with no Windows service and without being an administrator. Without it, the console must be opened as an administrator. |
| `--root PATH` | Where to put Apache (by default, `C:\Apache24`, or `%USERPROFILE%\Apache24` with `--user`). |
| `--port N` | The port, 80 by default. `--port auto` takes 80 if it is free, or else the first free port of 8080 to 8089. |

Uninstalling
------------

On Windows, after the graphical installer: Uninstall, in the Start menu.
Otherwise:

```
rexx uninstall.rex
```

It removes what the installer put on the machine, Apache included, and
leaves the machine as it was. The installer keeps a copy of the uninstaller
outside the package, so you can uninstall after deleting the directory you
unzipped: in `/usr/local/share/rexxhttp` on Linux, in `share/rexxhttp` under
the Homebrew prefix on macOS (`/opt/homebrew/share/rexxhttp` on Apple
silicon, `/usr/local/share/rexxhttp` on Intel), in `%ProgramData%\rexxhttp`
on Windows. The options:

| Option | Meaning |
|---|---|
| `--yes` | Answer "yes" to every question. |
| `--keep-apache` | Remove RexxHTTP and the sample site, and leave Apache installed. |
| `--user` | Windows only. Remove an installation made with `install --user`. |
| `--root PATH` | Windows only. The same path that was given to the installer. |
| `--help` | Show the options. |

Under Tomcat
------------

The site also runs under Tomcat 10.1 or 11, as a web application:
`rexxhttp-education.war`, attached to each release
(<https://github.com/JosepMariaBlasco/rexxhttp-education/releases/latest/download/rexxhttp-education.war>).
Copy it into Tomcat's `webapps` folder and open
`http://localhost:8080/rexxhttp-education/`; ooRexx's `rexx` must be on the
`PATH` of the account that runs Tomcat. Apache is not needed. It is built
by [`tomcat/build-war.rex`](tomcat/build-war.rex) with RexxHTTP's adapter
(`../tomcat/`), and checked by [`tomcat/test-war.sh`](tomcat/test-war.sh),
which the repository's "Tomcat" workflow runs on Linux, Windows and macOS. The book's chapter
"The Site under Tomcat" has the details.

The files
---------

- [`install.rex`](install.rex), [`uninstall.rex`](uninstall.rex) — what you
  run. They check the version of ooRexx, read the options, and call the
  installer of the system they are running on.
- [`Windows.install.orx`](Windows.install.orx),
  [`Linux.install.orx`](Linux.install.orx),
  [`Mac.install.orx`](Mac.install.orx) — one installer (and uninstaller)
  for each system.
- [`InstallHelpers.cls`](InstallHelpers.cls) — what the three share.
- [`check-rexx.rex`](check-rexx.rex) — says which ooRexx the machine has,
  and whether it is recent enough.
- [`linux/`](linux/) — the script that tests the installation on Linux.
- [`macos/`](macos/) — `install.command`, which looks at a Mac before
  installing, and the scripts that test the installation on macOS.
- [`tomcat/`](tomcat/) — the site as a `.war` for Tomcat: `web.xml`,
  `build-war.rex`, which builds it, and `test-war.sh`, which checks it.
- [`windows/`](windows/) — the graphical installer for Windows: its NSIS
  source, the Apache it carries (`apache.pin`), `build.sh`, which builds
  it on Linux, and `test-installer.ps1`, which installs, checks and
  uninstalls it.
