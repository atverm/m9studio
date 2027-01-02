# M9 Studio

Draw a form, write its handlers in [M9](https://github.com/atverm/m9c),
and run it as a desktop program and as a web page.

    export M9C=/path/to/m9c/out/m9c           # or have m9c on PATH
    sh m9studio.sh examples/Mean.form         # or the name of a new form
    sh m9studio.sh examples/Notes.project     # a program of several forms
    sh ide.sh examples/Notes.project          # the same in the IDE

![The designer](docs/designer.png)

## Install, or try it ready built

One command installs the Studio and builds the IDE.

On Linux and macOS, with m9c 0.34.0 or later installed, in a terminal:

    curl -fsSL https://raw.githubusercontent.com/atverm/m9studio/main/install.sh | sh

On Windows, in PowerShell; it installs Git for Windows and m9's Windows
package too when they are not there, asking first:

    irm https://raw.githubusercontent.com/atverm/m9studio/main/install.ps1 | iex

Both put M9 Studio on the desktop with its icon, after asking: in the
applications menu on Linux, in `~/Applications` on macOS, and in the
Start menu on Windows. They copy the examples to
`Documents/M9Studio/examples`, where the IDE starts. A copy that is
there already is kept as it is.

[docs/announce-lazarus.md](docs/announce-lazarus.md), "Installing", says
what each script does and what a system needs first.

Each [release](https://github.com/atverm/m9studio/releases) also has
files to run without building, for Linux x86_64 and arm64, macOS arm64
and Windows x86_64:

- `m9studio-apps-PLATFORM-VERSION`: the examples (Notes, Mean, GuiMean,
  Grid, Curve, Flock) as programs, a folder each. They need no compiler.
- `m9studio-web-VERSION`: the same examples as web pages, Grid's aside,
  for any web server. Curve's page is served by CurveServer, from the apps.
- `m9studio-ide-PLATFORM-VERSION`: the Studio with the IDE built. Unpack
  it and run `sh ide.sh` (`m9ide.cmd` on Windows); it needs m9c to build
  programs.

The Linux programs need Ubuntu 26.04's glibc or newer; the Mac's need
Homebrew's openssl@3, the IDE libpq, and Curve and Grid c-blosc
(`brew install openssl@3 libpq c-blosc`). [docs/release-plan.md](docs/release-plan.md) has the rest.

The Studio's first plan had four stages, all done: the designer with 38
kinds of control, menus and dialogs, and the import of Lazarus forms.
Programs of several forms came after them, and then an
[IDE for M9, made with this](docs/ide-plan.md).
[docs/release-plan.md](docs/release-plan.md) says what each release
brought and what is still to do.

A form (`examples/Mean.form`), with Lazarus' names for things:

```
form Mean
  Caption = 'M9: mean of a sample'
  ...
  Button MeanButton
    Left = 378  Top = 12  Width = 90  Height = 30
    Anchors = [Top, Right]
    Caption = 'Mean'
    OnClick = ButtonClick
  end
end
```

and its handler (`examples/MeanForm.m9`), which is yours to write:

```
PROCEDURE ButtonClick (VAR f: Form ; sender: MeanUi.Control) RAISES Gui.GuiError =
BEGIN
  Gui.SetText (f.ui.Answer, Sample.Summary (Gui.GetText (f.ui.Sample))) ;
  ...
END ButtonClick ;
```

Rename `ButtonClick` in one place and not the other, and the program
does not compile. `src/Forms.m9` describes the file format, and the
three modules a form becomes. `examples/GuiMean.m9` is the same window
written in code, without a form.

On the desktop these are the controls of Lazarus' LCL. In a page they
are HTML elements, and the program is WebAssembly.

## Several forms

A project file names them, the main one first:

```
project Notes
  form Main
  form Note      (* one note, asked for with ShowModal *)
  form Find      (* stays beside Main, with Show *)
  form About
end
```

Each is a form as above, with its own code, and `Notes.m9` is the one
program. A form reaches another through its Ui module:

```
Gui.SetText (NoteUi.Get ().TitleEdit, '') ;
Gui.ShowModal (NoteUi.Get ().Note)
```

`Show`, `ShowModal`, `Close` and a button's `ModalResult` are Lazarus'.
One thing is not: **`ShowModal` does not wait**, for a web page cannot.
What stands after it in Lazarus goes in the `OnReturn` of the form that
called it:

```
PROCEDURE MainReturn (VAR f: Form ; sender: MainUi.Control) RAISES Gui.GuiError =
BEGIN
  IF Gui.GetResult (NoteUi.Get ().Note) = Gui.Result.Ok THEN ... END
END MainReturn ;
```

A button sets its result before its own `OnClick`, so a handler that
finds a mistake calls `Gui.SetResult (f.ui.Note, Gui.Result.None)`, and
the form stays. Closing the main form ends the program.

Every form is made when the program starts. A Lazarus project file
(`.lpr`) is not imported yet: import its forms one by one, and name them
in a project.

## The IDE

![The IDE, on its own source](docs/ide.png)

    sh ide.sh ide/Ide.project

A desktop program, whose own forms and code are the project in `ide/`.
It is where M9 is written; the forms are still drawn in the designer
below, until the IDE can do that too.

- **It checks while you type**, with `m9c` itself, and lists the errors; a
  click goes to one. What is not saved yet in one file is what the others
  are checked against.
- **The colours** come from the compiler's own lexer.
- **A form or a project is text here.** Saving it writes its modules, so a
  handler that is missing is an error at once.
- **A file that another program changes** is read again. If you changed it
  too, nothing is written over without a question.

| | |
|---|---|
| Ctrl+N, O, S, Shift+S, W | new, open, save, save all, close |
| Ctrl+F, F3, Ctrl+G | find and replace, find next, go to a line |
| F9, Ctrl+F9, Shift+F9, Ctrl+F2 | run, build, run in your browser, stop |

What it builds goes in `build/` beside the project. It runs on Linux,
macOS and Windows. Building from it needs a Unix shell, which on Windows
is Git for Windows' own.

## The designer

It is a page in your web browser, served by a program on your own
machine. Choose a control in the palette and drag out its place. A
double-click goes to the control's handler, and makes it when there is
none. The other keys are Lazarus' where a browser leaves them free:

| | |
|---|---|
| Ctrl and arrows, Shift and arrows | move, size (Alt while dragging: off the grid) |
| Escape, Delete | the parent, delete |
| Ctrl+C, X, V, Z, Shift+Z | copy, cut, paste, undo, redo. A copied control is text, as in the form file |
| F12 | form or code |
| Ctrl+S | save, and check with `m9c` |
| F9, Ctrl+F9, Ctrl+F2 | run on the desktop, in the browser, stop |

For a project there is a row of its forms, where one is added or taken
out. Each keeps its own undo, and Save is for all of them.

It adds handlers to `NAMEForm.m9` and changes nothing else there: every
other byte stays, and so do the comments in a form file. When another
editor has changed a file, it asks before it writes over it. An edit
writes the form file out again with one property a line.

**Who it listens to.** Running a form runs its code, with your rights,
and nothing is sandboxed. So the designer answers 127.0.0.1 only, and
only requests that carry the session's token, which is in the address
`m9studio.sh` prints. Do not pass that address on.

## From Lazarus

    sh m9import.sh path/to/unit1.lfm newfolder

writes `NAME.form` and `NAMEForm.m9` there, with each event handler's
Pascal from `unit1.pas` as a comment where its M9 is to be. Nothing that
exists is written over.

It also writes `NAME.import.txt`, which accounts for every component and
every property: brought over, or saying nothing here, or lost, with its
value and the reason. A control M9 has none for becomes the nearest one,
or a panel in the same place, and is listed.

Of the 142,470 properties in the 929 forms that come with Lazarus 4.8,
70% are brought over, 13% say nothing here and 17% are lost and listed
(`test/import.sh` counts them). Every one of those forms imports and
compiles.
Code is not translated: only the form is.

## Build and run

    sh build-native.sh examples/Mean.form && build/native/Mean
    sh build-web.sh examples/Mean.form
    sh m9serve.sh build/web/Mean              # shows it in your browser

    sh build-windows.sh examples/Mean.form    # build/windows/Mean, a folder to give away

All of them take a `.project` as well. `sh m9form.sh NAME.form` writes the modules without building. It never
changes `NAMEForm.m9` once that exists.

On a Mac with Apple silicon, `brew install fpc gcc` gives the compilers.
The LCL comes from Lazarus' own source, 4.8 so far, compiled for Cocoa:
`.github/workflows/macos.yml` has the commands. `LAZARUS` then names that
folder, and `CC` Homebrew's gcc.

The page needs an m9c whose runtime has `m9wasm.h`: every
[release](https://github.com/atverm/m9c/releases) since 0.33.0 has it,
and the Studio as a whole needs 0.34.0.

On Ubuntu 24.04 the rest is:

| For | Packages |
|---|---|
| desktop | `gcc fp-compiler lcl-units lcl-gtk2 lcl-utils fp-units-misc` |
| web | `gcc clang lld wasi-libc libclang-rt-18-dev-wasm32` |
| Windows, built on Linux | `gcc-mingw-w64-x86-64 fp-compiler fpc-source lazarus-src lcl-units` |
| its test | `wine64` |
| the test on Linux | `xvfb xdotool x11-utils libx11-dev nodejs`, Playwright with Chromium |

## What is where

| | |
|---|---|
| `src/Gui.m9` | the module a program imports |
| `src/Code.m9` | colours for a `CodeEdit` that shows M9 |
| `ide.sh`, `ide/` | the IDE, a project of the Studio itself. What it does stands in `ide/Work.m9`, its form designer in `ide/Design.m9` |
| `m9serve.sh`, `tools/m9serve.m9` | shows a page that was built in your browser |
| `src/Layout.m9` | Align, Anchors, BorderSpacing and Constraints, for both sides |
| `src/Forms.m9`, `tools/m9form.m9` | the form file's reader and the generator |
| `src/Lfm.m9`, `src/FromLfm.m9`, `tools/m9import.m9` | the import: reading a `.lfm`, and making a form of it |
| `src/Data.m9`, `src/DataCore.m9`, `src/DataSqlite.m9`, `src/DataPg.m9` | the data controls' rows: queries, a master and its detail, writing; SQLite and PostgreSQL; the server's half for a page (`m9serve`) |
| `src/Sketch.m9` | a form drawn on a `Surface` with the mouse and the keys, for the IDE |
| `src/Designer.m9`, `src/Handlers.m9` | what each edit does to a form, and adding a handler |
| `m9studio.sh`, `tools/m9studio.m9`, `studio/` | the designer: how it starts, its server, its page |
| `studio-run.sh` | builds and runs a form for it, in `build/` beside the form |
| `native/m9gui.lpr` | the desktop half: the LCL behind plain C names |
| `web/gui_web.c`, `web/gui.js` | the page's half, behind the same names |
| `web/cell.js` | the tutorial's editor, a copy from `m9c`: a `CodeEdit` in a page |
| `native/m9gui_win64.c` | keeps the registers Free Pascal loses on Windows |
| `src/Project.m9` | the project file, and what is written for a program |
| `test/stage0.sh` to `stage5.sh` | the gates |
| `VERSION`, `tools/release.sh`, `test/release.sh`, `.github/workflows/release.yml` | a release: the sources, each system's desktop libraries, their SHA-256; started by hand |
| `test/windrive.c`, `.github/workflows/windows.yml` | the same steps on Windows itself, started by hand on GitHub |
| `test/macos.sh`, `.github/workflows/macos.yml` | one of every control on a Mac, started by hand on GitHub |
| `test/lcl/` | what the LCL does with 399 random forms, and the program that recorded it |

The gates build each program both ways and feed it the same mouse and
keyboard steps, in a window on a virtual display and in Chromium. What
it prints must match one expected file, byte for byte. `stage1.sh` also
holds the layout to the LCL's, control by control. `stage2.sh` draws a
form in the designer, writes its handler, and runs it on both sides.
`stage3.sh` does so with one of every control, on Windows' side under
Wine too, and imports every `.lfm` of Lazarus: a second reader, in
Python, counts that no property went missing without a word. It takes
four minutes. `stage4.sh` is for programs of several forms. `stage5.sh`
is for the IDE, which it has change, check and rebuild a copy of itself.

## Not yet

- In the IDE: completion, going to a declaration, and a
  debugger. The [plan](docs/ide-plan.md) has them.
- Data controls (SQLite, PostgreSQL) are tested on Linux only:
  [the plan](docs/data-plan.md).
- The assistant (Claude Code) in the IDE is tested with recorded
  sessions; the whole session of its plan (a form drawn, its handler
  written, built and run) is still to do: [the plan](docs/final-plan.md).
- Installs tried on clean machines, programs for every system from any
  system, and updates in place: [the plan](docs/install-plan.md).
- Undo for the code and the form together: each has its own.
- Importing a Lazarus project whole.
- `AutoSize` of a container and `ChildSizing` in the layout, and
  `Anchors` on an aligned control.
- Windows: the programs and the IDE run on Windows 11, driven by the
  tests (a build, a run, the steps of each example); the designer and
  the data controls less so.
- macOS has had less testing than Linux: the IDE is built and opened,
  the examples are built; the mouse and keyboard steps of the tests are
  not run there, as they would take the screen. A program is a file
  with its library beside it, not yet an `.app`, and nothing is signed.
- `THREAD` and `TASK` in a page: they raise `OutOfMemory` and say why.

## FAQ

### How do I start a new project?

In the IDE (`sh ide.sh`, or `m9ide.cmd` on Windows):

1. **File, New** (Ctrl+N). In a new folder, save a file whose name ends in
   `.project`, say `Hello.project`. The IDE writes a project with one
   form, `Main`:

   ```
   project Hello
     form Main
   end
   ```

   It also writes `Main.form`, an empty window of 320 by 240 pixels, and
   the modules made from the two: `MainUi.m9` (the controls, written anew
   each time), `MainForm.m9` (your code, never written over) and
   `Hello.m9` (the program).
2. **Draw the form**: choose a control in the palette and drag out its
   place. A double-click on a control goes to its handler in
   `MainForm.m9`, and makes the handler when there is none.
3. **Save all** (Shift+Ctrl+S) writes the modules again, so your code
   is checked against the form.
4. **Run** (F9). What it builds goes in `build/` beside the project.

For a second window, make `Find.form` with Ctrl+N, then add a line
`form Find` to the project and save it. A name is letters and digits,
and begins with a letter. Ctrl+N also makes a plain module, `NAME.m9`,
for the code that is not about windows.

Without the IDE, write the same two files with any editor, then run
these in the Studio's folder:

    sh m9form.sh ~/hello/Hello.project       # writes the three modules
    sh build-native.sh ~/hello/Hello.project && build/native/Hello
    sh build-web.sh ~/hello/Hello.project    # the same program as a page

`examples/Notes.project` is a program of four forms to start from.
To bring in a form from Lazarus, run `sh m9import.sh unit1.lfm newfolder`
([From Lazarus](#from-lazarus)).

### Is M9 a serious language, or an experiment?

M9 already does real work. At the ICOS Carbon Portal (ICOS CP) it runs:

- the ICOS zarr proxy;
- the ICOS MCP server, through which AI assistants reach ICOS data;
- several atmospheric transport models, FLEXPART among them;
- data processing routines;
- the real-time service.

M9 is also in [agentlanguages.dev](https://agentlanguages.dev/), a
catalogue of programming languages designed for AI agents to write. It
is listed as Modula-9, in the catalogue's Verification camp
([its page](https://agentlanguages.dev/languages/m9/)).

The compiler, its library and its tests are at
[atverm/m9c](https://github.com/atverm/m9c). M9 Studio is newer, and
the list under [Not yet](#not-yet) is honest about what it lacks.

### Where do I learn M9?

In the tutorial, live at
[tutorial.modula9.net](https://tutorial.modula9.net). Its 18 chapters
go from installing m9c and a first program through types, modules,
memory, reading data, statistics, time series, Zarr, plots and
threads, to a program on real data. Every example on its pages can be
edited and run, on the server. The service is itself written in M9.

The same chapters and examples are at
[atverm/M9Tutorial](https://github.com/atverm/M9Tutorial), checked by
the same tests. Beside it, `m9c --guide` shows the working loop, and
`m9c --explain` the cause and the fix of any refusal.

### Do I need Lazarus or Free Pascal?

No. The desktop controls are Lazarus' LCL, but each release has them
ready built for every system, and the install script takes them from
there. You need m9c, and on Windows the script installs that too. Free
Pascal and Lazarus are needed only to build the libraries yourself
(`install.sh --from-source`). The ready-built programs of a
[release](https://github.com/atverm/m9studio/releases) need no compiler
at all.

### Can my program run in a web browser?

Yes. `sh build-web.sh` builds the same forms and code as WebAssembly,
and in the IDE that is Shift+F9. Two things differ in a page:
`ShowModal` does not wait ([Several forms](#several-forms)), and
`THREAD` and `TASK` raise `OutOfMemory`.

## License

M9 Studio is free software under the GNU General Public License,
version 3 ([`LICENSE`](LICENSE)). The parts of it that end up in the programs it
builds carry an exception, as `m9c`'s runtime does, so your program can
have the licence you like ([`RUNTIME-EXCEPTION`](RUNTIME-EXCEPTION)).

A desktop program with a `CodeEdit` also carries SynEdit, from Lazarus,
under the MPL 1.1 or the GPL 2 or later. It has a library of its own for
that, `m9code` in the place of `m9gui`, and other programs do not carry it.
