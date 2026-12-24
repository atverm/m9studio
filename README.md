# M9 Studio

Draw a form, write its handlers in [M9](https://github.com/atverm/m9c),
and run it as a desktop program and as a web page.

**There is no designer yet.** What is here is stages 0 and 1 of the
[plan](https://github.com/atverm/m9c/blob/claude/practical-brown-lypjgl/docs/gui-plan.md):
forms as text files, the generator that turns them into M9, Lazarus'
layout rules, and a window, labels, edits, buttons and panels on both
sides.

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

## Build and run

    export M9C=/path/to/m9c/out/m9c           # or have m9c on PATH
    sh build-native.sh examples/Mean.form && build/native/Mean
    sh build-web.sh examples/Mean.form
    python3 -m http.server -d build/web/Mean

`sh m9form.sh NAME.form` writes the modules without building. It never
changes `NAMEForm.m9` once that exists.

The page needs an m9c whose runtime has `m9wasm.h`. At the time of
writing that is the branch `claude/practical-brown-lypjgl` of `m9c`.

On Ubuntu 24.04 the rest is:

| For | Packages |
|---|---|
| desktop | `gcc fp-compiler lcl-units lcl-gtk2 lcl-utils fp-units-misc` |
| web | `gcc clang lld wasi-libc libclang-rt-18-dev-wasm32` |
| the test | `xvfb xdotool libx11-dev nodejs`, Playwright with Chromium |

## What is where

| | |
|---|---|
| `src/Gui.m9` | the module a program imports |
| `src/Layout.m9` | Align, Anchors, BorderSpacing and Constraints, for both sides |
| `src/Forms.m9`, `tools/m9form.m9` | the form file's reader and the generator |
| `native/m9gui.lpr` | the desktop half: the LCL behind plain C names |
| `web/gui_web.c`, `web/gui.js` | the page's half, behind the same names |
| `test/stage0.sh`, `test/stage1.sh` | the gates |
| `test/lcl/` | what the LCL does with 399 random forms, and the program that recorded it |

The gates build each program both ways and feed it the same mouse and
keyboard steps, in a window on a virtual display and in Chromium. What
it prints must match one expected file, byte for byte. `stage1.sh` also
holds the layout to the LCL's, control by control.

## Not yet

- More controls, menus and dialogs: stage 3 of the plan.
- `AutoSize`, `AnchorSide` and `ChildSizing` in the layout, and `Anchors`
  on an aligned control.
- Windows and macOS: only Linux has been built and run.
- `THREAD` and `TASK` in a page: they raise `OutOfMemory` and say why.
- GTK 2 is the only widget set tried.

## License

M9 Studio is free software under the GNU General Public License,
version 3 ([`LICENSE`](LICENSE)).
