#!/usr/bin/env rexx
/******************************************************************************/
/*                                                                            */
/* install.rex - Installer for RexxHTTP                                       */
/* ====================================                                       */
/*                                                                            */
/* This file is part of the RexxHTTP for Education package                    */
/* [See https://rexx.epbcn.com/rexxhttp-education/]                           */
/*                                                                            */
/* Copyright (c) 2006-2026 Josep Maria Blasco <josep.maria.blasco@epbcn.com>  */
/*                                                                            */
/* License: Apache License 2.0 (https://www.apache.org/licenses/LICENSE-2.0)  */
/*                                                                            */
/* Installs RexxHTTP for Education on a CLEAN machine. See                    */
/* Windows.install.orx, Linux.install.orx and Mac.install.orx for the         */
/* os-specific installation details, and readme.md for the user's view.       */
/*                                                                            */
/* Usage:                                                                     */
/*   rexx install [--yes] [--port N] [--mod-orx] [--user] [--root PATH]       */
/*                [--apache-zip PATH | --zip-url URL]                         */
/*                                                                            */
/* The options are described in the Help resource below (install --help).     */
/*                                                                            */
/* Version history:                                                           */
/*                                                                            */
/* Date     Version Details                                                   */
/* -------- ------- --------------------------------------------------------- */
/* 20260630    1.0  First version                                             */
/* 20261130    1.1  Windows: --apache-zip, --port auto                        */
/* 20261210    1.2  --mod-orx (Linux, Windows)                                */
/* 20261213    1.3  --mod-orx on macOS                                        */
/*                                                                            */
/******************************************************************************/

  -- We rely on .sysCargs, which is trustworthy only when this driver is
  -- started directly (CLI or ADDRESS), not through an internal CALL. Guard
  -- inline: measuring the stack inside a routine would add its own frame.
  If .Context~stackFrames~items > 1 Then Do
    Say IndirectInvocationMsg("install")
    Exit 1
  End

  -- RexxHTTP requires ooRexx 5.3.0 r13934 or later. Stop early on an
  -- interpreter too old, before touching arguments or the system.
  If \RexxVersionOK() Then Do
    Say RexxVersionMsg()
    Exit 1
  End

  -- --help is driver-specific (its own usage text), so handle it here.
  Do a Over .sysCargs
    If a~caselessEquals("--help") Then Signal Help
  End

  -- Single point of parsing + sanitizing. Returns a structured directory;
  -- on a bad argument it reports valid = 0 rather than exiting (a ::Routine
  -- cannot end the program), so we print and exit here.
  opts = ParseArgs("install")
  If \opts~valid Then Do
    Say opts~errorMsg
    Exit 1
  End

  -- Hand the os-specific installer a ready-made options directory; it does
  -- no argument parsing of its own.
  Select Case OSType()
    When "Windows" Then Do
      -- A normal install writes under the server root (e.g. C:\Apache24) and
      -- registers Apache as a Windows service; both need Administrator, so we
      -- check up front and stop cleanly rather than failing halfway through.
      -- A --user install skips all of that: it roots under the user's home and
      -- runs Apache without a service, so it needs no elevation -- for people
      -- who do not control their machine (students on lab PCs, say).
      If \opts~user, \IsWindowsAdmin() Then Do
        Say "ERROR: this installer must be run as Administrator."
        Say "  Open a Command Prompt with 'Run as administrator' and try again,"
        Say "  or use --user to install under your home without a service."
        Exit 1
      End
      Call "Windows.install.orx" opts
    End
    When "Linux"   Then Call "Linux.install.orx"   opts
    When "MacOS"   Then Call "Mac.install.orx"     opts
    Otherwise Do
      Say "ERROR: unsupported platform" OSType()"."
      Exit 1
    End
  End

  Exit Result

Help:
  Say .Resources~Help
  Exit 1

::Resource Help
install - Installer for RexxHTTP for Education

Usage:
  rexx install [--yes] [--port N] [--mod-orx] [--user] [--root PATH]
               [--apache-zip PATH | --zip-url URL]

  --yes         Assume "yes" to every prompt (non-interactive).
  --port N      Have Apache listen on port N instead of the platform default
                (80 on Windows/Linux, 8080 on macOS). Install only.
                Windows only: "--port auto" takes 80 if it is free, or else
                the first free port of 8080 to 8089.
  --mod-orx     Serve RexxHTTP through mod_orx, an Apache module that runs
                it without starting a process for every request (several
                times faster). On Linux and macOS it is built here, from
                the package's copy: on Linux with the compiler and Apache's
                development files, which the installer adds (and the
                uninstall takes away again); on macOS with Homebrew's
                Apache and Apple's Command Line Tools, which Homebrew
                already needs. On Windows it comes built with the graphical
                installer. mod_orx is in beta: without this option,
                RexxHTTP runs as a CGI, as before.

Windows only (on Windows, the graphical installer of RexxHTTP for Education
does all of this for you; this script is what it runs):

  --apache-zip P  The Apache to install: an Apache Lounge Win64 ZIP that is
                already on this machine.
  --zip-url U   The Apache to install: the address of an Apache Lounge Win64
                ZIP to download. One of --apache-zip and --zip-url is needed.
  --root P      Server root (default C:\Apache24).
  --user        A user-level install under %USERPROFILE%\Apache24 with no
                Windows service and no elevation, for machines where you are
                not an administrator. Apache runs in a window of its own,
                answers on this machine only (127.0.0.1) and does not start
                with Windows; start.cmd, stop.cmd and open.cmd, in the server
                root, start it, stop it and open the site.

::END

::Requires "InstallHelpers.cls"
