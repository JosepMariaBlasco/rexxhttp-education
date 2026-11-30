/******************************************************************************/
/*                                                                            */
/* check-rexx.rex - Is this ooRexx recent enough?                             */
/* ==============================================                             */
/*                                                                            */
/* This file is part of the RexxHTTP for Education package                    */
/* [See https://rexx.epbcn.com/rexxhttp-education/]                           */
/*                                                                            */
/* Copyright (c) 2006-2026 Josep Maria Blasco <josep.maria.blasco@epbcn.com>  */
/*                                                                            */
/* License: Apache License 2.0 (https://www.apache.org/licenses/LICENSE-2.0)  */
/*                                                                            */
/* The graphical installer for Windows runs this to learn which ooRexx the    */
/* machine has. It prints one line, the version and the revision (for         */
/* example "5.3.0 r13704"), and ends with 0 when that is recent enough for    */
/* RexxHTTP, 1 when it is not. The rule itself is RexxVersionOK, in           */
/* InstallHelpers.cls, the one the installers use: the graphical installer    */
/* unpacks both files into the same directory. To run it from the package:    */
/*                                                                            */
/*   cd install                                                               */
/*   rexx windows/check-rexx.rex                                              */
/*                                                                            */
/* Version history:                                                           */
/*                                                                            */
/* Date     Version Details                                                   */
/* -------- ------- --------------------------------------------------------- */
/* 20261130    1.0  First version                                             */
/*                                                                            */
/******************************************************************************/

  Say .RexxInfo~version "r" || .RexxInfo~revision
  Exit \RexxVersionOK()

::Requires "InstallHelpers.cls"
