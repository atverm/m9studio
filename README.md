# M9 Studio

Draw a form, write its handlers in [M9](https://github.com/atverm/m9c),
and run it as a desktop program and as a web page.

    export M9C=/path/to/m9c/out/m9c           # or have m9c on PATH
    sh m9studio.sh examples/Mean.form         # or the name of a new form
    sh m9studio.sh examples/Notes.project     # a program of several forms
    sh ide.sh examples/Notes.project          # the same in the IDE

![The designer](docs/designer.png)

This is stages 0 to 3 of the
[plan](https://github.com/atverm/m9c/blob/claude/practical-brown-lypjgl/docs/gui-plan.md):
the designer with 38 kinds of control, menus and dialogs, and the import of
Lazarus forms. Programs of several forms came after them, and then the
first stage of an [IDE for M9, made with this](docs/ide-plan.md).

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

What it builds goes in `build/` beside the project. It has been run on
Linux only. Building from it needs a Unix shell, so on Windows it could
edit and check, but not build.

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

Of the 131,978 properties in the 885 forms that come with Lazarus 3.0,
71% are brought over, 12% say nothing here and 17% are lost and listed.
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

The page needs an m9c whose runtime has `m9wasm.h`. At the time of
writing that is the branch `claude/practical-brown-lypjgl` of `m9c`.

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
- Data controls, PostgreSQL and SQLite: [a plan](docs/data-plan.md).
- An assistant (Claude Code) in the IDE, and charts from `Plot` and
  `Map`: [a plan](docs/final-plan.md).
- A look like Bootstrap for a form, on both sides: [a plan](docs/style-plan.md).
- One command to install, a program for every system from any system,
  and updates: [a plan](docs/install-plan.md).
- Undo for the code and the form together: each has its own.
- Importing a Lazarus project whole. Several forms have run on Linux, in
  Chromium and under Wine, but not yet on Windows itself or on a Mac.
- `AutoSize` of a container and `ChildSizing` in the layout, and
  `Anchors` on an aligned control.
- Building for Windows is done on Linux. The programs have run on Windows
  Server 2025, with every mouse, keyboard and dialog step of the test;
  Windows 10 and 11 have not been tried, nor the designer on Windows.
- macOS has had less testing than Linux. On Apple silicon, macOS 15, the
  form with one of every control is built and run: every property reads
  back as elsewhere, the timer rings, and one text field and one button
  hear the keyboard and the mouse. The rest of the mouse and keyboard
  steps, the dialogs, the designer and Intel Macs have not been tried.
  A program is a file with its library beside it, not yet an `.app`.
- `THREAD` and `TASK` in a page: they raise `OutOfMemory` and say why.
- GTK 2 is the only widget set tried on Linux.

## License

M9 Studio is free software under the GNU General Public License,
version 3 ([`LICENSE`](LICENSE)). The parts of it that end up in the programs it
builds carry an exception, as `m9c`'s runtime does, so your program can
have the licence you like ([`RUNTIME-EXCEPTION`](RUNTIME-EXCEPTION)).

A desktop program with a `CodeEdit` also carries SynEdit, from Lazarus,
under the MPL 1.1 or the GPL 2 or later. It has a library of its own for
that, `m9code` in the place of `m9gui`, and other programs do not carry it.
