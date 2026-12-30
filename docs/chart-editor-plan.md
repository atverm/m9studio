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

### The JSON shape (draft for the m9 session, 2026-12-27)

The names are TeeChart's, without its type prefixes (`psCircle` is
`Circle`, `psSolid` is `Solid`), so that a form's items read as a
TeeChart user expects: `LeftAxis.Grid.Style = Dot` is the path
`{"LeftAxis": {"Grid": {"Style": "Dot"}}}`.  Marked **[1]** is what Plot
draws first, **[2]** second.

```json
{
  "Title":    {"Text": "CO2 at Mauna Loa", "Visible": true, "Font": {"Name": "", "Size": 12, "Style": [], "Color": "#000000"}},
  "SubTitle": {"Text": "monthly means", "Visible": true, "Font": {"Size": 10}},
  "Color": "#ffffff",
  "Frame": {"Visible": true, "Color": "#000000", "Width": 1},
  "Legend": {"Visible": true, "Alignment": "Right", "Font": {"Size": 9}},
  "BottomAxis": {
    "Visible": true,
    "Title": {"Text": "time", "Font": {"Size": 10}},
    "Automatic": true, "Minimum": 0, "Maximum": 0,
    "DateTime": true,
    "Logarithmic": false,
    "Increment": 0, "Count": 0,
    "Ticks": {"Visible": true, "Length": 4, "Inner": false},
    "Labels": {"Visible": true, "Format": "yyyy", "Angle": 0, "Font": {"Size": 9}},
    "Grid": {"Visible": true, "Style": "Dot", "Color": "#b0b0b0", "Width": 1},
    "MinorTickCount": 0,
    "MinorGrid": {"Visible": false, "Style": "Dot", "Color": "#dddddd", "Width": 1}
  },
  "LeftAxis":  {"Title": {"Text": "ppm"}, "Grid": {"Style": "Dot"}},
  "RightAxis": {"Visible": false},
  "TopAxis":   {"Visible": false},
  "Series": [
    {"Name": "Monthly", "Title": "monthly mean", "Kind": "Line",
     "Color": "#1f77b4", "VertAxis": "Left", "HorizAxis": "Bottom", "Visible": true,
     "LinePen": {"Visible": true, "Width": 2, "Style": "Solid"},
     "Stairs": false, "TreatNulls": "Skip",
     "Pointer": {"Visible": true, "Style": "Circle", "Size": 4, "Color": "#1f77b4",
                 "Pen": {"Color": "#ffffff", "Width": 1}},
     "Data": {"X": ["2025-01-15T00:00:00Z", "2025-02-15T00:00:00Z"], "Y": [424.1, 425.3]}},
    {"Name": "Spread", "Title": "25-75 %", "Kind": "Band",
     "Color": "#1f77b4", "Transparency": 75, "Pen": {"Visible": false},
     "Data": {"X": ["2025-01-15T00:00:00Z"], "Low": [423.0], "High": [425.2]}},
    {"Name": "Flask", "Title": "flask", "Kind": "Points",
     "Pointer": {"Style": "Diamond", "Size": 5},
     "ErrorBar": {"Visible": true, "Color": "#555555", "Width": 1},
     "Data": {"X": ["2025-01-20T00:00:00Z"], "Y": [424.4], "Error": [0.3]}}
  ],
  "Hover": {"Visible": true}
}
```

| Path | Values | |
|---|---|---|
| `Title`, `SubTitle` | `Text`, `Visible`, `Font` | [1] |
| `Font` | `Size` in points, `Color` [1]; `Name` and `Style` (a list of `Bold`, `Italic`) [2]: Png.FromSvg draws one face, DejaVu Sans regular, so in [1] `Name` must be '' and `Style` empty, and anything else is refused | [1] |
| `Color` | the background, `#rrggbb` | [1] |
| `Frame` | `Visible`, `Color`, `Width` in pixels | [1] |
| `Legend` | `Visible`, `Alignment` (`Left`, `Right`, `Top`, `Bottom`), `Font` | [1] |
| `BottomAxis`, `LeftAxis` | as below | [1] |
| `RightAxis`, `TopAxis` | as below; a series is on one by `VertAxis = Right`, `HorizAxis = Top` | [2] |
| axis `Visible`, `Title` | `Title` as a chart title, without `SubTitle` | [1] |
| axis `Automatic`, `Minimum`, `Maximum` | the range from the data, or, with `Automatic` false, from `Minimum` to `Maximum`, both given; a bound given while `Automatic` is true is refused by its path.  On a `DateTime` axis the bounds are RFC 3339 strings | [1] |
| axis `DateTime` | a time axis; `X` values are ISO 8601 (RFC 3339) strings | [1] |
| axis `Logarithmic` | | [2] |
| axis `Increment`, `Count` | the tick step, or about how many ticks; 0 and 0 is Plot's choice. On a time axis `Increment` is one unit with a count: `P1Y`, `P3M`, `P7D`, `PT6H`, `PT30M`, `PT10S`; a mixed duration (`P1M2D`) is refused | [1] |
| axis `Ticks` | `Visible`, `Length` in pixels, `Inner` (inside the plot) | [1] |
| axis `Labels` | `Visible`, `Format`, `Angle` in degrees, `Font`.  `Format` for numbers as Fmt's holes (`.2`, `.3e`), for times TeeChart's tokens, a closed set: `yyyy yy mm mmm dd hh nn ss` (`mmm` the English month abbreviation), any other text taken literally (`yyyy-mm`, `dd mmm`, `hh:nn`) | [1] |
| axis `Grid` | `Visible`, `Style` (`Solid`, `Dash`, `Dot`, `DashDot`), `Color`, `Width` | [1] |
| axis `MinorTickCount`, `MinorGrid` | minor ticks between two ticks, and their grid | [2] |
| `Series[]` | drawn in order, the first at the back | [1] |
| series `Name` | the id a program fills by (`PlotChart.SetData (chart, 'Monthly', ...)`); unique | [1] |
| series `Title` | in the legend and the hover readout | [1] |
| series `Kind` | `Line`, `Points` [1]; `Band` [2] (Bar later) | |
| series `Color`, `Visible`, `VertAxis`, `HorizAxis` | | [1], axes [2] |
| series `LinePen` | `Visible`, `Width`, `Style` | [1] |
| series `Stairs` | a step line | [2] |
| series `TreatNulls` | `Skip` (a gap where `Y` is null) or `Join` | [1] |
| series `Pointer` | the markers: `Visible`, `Style` (`Circle`, `Rectangle`, `Triangle`, `Diamond`, `Cross` (+), `DiagCross` (×)), `Size` in pixels, `Color` (fill), `Pen` (edge `Color`, `Width`) | [1] |
| series `Transparency` | 0 to 100, as TeeChart; a band's fill | [2] |
| series `Pen` | a band's edge line: `Visible`, `Color`, `Width`, `Style` | [2] |
| series `ErrorBar` | `Visible`, `Color`, `Width`; from `Data.Error` (±) or `Data.Low` and `Data.High` | [2] |
| series `Data` | `X`, and `Y`, or `Low` and `High` (a band), and `Error` or `Low` and `High` (error bars); null in `Y` is a missing value | [1] |
| `Hover` | `Visible`: the readout Plot.Chart has, for every series | [1] |

Rules:

- **What is absent is Plot's default**, the look Plot.Chart has now
  (matplotlib's), so `{}` with one series is a plain line chart.  A form
  stores only what differs from the default, and so does the editor's
  Export.
- **A name Plot does not know is refused by name**, with its path
  (`LeftAxis.Grid.Styel`), so a typo in a form or a file is found, not
  ignored.  So is a value outside its list (`Style = Dotted`).
- **Data may be absent**: a form carries the look, and the program fills
  `Data` by `Name` at run time.  A saved figure may carry it, for tests.
- **Written in one order**, the order of the table, so that two specs
  compare byte for byte; numbers in Fmt.Short's shortest form.
- Colours are `#rrggbb` only; an opacity is said once, by a series'
  `Transparency`.  Sizes are in pixels at 96 dots per inch (Plot's SVG
  is in points and converts, × 0.75), font sizes in points.
- Taken by the m9 session on 2026-12-27 with the five changes above
  (one opacity, a fixed range said one way, one-unit durations, closed
  time tokens, one font face in [1]).  On m9's side a module of its
  own, `PlotSpec`: `Read` refuses a name or value by its path
  (`BadSpec (path, what)`), `SetData`, `SetBand` and `SetErrors` give
  the values by a series' `Name` (on a time axis x in nanoseconds),
  `Render (s, width, height)` gives the SVG and `Text (s)` the canonical
  order; its plan is m9's docs/figure-spec-plan.md.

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

### What stands (2026-12-27), until PlotSpec is released

- **src/Figure.m9** keeps the spec as JSON text and changes it by path
  (`Put`, `PutStr`, `Drop`, `AddSeries`, `Swap`; `Str`, `Num`, `On`,
  `Has` with a default).  It neither checks names nor writes the
  canonical order: that stays PlotSpec's, so there is one copy.
  `Draw` draws what Plot draws now: on a time axis Plot.Chart (titles,
  ranges, Line series with width, dash and markers, one band, one Points
  series, and a series' `Color` in the place of its slot's colour), on a
  number axis Plot.Render (titles, log axes, four lines in their
  colours, dots).  Fonts, grids, ticks, labels, the legend and the frame
  are kept in the spec and drawn once PlotSpec draws them.
  Gate: test/figure.sh, Figure against Python's json, and both figures
  read for what Draw says it draws; 14 sabotages.
- **PlotChart** takes a spec (`SetSpec`, `Spec`) and values by name
  (`SetData`, `SetBand`), draws the figure at its own size, and opens
  the window on a right click unless `UserEdit` is off.
- **src/ChartEditor.m9** is the window, tabs Chart, Axes (bottom and
  left), Series and Export.  A field writes its path when it says
  something else than the spec, and takes the path out when it says the
  default, so the spec holds only what differs.  Gate: test/chartedit.sh
  (GTK, by test/native.sh), sabotages in test/chartedit/sabotage.txt.
- **Curve's figure as a spec** (examples/Curve/CurveSpec.m9): what
  View.Figure gives Plot.Chart, said in the spec, with its values by
  series name.  PlotSpec.Render of it is Curve's own figure byte for byte, for
  14 requests (test/curvespec.sh, stage 2).  It needed six things the
  spec of 2026-12-27 did not say.  The m9 session took them for PlotSpec
  (m9 develop 40364a53, docs/figure-spec-plan.md items 6-11), two made
  explicit:
  - a series `Color` is `#rrggbb` or a palette name: `net`, `s1` ..
    `s6`, `ink`, `grey`.  A name draws in Plot's palette key, so a page's
    light and dark stylesheet still colours it; a hex equal to a palette
    colour stays a literal colour, so the spec says which it means;
  - a `Band` series has a `Depth`: `Inner`, `Outer` or `Both` (the
    default); the order of the series does not matter, and two of one
    depth are refused (Figure keeps the first until then);
  - `LinePen.Style` `Dash`, `Dot`, `DashDot` are Plot's `7 5`, `1 5`,
    `7 5 1 5`;
  - a series' `EndLabel`, the text at the line's end;
  - `Hover`: `Format` of the heading (the time tokens), `Decimals`,
    `Unit`, and a series' `HoverTitle`.  The readout is at the first
    line's positions; a series on other positions gives its value from
    the same period, the finest unit of `Format` (a month for
    `mmm yyyy`); a band column reads `lo – hi`;
  - a series the program gave values for is drawn even when they are
    none, so it keeps its place in the legend.
  PlotSpec's stage 1 reads and renders CurveSpec's spec unchanged, and
  test/curvespec.sh will hold its Render to View.Figure too.
- Not yet: the right and top axes, fonts and colours by the system's
  dialogs, error bars, the `Edited` event, the IDE's "Edit chart...", the
  form's items for a spec, and the page.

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
