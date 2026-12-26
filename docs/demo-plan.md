# The Curve demo: a real app made in the Studio

The demo is **m9curve** (atverm/m9curve, `../../m9curve`): the ICOS
Curve in M9. It shows CO₂, CH₄ and N₂O at the labelled ICOS atmosphere
stations: the network's monthly median, with the stations' spread around
it as a band in two depths (percentiles p05…p95), chosen stations'
monthly curves, NOAA's global mean, and three summary numbers. It is the
rewrite of the Python Shiny app behind curve.icos-cp.eu. Today it is a
web server with a hand-written page. Here it is made again as a Studio
program, `examples/Curve/Curve.form`, and the same form is built five
ways:

| target | built on | runs on |
|---|---|---|
| native, GTK 3 | arm64vm | arm64vm |
| native, Cocoa | the Mac | the Mac |
| native, Windows | arm64vm, by cross build | the win11 VM |
| web page | the Mac | Safari and Chrome on the Mac, `m9serve` beside it |
| web page | the Mac | Edge on the win11 VM, `CurveServer.exe` beside it |

(The first plan, of 2026-12-25, named the CO₂ viewer demo atverm/m9demo
by mistake; its step 1 was rebuilt on m9curve on 2026-12-26.)

## What a user sees

One window, `Curve`:

- A **bar** with the gas (CO2, CH4, N2O), the dates (from, to), the
  band (cyan, gray, off) and its two depths (inner 50/40/30/20 %, outer
  90/80/70/60 %), as m9curve's page has them.
- **Three cards**, as m9curve's tiles: the median over the dates chosen,
  the last month's median, the network's annual trend.
- **Three tabs**:
  - *Trend*: the chart (the band in its two depths as filled areas, the
    network median over it, NOAA's global mean, and up to six stations
    in m9curve's six colours) and the list of the stations measuring
    the gas, where a click adds a station or takes it away (a tick
    marks the chosen).
  - *Station map*: a `MapChart` of the ICOS network's box (25 W to 45 E,
    30 to 80 N, m9curve's) over NASA's finer Blue Marble (5400 by 2700,
    decoded by m9c's `Jpg`), with Natural
    Earth's 1:50m coast, borders and lakes; the wheel zooms about the
    mouse and a drag moves the zoomed map. Every station measuring the
    gas in cyan, the chosen in pink, larger and named, as m9curve's map
    has them; a click on a station adds it or takes it away, as in the
    list.
  - *About*: m9curve's own explanatory text, read from its page
    (`web/index.html` at the pinned commit), never copied.
- A **status bar** for what was read and for errors.

Left out, for now: Mauna Loa, the hourly view, the line width, m9curve's
fourth tab (Animation), the globe and the finer pictures. See Limits.

## How

- **The computation is not copied.** The program uses m9curve's own
  `View`, `Product`, `Obs`, and its figure through `View.Figure` (which
  m9curve draws with m9c's `Plot.Chart` since its branch plot-chart; its
  own `Chart` was copied in as `CurveChart` until then), from the commit in
  `examples/Curve/curve.pin`, taken by `fetch.sh`. Only the form, its
  handlers and a small `Load` module are new: `Load` asks `View.Stats`
  and `View.Table` (every number m9curve's figure draws) and takes them
  apart for the window. A fix in m9curve reaches the Studio app.
- **The data** is m9curve's product files: the folder `m9curve update`
  writes, given as the program's argument. The gates use m9curve's
  `gate/fixture` and its day, 2025-06-15.
- **The form is made in the IDE**: placed from the palette, set in the
  inspector, handlers with F12. The steps are recorded as an IDE steps
  file, so making the form is itself a test (gate 4, to do).
- **Style**: `Style = Bootstrap` on the form (`docs/style-plan.md`),
  when it lands.
- **Data in the page**: a page cannot read the product files. The
  program has a computing half, `Load.Answer`: a request (gas, query,
  stations wanted, About wanted) in, one JSON reply out (the day, the
  stations, the About text, View.Stats and View.Table as they are).
  The form asks through `CurveAsk`: on the desktop it answers at once;
  the page carries `page/CurveAsk.m9` instead, which posts the request
  with `Gui.Fetch`, and the reply comes as the form's event `Answer`
  (`OnAnswer`). Both take the reply apart with the same `CurveReply`.
  The page's server is `CurveServer.m9`, m9serve's part (`src/Serve.m9`:
  the files, the port, the session's token) with `/curve/ask` added.
  `build-web.sh` builds it beside the page as `Curve.server`, and
  `m9serve.sh` runs it in m9serve's place; `CURVE_DATA`, `CURVE_WEB` and
  `CURVE_TODAY` say where m9curve's files are. So the page carries none
  of m9curve's modules, and the numbers are computed once, by them.

## Gates (`test/curve.sh`)

1. **Numbers against m9curve's oracle**: the summary numbers for each
   request of m9curve's `gate/golden/view/stats.tsv` (15), as strings,
   and the tables of `tables.txt` (4), byte for byte. Those references
   were written from the Python app's rules (m9curve's
   `gate/view_ref.py`). A control (a median moved by 0.01) must be told
   apart on every run.
2. **Same steps, same lines**: `test/curve/Curve.steps` (three
   stations chosen and one taken away, the depths 30 and 80, the gray
   band, another start, another gas, the About tab) prints
   `test/curve/Curve.expect`; and for each request the window shows, its
   lines equal what `CurveLines` prints for that request, so gate 1's
   numbers are the window's. The page, served by `CurveServer`, prints
   the same lines in Chromium; the server refuses a request without
   the session's token and one from another page, and answers what
   `Load.Answer` answers in `CurveLines`. On all five targets in the
   end.
   The About text must equal what Python's own HTML parser reads from
   the same panel of m9curve's page (`test/curve/about.py`).
3. **The plot**: the window's chart is m9curve's own figure for the same
   request (`View.Figure`, drawn by m9c's `Plot.Chart`, without its
   stylesheet, 540 by 380), held by its SHA-256 on every side: the
   window prints the digest the computing half sends with the figure,
   and `test/curve.sh` holds it to `CurveLines svg`. *Done 2026-12-26.*
4. **The form was made in the IDE**: the IDE steps file builds
   `Curve.form`, and it must equal the committed one. To do.
5. **Sabotages**: each must turn the gate red for its reason.

## Steps

1. *Done 2026-12-26.* `Load` and `CurveLines` over m9curve's modules;
   gate 1 on the Mac and arm64vm.
2. *Done 2026-12-26 for GTK 3, but for gate 4.* The window, with filled
   bands in the Studio's `Chart` (`Gui.SetBand`, `Gui.SetLook`, a
   polygon on the desktop and in the page); gate 2 on arm64vm.
   Then several stations, the band's depths, the three cards and the
   three tabs (Trend, Station map, About). Next: the IDE steps that draw
   the form (gate 4).
3. *Done 2026-12-26.* The page with its own server over m9serve's
   part; gate 2 in Chromium, the same 117 lines as the window.
4. The Mac: native and page; then Windows: the cross build run on
   win11, the page in Edge. *Windows' program done 2026-12-26*: the
   cross build on the win11 VM prints `Curve.expect` (171 lines) for the
   same steps, with Windows' own places (`windows` lines), its arguments
   in `args.txt` (test/windrive.c), and Blosc left out (no Windows build
   of it: m9curve's hourly data cannot be read there).  *The Mac's
   program builds and runs* (Cocoa, from the release's library in
   ~/M9studio); its steps are not played, for macOS lets no program move
   the mouse unasked.  *The Mac's page too*: build-web.sh takes
   Homebrew's clang, lld and WASI sysroot (wasi-libc, wasi-runtimes,
   lld); the designer's page Run starts CurveServer and opens it, and
   the page shows m9curve's real data there.  *The page in Edge too*
   (2026-12-26): CurveServer built for Windows as a console program
   serves it on win11, and Edge 159, headless, prints `Curve.expect`
   for the same steps, driven over its DevTools port through an ssh
   tunnel (test/winpage.sh; part `edge` of test/curve.sh).
5. Mauna Loa; the map's globe and finer pictures; Bootstrap style and
   `PlotChart` as they land; gate 3.
6. A short screen recording of the five, and a README section.

## Honest limits

- **The map's picture stops at 15 pixels a degree.** The finer Blue
  Marble is NASA's 5400 by 2700; its full 21600 by 10800, cut into the
  kit's 162 tiles, and the tile service are m9curve's and not here.
- **No dashes, no transparency** in the Studio's chart yet: NOAA's line
  is solid, and a band's colour is its wash over m9curve's page, worked
  out once (outer 20 %, inner 26 % on the outer).
- **GTK 3 lists**: a focused list crashed when its rows were cleared
  and put in again (a click that changes its ticks), and GTK chose the
  first row of rows put in as if the user had. `m9gui` now changes the
  rows in place when their number stays, and what the program sets is
  not reported as the user's.
- **Windows runs on ARM.** The win11 VM is arm64, so the x86_64 build
  runs under Windows' emulation.
- **One request at a time.** A change made while a request is out is
  asked for when the reply is in, and that reply is not shown. The
  steps wait for each figure, so the gate does not hold this queue.
- **The page's controls are the browser's.** Its combos open the
  browser's own list, which a click in Chromium does not reach: the
  page's steps choose with `select`, and its list rows are 20 pixels
  where GTK's are 23.
- **No GitHub runs** for this: the Mac and its two VMs.

## Decisions

Agreed 2026-12-25, and still standing for m9curve:

1. The app's modules are used from a pinned commit, not copied.
2. The page's data goes through `m9serve`, like the database.
3. A station list, and the map beside it (`MapChart`, 2026-12-26).
4. Order: GTK 3, then the five targets with the native style, then
   style and chart.

2026-12-26: the demo is m9curve, not m9demo; its median and percentile
bands are drawn as m9curve draws them.
