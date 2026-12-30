# Installing, building for every system, updating

A plan. Three things a user should be able to count on: one command
installs the Studio; the Studio makes a program for any system from any
system; and it says when there is a new version, and installs it when
asked.

## 1. One command

```
curl -fsSL https://raw.githubusercontent.com/atverm/m9studio/main/install.sh | sh
```

on Linux and macOS, and on Windows, which has no `sh` of its own,

```
irm https://raw.githubusercontent.com/atverm/m9studio/main/install.ps1 | iex
```

What the script does, saying each step before it takes it:

1. **m9c.** `m9c --version`; when it is missing or older than the
   Studio needs, it installs m9c the way m9c's own release does: the
   package of the distribution (deb, rpm, pkg) on Linux, the Homebrew
   tap on macOS, the zip with its own gcc on Windows. Where none fits,
   m9c's source tarball and its `./build.sh`, which needs gcc only. It
   asks before it uses `sudo`.
2. **The Studio's sources**, as the release tarball, not a git clone: a
   user needs no git. Into `~/.m9studio/VERSION/`, and `~/.m9studio/
   current` points to it.
3. **The desktop library.** It is written in Free Pascal against the
   LCL, which gcc cannot build. The release carries it built for each
   system (below); the script takes the one for this system. With
   `--from-source` it builds it here instead, when Free Pascal and
   Lazarus are installed.
4. **The Studio compiles itself** with m9c and gcc: m9form, m9serve, the
   IDE.
5. A command `m9studio` on the PATH (it asks first), and on Windows and
   macOS an entry in the start menu or Applications.

Every download is held to the SHA-256 the release states, as m9c's
receipts are; one that differs is refused, and nothing is installed.

**The repository must be public** for this, or at least the releases.
A `curl` from a private repository needs a token.

## 2. A program for every system, from any system

`File > Build for...` in the IDE, and `m9build PROG TARGET` on the
command line, for these targets:

| Target | What is made |
| --- | --- |
| Linux x86_64, arm64 | one folder: the program, its library beside it (`$ORIGIN`) |
| Windows x86_64, arm64 | one folder, or one `.exe` if the library links statically (a trial) |
| macOS arm64, x86_64 | one `PROG.app` |
| a web page | one folder for any web server; with data, `m9serve` beside it |

How:

- **M9 to C is the same everywhere**: m9c writes the C once, on any
  system.
- **C to the target's machine code needs a compiler for the target.**
  gcc makes code for its own system only, and no gcc makes code for
  macOS away from a Mac. So the Studio takes **`zig cc`**, one download
  of about 50 MB, fetched the first time another target is asked for: it
  compiles C for Linux, Windows, macOS and WebAssembly from any of them,
  with each system's C library in it. For the system it runs on, the
  Studio keeps using gcc.
- **The desktop library for the target** comes from the release (as in
  1.3), so no Free Pascal is needed to build for another system.
- **Data**: SQLite's single C file is compiled into the program for every
  target (data plan, decision 3), so a program with SQLite needs nothing
  installed. PostgreSQL's libpq is the target system's.

What "self-contained" can mean, honestly, per system:

- **Windows**: the program and `m9gui.dll` in one folder; one `.exe` if
  the trial of linking the LCL statically works.
- **macOS**: one `.app`, which is what a Mac user drags. Unsigned: macOS
  stops it at the first start on another Mac until the user allows it.
  Signing for other Macs needs an Apple developer account, which is the
  user's to have.
- **Linux**: the program and its library in one folder. The LCL draws
  with GTK 2, which the target must have; Ubuntu 24.04, Debian 13 and
  Fedora 43 still ship it. A program that brings GTK with it, as an
  AppImage, is possible and large: not in the first round.

## 3. Updates

- Once a day, when the IDE starts, it asks GitHub for the Studio's latest
  release, and nothing else. It sends no data of the user's; a setting
  turns the check off.
- When there is a newer one, a line under the tool bar says so, with
  what it brings (the release's notes): *Update*, *Later*, *Skip this
  version*.
- *Update* runs the installer for that version beside the one in use,
  into its own folder. Only when it has built and its own checks pass
  does `current` point to it, and the IDE starts again on it. The old
  version stays, so that one step back is possible.
- When the new Studio needs a newer m9c, the installer brings that too,
  and says so first.

## Releases, which all of this needs

A release is a tag, built on our own machines by `tools/ci/release.sh`
(the Mac, arm64vm, an x86_64 Linux host; Windows cross-built on
arm64vm and tried on win11), and published on GitHub with its files and
`SHA256SUMS`.  0.1.0 (2026-12-27) carried the source tarball and the
desktop libraries for Linux x86_64 and arm64, Windows x86_64 and macOS
arm64.  0.2.0 (2026-12-30) adds, for each of them, the Studio with the
IDE built and the examples as programs, and the examples as pages
(`release-plan.md`, "0.2.0").  The workflow `.github/workflows/release.yml`
runs only when started by hand, since a Mac and a Windows machine on
GitHub cost the user's minutes.

## Gates

- **Install**: the one command in fresh containers of Ubuntu 24.04 and
  26.04, Debian 13, Fedora 43 and Arch, with and without m9c before; on
  the Windows VM and on a Mac, in a user account that has neither. Each
  ends by building and running the Draw and Notes tests. A download
  whose SHA-256 is changed must be refused.
- **Building for others**: from Linux, the Draw and Notes programs for
  Windows (run under Wine and on the Windows VM), for macOS (run on the
  Mac), for a page (Chromium), and back; the same lines as the native
  builds.
- **Updates**: a local server stands for GitHub with a newer release.
  The IDE must show it, update when asked, start on the new version,
  and keep the old; a release whose build fails must leave the old in
  place and say why. Asked twice in a day, it must not ask GitHub
  twice.

## Steps

1. Releases: the workflow, the libraries for each system, checksums.
   *Made* (2026-12-25): `VERSION`; `tools/release.sh` makes the source
   tarball, each system's libraries and `SHA256SUMS`;
   `.github/workflows/release.yml` makes them on Linux x86_64 and arm64
   (Windows' on Linux too) and macOS arm64, and a draft release;
   `build-native.sh` and `build-windows.sh` take a library from
   `lib/PLATFORM/` when one is there. `test/release.sh` builds the Draw
   test from a release alone with no Free Pascal: a local 0.1.0 passed
   on Linux, under Wine, and was built on this Mac. The workflow has not
   run yet. macOS has no code editor: SynEdit is not built for Cocoa,
   so the IDE itself waits on a Mac.
2. `install.sh` and `install.ps1`, and their gates in containers and the
   two machines. *`install.sh` made 2026-12-26*: m9c checked (its version,
   and that its library has what the Studio's tools import: `Sqlite`
   came after 0.32.0, so the Studio needs an m9c from develop until 0.33
   is out), SHA256SUMS fetched first and every file held to it, the
   sources into `~/.m9studio/VERSION` with this system's libraries and
   the files kept as a receipt, `current` pointed to it, the designer,
   m9form and m9serve built, the Draw test built as a trial, and a
   command `m9studio` (asked first). It deletes nothing. `test/install.sh`
   serves a release from a web server of its own: installed, Draw built
   (and run on Linux), a library tarball with one octet changed refused
   with nothing installed, and no m9c refused with nothing installed;
   green on Linux arm64 (arm64vm) and the Mac. A sabotage (the library
   not held to its sum) turned it red. On the Mac, m9c 0.32 dropped
   SQLite's link words (the SDK has only `libsqlite3.tbd`); m9 develop
   (e4fc8087) counts the SDK's `.tbd`, and with an m9c from it the gate
   is green on the Mac with no `LIBRARY_PATH`.
   `install.ps1` (2026-12-27) does the same on Windows: Git for Windows
   (winget, asked first), m9 (the m9c named or on PATH, at least 0.33,
   with its gcc beside it; else m9's Windows zip, held to the sha256 of
   its `.receipt` and installed by its own `install.bat`), the release
   held to SHA256SUMS into `%LOCALAPPDATA%\M9Studio\VERSION`, the IDE built
   in Git's sh with m9's gcc, `m9ide.cmd`, the user PATH and the Start
   menu (each asked first), and the IDE started. `test/installwin.sh`
   on the Windows VM: with `-M9C` the IDE built; from m9's 0.33.0-dev
   zip, m9 and the IDE; a changed tarball refused with nothing
   installed; a changed zip refused against its receipt. A sabotage (the
   receipt not compared) turned it red. m9c 0.33.0 is published
   (2026-12-27), whose zip carries what a window needs, so the Studio's
   link-around for the 0.33.0-dev zip is gone and install.ps1 refuses a
   package without it.  Not yet: the fresh containers.
3. `zig cc` for other targets; Linux and Windows first, then macOS, then
   the page through it instead of clang.
4. Packaging per system: the folder, the `.app`, the trial of one
   `.exe`.
5. The daily check and the update in place.

## Decisions

1. **The repository, or its releases, public**, so that `curl` needs no
   token. *Recommended: yes*, when the author wants the Studio seen.
2. **The desktop library comes built from the release**, and is built
   locally only with `--from-source`. *Recommended: yes.* The other way
   is Free Pascal and Lazarus on every user's machine, which is a large
   install on Windows and macOS.
3. **`zig cc` for the other systems**, fetched when first needed.
   *Recommended: yes.* The other way is a cross gcc for each pair of
   systems (MinGW, osxcross with Apple's SDK), which a user installs
   and keeps up to date.
4. **A folder, or an `.app`, rather than one file**, with one `.exe` on
   Windows if the trial works. *Recommended: yes.*
5. **The update asks**, and never installs by itself. *Recommended:
   yes*, as you said.
