RexxHTTP for Education
======================

RexxHTTP for Education is hosted on:

- <https://rexx.epbcn.com/rexxhttp-education/>
- <https://github.com/JosepMariaBlasco/rexxhttp-education/>

What it is
----------

[RexxHTTP](https://rexx.epbcn.com/rexxhttp/) is a rexxlet processor for
[ooRexx](https://en.wikipedia.org/wiki/Object_REXX): it lets you write web
pages as ordinary ooRexx programs (*rexxlets*) running under CGI on
[Apache](https://httpd.apache.org/).

This package is RexxHTTP made ready for learning and teaching. It adds, to
the processor itself:

- installers for Windows, Linux and macOS that set up Apache and RexxHTTP on
  a clean machine, and the site as a `.war` for Tomcat;
- a sample site that the installer plants and that explains itself: every
  page is a rexxlet whose source you can read from the page;
- a set of examples, from a one-line greeting to a page that fetches data
  from the network;
- a source viewer and a Markdown renderer, both rexxlets.

A word about what this package is not. To let a site show its own source,
the sample site serves each page through a one-line `wrapper.rxl` and keeps
the program beside it, where the source viewer can reach it. That is a
teaching device. It is not how a production site is set up, where nobody
wants the sources to be readable. If you run your own Apache and want the
processor alone, use [RexxHTTP](https://rexx.epbcn.com/rexxhttp/).

RexxHTTP for Education is written by Josep Maria Blasco
&lt;<josep.maria.blasco@epbcn.com>&gt; and distributed
under [the Apache 2.0 license](LICENSE). Some files may
contain contributions from other authors, as attributed
in the corresponding copyright notices.

Requirements
------------

- [ooRexx](https://www.oorexx.org/) 5.3.0 r13807 or later. It carries the
  [Rexx Parser](https://rexx.epbcn.com/rexx-parser/), which highlights the
  Rexx programs that the site shows.
- [Apache](https://httpd.apache.org/) 2.4 or later. The installer sets it
  up on a clean machine.
- (Optional) [Pandoc](https://pandoc.org/), to
  [render Markdown documents](bin/markdown.rxl) nicely.
  Under Windows, Pandoc should be installed for all users.

Installation
------------

Under Windows, download
[`rexxhttp-education-setup.exe`](https://github.com/JosepMariaBlasco/rexxhttp-education/releases/latest/download/rexxhttp-education-setup.exe)
and run it: it carries the package and its own Apache. Started normally, it
installs for you only and needs no administrator rights; started as an
administrator, it installs Apache as a Windows service.

Under Linux and macOS, unzip the package in a directory of your choice and
open a terminal in the `install/` subdirectory, then type `rexx install`;
under Linux, you will need the `sudo` password. `rexx install --help` lists
the options.

[The installers' page](https://rexx.epbcn.com/rexxhttp-education/install/)
explains what the installer does on each system and how to uninstall.

Documentation
-------------

The book of this package (the basic concepts, two tutorials, installation,
three rexxlets in production) is in [`book/`](book/index.html), as HTML, and
in [rexxhttp-education.pdf](rexxhttp-education.pdf). The reference to
RexxHTTP itself (installation by hand, the request/response model, the four
classes, the rationale) is a separate book, published with
[RexxHTTP](https://rexx.epbcn.com/rexxhttp/).

Examples
--------

Take a look at the [examples](examples/) (source code included).

The copy of RexxHTTP
--------------------

[`src/`](src/) and [`tomcat/`](tomcat/) are verbatim copies of the
`src/` and `tomcat/` directories of
[RexxHTTP](https://github.com/JosepMariaBlasco/RexxHTTP), so that this
package is all a student needs: the processor, and its adapter for Tomcat.
The copies are never edited here: a change is made in RexxHTTP, and the
copies are replaced whole.

The copies in this tree were taken from RexxHTTP commit `a35cefb`.

The copy of mod_orx
-------------------

[`mod_orx/`](mod_orx/) is a verbatim copy of the files of
[mod_orx](https://github.com/JosepMariaBlasco/mod_orx) that build its core:
the Apache module that runs RexxHTTP without starting a process for every
request. The installers use it when asked to (see
[`install/readme.md`](install/readme.md)). The copy is never edited here: a
change is made in mod_orx, and the copy is replaced whole.

The copy in this tree was taken from mod_orx commit `c044983`.

Repository layout
-----------------

- [`bin/`](bin/) — loadable Rexx served through the site: an example page
  factory ([`HTML.Page.cls`](bin/HTML.Page.cls)), the Pandoc-aware Markdown
  processor ([`markdown.rxl`](bin/markdown.rxl)), and the source viewer
  ([`src-viewer.rxl`](bin/src-viewer.rxl)).
- `css/`, `js/` — the style sheets and the script of the sample site.
- `book/`, `rexxhttp-education.pdf` — this package's book, built.
- `docbook/` — the sources of the book.
- [`examples/`](examples/) — the examples.
- `install/` — the installers.
- [`src/`](src/) — the copy of RexxHTTP.
- [`tomcat/`](tomcat/) — the copy of RexxHTTP's adapter for Tomcat (not
  served).
- [`mod_orx/`](mod_orx/) — the copy of mod_orx's core (not served).
- [`home-page.rex`](home-page.rex), `wrapper.rxl` — the home page of the
  sample site.
- [`architecture.md`](architecture.md) — how the sample site works.
