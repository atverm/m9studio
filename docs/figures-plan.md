# Figures: the rest of the chart spec, map heat maps, scatter, Taylor

Plan of 2026-12-28.  Four parts, in this order of work.  Each part ends
with its gate green and its sabotages red, and is committed by itself.
What m9's library must do goes to the m9 session at the start of a part,
so that both sides work at once.

## The branch m9-develop (2026-12-29)

What m9 develop has added since 0.33.1 is connected on the branch
`m9-develop`, built with m9c from m9 develop (6caabb62, 0.34.0-dev):
`M9C=<m9 develop>/out/m9c`, the corpus and runtime beside it.  main
keeps building with the released 0.33.1.  The branch merges into main
when m9 0.34.0 is released and `tools/m9win.pin` names its Windows zip.
Its Windows programs are cross-built on Linux with the same m9c
(build-windows.sh); a build on Windows itself takes the corpus from
0.33.1's zip and cannot be made until then.

On the branch:
- the map grid's six palettes (Plot.Cmap: Viridis, Coolwarm, Cividis,
  Turbo, Thermal, RdBu_r, matplotlib's 256 colours) and the whole scale
  handed to Map.Range; heat.py holds them to matplotlib's own maps;
- Scatter pairs and Points series as Plot's point series (AddPoints),
  in their colour and marker, with a legend entry;
- on a time axis, Plot.Chart draws the markers (every point, shape,
  size, Pointer.Color, Pointer.Pen) and the frame: SubTitle, the bottom
  axis' title, the background, the Fonts, Frame and Legend.  Figure
  keeps its layers: bars, error bars, stairs, joins, band opacity and
  edges, the inner band's colour, a bar series' square in the legend;
- each axis' look (Plot.AxisLook): Visible, Increment (a duration on the
  time axis, a step on the value axis) or Count, Ticks (Visible, Inner,
  Length), Labels (Visible, Format in the time tokens or `.2` decimals,
  Angle, Font), Grid (Visible, Style, Color, Width), MinorTickCount,
  MinorGrid.Visible and LeftAxis.Logarithmic.  draw.py works out from the
  spec and the data where each line, tick and label falls, its text by
  strftime, its angle, length, colour and dash (test/figure/axes*.txt);
  the editor's Axes tab has every one.

- the right and top axes (Plot's ae7f40f9): RightAxis and TopAxis take
  the same keys, a fixed range or window and a title; a Line series goes
  on them by VertAxis Right and HorizAxis Top (a bar, a band and points
  stay on the first two).  draw.py places the right axis' labels and
  ticks by its fixed range, the top axis' by its window, and each line's
  points by its own axes (test/figure/axes4.txt); the Axes tab has Right
  and Top, the Series tab each series' axes;
- the chart editor's Data tab (src/ChartData.m9): the index (times or
  numbers) and a column per Line, Points or Bar series, at most 256 rows
  (the row after them says so), a value edited, a row moved, added or
  taken away, a column's title, a series added.  A series the program
  feeds, or one with error bars, is shown and not edited.
  test/chartdata.sh holds it to chartdata.py, which does the same
  operations by the same rules in Python.

- four value axes (Plot's bfae50ea), as the multi-domain viewer has
  them: a series takes Left, Right, LeftOuter or RightOuter (VertAxis),
  or ByUnit with its Unit: the first axis used with that unit, else the
  next free one.  The outer axes take the axis keys and an axis its
  Color; an axis without a title, when a series goes by its unit, is
  titled by its series and the unit.  draw.py places series by the
  same rule, written again in Python, and checks each axis' labels,
  colour, line and title (test/figure/axes5.txt).

Done (2026-12-30, m9 develop 6caabb62): PlotSpec.Render in the place of
Figure.Draw.  m9's Plot draws what Figure patched into its SVG (bars,
stairs, error bars, a band's opacity and edges, the inner band's colour),
and PlotSpec draws the number, scatter and Taylor charts as Figure drew
them, with the spec's fonts, bold and italic, and sub- and superscript
marks.  Figure.Picture is Read, SetData, SetBand, SetError and Render; a
spec Render refuses is drawn as its reason.  Figure's drawing (1400
lines) is gone.  test/figure.sh holds every figure to draw.py, the
program's error bars to the spec's, and the refusal; test/scatter.sh the
scatter and Taylor charts to scipy.  The settings window sets the
title's, the legend's and an axis' title and labels' Font.Style.

What follows below is the history of how the parts came to be drawn.

## A. The rest of the JSON shape, for time-series charts and the frame

docs/chart-editor-plan.md ("The JSON shape") lists what a spec may say.
Figure.Draw draws, on a time axis: `Title.Text`, `LeftAxis.Title.Text`,
both ranges, Line series (`LinePen`, `Color`, `EndLabel`, `HoverTitle`),
`Pointer` (`Visible`, `Style`, `Size`, `Legend`), `Band` with `Depth`, one
`Points` series, `Bar` with `Data.Error`, and `Hover`.

Still to draw:

| Part of the spec | Where it is drawn |
|---|---|
| `SubTitle`; `Font` (`Size`, `Color`) of titles, axis titles, labels and the legend | Plot's layout |
| `Color` (the background); `Frame` (`Visible`, `Color`, `Width`) | Plot's layout |
| `Legend` (`Visible`, `Alignment` Left/Right/Top/Bottom, `Font`) | Plot's layout |
| axis `Visible`; `Increment` (`P1Y`, `P3M`, `P7D`, `PT6H` ...) or `Count` | Plot's layout |
| axis `Ticks` (`Visible`, `Length`, `Inner`); `Labels` (`Visible`, `Format` in the time tokens, `Angle`, `Font`) | Plot's layout |
| axis `Grid` (`Visible`, `Style`, `Color`, `Width`); `MinorTickCount`, `MinorGrid` | Plot's layout |
| `LeftAxis.Logarithmic` | Plot's layout |
| `RightAxis`, `TopAxis`; a series' `VertAxis = Right`, `HorizAxis = Top` | Plot's layout |
| series `Stairs`; `TreatNulls = Join` | the line's path |
| `Pointer.Color` (fill) and `Pointer.Pen` (edge colour, width) | Figure's marker layer |
| band `Transparency` and `Pen` (edge line) | the band's path |
| `ErrorBar` (`Visible`, `Color`, `Width`) on a Line or Points series, from `Data.Error` or `Data.Low`/`Data.High` | Figure, as for bars |

The split, agreed with the m9 session on 2026-12-28 (it starts once
Alex confirms the route there): everything marked "Plot's layout"
becomes widened Plot.ChartSpec fields that Figure fills, and Plot.Chart's
own markers take every point, a shape, a size, `Pointer.Color` and
`Pen`, so Figure's marker layer goes.  Figure draws the layers: bars,
error bars, `Stairs`, `TreatNulls = Join`, a band's `Transparency` and
`Pen`.  For the right and top axes Plot exposes each axis' mapping, so
Figure's layers place points on them.  m9's order: frame, background,
fonts, subtitle, legend; then the axes (increment, ticks, labels,
grid, minor); then the logarithmic axis and the right and top axes.
Each lands in m9 develop with its field names, and Figure fills it
then.  PlotSpec.Read and Render follow over the same fields.

The Studio side, for every element: the editor's field (the Chart and
Axes tabs have most of them already, drawn by nothing so far), Figure's
mapping, and the checks in test/figure/draw.py.  The oracle reads the
SVG for what the spec says: a tick at each `Increment` from the axis'
start, labels in `Format` as Python's strftime writes the same tokens, a
grid line per tick with its dash, the frame's rectangle and colour, the
legend's place.  test/curvespec.sh stays byte for byte: a spec without
these keys draws as now.

## B. Heat maps on the map

A see-through colour grid on a longitude-latitude grid, under the
markers, with a colour legend.

- **m9 (corpus)**: Map.Render draws such a grid now, in viridis, with
  percentile ends, linear or logarithmic, an opacity and a colour band.
  Asked of the m9 session: the palettes the ICOS zarr viewers offer
  (Viridis, Cividis, Turbo, Thermal, RdBu reversed) as Plot.Cmap
  entries; a Scale with fixed ends or percentiles, symmetric around 0
  or not, linear or logarithmic.  Oracle: matplotlib's colour maps
  (the hex at t), numpy's percentile.
- **Studio**: MapChart gets a grid layer, drawn by MapDraw in every
  projection, the globe too: `MapChart.SetGrid (map, lons, lats,
  values)`, the cell edges halfway between centres, a NaN cell not
  drawn.  The map's settings window gets the layer's opacity, palette,
  scale (ends, symmetric, log) and units; the colour legend is drawn on
  the map.  Oracle for places: PROJ, as test/globe.sh; for colours,
  matplotlib.
- **Data**: the gate and the demo use public data,
  `socat-gridded.zarr` (monthly 1 x 1 degree fCO2).  The demo reads
  FLUXCOM-X NEE, hourly at 0.5 degree (`fluxcom-x-europe.zarr`, group
  `hourly_050`, 10 members x 5114 days x 24 hours x 84 x 164), from a
  URL given when it runs (an environment variable): that store is
  served inside ICOS only until MPI-BGC agrees to publication, and
  this repository is public, so no internal host name is in it.

## C. Scatter plots with a linear regression

- Two kinds: X-Y pairs, and two series on one time axis paired by time
  (the same instant, day or month, chosen in the spec).
- A series' regression line, chosen per series (TeeChart's trend
  function); the legend gives slope, intercept, r squared, n and p.
- The numbers are m9's Stats.LinReg, scipy.stats.linregress's; the gate
  holds them to scipy.  Plot.Render has one dot layer: more scatter
  series are m9's, or Figure's layer until they are.

## D. Taylor diagrams

- A chart kind Taylor: one series is the reference, the others are
  models; Figure pairs each with the reference by time and computes the
  ratio of standard deviations and the correlation (Stats.Std,
  Stats.Corr); Plot.RenderTaylor draws them.
- Gate: the two numbers held to numpy's std and corrcoef; the places by
  Plot.TaylorXY, whose geometry m9's own gate holds.
- In Curve: stations against the network's median, or against NOAA.
