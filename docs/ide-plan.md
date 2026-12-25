# An IDE for M9, made with M9 Studio

A plan. Stage 1 is built: `sh ide.sh`. The three decisions at the end
were taken as recommended.

## The aim

One desktop program in which a person writes, draws, checks, runs and
debugs M9, as one does Pascal in Lazarus. It is itself a project of
M9 Studio: its windows are `.form` files, its code is M9, and it is
opened, changed and rebuilt in itself.

That is also the best test the Studio can have. What the IDE misses in
`Gui`, every serious program would miss.

## What a user sees

```
+--------------------------------------------------------------+
| File  Edit  Search  View  Project  Run  Tools  Help          |
| [New] [Open] [Save]  |  [Check] [Run] [Stop]  | Desktop v    |
+-----------+--------------------------------------+-----------+
| Project   | NoteForm.m9 | Note.form | Main.m9    | Inspector |
|  Notes    |                                      |           |
|   Main    |   the text, or the form being drawn  |  Caption  |
|   Note    |                                      |  Width    |
|   Find    |                                      |  OnClick  |
|  Outline  +--------------------------------------+           |
|   OkClick | Messages | Output | Search | Variables           |
+-----------+--------------------------------------------------+
```

A Lazarus user finds the same keys: F9 runs, F12 goes from a form to
its code and back, Ctrl+F9 builds, Ctrl+click goes to a declaration,
F5 sets a breakpoint, F8 steps over and F7 steps into.

## What is there already

| Needed | There |
| --- | --- |
| Windows, dialogs, menus, trees, tabs, splitters, grids | `Gui`, on Linux, Windows, macOS and in a page |
| Several forms in a program | `.project` files, just made |
| Every edit to a form | `Designer.m9` and `Forms.m9`; the browser page only draws |
| Adding a handler without touching the rest of the code | `Handlers.m9` |
| Colours that agree with the compiler | `Lex`, the compiler's own, in the library |
| Errors with their place | `m9c --check`, read by `Diag`. 0.4 s for `Forms.m9`, the largest module here |
| Why an error is one, and what to do | `m9c --explain` |
| What a module offers, for completion and hints | `m9c --doc --json` |
| An editor in a page | `M9Cell` and `M9Hover` in `m9c/tools/edit`, which the tutorial and `m9edit` use: colours, line numbers, errors to click on, documentation under the mouse, layout |
| Layout of the text | `M9fmt` |
| What was proved and what a person decided | `m9c --review`. No other IDE has this page |
| Debugging | `m9c -g` and `gdb`, tried on Linux for this plan: it stops at a line of M9, and shows the M9 variables and records by name |

## What is missing

1. **A code editor on the desktop.** In a page it is almost there: the
   tutorial's `M9Cell`. What that lacks for an IDE is finding and
   replacing, indenting several lines, undo that survives the layout
   being changed, completion, and marks for breakpoints. The Studio's
   own code pane does the same as `M9Cell` a second time. It goes, so
   that the tutorial, `m9edit` and the Studio have one editor.

   `M9Cell` is HTML, so a desktop window cannot show it. What it is
   asked and what it answers can be the same there: a control
   `CodeEdit` gets its text, its colours from `Lex`, its errors and its
   hints from the program, and says what was typed and where the cursor
   is. In a page `M9Cell` is behind it. On the desktop something has to
   draw the text and handle the cursor, the clipboard and undo, and for
   that part only there is SynEdit, the editor in Lazarus itself.
   Neither knows M9: that stays with the compiler's own lexer.
2. **A program that runs beside.** `System.Exec` waits until the other
   program ends. The IDE needs one that is started, stopped, written
   to, and whose lines arrive as events: Lazarus' `TAsyncProcess`.
3. **A surface to draw forms on.** The one we have is in JavaScript.
   The IDE needs a control that shows a form's controls dead, with
   handles, and says what the mouse did. `Designer.m9` does the rest.
4. **Small things.** A tool bar and a status bar, giving a control the
   keyboard, key events, choosing a folder, asking before a window
   closes (`OnCloseQuery`), and taking controls away while a program
   runs.

All but the surface are what users' own programs need too, so each
becomes an ordinary control in the palette, with its import from
Lazarus.

## Stages

Each ends in something that can be used, with a gate that is run.

**1. An editor that checks.** `CodeEdit` on both sides, the process, the tool
bar and the small things. The IDE opens a project, edits its files in
tabs, checks as one types, lists the errors and goes to them, builds
and runs for the desktop and the page, and shows the output.
*Done when* the IDE's own source is edited, checked and rebuilt in it.

*Done:* `test/stage5.sh` does that on Linux. What is otherwise than
planned:

- The browser designer's own code pane is still there. It goes with that
  designer, at the end of stage 2.
- The list of files is flat: a project, its forms and its modules.
- Building from the IDE starts the Studio's shell scripts, so on Windows
  it waits for stage 5. The new controls themselves run under Wine.
- A page cannot start programs, so `Process` refuses there.

**2. The designer inside.** The surface, the palette and the object
inspector, over `Designer.m9`. F12 between form and code.
*Done when* it passes every step that the browser designer's gates
hold now, and the IDE's own forms are drawn in it.

*Done so far:* the surface, and the designer in the IDE.

- `Gui.Kind.Surface` is a control that shows other controls without
  letting them act. It tells the program where the mouse went, and draws
  the frame and its eight handles. It is on the desktop and in the page.
- `src/Sketch.m9` shows a form on it and turns the mouse and the keys
  into the edits of `Designer.m9`: pick, place, move, size, remove, go to
  the code.
- `test/Draw.m9` draws on a form of some twenty controls. It printed the
  same 48 lines on Linux, in Chromium, under Wine, on Windows 11 and on a
  Mac. `test/stage5.sh` runs the first three.

- A form opens drawn (`ide/Design.m9`). Above is the palette, in groups
  as Lazarus' tabs; at the right the list of the form's controls and the
  object inspector, with Properties and Events over `Designer.Rows`, the
  same rows the browser designer shows. What has no place in the form
  stands in a tray under it.
- Double-click on a control, or `...` beside an event, makes the handler
  in the form's module and goes to it. F12 goes from a form to its code
  and back; Alt+F12 shows the form's text. Undo and redo are the
  designer's own, as a list of texts.
- The form's text stays in its editor, so saving, checking and changes
  on the disk work as for any file.
- Copy, cut and paste go through the system's clipboard, as a control's
  lines in a form file (`Gui.SetClipboard`, `Gui.Clipboard`). What
  Lazarus copies, `object Button1: TButton ... end`, is imported on the
  way in, so controls come over from a Lazarus form by copy and paste.
- Several controls are chosen with Shift and a click, or with a band
  drawn on the form, and are marked at their corners as in Lazarus.
  Moving them, the arrows, Delete, copy and cut are then for all of
  them, as one step to undo. The inspector shows what they have in
  common, and a value set there goes to each.
- `test/ide/design.steps` draws on the IDE's own `About.form` with all of
  that, a paste from Lazarus' clipboard text among it, saves it, and
  builds the IDE from it. `test/Draw.m9` chooses with Shift and a band on
  Linux, in Chromium, under Wine and on Windows 11.

Still to do: the data
controls' choices (`docs/data-plan.md`), and the browser designer's other
steps, before it goes. Small things: a cross for a cursor while placing,
and the size shown while one drags. The IDE's designer has run on Linux
only.

**3. It knows the code.** Completion, hints with a procedure's
documentation, go to declaration, find uses, rename, outline, layout,
`--explain` beside an error, and the review page.
*Done when* each works across the modules of the IDE itself.

**4. Debugger.** Breakpoints, stepping, variables, the call stack, and
stopping where an exception is raised. Over `gdb` on Linux and
Windows, and `lldb` on macOS. Its own names for things (`m9res` and
so on) are hidden, and a string is shown as text.
*Done when* a planted mistake is found with it on Linux and Windows.

**5. To hand out.** Packages with the compiler in them for Linux,
Windows and macOS, a first project to open, and a guide for people who
come from Lazarus.

Stage 1 is the largest step in worth, stage 2 in work. The debugger is
the least certain.

## Honest limits

- **In a browser** the same forms run, but a page has no files and no C
  compiler. It would need a program on the machine behind it, as the
  browser designer has now. The desktop comes first.
- **`m9c --check` reads files.** To check as one types, the IDE writes
  the unsaved text to a folder of its own and checks it there. A
  module's neighbours are found with `-I`.
- **It needs a C compiler on the user's machine** to build, as `m9c`
  does. Packages for Windows must bring one.
- **Debugging a page** is left to the browser.

## Risks

- *Two designers.* Until stage 2 is done there are the browser one and
  a half one. The browser one stays the one to use, and is removed only
  when the other does all it does.
- *SynEdit for Windows* has to be compiled from source, as the rest of
  the LCL is now. Its licence is MPL 1.1 or GPL 2 and later, so it fits
  GPL-3. Programs made with the Studio under the runtime exception
  would use it under the MPL. To keep that simple it can be a library
  of its own, which only programs with a code editor carry.
- *Drawing a form on a form.* The controls on the surface must not
  react. The LCL has a way (`csDesigning`), which Lazarus uses.
  *Tried on 2026-12-25, and it works on all three* (below).

## The trial of the surface

`test/surface/surface.lpr` puts a form in a scroll box in another window
and, with events of the system, clicks on every control, types, turns
the wheel and drags. `live` is the same without design mode, to show
that a reaction would be seen.

| | Controls | Picked and moved | Sized | Reacted or changed | The same, `live` |
| --- | --- | --- | --- | --- | --- |
| Linux, GTK 2, Lazarus 3.0 | 24 | 24 | 5 of 5 | 0 | 39 and 10 |
| Windows 11 on ARM, Lazarus 3.0 | 24 | 24 | 5 of 5 | 0 | 38 and 10 |
| macOS, Cocoa, Lazarus 4.8 | 23 | 23 | 5 of 5 | 0 | 23 and 8 |

What it takes, beside `csDesigning` and a `TIDesigner`:

- **The surface looks for itself what was hit.** A label has no window,
  so its parent gets the click.
- **The wheel is answered with 1**, or a spin edit and a track bar turn.
- **Windows: `LM_NCHITTEST` is answered with -1**, so that the mouse goes
  to the form behind. A list box took the click otherwise.
- **macOS: a clear control lies over the form** and takes the mouse. A
  memo there tells the LCL nothing of a click. Only Cocoa draws what is
  behind such a control.
- **The keyboard is with a control of the surface's own.**
- While one drags, only the frame moves; the control follows at the end.

Not tried: `CodeEdit` on macOS, and menus. The Mac's events were posted to the program's own
window, not made with a mouse.

On a Mac with Apple's linker of 2026, Free Pascal 3.2.2's Cocoa units are
refused ("malformed method list atom"). `native/macos/clang` mends what
Free Pascal writes, when `-FD` names its folder, for the LCL too.
`build-native.sh` does so on a Mac.

## Decisions

1. **Desktop first**, the page later. *Recommended: yes.*
2. **The tutorial's editor sets what `CodeEdit` does.** The page uses it
   as it is, and grows it. The desktop does the same with SynEdit as its
   text area. *Recommended: yes.* The other ways are a browser inside
   the desktop window, which is a large thing to carry to three systems,
   and a text area of our own, which would take longer than the rest of
   stage 1.
3. **It lives in this repository and replaces the browser designer** at
   the end of stage 2, so that there is one Studio and not two.
   *Recommended: yes.*
