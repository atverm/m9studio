# Chart and map editors

*Plan, 2026-12-27.*

**Where it stands (2026-12-27):**
- *The map editor, a first part, is built.* `src/MapEditor.m9` shows the
  window "Map settings": View (projection, west to north, zoom), Layers
  (backdrop, detail, borders, lakes), Graticule. A right click on a
  MapChart opens it at run time (property `UserEdit`, on by default);
  changes go to the map at once, OK keeps them, Cancel gives back what it
  had. In the IDE a right click on a map in the drawing opens it, and OK
  writes the changes into the form as edits, which undo takes back.
  Tests: `test/mapedit.sh` (stage3) and `test/ide/mapform.steps` (stage5),
  on Linux; 2 sabotages, 2 red. Not yet: the Markers tab, a page (the
  browser's own menu on a right click), the tabs of the plan (it is one
  window of three groups).
- *Step 1, the figure spec in m9's Plot*, is taken on by the m9 session
  after m9 0.33.1; it sends the spec's JSON shape first, with field names
  close to TeeChart's.
- Steps 2 to 4 and 6 wait for step 1.

The goal is TeeChart's way of working, for M9 Studio's PlotChart and
MapChart. A chart's settings are edited in a form of its own, at design
time in the IDE, and at run time by the program's user, who right-clicks
the chart. A map gets the same.

## What there is now

- **PlotChart** shows an SVG figure that the program gives
  (`PlotChart.SetFigure`), as m9's `Plot.Chart` draws it from a
  `Plot.ChartSpec`. The spec holds a title, a y-axis label, a time window,
  percentile bands (outer and inner, as in Curve), lines, dots, and a hover
  table. It has no axis fonts, ticks, grid styles, marker shapes, or second
  axis, and nothing a user can change at run time.
- **MapChart** has its properties in Gui: Projection, West/East/South/North,
  Graticule, Backdrop, Detail, Borders, Lakes, Zoom, and markers set by the
  program. The user can zoom and pan, and change nothing else.

## Decisions to make

1. **Who draws the richer chart.** *Recommended: m9's Plot, extended.*
   Plot is one renderer, held to matplotlib's output by m9's gates, and
   both the desktop (`Png.FromSvg`) and the page draw what it writes. A
   second renderer in the Studio would need its own oracle and would drift
   from Plot. So Plot gets a general figure spec (below), as a change in
   m9's library, made by the m9 session and released with m9. Plot.Chart
   stays as it is, for m9curve.
2. **Where a chart's settings live.** *Recommended: in the form, as
   nested items, the way a .lfm keeps TeeChart's series.* For example:

   ```
   PlotChart Trend
     Title.Text = 'CO2 at Mauna Loa'
     LeftAxis.Title.Text = 'ppm'
     LeftAxis.Grid.Style = Dot
     BottomAxis.Labels.Format = 'yyyy'
     Series Monthly
       Kind = Line
       Color = '#1f77b4'
       Line.Width = 2
       Marker.Shape = None
     end
     Series Spread
       Kind = Band
       Low = P25
       High = P75
       Color = '#1f77b440'
     end
   end
   ```

   The program fills the series with data (`PlotChart.SetData (chart,
   'Monthly', xs, ys)`). The form keeps their look, and the program can
   change any setting by name as it can a property now. A user's changes
   at run time can be saved and loaded as the same text.
3. **The editor is part of the Studio's library**, not of each program:
   one window, `ChartEditor`, that every program with a PlotChart gets.
   The IDE uses the same window for "Edit chart..." in the inspector.

## The figure spec (in m9's Plot)

What TeeChart's editor covers that a scientific figure needs:

- **Chart:** title and subtitle (text, font, colour), background, frame,
  legend (shown, place, font), size by the control.
- **Axes:** bottom, left, and optionally right and top. For each:
  - title (text, font, colour);
  - range, automatic or from–to, with a time axis or a value axis;
  - logarithmic or not;
  - ticks: count or step, inside or outside, length;
  - labels: format (numbers, dates), font, angle;
  - grid lines: shown, style (solid, dash, dot), colour, width;
  - minor ticks and grid.
- **Series**, any number, drawn in order, each on the left or right axis:
  - *Line:* colour, width, style (solid, dash, dot, dash-dot), steps or
    straight, gaps where a value is missing;
  - *Markers:* shape (circle, square, triangle, diamond, cross, plus),
    size, fill and edge colour; on a line or alone (points);
  - *Error bars:* from a ± column or from low and high columns;
  - *Band:* shaded between a low and a high series, such as Curve's
    percentiles: colour and opacity, edge line or none;
  - *Bars*, perhaps later;
  - name in the legend, and in the hover readout as now.
- **Hover:** as Plot.Chart's hover layer, for every series.

The spec stays text that m9 can read and write (JSON, from the form's
items), so a chart can be saved, compared byte for byte, and tested.

## The chart editor window

Shaped like TeeChart's editor, with tabs:

| Tab | What it edits |
|---|---|
| Chart | titles, background, frame, legend |
| Axes | a list of the axes; for the chosen one: title, range, scale, ticks, labels, grid |
| Series | the list of series, with Add, Remove, Up, Down; for the chosen one: kind, name, axis, line, markers, error bars or band |
| Export | the figure as SVG or PNG, and the settings as text |

- A change is shown at once in the chart behind the window (Apply is
  implicit), and Cancel goes back to how it was when the window opened.
- Fonts and colours use the system's own font and colour dialogs, which
  Gui already has (FontDialog and ColorDialog would be added to Gui's
  kinds).
- **At run time:** a right-click on a PlotChart opens a popup menu with
  "Chart settings...". A property `UserEdit = TRUE` (the default) allows
  it, and `FALSE` keeps a program's chart as the program set it. The
  program hears the change (an event `Edited`), for one that keeps the
  user's settings.
- **At design time:** the IDE's inspector shows "Edit chart..." for a
  PlotChart. The editor writes the chart's items into the form, which is
  then undone as any other edit.
- **In a page:** the same window, drawn by the page as every form is; the
  figure is redrawn by the page's own copy of Plot.

## The map editor window

The same pattern for MapChart: right-click → "Map settings...", and
"Edit map..." in the inspector. Tabs:

| Tab | What it edits |
|---|---|
| View | projection, extent (west, east, south, north, or a centre and zoom), background colour |
| Layers | backdrop (none, Blue Marble, satellite tiles), coastlines, borders, lakes, rivers: shown, colour, width, level of detail |
| Graticule | shown, step, line colour, style and width, labels |
| Markers | the program's marker sets: shape, size, colour, labels (font, place), and a legend |

The settings are kept as the map's properties (most exist already) and
nested `Markers` items, like a chart's series.

## Steps, each with its gate

1. **m9's Plot gets the figure spec** (the m9 session). Its gate: figures
   compared with matplotlib's for a set of specs covering each setting
   (axes, ticks, grids, line styles, markers, error bars, bands), and
   `Png.FromSvg` drawing every one. Sabotages: a dash pattern, a tick
   step, a marker shape.
2. **PlotChart takes series and settings** from the form's items and from
   the program (`SetData`, settings by name), and draws by the new spec.
   Its gate: a form with every setting, drawn on the desktop and in the
   page, compared by pixels, as the Bootstrap look is (test/boot).
3. **The chart editor window**, at run time: driven by test steps that
   change a title, an axis range, a grid style, a series' colour and
   marker, add a band, and Cancel. The figure is checked after each step,
   on GTK, Windows and in the page.
4. **The IDE's "Edit chart..."**: the form's text after the edits, compared
   with a golden; undo takes the edit back.
5. **The map editor**, steps 2 to 4 for MapChart.
6. **Curve** uses it: its figure's look moves into Curve.form's items, and
   its user can change the colours and the bands at run time.

## Not in this plan

3-D charts, pie charts, and TeeChart's tools (cursors, zoom rectangles,
annotations) are left out. They can be added as series kinds or tools
once the editor and the spec stand.
