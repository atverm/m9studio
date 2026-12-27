# M9 Studio: Lazarus-style forms and IDE for M9, a Pascal-family language that compiles to C

*A draft for the Lazarus forum. The links in brackets are filled in when
the repository is public.*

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
- **Charts and maps:** a chart control that shows a figure from M9's Plot
  module, and a map control with coastlines, borders, a satellite
  backdrop, zoom and markers.
- **An optional Bootstrap look** for a form (buttons in variants, cards,
  alerts, badges, tabs), drawn the same on the desktop and in the browser.
- **An IDE written in M9 with M9 Studio itself.** It has an editor, a
  designer, an inspector, building and running, and an optional assistant
  pane for Claude Code. The editor works as you'd expect from Lazarus,
  Delphi or Notepad++:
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

This is an early release (0.1.0).

- The native IDE runs on Linux (GTK 3, x86_64 and arm64), on macOS
  (Cocoa) and on Windows (Win32). On each it opens a project, designs
  forms, checks, builds, runs and stops programs. Linux is the most
  tested; on macOS and Windows the IDE is newer.
- M9 Studio needs m9c 0.33.0 or later, released on 27 December 2026 for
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

You need m9c, the M9 compiler, at version 0.33 or later. Then one
command installs M9 Studio, builds the native IDE and starts it:

```
curl -fsSL [https://raw.githubusercontent.com/atverm/m9studio/main/install.sh] | sh
```

The script says each step before it takes it. It checks every download
against the release's SHA-256 sums and installs nothing if one differs.
It puts the Studio in `~/.m9studio`, and two commands in `~/.local/bin`
(after asking): `m9ide` for the native IDE, and `m9studio NAME.form` for
the form designer in a browser. It needs no Free Pascal or Lazarus: the
desktop library comes built with the release.

What the system needs first:

- **Ubuntu / Debian:** gcc, GTK 3, and the libraries the Studio's own
  server links:
  `sudo apt install gcc libgtk-3-0 libssl-dev libsqlite3-dev libpq-dev`.
  To build programs as web pages, also
  `sudo apt install clang lld wasi-libc libclang-rt-dev-wasm32`.
- **macOS:** the Command Line Tools (`xcode-select --install`) and
  Homebrew's m9c, which brings what it needs. For web pages:
  `brew install wasi-libc wasi-runtimes lld`.
- **Windows:** in PowerShell,
  `irm https://raw.githubusercontent.com/atverm/m9studio/main/install.ps1 | iex`.
  It installs Git for Windows (with winget, asked first) and m9's
  Windows package, with its own gcc, when they are not there. It fetches
  that package from m9c's latest release and checks it against the
  release's receipt. Then it builds the IDE there, and puts `m9ide` and a
  Start menu entry in place (each asked first).

## More information

- **M9 Studio:** source, documentation and releases at
  [https://github.com/atverm/m9studio]. The `docs/` folder has the plans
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
  ([https://github.com/atverm/m9studio/issues] for the Studio,
  https://github.com/atverm/m9c/issues for the compiler and its library).
  A change comes with a test that fails without it: the project's gates
  are how it keeps working on every system.
- **Documentation and examples:** a tutorial chapter, an example program,
  or a clearer error message are all real contributions.

I'd welcome feedback from this forum above all: you know the LCL and the
Lazarus way of working better than anyone. Questions, criticism, and forms
that don't import well are all welcome.

[your name]
