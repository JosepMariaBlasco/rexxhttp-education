AGENTS.md
=========

Guidance for AI agents working on RexxHTTP for Education. Read this before
changing anything.

What this project is
--------------------

RexxHTTP for Education is [RexxHTTP](https://github.com/JosepMariaBlasco/RexxHTTP)
packaged for learning and teaching: the processor, installers for Windows,
Linux and macOS, a sample site that shows its own source, examples, a source
viewer and a Markdown renderer. See [`readme.md`](readme.md) for the layout
and [`architecture.md`](architecture.md) for how the sample site works.

The copy of RexxHTTP
--------------------

[`src/`](src/) and [`tomcat/`](tomcat/) are verbatim copies of the `src/`
and `tomcat/` directories of RexxHTTP (the processor, and its adapter for
Tomcat). Do not edit them here: a problem is reported and fixed in RexxHTTP,
and the copies are then replaced whole, in a commit that names the RexxHTTP
commit they come from. `readme.md` records that commit.

[`mod_orx/`](mod_orx/) is, in the same way, a verbatim copy of the files of
[mod_orx](https://github.com/JosepMariaBlasco/mod_orx) that build its core
(the Apache module and the host; not its tests, probes or mod_rexx layer).
With `--mod-orx`, the Linux and macOS installers build it on the student's machine;
the Windows installer carries binaries built from it by the "Windows
installer" workflow (`install/windows/build.sh`, `MODORX_BIN`). Do not edit it here either: change mod_orx, then replace the
copy whole, in a commit that names the mod_orx commit; `readme.md` records it.

The processor's own invariants (the frozen invocation contract, the
resolution of `request~unknown`, lazy headers, the handling of conditions)
are in RexxHTTP's `agents.md`. They hold for everything written here: the
rexxlets of this package are clients of that contract.

What is teaching and what is recommended
----------------------------------------

The sample site serves each page through a one-line `wrapper.rxl` beside the
program, and wires the source viewer to `.rex` and `.cls` files, so that
every page can show its source. This is a teaching device. Do not present it,
in code comments or in documentation, as the way to set up a site: a
production site does not expose its sources.

The book
--------

The sources of this package's book are in
[`docbook/rexxhttp-education/`](docbook/rexxhttp-education/) (DocBook 4.5,
the layout of the ooRexx books). [`book/`](book/) (HTML) and
`rexxhttp-education.pdf` are built from them with the official ooRexx
documentation tools (`tools/bldoc_orx`: `hldoc2pdf`, `hldoc2HTML`): never
edit them by hand; change the sources, build both again, and commit sources
and outputs together. A listing in the book is run before it is printed.
The reference to RexxHTTP itself is another book, in RexxHTTP's repository.

Environment
-----------

- **Minimum ooRexx version: 5.3.0 r13934.** From r13572 ooRexx carries the
  Rexx Parser (`parser.cls` and its `parser/` folder, in ooRexx's bin
  directory), which the viewers use to highlight (`ParserComponent`, in
  `bin/src-viewer.cls`). No stand-alone Parser.
- **Apache 2.4**, which the installers set up.

Line endings
------------

The tree is **LF**; the one exception is `css/rexx-electric.css`, which is
kept as the Rexx Parser ships it. When editing or adding a file, keep it LF.

When in doubt
-------------

- An installer changes a machine: say what a change does on each platform,
  and verify it there, before calling it done.
- If a change would alter what the processor does, stop: it belongs in
  RexxHTTP.
