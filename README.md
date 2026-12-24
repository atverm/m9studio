# M9 Studio

Draw a form, write its handlers in [M9](https://github.com/atverm/m9c),
and run it as a desktop program and as a web page.

**There is no designer yet.** What is here is stage 0 of the
[plan](https://github.com/atverm/m9c/blob/claude/practical-brown-lypjgl/docs/gui-plan.md):
the `Gui` module, with a window, labels, edits and buttons, on both
sides.

```
PROCEDURE OnEvent (control: I64 ; event: Gui.Event) = ...

BEGIN
  Gui.Open ('M9: mean of a sample', 480, 150) ;
  sample := Gui.Edit ('394.98, 403.89, nan, 404.61', 12, 36, 456, 30) ;
  mean := Gui.Button ('Mean', 12, 76, 90, 30) ;
  Gui.Run (OnEvent)
```

On the desktop these are the controls of Lazarus' LCL. In a page they
are HTML elements, and the program is WebAssembly.

## Build and run

    export M9C=/path/to/m9c/out/m9c           # or have m9c on PATH
    sh build-native.sh examples/GuiMean.m9 && build/native/GuiMean
    sh build-web.sh examples/GuiMean.m9
    python3 -m http.server -d build/web/GuiMean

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
| `native/m9gui.lpr` | the desktop half: the LCL behind eight C names |
| `web/gui_web.c`, `web/gui.js` | the page's half, behind the same names |
| `test/stage0.sh` | the gate |

The gate builds two programs both ways and feeds them the same mouse
and keyboard steps, in a window on a virtual display and in Chromium.
What they print must match one expected file, byte for byte.

## Not yet

- Windows and macOS: only Linux has been built and run.
- `THREAD` and `TASK` in a page: they raise `OutOfMemory` and say why.
- GTK 2 is the only widget set tried.
