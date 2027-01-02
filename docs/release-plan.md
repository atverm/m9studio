# The next release

A plan, written 2026-12-29.  0.1.0 is out; 0.2.0 is made on
2026-12-30 (below, "0.2.0").  This says what the next release needs, in the order it is done, and what waits.  Each part ends
in a gate, as the other plans' do; a part is done when its gate says so.

## Where it stands

| Part | Plan | State |
|---|---|---|
| Charts | `figures-plan.md`, `chart-editor-plan.md` | Done for the release, on main since m9 0.34.0: m9's PlotSpec draws every figure (Curve's byte for byte; bars, stairs, error bars, bands, number axes, scatter, Taylor; fonts in bold and italic), Figure's own drawing is gone; axes, four value axes, the Data tab, the settings window with the fonts' styles. |
| Style | `style-plan.md` | Bootstrap's look in a page and on the desktop, gated; the settings windows in it. |
| Data | `data-plan.md` | SQLite and the data controls on the desktop, Linux. Not Windows. |
| IDE | `ide-plan.md` | Stage 1 (the IDE edits, checks and rebuilds itself) and most of stage 2 (the designer); the layouts, docked or floating, kept in the project; git, first step (each file's state, the branch).  Linux most; Windows driven by `test/winide.sh`.  Not: stage 3 (it knows the code), 4 (debugger). |
| Assistant | `final-plan.md` A | The pane, its account, Markdown, approvals with the change shown, the IDE's own tools (errors, check, forms); gated with recorded sessions.  Not: the whole session of step 3, a picture of the form. |
| Install | `install-plan.md` | Releases by local CI (`tools/ci/release.sh`), with ready-built Studios, examples and pages since 0.2.0.  Not: installs tried on clean machines. |

m9 0.34.0 was released on 30 December 2026 (b6f0f4de).  The branch
`m9-develop` takes it as its floor: install.sh and install.ps1 ask for
0.34.0, and `tools/m9win.pin` names its Windows zip.  The branch merges
into main from there.

## 0.2.0

Made 2026-12-30 from main, with m9 0.34.0.  Besides the source tarball
and each system's libraries, as 0.1.0 had, a release now carries what
can be run without building:

| File | What it is |
|---|---|
| `m9studio-ide-PLATFORM-VERSION.tar.gz` (`.zip` for Windows) | The Studio ready to run: the sources, the libraries, and the IDE, ClaudeTools and m9form built.  `ide.sh` starts it, `m9ide.cmd` on Windows.  It needs m9c to build programs, not Free Pascal. |
| `m9studio-apps-PLATFORM-VERSION.tar.gz` (`.zip` for Windows) | The examples as programs: Notes, Mean, GuiMean, Grid, Curve and Flock, a folder each with its library, and CurveServer, the server of Curve's page.  They need no compiler. |
| `m9studio-web-VERSION.tar.gz` | The examples Notes, Mean, GuiMean, Curve and Flock as pages, for any web server; Curve's needs its CurveServer.  Grid has no page: its data module reaches the network, which a page cannot. |

PLATFORM is linux-x86_64, linux-arm64, macos-arm64 and windows-x86_64.
Each system builds its own (`tools/release.sh ide apps`), Windows' on
Linux with MinGW (`winide winapps`), the pages once on Linux (`web`).
macOS can be built only on a Mac: the LCL for Cocoa and Apple's SDK are
there only.

The Linux programs of 0.2.0 are built on Ubuntu 26.04 and need its
glibc (2.43) or a newer one.  From the next release on they are built
in Rocky Linux 9 (tools/linux/release.sh) and need glibc 2.34 or newer:
Debian 12, Ubuntu 22.04, RHEL 9 and later (test/oldlinux.sh runs the
gates there).  They need GTK 3 (libgtk-3-0t64; on Debian 12 and Ubuntu
22.04 libgtk-3-0 and libharfbuzz-gobject0), and for Curve and Grid libblosc1, libsnappy1v5,
libxxhash0 and libssl3t64 (Ubuntu's names).  The Mac's need Homebrew's openssl@3, the IDE libpq,
and Curve, Grid and CurveServer c-blosc.  Neither is signed
or notarized: macOS asks before it opens a downloaded program.

*Gates:* `test/release.sh` on each Linux host and the Mac: the ready
Studio unpacked alone holds the IDE, ClaudeTools and m9form, newer than
their sources, every library they name found; on Linux the IDE opens,
checks and builds Mean with no Free Pascal, Mean, GuiMean and Notes play
as their `.expect` says, the same in Chromium as pages, and CurveServer
serves Curve's page.  On the Mac nothing is started (it would take the
screen).  `test/winready.sh` on win11: the Windows examples play as
their `.expect` says, and the ready IDE, not built, opens, checks,
builds, runs and stops Mean.

## What the release needs, in order

### 1. Charts: frozen at what there is

No new chart features before the release.  What is begun is finished:
PlotSpec as the drawer (Figure where PlotSpec refuses), the axes'
automatic values in the settings window, the fields' rounded borders on
Windows.  The rest of the patches moves into Plot as m9 does it; each
that lands takes its Figure code away, with its gate.

*Gate:* `test/figure.sh`, `test/curvespec.sh`, `test/chartedit.sh` and
their sabotages, on the release's m9.

### 2. The Assistant: usable

What a user meets first, so it comes before the rest.

- **The account.**  The IDE runs the user's own `claude` and holds no
  key (`final-plan.md`, decision 1).  It finds whether `claude` is
  there and logged in (`claude --version`, and a first request's
  answer), and says which account and model.  Not there: how to install
  it, with the command.  Not logged in: a button that opens a terminal
  running `claude`'s own login.  Nothing of the login passes through
  the IDE.
- **Room.**  The Assistant is a pane of its own beside the editor, not
  a tab under it: the conversation in most of it, the question below,
  each tool used folded to a line that opens, a file's change shown as
  a diff.  It can be a window of its own.  Its size is kept.
- **What Claude knows when it starts.**  The IDE puts, in the
  project's `.claude/skills/`, the skills it ships with: `m9` and
  `m9-lookup` (the language, the library by the compiler),
  `oracles-gates` (a claim rests on a gate), and `m9studio`, new: a
  project's layout, forms and `Designer`, the controls and their
  properties, the gates a project has and how to run them, and how the
  IDE shows a change.  The project's gates are named in it, so that
  "done" is what `m9c --check` and the tests print, and the pane shows
  that output.  A skill the user has of their own is not overwritten.
- **A real run.**  The pane against the real `claude`, once on each
  system, by hand: a question, a file changed, taken in.

*Gate:* `test/ide/assist.steps` with recorded sessions (no account
needed, the same bytes each run): not installed, not logged in, logged
in; the skills in place after the first question and a user's own left
alone; a change shown and taken in.  The real runs are written down
with the release.

Done since (2026-12-30): **Claude's answers are shown as Markdown**, as
Claude Code shows them in a terminal: the marks taken out, headings,
bold, italics, code, quotations and links in inks of their own, lists
with bullets, lines wrapped (src/Markdown.m9; the pane a CodeEdit with
WordWrap).  Gate: `test/markdown.sh`, 14 samples byte for byte as
markdown-it-py reads them; the assist gate sees the marks go.

### 2b. Layouts: docked, or a window each, as Delphi has them

The user chooses, in View, between two layouts, and can change at any
time:

- **Docked** (as now, and as Lazarus' docked IDE): one main window with
  the menu bar and tool bar on top, the files at the left, the editor
  in the middle, the inspector (properties and events) and the
  Assistant at the right, errors and output below; splitters between
  them.
- **Floating** (as Delphi 7 and Lazarus' classic IDE): each part a
  window of its own, placed anywhere on any screen: the menu bar and
  tool bar with the palette (the main window, a strip across the top),
  the inspector, the code editor, the form being designed (the form
  itself, drawn as it will be), the Assistant, and the messages (errors
  and output).  Closing one hides it; View shows it again.

**Where things are is kept with the project**: each window's place and
size (left, top, width, height, shown or not, which screen) and, when
docked, each splitter's place, in the `.project` (as Lazarus keeps a
project's windows with it), written when the project is saved or
closed and read when it opens.  A screen that is no longer there puts
the window on the first one.  A project without them opens docked, as
now.

Possible in the LCL as it is: a form of the program can be a window of
its own or a panel's child, and the designer's surface already draws a
form apart from the IDE's window.  What is new is `Gui`'s side: moving a
control from one window to another (docking it), and asking a window
its place and the screens there are.

The menu's short cuts work from every window of the floating layout,
as Delphi's do (Gui hears them in each; test/layout.sh docks by one
pressed in the editor's window).

*Gate:* the IDE driven (test/native.sh, windrive on win11) into the
floating layout, its windows moved and sized, the project saved and
opened again: each window where it was left, the `.project` holding
it; then docked again, as before.  A screen gone puts the window on the
first one.

Done since (2026-12-30):
- **Every splitter drags**, the inspector's too (beside the editor, and
  between its parts and its pages), and the line between the inspector's
  names and values (an undocked Gui splitter, Gui.Dragged).  Save all
  keeps the panes' sizes; docking again after floating gives each its
  size and its splitter back (Panes.Order).  Gate: `test/split.sh`.
- **File, Save project as** (Ctrl+Alt+S) writes a `.project` for what
  is open, a single form among it, with the layout and the floating
  windows' places; the IDE goes on with it.  A project may not be named
  as its form (its program would be the form's).  Gate:
  `test/saveproject.sh`.
- **The floating windows come to the front as one** (Gui.Together): one
  of them made active brings the others in front of another program's
  window, without the keyboard (gdk_window_raise on GTK, SWP_NOACTIVATE
  on Windows, orderFront on macOS).  Gate: `test/raise.sh`, on Linux;
  by hand on win11 and the Mac.
- **An m9c older than the IDE is named at once** (no PlotSpec in its
  library), not left to a check's riddle.  Gate: `test/older.sh`.

### 2c. Git

The IDE works with the user's own `git`, as it does with their own
`claude`: it runs the program, reads what it prints, and keeps no copy
of its own.  Without git, or in a folder that is no repository, the rest
is as before.

- **What changed, where one looks anyway**: in the file tree, each
  file's state (changed, new, not tracked, in conflict) by
  `git status --porcelain=v2`; the branch and how far it is ahead of or
  behind its remote in the status bar.
- **A file's changes**: in the editor's gutter, the lines changed since
  the last commit; *Show changes* gives the file's diff, and *Undo
  changes* takes a file or a hunk back to the commit, after asking.
- **Commit**: a pane (or a window, in the floating layout) with the
  changed files to choose, the message, and Commit; Push and Pull, whose
  output and errors show as the build's do.  A merge conflict opens the
  file at its markers.
- **History**: a file's commits (`git log --follow`), and the file as it
  was at one of them, read only.
- **A new project** can be made a repository, with a `.gitignore` for
  what the Studio makes (`build/`, the IDE's shadow texts,
  `.claude/settings.local.json`).
- **The Assistant and git**: Claude may run git itself, as Claude Code
  does; what it commits shows in the tree and the history like anything
  else.  The IDE never commits or pushes on its own.

*Gate:* the IDE driven on a repository the test makes (git init, files,
commits, a branch, a bare remote): the tree's states, the diff of a
file, a commit made in the pane and found by `git log`, a push to the
bare remote, a conflict opened at its markers, a file's history; and in
a folder that is no repository, none of it shown.

### 3. The Assistant: the IDE's own tools

`final-plan.md` A, steps 3 and 4: an MCP server of the IDE's (the
errors as the IDE has them, a form as `Designer.Model` has it, edits as
`Designer.Apply` takes them, a picture of the form), and approvals in a
dialog of the IDE's with the change shown.

*Gate:* the plan's: a recorded session draws a form through the MCP
edits, writes its handler, and the IDE builds and runs it; a refused
approval leaves every file as it was.

*Done so far* (`ide/ClaudeTools.m9`, gate `test/assist.sh`): the
server, which Assist names in `--mcp-config`; `errors` and `check`
(answered once the check has finished); `form`, `form_classes` and
`form_edit`, the last asked first in the IDE's approval bar with the
edit shown.  The IDE and the server share a folder: errors.txt, and a
request file answered by an answer file.  *Still to do:* a picture of
the form, and the plan's whole session (a form drawn, its handler
written, built and run).

### 4. Windows and macOS as Linux

The IDE, the designer and the data controls run on Linux only.  Each on
win11 and on the Mac, by the gates they have on Linux (windrive on
win11; the Mac's only with permission, as it takes the screen).

Done so far: a Build on Windows itself keeps its objects, and m9c
--make compiles only what changed (-O0, m9c's `--dev`).  The IDE
builds through one shell that stays, `build-console.sh`, fed a line a
build; the build scripts start no program where the shell can do it
(each costs 0.1 to 0.15 s in Git Bash on win11).  Notes takes 2.2 s
after one form changed, and 15 s from nothing; it took 32 to 35 s
every time.  The gates are `test/winbuild.sh` (win11, m9 0.34.0) and
`test/console.sh`.  -O2 without LTO is open: flags after m9c's `--`
replace all of its own, so they would be `-O2 -ffp-contract=off -iquote
RUNTIME -iquote .`, at the cost of a slower compile of what changed.

### 5. To hand out

`ide-plan.md` stage 5 and `install-plan.md`: packages with the compiler
for Linux, Windows and macOS, tried on clean machines; a first project
to open; a guide for people who come from Lazarus; the release notes.

*Gate:* every stage, fresh (no cached keys), then `tools/ci/release.sh`.

## What waits

- `ide-plan.md` stage 3 (completion, go to declaration, rename) and
  stage 4 (the debugger): after the release.
- More chart kinds (pie, 3D) are not planned.
- The Assistant in a page: a page has no processes.

## Decisions

1. **Charts frozen until the release.**  *Recommended: yes.*  They are
   ahead of the rest; the Assistant is what is behind.
2. **The skills go into the project, not the user's home.**
   *Recommended: yes.*  A project carries what its assistant needs, and
   a user's own skills are not touched.
3. **The release after m9 0.34.0.**  *Recommended: yes.*  An m9 Studio
   on 0.33.1 without the branch would ship charts that are a step back.
4. **The windows' places in the `.project`** (as asked), or in a file of
   their own beside it (Lazarus' `.lps`).  In the `.project` they travel
   with it, and a project in git changes when a window moves; a file
   beside it can be left out of git.  *Recommended: the `.project`, as
   asked, in a `layout` block of its own at its end, so that the forms'
   lines above it do not change.*
