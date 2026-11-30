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

- [ooRexx](https://www.oorexx.org/) 5.3.0 r13704 or later. The installer
  checks it and does not install it.
- `curl`, which Windows 10 and 11, macOS and most Linux systems already
  have.
- On Windows, the Visual C++ Redistributable (x64). If it is missing, the
  installer stops and gives the link to download it.
- On macOS, [Homebrew](https://brew.sh/).

Installing
----------

Unzip the package, open a terminal in this directory, and type:

```
rexx install.rex
```

The installer says what it is about to do and asks before changing
anything. The options:

| Option | Meaning |
|---|---|
| `--yes` | Answer "yes" to every question. |
| `--port N` | Have Apache listen on port N instead of the default (80 on Windows and Linux, 8080 on macOS). |
| `--user` | Windows only. Install under your home directory, with no Windows service and without being an administrator. Apache runs in a window of its own and does not start with Windows. |
| `--root PATH` | Windows only. Where to put Apache (by default, `C:\Apache24`). |
| `--zip-url URL` | Windows only. The Apache build to download, instead of the one the installer finds. |
| `--help` | Show the options. |

What it does on each system:

- **Windows** — run it from a console opened as an administrator, or with
  `--user` if you are not one. It downloads a ready-built Apache from
  [Apache Lounge](https://www.apachelounge.com/), unpacks it, and installs
  it as a Windows service (with `--user`, it starts it in a window instead).
- **Linux** (Debian and Ubuntu, WSL included) — it installs Apache with
  `apt-get`, so it asks for the `sudo` password.
- **macOS** — it installs Homebrew's `httpd`, which listens on port 8080 and
  needs no administrator rights.

When it ends, it tells you the address of the site: `http://localhost/`,
or `http://localhost:8080/` on macOS.

Uninstalling
------------

```
rexx uninstall.rex
```

It removes what the installer put on the machine, Apache included, and
leaves the machine as it was. The installer keeps a copy of the uninstaller
outside the package (in `/usr/local/share/rexxhttp` on Linux and macOS, in
`%ProgramData%\rexxhttp` on Windows), so you can uninstall after deleting
the directory you unzipped. The options:

| Option | Meaning |
|---|---|
| `--yes` | Answer "yes" to every question. |
| `--keep-apache` | Remove RexxHTTP and the sample site, and leave Apache installed. |
| `--user` | Windows only. Remove an installation made with `install --user`. |
| `--root PATH` | Windows only. The same path that was given to the installer. |
| `--help` | Show the options. |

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
