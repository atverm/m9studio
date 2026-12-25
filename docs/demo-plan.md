# The curve demo: a real app made in the Studio

The demo is the CO₂ viewer in `../demo` (atverm/m9demo). It shows ICOS
stations, their daily means, NOAA's smooth curve and trend, the growth
rate, the seasonal amplitude and the citation. Today it is a web server
with a hand-written page (`web/app.ts`, 500 lines). Here it is made
again as a Studio project. The form is drawn in the designer in the
Bootstrap style, and the same project is built five ways:

| target | built on | runs on |
|---|---|---|
| native, GTK 3 | Ubuntu (container, UTM VM) | Ubuntu |
| native, Cocoa | the Mac | the Mac |
| native, Windows | the Mac or Ubuntu, by cross build | the win11 VM |
| web page | the Mac | Safari and Chrome on the Mac, `m9serve` beside it |
| web page | the Mac | Edge on the win11 VM, `m9serve.exe` beside it |

## What a user sees

One window, `Curve`:

- A **navbar** with the title and a station chooser (a ComboBox of the
  labelled stations: name, country, height).
- A **card** with the plot: daily means as dots, the smooth curve and the
  trend as lines (`PlotChart`).
- A **card** with the numbers: growth rate, seasonal amplitude, the
  period, the number of days, as Bootstrap list rows with badges.
- A **check box** "only good data" (the demo's `good=0|1`).
- An **alert** with the citation and the DOI, and a button that copies it.
- A **status bar** for "loading…" and errors.

The map and the Evidence tab of the web demo are left out (see Limits).

## How

- **The computation is not copied.** The project uses the demo's own
  modules `Series`, `Stations`, `Thoning` and `Numbers` from a pinned
  commit of the demo. Only the form, its handlers and a small `Load`
  module are new. A fix in the demo reaches the Studio app.
- **The form is made in the IDE**: placed from the palette, set in the
  inspector, handlers with F12. `Curve.form` is what the designer
  saved, not written by hand. The steps are recorded as an IDE steps
  file, so making the form is itself a test.
- **Style**: `Style = Bootstrap` on the form (`docs/style-plan.md`).
- **Data on the desktop**: the program reads the ICOS store itself, as the
  demo does (`ZarrStore` over HTTPS). A worker thread does the reading.
  The window shows "loading…" and stays responsive.
- **Data in the page**: a page cannot open the store. It has no sockets,
  and blosc is not in its runtime. `m9serve` runs the data half: the
  page asks with `Gui.Fetch`, as it already does for a database
  (`docs/data-plan.md`), and gets the series and the fit back as JSON.
  The page only draws them.
- **Offline**: a `--fixture` folder (the demo's `gate/fixture`, 1.1 MB)
  in place of the store, so the gates and a demo without a network give
  the same numbers.

## What has to be there first

1. GTK 3 finished (in progress, branch `gtk3`).
2. Bootstrap style, steps 1–4 of `docs/style-plan.md`: buttons, fields,
   check boxes, alert, badge, card, navbar.
3. `PlotChart` step 1 of `docs/final-plan.md` B: lines and dots, on the
   desktop by `Png.Raster`, in the page as SVG.
4. `ZarrStore`'s link line for macOS and Windows. Today it names
   `-l:libblosc.so.1`, which exists only on Linux.
5. TLS on Windows checked in `m9c`'s `tlsshim.c`. Without it the
   Windows build reads the fixture only.

## Gates

1. **Numbers against the demo's oracle.** For the fixture's stations, the
   app prints the growth rate, amplitude and curve values. They must
   equal the demo's goldens (`gate/golden`, from NOAA's Python ccgcrv),
   to the demo's own stated tolerance, on all five targets.
2. **Same steps, same lines**: one steps file (choose a station, toggle
   "good", copy the citation) gives the same printed lines on all five.
3. **The plot**: the `PlotChart`'s SVG for a station equals what the
   demo's `Figure.Plot` makes for it, byte for byte. On the desktop the
   pixels must match the browser's drawing of that SVG within the
   tolerance of style-plan gate 2.
4. **The form was made in the IDE**: the IDE steps file builds
   `Curve.form`, and it must equal the committed one.
5. **Sabotages**: a wrong sign in the trend, a station's citation
   swapped, the "good" flag ignored. Each must turn gate 1 or 2 red.

## Steps

1. The project's skeleton: `Curve.project`, the `Load` module, the
   fixture. It prints its numbers with no window, and gate 1 runs on
   Linux. *Done 2026-12-26*: `examples/Curve/Load.m9` and
   `CurveLines.m9` over the demo's Series, Stations and Thoning
   (`demo.pin`, taken by `fetch.sh`); `test/curve.sh` holds the six
   cases of the demo's `gate/cases.txt` to its `ref.py` references,
   15,000 rows within 0.001 (the largest difference 9.7e-07), with a
   control. It passes on the Mac and on arm64vm (9 s). Two sabotages
   (`good` ignored, smooth and trend swapped) each turned it red.
   `Curve.project` comes with the form, in step 2.
2. The form in the IDE with the native style; gates 2 and 4 on GTK 3.
3. The page with `m9serve`; gate 2 in Chromium.
4. The Mac: native and page; then Windows: the cross build run on win11,
   the page in Edge.
5. Bootstrap style and `PlotChart` as they land; gate 3.
6. A short screen recording of the five, and a README section.

## Honest limits

- **No map.** The web demo's map and globe need `MapChart`
  (final-plan B step 3) and the kit's tiles (libturbojpeg). The station
  chooser stands in for them until `MapChart` exists.
- **No Evidence tab.** It shows the demo's gate runs, which belong to
  the demo's repository, not to the app.
- **Windows runs on ARM.** The win11 VM is arm64, so the x86_64 build runs
  under Windows' emulation. That is a real Windows, but not a native
  arm64 build.
- **No GitHub runs** for this. All builds use the Mac and its two VMs, so
  the demo costs no Actions minutes.

## Decisions (agreed 2026-12-25)

1. **The demo's modules are used from a pinned commit, not copied.**
   *Recommended.* (Or: copy them into `examples/Curve`, which needs no
   second checkout but lets the two drift.)
2. **The page's data goes through `m9serve`**, like the database.
   *Recommended.* (Or: the page fetches the store itself, which needs
   blosc in wasm and the store to allow other origins.)
3. **A station chooser now, the map when `MapChart` exists.**
   *Recommended.* (Or: build `MapChart` first, which puts the demo
   after final-plan B step 3.)
4. **Order: GTK 3, then steps 1–4 with the native style, then style and
   chart.** *Recommended*, so that the five targets work early and the
   look comes after. (Or: style and chart first, so the first demo
   already looks like Bootstrap.)
