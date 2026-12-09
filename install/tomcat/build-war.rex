#!/usr/bin/env rexx
/******************************************************************************/
/*                                                                            */
/* build-war.rex - Builds rexxhttp-education.war: the site, for Tomcat        */
/* ===================================================================        */
/*                                                                            */
/* This file is part of RexxHTTP for Education                                */
/* [See https://rexx.epbcn.com/rexxhttp-education/]                           */
/*                                                                            */
/* License: Apache License 2.0 (https://www.apache.org/licenses/LICENSE-2.0)  */
/*                                                                            */
/******************************************************************************/
/*                                                                            */
/* Usage: rexx build-war.rex <catalina_home>                                  */
/*                                                                            */
/* The .war holds the same files the installers put in Apache's document      */
/* root (PlantHtdocs, in install/InstallHelpers.cls: everything but install/, */
/* docbook/, tomcat/ and the files about the repository), with this folder's  */
/* web.xml as WEB-INF/web.xml. RexxHTTP's build.rex (tomcat/, the copy of     */
/* RexxHTTP's adapter) adds the adapter and the processor, and packs it.      */
/*                                                                            */
/* The site is staged in build/tomcat-site/, and the result is                */
/* build/rexxhttp-education.war (build/ is ignored by git and never served).  */
/* Copied into Tomcat's webapps folder, it is served at /rexxhttp-education/. */
/*                                                                            */
/* Needs a JDK 17 or later (javac and jar on the PATH), Tomcat 10.1 or 11     */
/* (its lib/servlet-api.jar), and ooRexx.                                     */
/*                                                                            */
/******************************************************************************/

  Parse Arg catalina
  If catalina = "" Then Do
    Say "build-war.rex: builds rexxhttp-education.war, the site for Tomcat"
    Say "usage: rexx build-war.rex <catalina_home>"
    Exit 1
  End

  s    = .File~separator
  here = FileSpec("Location", .context~package~name)   -- install/tomcat/, ends with s
  root = Parent(Parent(here~left(here~length - 1)))    -- the package
  build   = root || s"build"
  staging = build || s"tomcat-site"
  war     = build || s"rexxhttp-education.war"

  -- 1. The site, as the installers plant it
  If s == "\" Then Address System 'if exist "'staging'" rd /s /q "'staging'"'
              Else Address System 'rm -rf "'staging'"'
  Call SysMkDir build
  Call SysMkDir staging
  planted = PlantHtdocs(root, staging)
  If planted~items == 0 Then Call Fail "nothing was planted from" root
  Call SysMkDir staging || s"WEB-INF"
  If SysFileCopy(here"web.xml", staging || s"WEB-INF"s"web.xml") <> 0 Then
    Call Fail "cannot copy" here"web.xml"

  -- 2. The adapter and the processor, and the .war (RexxHTTP's build.rex)
  -- Called as a routine, with its arguments apart: through the shell, Windows
  -- would hand it the quotes around the paths as part of them.
  builder = root || s"tomcat"s"build.rex"
  Call (builder) catalina, staging, "rexxhttp-education"
  If result \== 0 Then Call Fail "tomcat/build.rex failed"
  If SysFileCopy(root || s"tomcat"s"out"s"rexxhttp-education.war", war) <> 0 Then
    Call Fail "cannot copy the .war to" war
  Say "built:" war "("planted~items "files of the site)"
  Exit 0

Parent: Return Arg(1)~left(Max(0, Arg(1)~lastPos(s) - 1))

Fail:
  Say "build-war.rex:" Arg(1)
  Exit 2

::Requires "../InstallHelpers.cls"
