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
| web page | the Mac | Edge on the win11 VM, `m9serve.exe` beside it |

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
  - *Station map*: room for the map, which comes with `MapChart`.
  - *About*: m9curve's own explanatory text, read from its page
    (`web/index.html` at the pinned commit), never copied.
- A **status bar** for what was read and for errors.

Left out, for now: Mauna Loa, the hourly view, the line width, m9curve's
fourth tab (Animation), the map itself. See Limits.

## How

- **The computation is not copied.** The program uses m9curve's own
  `View`, `Product`, `Obs` and its `Chart` (renamed `CurveChart` in the
  copy, beside the Studio's `Chart`), from the commit in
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
- **Data in the page**: a page cannot read the product files. `m9serve`
  runs the data half: the page asks with `Gui.Fetch`, as it does for a
  database (`docs/data-plan.md`), and gets the stats and the table back.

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
   numbers are the window's. On all five targets in the end.
   The About text must equal what Python's own HTML parser reads from
   the same panel of m9curve's page (`test/curve/about.py`).
3. **The plot**: the window's chart against m9curve's SVG for the same
   request, within the tolerance of style-plan gate 2. To do.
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
3. The page with `m9serve`; gate 2 in Chromium.
4. The Mac: native and page; then Windows: the cross build run on
   win11, the page in Edge.
5. Mauna Loa, the map; Bootstrap style and
   `PlotChart` as they land; gate 3.
6. A short screen recording of the five, and a README section.

## Honest limits

- **No map.** m9curve's map needs `MapChart` (final-plan B step 3) and
  the kit's tiles. The station list stands in for it.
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
- **No GitHub runs** for this: the Mac and its two VMs.

## Decisions

Agreed 2026-12-25, and still standing for m9curve:

1. The app's modules are used from a pinned commit, not copied.
2. The page's data goes through `m9serve`, like the database.
3. A station list now, the map when `MapChart` exists.
4. Order: GTK 3, then the five targets with the native style, then
   style and chart.

2026-12-26: the demo is m9curve, not m9demo; its median and percentile
bands are drawn as m9curve draws them.
