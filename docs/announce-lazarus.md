# M9 Studio: Lazarus-style forms and IDE for M9, a Pascal-family language that compiles to C

*For the Lazarus forum.*

---

Hello all,

I'd like to introduce M9 Studio, a form designer and IDE in the Lazarus
spirit. You use it with M9 (Modula-9), a new language in the Pascal and
Modula family. M9 Studio is built on the LCL, so first of all: thank you to
the Lazarus team. Without the LCL there would be no native desktop side to
this project.

## What M9 Studio is

- **Lazarus' way of working.** You draw a form, set properties in an
  inspector and write event handlers. The form is a text file in the
  familiar shape (`Button Save / Caption = 'Save' / OnClick = SaveClick /
  end`), with Lazarus' names for controls, properties and events.
- **One form, three targets.** The same program runs as a native desktop
  program (the LCL on GTK 3, Cocoa and Win32) and as a web page
  (WebAssembly), with the same layout and the same behaviour. A web
  program that needs a database or files gets a small server of its own.
- **It imports your .lfm forms.** On a test set of 929 Lazarus forms,
  every form imports and compiles. Of 142,470 properties, 100,247 are
  brought over; the ones that can't be are listed, never dropped silently.
- **Data controls** in the SQLdb style: Connection, Query, DBGrid, DBEdit,
  DBMemo, DBCheckBox, DBComboBox, DBText and DBNavigator, on SQLite and
  PostgreSQL. In a page, the same program gets its rows from its server.
- **Charts and maps:** a chart control that draws a figure described in
  JSON by M9's PlotSpec module: lines, bars, stairs, bands, error bars,
  scatter plots with regression lines and Taylor diagrams, on up to four
  value axes. The user of the program can change a chart in a settings
  window opened with a right click: its series, axes, colours, markers
  and fonts. A map control has coastlines, borders, a satellite backdrop,
  a grid of values in colour with its legend, zoom and markers.
- **An optional Bootstrap look** for a form (buttons in variants, cards,
  alerts, badges, tabs), drawn the same on the desktop and in the browser.
- **An IDE written in M9 with M9 Studio itself.** It has an editor, a
  designer, an inspector, building and running. Its windows can be
  docked in one, or each a window of its own, as in Delphi 7 and
  Lazarus' classic layout, and the project keeps where they were. It
  shows each file's git state and the branch. An optional assistant pane
  runs Claude Code: the answers shown as formatted text, and each change
  Claude wants to make shown first, to allow or deny. Claude can ask the
  IDE for its errors and its forms, and change a form through the IDE.
  The editor works as you'd expect from Lazarus, Delphi or Notepad++:
  - find and replace in three modes: plain text, text with escapes
    (`\n`, `\t`, `\x41`), or a regular expression with groups in the
    replacement; match case, whole word, find previous, count, replace
    in the selection;
  - Delphi's Classic colour scheme (yellow on dark blue) beside the
    desktop's own light or dark one;
  - Code Insight: hover over a name to see its declaration and comment,
    and while you type a call its parameters show, the current one in
    bold. All of it comes from the compiler itself, never from a second
    parser in the editor.

## Why M9 was made

More and more code is written with an AI assistant, and the person
responsible for it has to read it, judge it and keep it. M9 was designed
for that situation: code that is easy for a human to review, written in a
language where the compiler, not the reader, catches the mistakes that
fluent but careless code makes.

Pascal and Modula-2 were already good at being read. M9 keeps their shape,
and moves into the compiler the checks that a reviewer otherwise has to do
by eye: who owns a pointer, whether it can be nil, what a call can raise,
whether a value fits. It then compiles to C, so the result runs as fast as
the C it becomes, wherever there is a C compiler.

## Why M9 suits AI-assisted, responsible development

- **Code a person can review.** Wirth's syntax, explicit types, no
  implicit conversions, no hidden control flow. A procedure's heading says
  what it takes, what it may change, what it keeps and what it can raise.
  A reviewer reads the contract, and the compiler holds the body to it.
- **The compiler catches the typical AI mistakes before anything runs.**
  Assistants write code that looks right: an unhandled error, a nil that
  "cannot happen", a pointer kept past the life of what it points to, a
  narrowing that silently truncates, a name borrowed from another
  language. In M9 each of these is a compile-time refusal:
  - there is no nil, and an optional value is used only after `IS SOME`;
  - a procedure's `RAISES` list must be complete, and the compiler proves
    it;
  - parameter modes and pools are a borrow checker: storage kept past its
    owner's life is refused;
  - every conversion is named, and a narrowing that doesn't fit raises;
  - a name that doesn't exist is refused, and the compiler says where the
    real one is.
- **Refusals that teach.** Under every refusal m9c prints the fix, and
  `m9c --explain` gives the cause and the smallest program that shows it.
  The assistant reads the message and corrects itself, and the human sees
  the same message. `m9c --review` reports style issues for review:
  over-long procedures, long `IF` chains.
- **Tests against an independent oracle.** The standard library is tested
  against reference implementations: the JPEG decoder byte-for-byte
  against libjpeg-turbo, the plots against matplotlib's, the numeric
  modules against numpy and similar references. You get the same
  discipline for your own code: a test module, `NameTest.m9`, and gates
  that must be seen to fail before they're trusted.
- **C-like performance.** m9c writes plain C, and gcc or clang compiles it
  with their full optimisers. There is no virtual machine and no garbage
  collector; storage lives in pools and frames that the compiler checks.
- **Portable wherever C goes.** The same source builds for Linux, macOS,
  Windows and WebAssembly. M9 Studio's own programs run with the same
  printed results on all of them, and that is checked by tests on each.

## Porting Free Pascal programs to M9, with an AI assistant

Because M9 is in Pascal's family, a Free Pascal program maps onto it
closely: records, procedures, enumerations, sets of cases, units as
modules. With an AI assistant much of that port can now be done, and done
safely, because the assistant is guided and every step is checked:

- **Skills that guide the assistant.** m9c ships skills for Claude Code
  (`m9c --guide` says where, and how to copy them into a project):
  - `m9`: what a Pascal or Modula-2 hand gets wrong in M9, each with a
    pointer into the tested documentation;
  - `m9-lookup`: how to find what the library already has, by asking the
    compiler, instead of writing it again;
  - `oracles-gates`: the method for proving a port right.
- **The original program is the oracle.** The Free Pascal program keeps
  running beside the port. A gate, a script that passes or fails, gives
  both the same inputs and compares their outputs byte for byte. Recorded
  expected outputs (goldens) hold the results, and are never re-recorded
  just to make a gate pass.
- **A gate must be seen to fail.** Small deliberate breaks of a copy of
  the port (sabotages) show that each gate catches what it claims to
  catch.
- **The compiler does the rest.** What the gates don't see, M9's checker
  refuses: unhandled errors, nil, storage kept too long, silent
  narrowing.
- **The forms come along.** M9 Studio imports a Lazarus program's .lfm
  forms, and lists every property it can't bring.

The result is a port that a person can review step by step, with
evidence at each step that it behaves as the original did, rather than
a translation taken on trust.

## What M9 is, for a Pascal programmer

M9 reads like Pascal and Modula-2. What it adds is mostly what the compiler
checks for you:

- `OPT PTR T` instead of nil; `IS SOME` to use it.
- Checked exceptions: a complete `RAISES` list on every procedure.
- Parameter modes value, `VAR`, `RO`, `OWN` and `KEPT`, and storage in
  pools or the frame, checked by the compiler.
- No implicit conversions, not even widening: `I64 (x)`.
- UTF-8 strings throughout, string interpolation `$'... ${x:.2} ...'`,
  record and array constants, `FOR x IN s`.
- A tested standard library: JSON, HTTP client and server, TLS,
  PostgreSQL, SQLite, CSV, data frames, Zarr, PNG and JPEG, plots and maps.

M9 is not a Free Pascal replacement for existing code. It is a different
language. But if you like Pascal's readability and want a compiler that
catches more mistakes, your own and an assistant's, it may interest you.
The tutorial is at https://tutorial.modula9.net, and the compiler's source
is at https://github.com/atverm/m9c.

## Status

This is an early release (0.2.0).

- The native IDE runs on Linux (GTK 3, x86_64 and arm64), on macOS
  (Cocoa, Apple silicon) and on Windows (Win32). On each it opens a
  project, designs forms, checks, builds, runs and stops programs. Linux
  is the most tested. On Windows the tests drive the IDE through a build
  and a run; on macOS the IDE is built and opened, and has had the least
  testing.
- Each release has ready-built downloads: the IDE ready to run for each
  system, the example programs (a notes editor, a data grid, a chart of
  greenhouse gas measurements, and two small ones) for each system, and
  the same examples as web pages. The programs need no compiler; the IDE
  needs m9c to build your programs.
- Not done yet: completion, go to declaration and a debugger in the
  IDE; the assistant has been tested against recorded sessions more than
  against Claude itself; the data controls are tested on Linux only; a
  program on macOS is a file with its library beside it, not yet an
  `.app`.
- M9 Studio needs m9c 0.34.0 or later, released on 30 December 2026 for
  Debian, Ubuntu, Fedora, RHEL and Arch, as a Homebrew formula, and as a
  Windows package that brings its own gcc.
- Each release of M9 Studio is built and tested on our own machines
  (Linux x86_64 and arm64, macOS, Windows), from one commit. Every
  download carries a SHA-256 sum that the install scripts check.
- One script installs it on Linux and macOS, another on Windows (below).
- M9 Studio's licence is GPL 3 with a runtime library exception, so
  programs you build with it can carry any licence. On the desktop it
  links the LCL (modified LGPL).

## Installing

One command installs M9 Studio, builds the native IDE and starts it.
Each script says each step before it takes it. It checks every download
against the release's SHA-256 sums and installs nothing if one differs.
It needs no Free Pascal or Lazarus: the desktop library comes built with
the release.

### Linux and macOS

You need m9c, the M9 compiler, at version 0.34 or later. Then, in a
terminal:

```
curl -fsSL https://raw.githubusercontent.com/atverm/m9studio/main/install.sh | sh
```

It puts the Studio in `~/.m9studio`, and two commands in `~/.local/bin`
(after asking): `m9ide` for the native IDE, and `m9studio NAME.form` for
the form designer in a browser. It also asks to put M9 Studio on the
desktop, with its icon: in the applications menu on Linux, as
`~/Applications/M9 Studio.app` on macOS. The examples are copied to
`~/Documents/M9Studio/examples`, where the IDE starts; a copy that is
there already is kept as it is.

What the system needs first:

- **Ubuntu / Debian:** gcc, GTK 3, and the libraries the Studio's own
  server links:
  `sudo apt install gcc libgtk-3-0 libssl-dev libsqlite3-dev libpq-dev`.
  To build programs as web pages, also
  `sudo apt install clang lld wasi-libc libclang-rt-dev-wasm32`.
- **macOS:** the Command Line Tools (`xcode-select --install`) and
  Homebrew's m9c, which brings what it needs. For web pages:
  `brew install wasi-libc wasi-runtimes lld`.

### Windows

64-bit Windows (tried on Windows 11). You need nothing installed
first. In PowerShell:

```
irm https://raw.githubusercontent.com/atverm/m9studio/main/install.ps1 | iex
```

It asks before each step that changes your system:

1. **Git for Windows**, whose shell the IDE builds programs with: when it
   is not there, the script offers to install it with winget.
2. **m9**: an m9c 0.34 or later on PATH (or in `M9C`) is taken as it is.
   When there is none, the script fetches m9's Windows package from
   m9c's latest release, checks it against the release's receipt, and
   installs it in `%LOCALAPPDATA%\M9Studio\m9`. The package brings its
   own gcc.
3. **M9 Studio** in `%LOCALAPPDATA%\M9Studio`, the IDE built there.
4. **The command `m9ide`** in `%LOCALAPPDATA%\M9Studio\bin`, that folder
   on your user PATH, and M9 Studio in the Start menu and on the desktop,
   with its icon.

It copies the examples to `Documents\M9Studio\examples`, where the IDE
starts; a copy that is there already is kept as it is.

Then it starts the IDE. To install without the questions, or somewhere
else, save the script and run it with options, for example
`powershell -ExecutionPolicy Bypass -File install.ps1 -Yes`; its first
lines list the options (`-Prefix`, `-M9C`, `-NoPath`, `-NoMenu`, ...).

### Without installing

To try it first, take the files for your system from the release page
(https://github.com/atverm/m9studio/releases):

- `m9studio-apps-...` holds the example programs, ready to run.
- `m9studio-web-...` holds the same examples as web pages.
- `m9studio-ide-...` is the IDE ready to run: unpack it and start
  `ide.sh`, or `m9ide.cmd` on Windows. It needs m9c to build programs.

## FAQ

**How do I start a new project?**

In the IDE, choose File, New (Ctrl+N) and save a file whose name ends in
`.project`, say `Hello.project`, in a new folder. The IDE writes the
project, which names one form:

```
project Hello
  form Main
end
```

It also writes `Main.form`, an empty window, and the three modules made
from them: `MainUi.m9` (the controls, written anew each time),
`MainForm.m9` (your event handlers, never written over) and `Hello.m9`
(the program, like a `.lpr`). Draw the form, double-click a control to
get its handler, save, and run with F9. For a second window, make
`Find.form` with Ctrl+N, then add a line `form Find` to the project.
The same can be done without the IDE, with `m9form.sh` and
`build-native.sh`; the README's FAQ shows how.

**Can I open my Lazarus project?**

Not as a whole yet. Import its forms one at a time
(`sh m9import.sh unit1.lfm newfolder`), then name them in a project.
The event handlers' Pascal comes along as comments, where the M9 is to
go. Code is not translated; only the form is.

**Do I need Free Pascal or Lazarus installed?**

No. Each release has the LCL ready built for every system, and the
install scripts take it from there. You need them only to build the
library yourself (`install.sh --from-source`).

**Is M9 a serious language, or an experiment?**

M9 already does real work. At the ICOS Carbon Portal (ICOS CP) it runs:

- the ICOS zarr proxy;
- the ICOS MCP server, through which AI assistants reach ICOS data;
- several atmospheric transport models, FLEXPART among them;
- data processing routines;
- the real-time service.

M9 is also in agentlanguages.dev, a catalogue of programming languages
designed for AI agents to write. It is listed as Modula-9, in the
catalogue's Verification camp: https://agentlanguages.dev/languages/m9/

M9 Studio is younger than the language, and the Status section above
says what it still lacks.

**Where do I learn M9?**

In the tutorial, live at https://tutorial.modula9.net. Its 18 chapters
go from installing m9c and a first program through types, modules,
memory, reading data, statistics, time series, Zarr, plots and threads,
to a program on real data. Every example on its pages can be edited and
run, on the server, and the service is itself written in M9. The same
chapters and examples are at https://github.com/atverm/M9Tutorial,
checked by the same tests.

**Can my program run in a web browser?**

Yes. The same forms and code build to WebAssembly (Shift+F9 in the
IDE). Two things differ in a page. `ShowModal` does not wait, because
a browser cannot, so what follows it in Lazarus goes in the calling
form's `OnReturn`. `THREAD` and `TASK` are not available.

## More information

- **M9 Studio:** source, documentation and releases at
  https://github.com/atverm/m9studio. The `docs/` folder has the plans
  behind each part, each with what's done and what isn't yet.
- **The M9 language:** the tutorial at https://tutorial.modula9.net
  takes you through the language in complete, tested programs. The
  compiler, its library and its reference documentation are at
  https://github.com/atverm/m9c, with a page for every library module.
- **From the compiler itself:** `m9c --guide` shows the working loop,
  and `m9c --explain` the cause and the fix for any refusal.

## Contributing

Help is very welcome, and most of all from people who know Lazarus:

- **Try your forms.** Import your .lfm forms and report what doesn't come
  across. The import lists every property it can't bring.
- **Try it on your system,** especially macOS and Windows, and report
  what breaks.
- **Port a program.** Port one of your Free Pascal programs, by hand or
  with an assistant and the skills that come with m9c, and tell us what
  was hard. A port with the original program as its oracle is the best
  test M9 can get.
- **Issues and pull requests** go on GitHub
  (https://github.com/atverm/m9studio/issues for the Studio,
  https://github.com/atverm/m9c/issues for the compiler and its library).
  A change comes with a test that fails without it: the project's gates
  are how it keeps working on every system.
- **Documentation and examples:** a tutorial chapter, an example program,
  or a clearer error message are all real contributions.

I'd welcome feedback from this forum above all: you know the LCL and the
Lazarus way of working better than anyone. Questions, criticism, and forms
that don't import well are all welcome.

[your name]
