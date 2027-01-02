# An installer and an uninstaller for M9 Studio

A plan. Stages 1 to 4 are built (2026-12-31): the IDE reads the folders,
the installer and uninstaller work, with and without a window, on Linux,
macOS and Windows, and each release carries them packaged
(m9studio-setup-PLATFORM-VERSION: a tarball for Linux, a disk image for
macOS, one .exe for Windows). Stage 4b builds the Linux release on
Rocky Linux 9 (glibc 2.34), so that it and its installer run on Debian
12, Ubuntu 22.04, RHEL 9 and later. Stage 5 is built: install.sh and
install.ps1 fetch the release's installer, hold it to its SHA-256 and run
its SetupCmd with their options; install.ps1 keeps its Git and m9 steps.
SetupCmd writes the command m9ide (--bin; on Windows INSTALL\bin, put on
the person's PATH unless --no-path), and with --designer the designer in
a browser, m9studio (Linux and macOS; Windows waits for m9 0.34.1). The
scripts before it, their --from-source and ~/.m9studio, are gone: a
Studio there is named and left alone. It began with what a first install
on a Mac found: m9c is looked for where Homebrew puts it, the uninstaller
takes back its list so that it can be installed again, a release without
an icon installs, and an empty Edit shows a frame on a Mac. The new
scripts need a release that carries the installer, so they reach main
with that release. The decisions at the end were taken as recommended.

## The aim

A person who has never used a terminal downloads one file, opens it, and
answers a few questions in a window. M9 Studio is then installed, with
an icon on the desktop, and opening that icon opens the IDE among the
examples. A second program takes it all away again, and nothing else.

The installer asks for three folders:

- **the installation folder**: the Studio's programs, libraries and
  sources, one folder for each version. Nobody writes in it after the
  install, except the next install.
- **the data folder**: what the Studio keeps for the person: the IDE's
  settings (`ide.conf`), its session folders, its logs, the release
  files as they were fetched, and on Windows m9's own package when the
  installer fetched it. Today these are scattered: the settings and
  session folders sit in a cache folder (`XDG_CACHE_HOME`, else
  `%LOCALAPPDATA%`, else `~/.cache`, then `m9studio/`; `ide/Work.m9`),
  where a cache cleaner may remove them, and the receipts sit in the
  installation folder.
- **the projects folder**: the examples, copied there, and the person's
  own projects. File, New and File, Open start there.

Each has a default that needs no thought, so that Next, Next, Install is
a good install:

| | Windows | macOS | Linux |
|---|---|---|---|
| installation | `%LOCALAPPDATA%\Programs\M9Studio` | `~/Library/M9Studio`, with `/Applications/M9 Studio.app` to start it (`~/Applications` for a user who may not write there) | `~/.local/share/m9studio` |
| data | `%LOCALAPPDATA%\M9Studio` | `~/Library/Application Support/M9Studio` | `~/.config/m9studio` |
| projects | `Documents\M9Studio` | `~/Documents/M9Studio` | `~/Documents/M9Studio`, or the desktop's own Documents folder |

All three are the person's own: the default install needs no
administrator, as install.sh and install.ps1 need none today.

## The installer

An example of M9 Studio, like Notes, Grid and Curve:
`examples/Setup/Setup.project`, with a form for each page of the wizard
and the uninstaller as a second program beside it
(`examples/Setup/Uninstall.project`). It is built by the release as the
other examples are, and it is copied into the projects folder with
them, so the program that installed the Studio is also one to read,
change and build in it. It shows what the other examples do not: a
wizard of pages, folder dialogs, a list that fills as work goes on in
the background, and files fetched and checked.

The pages:

1. **Welcome**: the version, what will be installed, and the licence
   (GPL 3 with the runtime exception) to read.
2. **Folders**: the three folders, each with its default and a Browse
   button. A folder that holds files already is named as such: the
   projects folder may (they are kept), the installation folder may
   only if it holds an earlier M9 Studio (an update, below).
3. **What else**: each an option, as the scripts ask today:
   - m9c: the one found, with its version, or else what to do. On
     Windows the installer fetches m9's package and checks it against
     its receipt, as install.ps1 does. On Linux and macOS it says how
     (the m9 release page, `brew install`), for those need the system's
     package manager.
   - Git for Windows (Windows only), whose shell builds programs.
   - an icon on the desktop; the applications menu, the Start menu or
     `/Applications` (`~/Applications` where the user may not write it); the commands `m9ide` and `m9studio` on the PATH.
4. **Installing**: each step and its outcome in a list, as the scripts
   print them. Every file fetched is held to the release's SHA-256
   sums, and one that differs stops the install with nothing installed.
5. **Done**: open the IDE now, or not.  Opened now, it opens on the Flock
   example (`examples/Flock/FlockForm.m9` in the projects folder), when the
   examples are there.

It installs the ready-built Studio of the release
(`m9studio-ide-PLATFORM-VERSION`), so there is no wait for the IDE to
compile: m9c is needed for the person's programs, not to install.

**Where the files come from.** By default the installer fetches them
from the release on GitHub, as the scripts do, so the installer itself
stays small. A second, larger form carries them inside, for a machine
without the network.

**Telling the IDE.** The installer writes `m9studio.conf` in the
installation folder, naming the data folder and the projects folder.
The IDE reads it: its settings and session folders go in the data
folder, and New and Open start in the projects folder. Without the
file (a Studio from git, or from the scripts) the IDE does as today.

**Updating.** An installation folder with an earlier version is offered
as an update: the new version goes beside the old one, `current` names
it, the old one stays until the uninstaller or the person removes it,
and the data and projects folders are kept as they are. Examples are
copied only into a projects folder that has none: copies there may hold
changes.

**Without a window.** The wizard does no install of its own: it runs
`SetupCmd`, beside it, with the choices, and shows its lines as they
come. `SetupCmd` with the folders as options is the same install with no
questions, for scripts and for the tests. The install scripts can then
become small: fetch it, check its sum, run it. Until then they stay as
they are.

## The uninstaller

Every change the installer makes is written down as it is made, in a
list kept in the data folder (`installed.txt`): each folder and file it
created, each shortcut, the PATH entry, the commands, and on Windows the
registry key. The uninstaller removes what that list names and nothing
else, so a file the person put in the installation folder is named and
kept, not deleted.

- **Where it is.** Its window, `Uninstall`, is in the installation
  folder's `uninstall/`, and `UninstallCmd`, without a window, beside
  it. Windows: in Settings, Apps (the registry key under
  `HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall`; its
  quiet form runs `UninstallCmd`). macOS: `Uninstall M9 Studio.app`
  in the installation folder, not in Applications. Linux: an entry in the applications menu.
- **What it asks.** It lists what it will remove first. The data folder
  is removed only when asked (the settings may be wanted again). The
  projects folder is never removed: it holds the person's work. The
  uninstaller says where it is.
- **m9 and Git** are not removed: other programs may use them. The
  uninstaller says where they are and how to remove them.
- **Running itself away.** On Windows a running program cannot be
  deleted, but it can be moved on the same drive (seen on Windows 11).
  So the uninstaller, and its window, first move their own files into
  the temporary folder, where they are left, and go on.

## Stages, each with its gate

1. **The folders in the IDE.** `m9studio.conf` read by the IDE; settings
   and session folders in the data folder; New and Open in the projects
   folder. *Gate:* the IDE started with a conf naming three test
   folders writes only there, and its New dialog opens in the projects
   folder; without a conf, as today (test/ide's steps on Linux).
2. **Install and uninstall without a window.** The example's own
   modules (`examples/Setup/Steps.m9`, `examples/Setup/Undo.m9`) that do
   the install's steps and write `installed.txt`, and undo them. *Gate:* in a home of the test's own, on Linux, macOS
   and win11: install, then every entry of `installed.txt` exists; run
   the IDE from the desktop entry; uninstall; then the home is as it
   was before the install, file for file, except the projects folder
   (and the data folder, unless asked); a file planted in the
   installation folder is kept and named. Sabotages: an entry not
   written, a file removed that the list does not name, the projects
   folder removed.
3. **The wizard.** The pages above, over the stage 2 modules. *Gate:*
   as for every example: `examples/Setup` driven by its steps on a
   virtual display (test/native.sh) and on win11 (windrive), its choices
   reaching the same install as `--yes` with the same folders. It has
   no page in the browser: a page cannot install.
4. **Packaging.** The ready-built example, packed so that it opens with
   a double-click. Windows: `M9StudioSetup.exe`, Setup with its
   libraries in one file. macOS: a `.dmg` with the installer. Linux: a
   tarball with the installer, or an AppImage (a decision below). Made
   by tools/release.sh as new parts, listed in SHA256SUMS. *Gate:* the
   release gates install from the package on each system.
4b. **Older Linux.** Built on Ubuntu 26.04, every M9 program asks for
   glibc 2.43 (libm's new symbol versions, C23's `__isoc23_strtol`), the
   installer's own included; the Free Pascal libraries ask for 2.34.
   So the Linux parts (`lib ide apps setup`) are built in a Rocky Linux
   9 container (tools/linux/Containerfile, tools/linux/release.sh) on
   both Linux hosts, with m9 0.34.0 from its source tarball and the LCL
   as tools/lcl.sh makes it. *Gates:* test/release.sh refuses any ELF
   file of a Linux archive asking for a glibc newer than 2.34 (a planted
   one is its control); test/oldlinux.sh runs test/release.sh and
   test/setup.sh unchanged in Rocky Linux 9, Debian 12 and Ubuntu 22.04,
   with only what a user there installs. Sabotages: the Linux parts
   built on the host; the installer ended by a system without gio.
   What it found: Debian's and Ubuntu's libgtk-3-0 does not bring
   libharfbuzz-gobject0, which the desktop library names (a user
   without a full desktop installs it), and the installer stopped where
   gio, which marks the desktop's launcher trusted for GNOME, is not
   there; now it says so and goes on. A user of an older Linux needs m9c
   0.34.0 too: m9 has a package for Rocky 9 on x86_64, elsewhere it is
   built from m9's source tarball.
5. **The scripts become small**, as above. *Gate:* test/install.sh and
   test/installwin.sh unchanged, green against the small scripts.

## Decisions

1. **For the person, or for every user of the machine.** For the person
   needs no administrator, and is what the scripts do. For everyone
   (`Program Files`, `/Applications`, `/opt`) needs the administrator,
   and the uninstaller the same. *Recommended: for the person only, at
   first; for everyone later, as an option.*
2. **The files fetched, or carried.** *Recommended: fetched by default,
   with the larger offline form as a second download.*
3. **Signing.** Without it, Windows shows SmartScreen's warning and
   macOS refuses to open the installer until it is allowed in the
   settings. Signing needs a Windows code-signing certificate and an
   Apple Developer account, each paid yearly. *Recommended: unsigned at
   first, saying so on the release page and in the installer's
   instructions; signing when the Studio has users who need it.*
4. **Linux packaging.** A tarball with the installer in it is simplest.
   An AppImage runs with a double-click on most desktops, but brings
   its own rules. *Recommended: the tarball first.*
5. **m9c on Linux and macOS.** The installer could install m9's own
   package itself, as it does on Windows, if m9 releases a tarball that
   needs no system package manager. *Recommended: ask m9 for such a
   tarball; until then, say how to install m9c and stop, as install.sh
   does.*
