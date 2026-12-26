# The last phases: an assistant in the IDE, and charts

A plan, for after the designer (stage 2 of `docs/ide-plan.md`) and data
(`docs/data-plan.md`). Two phases, each ending in a gate.

## A. Claude Code in the IDE

### What a user sees

A pane *Assistant* beside *Errors* and *Output*. One types what one
wants: "a form to edit a station, with a map of where it is", "why does
this not compile", "make the grid sort by date". The assistant reads and
changes the project's files, runs `m9c`, and answers. The IDE shows each
change as it happens:

- a module changed on the disk is taken in, as it is now when another
  program changes a file, and never over what the user has not saved;
- a form changed is drawn again at once;
- before a file is written, the IDE can ask, in a dialog of its own,
  with the change shown.

Right-click on an error, a selection or a control gives *Ask about
this*, which starts the question with that place filled in.

### How

- **The IDE does not talk to a model itself.** It starts the user's own
  `claude` as a `Process` (the control is there since stage 1):
  `claude -p --input-format stream-json --output-format stream-json`,
  in the project's folder. Each line out is an event; the IDE shows the
  text and the tools used. `--resume` keeps a conversation across
  questions and across runs. The login, the account, the model and the
  bill are the user's own Claude Code's; the IDE holds no key.
- **An MCP server of the IDE's own**, written in M9 and started with
  `--mcp-config`, gives the assistant what a file cannot:
  - the errors as the IDE has them, with the unsaved texts;
  - a form as `Designer.Model` has it, and **an edit as `Designer.Apply`
    takes it**. So the assistant changes a form through the same typed
    edits as the mouse, and an edit that is wrong is refused with the
    reason, not written as broken text;
  - a picture of the form as drawn, so it can see what it made;
  - the IDE's own actions: open, go to, build, run.
- **Approvals** go through `--permission-prompt-tool` to the IDE, which
  asks the user in a dialog: "write `StationForm.m9`?", with the diff.
  The permission mode is the user's choice in the IDE's settings.
- **What it knows of M9** comes from the `m9` and `m9-lookup` skills and
  the compiler (`m9c --guide`, `--explain`, `--json`), which the IDE puts
  where `claude` finds them. The rule of the user's `oracles-gates`
  skill holds here too: a change is done when `m9c --check` and the
  project's tests say so, and the pane shows that output, not the
  model's word.
- **Code leaves the machine.** What the assistant reads is sent to
  Anthropic. The pane says so the first time, and a project can switch
  it off.

### Steps

1. A trial: the IDE runs `claude` in stream-json, shows the answer, and
   takes in a file it changed. Done on all three systems before more.
   *Begun* (2026-12-25): the Assistant pane (`ide/Assist.m9`) starts
   `claude -p --input-format stream-json --output-format stream-json
   --verbose` in the project's folder at the first question, writes each
   question as a line, shows the text and each tool with its file, goes
   on with `--resume`, and says first that what is asked goes to
   Anthropic. The IDE takes in what Claude changed as it does any
   program's change. `test/ide/assist.steps`, in stage5, with a recorded
   session (`test/ide/claude.py`) that refuses other arguments. Not yet
   run against the real `claude`, and only on Linux.
2. The pane, the conversation kept, *Ask about this*.
3. The MCP server: errors, the form model, `Designer` edits, a picture.
4. Approvals in the IDE.

*Done when* a recorded session (the model's answers replayed from a
file, so the gate needs no account and gives the same bytes) draws a
form through the MCP edits, writes its handler, and the IDE builds and
runs it; and a refused approval leaves every file as it was. One run
against the real `claude` is made by hand before a release.

### Honest limits

- It needs Claude Code installed and logged in; without it the pane says
  how, and the rest of the IDE is as before.
- In a page the IDE has no processes, so no assistant there.
- The model can be wrong: the compiler and the tests are the judges,
  as for a person.

## B. Charts like TeeChart, from `Plot` and `Map`

### What a Lazarus user knows

TeeChart (TAChart in Lazarus) puts a chart in a form, with series of
several kinds (line, bar, area, points, pie), axes, a legend, zoom with
the mouse, hints over points, and an editor at design time. `TDBChart`
takes its series from a dataset.

### What there is

- `Chart` here: lines, points and bars, drawn by `Gui` on both sides.
- `Plot` in `m9c`'s library: matplotlib's look, gated digit for digit
  against matplotlib; lines, dots, bars with errors, log axes, heat
  maps, Taylor diagrams, time axes in a time zone, hover tables, panels.
- `Map`: a world map with coastlines, a graticule, projections (Natural
  Earth, plate carree, or one the caller writes), a value grid, markers.
- `Png.Raster`: SVG to pixels, in M9.

Both answer SVG.

### How

- **One picture, two ways to show it.** `Plot` and `Map` make the SVG.
  A page puts it in as it is; the desktop turns it into pixels with
  `Png.Raster` and shows them. So a chart looks the same everywhere, and
  is as exact as the gates of `Plot` already prove.
- **New controls:** `PlotChart` (series, axes, legend, title, from
  `Plot.ChartSpec`) and `MapChart` (a window, a projection, markers, a
  grid). Their properties go in `Catalog` like any other, so the
  inspector edits them and the import maps TAChart's.
- **Interaction in M9**: zoom by dragging a rectangle, back with a
  click, panning, a hint for the point under the mouse. M9 knows where
  each point is, since it laid them out, so the hit test needs no help
  from the SVG renderer.
- **Data:** a series names a `Query` and two fields, as `TDBChart`
  does, after `docs/data-plan.md`.
- **At design time** the chart draws with sample data, as TeeChart's
  does, and the inspector has a list of its series.
- The `Chart` that is here stays for programs that use it.

### Steps

1. *Begun 2026-12-26*: `PlotChart` shows an SVG document the program
   gives (`PlotChart.SetFigure`): a page as the browser draws it
   (`Gui.DrawSvg`), the desktop through `Png.Raster` (`Gui.DrawPixels`).
   Curve shows m9curve's own figure in it, which m9curve now draws with
   m9c's `Plot.Chart` (brought level with m9curve's chart, its stylesheet
   on request), and a page shows its styled figure, light or dark.
   *Sized 2026-12-26*: the figure is drawn as large as the control holds
   it, with its own proportions, and `OnResize` tells the program the
   layout gave the control another size, to ask for a figure of it (All:
   a figure of half the size drawn twice as large, and its Resize heard
   once the window grows, on Linux, in Chromium and on Windows).
   *A hint, 2026-12-26*: PlotChart reads Plot.Chart's hover layer from
   the figure (a column per position, its heading and cells as
   attributes) and over a column its Hint is the heading and a line per
   series with its value and unit, as m9curve's page reads them out;
   `PlotChart.Hovered` says which column.  Curve's figure has the layer,
   so its plot has the hint as it is.  All moves over two columns on
   all three sides. Not yet: series and axes as properties, zoom.
   The plan was: `PlotChart` with lines and bars, on the desktop by `Png.Raster` and in
   the page, held to `Plot`'s SVG: the desktop's pixels against the
   browser's own drawing of the same SVG, within a stated tolerance.
2. Zoom, panning and hints.
3. `MapChart`. *Begun 2026-12-26*, the other way than decision 3: drawn
   by `Gui` as `Chart` is (marks from `src/MapDraw.m9`, with m9c's
   `Map` for the coastlines and the projections), because the SVG
   route (`Png.Raster` on the desktop) is not there yet. A window in
   degrees, Natural Earth or the plate carree, a graticule, the
   program's markers (`MapChart.SetMarker`), a click on one its
   Selection. A form with a map imports `MapChart`, whose body draws it
   through `Gui.Adopt`: a program without one carries no coastlines.
   Options as properties: `Backdrop` (NASA's Blue Marble, 2048 by 1024
   or its finer 5400 by 2700 JPEG, decoded by m9c's `Jpg`, warped by
   m9c's `Map.Warp`), `Detail` (Natural Earth 1:110m in the program,
   1:50m or 1:10m from the viewer kit's files), `Borders`, `Lakes`, and
   `Zoom` (the wheel about the mouse, a drag to move). The kit's files
   come pinned (`tools/mapdata.pin`, `tools/mapdata.sh`) and the builds
   copy what a form asks for into `map/` beside the program; a page
   asks its server for them (`Gui.Get`). Gated by `test/MapDrawTest.m9`
   (stage 1; 43 checks: fit, hit, zoom, pan, both line formats, the
   backdrop's pixels), All's map (stage 3, the desktop, the page and
   Windows) and Curve's station map (`test/curve.sh`: a zoom and clicks
   only a zoom makes land). *A hint, 2026-12-26*: over a marker the
   control's Hint gives its label and place (`Lund (55.70° N, 13.20° E)`),
   and `MapChart.Hovered` which marker it is; All moves the mouse onto
   Lund and off it on all three sides (the drivers' `move` step). Not
   yet: the globe, the full picture's tiles, the SVG route.
4. Series from a query; the import of TAChart.

*Done when* a program with a `PlotChart` and a `MapChart` takes the same
steps (zoom, a hint, a marker clicked) and prints the same lines on
Linux, in Chromium and on Windows.

### Honest limits

- `Png.Raster` is slower than a native drawing. A chart redrawn on every
  mouse move may be too slow on the desktop; then the hint is drawn over
  the picture instead of drawing the picture again. The trial measures it.
- Pie, 3D and the many special series of TeeChart are not planned.

## Decisions

1. **The IDE runs the user's own `claude`**, and holds no key.
   *Recommended: yes.* The other way, the IDE calling the API itself,
   needs a key in the IDE and a loop of tools written again.
2. **Forms are changed by the assistant through `Designer` edits** over
   MCP, not by writing the form's text. *Recommended: yes.*
3. **Charts are `Plot` and `Map`'s SVG**, shown as it is in a page and as
   pixels on the desktop. *Recommended: yes.* The other way is to draw
   them again with `Gui` calls, as `Chart` does, which means a second
   drawing of everything `Plot` already draws and gates.
