"""draw.py OPS SVG [time|numbers]: what test/figure.sh holds Figure.Draw to.

It builds the spec from OPS with ops.py's rules (Python's json), and reads
in the figure Figure.Draw made of it what src/Figure.m9 says Draw draws
until PlotSpec does:
  time (Plot.Chart):
    the title and the left axis' title;
    a line for each visible Line series, in its own slot (cv-k-s1 ...),
      split where a value is missing, and none for a hidden series;
    a series' Color in the place of its slot's colour, which is gone;
    LinePen.Style Dash as Plot's dash 7 5;
    extras (extras.txt): Stairs as level-then-vertical steps at the
      points; TreatNulls Join as one piece; a band's Transparency as its
      opacity and its Pen as two edges along Low and High; an Inner and an
      Outer band each in its own colour, in the plot and the legend; error bars on
      Points and Line series from Error or Low and High, in ErrorBar's
      colour and width;
    Bar series (bars.txt): a bar for each value, at its time, from 0 to the
      value where Plot puts values (its clip and data-y0, data-y1, which
      its ticks agree with), side by side in the narrowest slot, the
      window half a slot wider; an error bar from y - Error to y + Error
      where Error is 0 or more; the axis taking in 0 and every error bar;
      no Plot dots on them, and a square in the legend;
    a marker for each value of a series with Pointer.Visible, however
      many, in its Pointer.Style's shape and Pointer.Size (2.8 when it has
      none), each centred on a point of the series' own line, as Plot
      drew it (a vertex of its path, within 0.15 pixels); and one in the
      legend on the middle of its line's swatch, at most 6 across from its
      centre, unless Pointer.Legend is false;
    the first Band series as a band, and each series' title in the legend;
    a fixed left axis from Minimum to Maximum: no tick outside them, and
      one above the highest value;
  numbers (Plot.Render):
    the title, both axes' titles, each series' title, and a series'
    Color; a Bar series' bars in its Color and Plot's error bars where
    Error is above 0.
"""
import datetime
import re
import sys

EPOCH = datetime.datetime(1970, 1, 1, tzinfo=datetime.timezone.utc)

here = sys.argv[0].rsplit('/', 1)[0]
# ops.py runs main() when loaded; take its rules without that
src = open(here + '/ops.py', encoding='utf-8').read().replace('\nmain()\n', '\n')
ops = {}
exec(compile(src, 'ops.py', 'exec'), ops)

PALETTE = {'net': '#00abc9', 'ink': '#52514e', 'grey': '#898781'}
PALETTE_KEY = {'net': 'net', 'ink': 'ref', 'grey': 'gray'}   # Plot's, as src/Figure.m9's KeyHex
SLOT_HEX = ['#eb6834', '#4a3aa7', '#eda100', '#e87ba4', '#008300', '#e34948']

fail = []
checks = 0


def check(ok, what):
    global checks
    checks += 1
    if not ok:
        fail.append(what)


def build(path):
    spec = {}
    for line in open(path, encoding='utf-8').read().split('\n'):
        if line and not line.startswith('#'):
            ops['apply'](spec, line)
    return spec


def texts(svg):
    return [t for t in re.findall(r'<text[^>]*>([^<]*)</text>', svg)]


def unescape(s):
    return s.replace('&lt;', '<').replace('&gt;', '>').replace('&quot;', '"').replace('&#39;', "'").replace('&amp;', '&')


SHAPES = {'Circle': 'circle', 'Rectangle': 'rect', 'Triangle': 'polygon',
          'Diamond': 'polygon', 'Cross': 'path', 'DiagCross': 'path'}


def centre(tag, kind):
    num = lambda n: float(re.search(r' %s="([-0-9.]+)"' % n, tag).group(1))
    if kind == 'circle':
        return num('cx'), num('cy'), num('r')
    if kind == 'rect':
        return num('x') + num('width') / 2, num('y') + num('height') / 2, num('width') / 2
    pts = [float(v) for v in re.findall(r'[-0-9.]+', re.search(r' (?:points|d)="([^"]*)"', tag).group(1))]
    xs, ys = pts[0::2], pts[1::2]
    if kind == 'path':                     # the crosses: M x y H x M x y V y, or two diagonals
        return None
    return (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, (max(xs) - min(xs)) / 2


def legend(s, key, svg, pointer):
    # the line's swatch in the legend, d="Mx yh22", with the marker on its middle
    head = svg.split('<g clip-path="url(#cv-clip)">', 1)[0]
    kind = SHAPES[pointer.get('Style', 'Circle')]
    tags = re.findall(r'<(?:circle|rect|polygon|path) class="cv-mark %s"[^>]*>' % key, head)
    if pointer.get('Legend') is False or s.get('LinePen', {}).get('Visible') is False:
        check(not tags or pointer.get('Legend') is not False, '%s: a marker in the legend' % s['Name'])
        return
    sw = re.search(r'<path class="cv-line %s"[^>]*d="M([-0-9.]+) ([-0-9.]+)h22"' % key, head)
    check(sw is not None and len(tags) == 1, '%s: %d markers in the legend, not 1' % (s['Name'], len(tags)))
    if sw is None or len(tags) != 1:
        return
    c = centre(tags[0], kind) if tags[0].startswith('<' + kind) else None
    check(c is not None, '%s: the legend\'s marker is not a %s' % (s['Name'], kind))
    if c is None:
        return
    x, y, r = c
    size = min(pointer.get('Size', 2.8), 6)
    check(abs(r - size) < 0.11, '%s: the legend\'s marker %.2f from its centre to its edge, not %s' % (s['Name'], r, size))
    check(abs(x - float(sw.group(1)) - 11) <= 0.15 and abs(y - float(sw.group(2))) <= 0.15,
          '%s: the legend\'s marker off its swatch' % s['Name'])


def markers(s, key, lines, svg):
    pointer = s.get('Pointer', {})
    clip = svg.split('<g clip-path="url(#cv-clip)">', 1)[1]
    found = re.findall(r'<(circle|rect|polygon|path) class="cv-mark %s"[^>]*>' % key, clip)
    tags = re.findall(r'<(?:circle|rect|polygon|path) class="cv-mark %s"[^>]*>' % key, clip)
    ys = s['Data']['Y']
    if s.get('TreatNulls') == 'Join':          # the line is given no missing value
        ys = [y for y in ys if y is not None]
    if not pointer.get('Visible'):
        # Plot's circle on a point with no value on either side, alone
        alone = sum(1 for i, y in enumerate(ys) if y is not None
                    and (i == 0 or ys[i - 1] is None) and (i == len(ys) - 1 or ys[i + 1] is None))
        check(len(tags) == alone, '%s: %d markers, not %d' % (s['Name'], len(tags), alone))
        return
    want = sum(1 for y in ys if y is not None)
    legend(s, key, svg, pointer)
    check(len(tags) == want, '%s: %d markers, not %d' % (s['Name'], len(tags), want))
    kind = SHAPES[pointer.get('Style', 'Circle')]
    check(all(k == kind for k in found), '%s: markers drawn as %s, not %s' % (s['Name'], sorted(set(found)), kind))
    size = pointer.get('Size', 2.8)            # Plot's own circle when the spec has no Size
    vertices = [(float(x), float(y)) for l in lines
                for x, y in re.findall(r'[ML]([-0-9.]+) ([-0-9.]+)', re.search(r'd="([^"]*)"', l).group(1))]
    for t in tags:
        c = centre(t, kind) if t.startswith('<' + kind) else None
        if c is None:
            continue
        x, y, r = c
        check(abs(r - size) < 0.11, '%s: a marker %.2f from its centre to its edge, not %s' % (s['Name'], r, size))
        check(any(abs(x - vx) <= 0.15 and abs(y - vy) <= 0.15 for vx, vy in vertices),
              '%s: a marker at %.1f, %.1f, on no point of its line' % (s['Name'], x, y))


def days(t):
    return (datetime.datetime.fromisoformat(t.replace('Z', '+00:00')) - EPOCH).total_seconds() / 86400


def geo(spec, svg, widen=0.0):
    # Plot's mapping, from what the figure says: the clip's rectangle, the
    # value axis' ends data-y0 and data-y1, and the window from the spec
    num = lambda n, t: float(re.search(r' %s="([-0-9.]+)"' % n, t).group(1))
    rect = ' ' + re.search(r'<clipPath id="cv-clip"><rect ([^>]*)>', svg).group(1)
    l, t = num('x', rect), num('y', rect)
    r, b = l + num('width', rect), t + num('height', rect)
    root = svg[:svg.index('>')]
    y0, y1 = num('data-y0', root), num('data-y1', root)
    xs = [days(x) for s in spec['Series'] if s.get('Visible', True) for x in s['Data']['X']]
    x0, x1 = min(xs) - widen, max(xs) + widen
    return (lambda d: l + (d - x0) / (x1 - x0) * (r - l)), (lambda v: b - (v - y0) / (y1 - y0) * (b - t))


def near(a, b):
    return abs(a - b) <= 0.15


def stairs(spec, svg, s, key, lines):
    # every piece goes level to the next point's time, then to its value
    px, py = geo(spec, svg)
    d = re.search(r'd="([^"]*)"', lines[0]).group(1) if lines else ''
    check('L' not in d and 'H' in d and 'V' in d, '%s: a line that is no stairs: %s' % (s['Name'], d[:60]))
    pts = [(days(x), y) for x, y in zip(s['Data']['X'], s['Data']['Y'])]
    want = []
    for i, (x, y) in enumerate(pts):
        if y is None:
            continue
        if i == 0 or pts[i - 1][1] is None:
            want += [('M', px(x)), ('', py(y))]
        else:
            want += [('H', px(x)), ('V', py(y))]
    got = re.findall(r'([MHV]?)([-0-9.]+)', d)
    check(len(got) == len(want) and all(g[0] == w[0] and near(float(g[1]), w[1]) for g, w in zip(got, want)),
          '%s: the stairs are not at its points: %s' % (s['Name'], d[:80]))


def ends(s):
    data = s['Data']
    if 'Error' in data:
        return [(days(x), None if y is None or e is None or e < 0 else y - e, None if y is None or e is None or e < 0 else y + e)
                for x, y, e in zip(data['X'], data['Y'], data['Error'])]
    if 'Low' in data and 'High' in data:
        return [(days(x), lo, hi) for x, lo, hi in zip(data['X'], data['Low'], data['High'])]
    return []


def errors(spec, svg, s, key):
    # a whisker from the low end to the high end at each time that has both
    clip = svg.split('<g clip-path="url(#cv-clip)">', 1)[1]
    tags = re.findall(r'<path class="cv-error %s"[^>]*>' % key, clip)
    eb = s.get('ErrorBar', {})
    want = [(x, lo, hi) for x, lo, hi in ends(s) if lo is not None and hi is not None] if eb.get('Visible', True) else []
    check(len(tags) == len(want), '%s: %d error bars, not %d' % (s['Name'], len(tags), len(want)))
    px, py = geo(spec, svg)
    for t, (x, lo, hi) in zip(tags, want):
        m = re.search(r'd="M([-0-9.]+) ([-0-9.]+)V([-0-9.]+)', t)
        check(m and near(float(m.group(1)), px(x)) and near(float(m.group(2)), py(hi)) and near(float(m.group(3)), py(lo)),
              '%s: an error bar not from %s to %s' % (s['Name'], lo, hi))
        check('stroke="%s"' % eb.get('Color', '#0b0b0b') in t and 'stroke-width="%.1f"' % eb.get('Width', 1) in t,
              "%s: an error bar not in its ErrorBar's colour and width" % s['Name'])


def edges(spec, svg, s, key):
    # Transparency as the band's opacity; with a visible Pen, a line along
    # the low and one along the high edge, lifting at a missing value
    if 'Transparency' in s:
        ops = re.findall(r'<path class="cv-(?:outer|inner) %s"[^>]*opacity="([0-9.]+)"' % key, svg)
        check(ops and all(abs(float(o) - (1 - s['Transparency'] / 100)) < 1e-9 for o in ops),
              '%s: opacity %s, not %s' % (s['Name'], ops, 1 - s['Transparency'] / 100))
    pen = s.get('Pen', {})
    tags = re.findall(r'<path class="cv-edge %s"[^>]*>' % key, svg)
    if not pen.get('Visible'):
        check(not tags, '%s: edges without a Pen' % s['Name'])
        return
    check(len(tags) == 2, '%s: %d edges, not 2' % (s['Name'], len(tags)))
    px, py = geo(spec, svg)
    data = s['Data']
    for t, side in zip(tags, ('Low', 'High')):
        pts = [(px(days(x)), py(v)) for x, v in zip(data['X'], data[side]) if v is not None]
        got = [(float(a), float(b)) for a, b in re.findall(r'[ML]([-0-9.]+) ([-0-9.]+)', t)]
        check(len(got) == len(pts) and all(near(a, c) and near(b, d) for (a, b), (c, d) in zip(got, pts)),
              '%s: its %s edge not along its values' % (s['Name'], side.lower()))
        check('stroke="%s"' % pen.get('Color', '') in t and 'stroke-width="%.1f"' % pen.get('Width', 1) in t
              and ('stroke-dasharray="7 5"' in t) == (pen.get('Style') == 'Dash'),
              "%s: an edge not in its Pen's colour, width and style" % s['Name'])


def barred(spec, svg, bars):
    # where Plot puts a value: its plot's rectangle (the clip) and the
    # values of its bottom and top edges (data-y0, data-y1), which its
    # tick labels must agree with
    num = lambda n, t: float(re.search(r' %s="([-0-9.]+)"' % n, t).group(1))
    rect = re.search(r'<clipPath id="cv-clip"><rect ([^>]*)>', svg).group(1)
    l, t = num('x', ' ' + rect), num('y', ' ' + rect)
    r, b = l + num('width', ' ' + rect), t + num('height', ' ' + rect)
    root = svg[:svg.index('>')]
    y0, y1 = num('data-y0', root), num('data-y1', root)
    py = lambda v: b - (v - y0) / (y1 - y0) * (b - t)
    ticks = [(float(v), float(y)) for y, v in re.findall(r'<text x="[-0-9.]+" y="([-0-9.]+)" class="cv-tick"[^>]*text-anchor="end">([-0-9.]+)<', svg)]
    check(len(ticks) >= 2 and all(abs((ya - yb) - (py(va) - py(vb))) < 0.2 for (va, ya), (vb, yb) in zip(ticks, ticks[1:])),
          "bars: the value axis' ticks are not where data-y0 and data-y1 put them")
    # the window: the times of every series shown, half a slot more at each end
    shown = [s for s in spec['Series'] if s.get('Visible', True)]
    xs = [days(x) for s in shown for x in s['Data']['X']]
    step = min((b2 - a2) for s, _ in bars for a2, b2 in zip(sorted(map(days, s['Data']['X'])), sorted(map(days, s['Data']['X']))[1:]) if b2 > a2)
    x0, x1 = min(xs) - step / 2, max(xs) + step / 2
    sx = (r - l) / (x1 - x0)
    w = 0.8 * step * sx / len(bars)
    values = [v for s in shown for v in s['Data'].get('Y', []) if v is not None]
    ends = [v + sign * e for s, _ in bars for v, e in zip(s['Data']['Y'], s['Data'].get('Error', []))
            if v is not None and e is not None and e > 0 for sign in (1, -1)]
    check(y0 <= min(values + ends + [0]) and y1 >= max(values + ends + [0]),
          'bars: the value axis %s .. %s leaves out 0, a value or an error bar' % (y0, y1))
    clip = svg.split('<g clip-path="url(#cv-clip)">', 1)[1]
    head = svg.split('<g clip-path="url(#cv-clip)">', 1)[0]
    base = min(max(py(0), t), b)
    for at, (s, key) in enumerate(bars):
        name = s['Name']
        rects = re.findall(r'<rect class="cv-bar %s"[^>]*>' % key, clip)
        pts = [(days(x), v, e) for x, v, e in zip(s['Data']['X'], s['Data']['Y'], s['Data'].get('Error', [None] * len(s['Data']['Y'])))
               if v is not None]
        check(len(rects) == len(pts), '%s: %d bars, not %d' % (name, len(rects), len(pts)))
        check(not re.search(r'<circle class="cv-mark %s"' % key, clip), "%s: Plot's dots on the bars" % name)
        check(re.search(r'<rect class="cv-mark %s"' % key, head) is not None, '%s: no square in the legend' % name)
        for rt, (x, v, e) in zip(rects, pts):
            cx = l + (x - x0) * sx + (at - (len(bars) - 1) / 2) * w
            ry, rh, rx, rw = num('y', rt), num('height', rt), num('x', rt), num('width', rt)
            check(abs(rx + rw / 2 - cx) <= 0.15 and abs(rw - w) <= 0.15, '%s: the bar of %s not at its time' % (name, v))
            check(abs(min(py(v), base) - ry) <= 0.15 and abs(abs(base - py(v)) - rh) <= 0.15,
                  '%s: the bar of %s from %.1f to %.1f, not from 0 to it' % (name, v, ry, ry + rh))
        whisk = re.findall(r'<path class="cv-error %s"[^>]*d="M([-0-9.]+) ([-0-9.]+)V([-0-9.]+)' % key, clip)
        want = [(x, v, e) for x, v, e in pts if e is not None and e >= 0]
        check(len(whisk) == len(want), '%s: %d error bars, not %d' % (name, len(whisk), len(want)))
        for (wx, wa, wb), (x, v, e) in zip(whisk, want):
            check(abs(float(wa) - py(v + e)) <= 0.15 and abs(float(wb) - py(v - e)) <= 0.15,
                  '%s: the error bar of %s +- %s from %s to %s' % (name, v, e, wa, wb))


def timed(spec, svg):
    words = [unescape(t) for t in texts(svg)]
    check(spec['Title']['Text'] in words, 'the title is not drawn')
    check(spec['LeftAxis']['Title']['Text'] in words, "the left axis' title is not drawn")
    slot = 0
    band = False
    bars = []
    for s in spec.get('Series', []):
        if not s.get('Visible', True):
            continue
        # a palette name keeps its own key; any other colour takes the next
        # station slot (src/Figure.m9's KeyOf)
        named = PALETTE_KEY.get(s.get('Color'))
        key = 'cv-k-' + named if named else 'cv-k-s%d' % (slot + 1)
        kind = s.get('Kind', 'Line')
        title = s.get('Title', s['Name'])
        check(title in words, 'the legend has no %r' % title)
        if kind == 'Line':
            ys = s['Data']['Y']
            runs = sum(1 for i, y in enumerate(ys) if y is not None and (i == 0 or ys[i - 1] is None))
            if s.get('TreatNulls') == 'Join':
                runs = 1 if any(y is not None for y in ys) else 0
            # the line, not its swatch in the legend (a stroke 22 long); a
            # piece starts at each move (M) of its path
            lines = [l for l in re.findall(r'<path class="cv-line %s"[^>]*>' % key, svg)
                     if not re.search(r'd="M[-0-9.]+ [-0-9.]+h22"', l)]
            pieces = sum(re.search(r'd="([^"]*)"', l).group(1).count('M') for l in lines)
            check(pieces == runs, '%s: %d pieces of line, not %d' % (s['Name'], pieces, runs))
            if s.get('LinePen', {}).get('Style') == 'Dash':
                check(all('stroke-dasharray="7 5"' in l for l in lines) and lines,
                      '%s: not dashed 7 5' % s['Name'])
            markers(s, key, lines, svg)
            if s.get('Stairs'):
                stairs(spec, svg, s, key, lines)
            errors(spec, svg, s, key)
        elif kind == 'Points':
            errors(spec, svg, s, key)
        elif kind == 'Bar':
            bars.append((s, key))
        elif kind == 'Band' and s.get('Depth') in ('Inner', 'Outer'):
            # a depth of its own: everything of that depth (the plot's
            # fill, the legend's swatch) in its colour
            depth = 'cv-' + s['Depth'].lower()
            fills = re.findall(r'class="%s cv-k-[a-z0-9]+" fill="([^"]+)"' % depth, svg)
            want = PALETTE.get(s.get('Color'), s.get('Color'))
            check(fills and all(f == want for f in fills), '%s: its %s drawn in %s, not %s' % (s['Name'], depth, sorted(set(fills)), want))
            if not band:
                band = True
                edges(spec, svg, s, key)
            else:
                edges(spec, svg, s, key)
        elif kind == 'Band' and not band:
            band = True
            check(re.search(r'<path class="cv-outer %s"' % key, svg) is not None, '%s: no band' % s['Name'])
            edges(spec, svg, s, key)
        if named:
            continue
        if 'Color' in s:
            check(s['Color'] in svg, '%s: its colour %s is not drawn' % (s['Name'], s['Color']))
            check(SLOT_HEX[slot] not in svg, "%s: its slot's colour %s is still drawn" % (s['Name'], SLOT_HEX[slot]))
        slot += 1
    check('cv-k-s%d' % (slot + 1) not in svg, 'a hidden series is drawn')
    if bars:
        barred(spec, svg, bars)
    ax = spec.get('LeftAxis', {})
    if ax.get('Automatic') is False:
        ticks = [float(t) for t in re.findall(r'class="cv-tick"[^>]*text-anchor="end">([-0-9.]+)<', svg)]
        top = max(y for s in spec['Series'] if s.get('Visible', True)
                  for k in ('Y', 'High') for y in s['Data'].get(k, []) if y is not None)
        check(ticks and min(ticks) >= ax['Minimum'] and max(ticks) <= ax['Maximum'],
              'a tick outside %s .. %s: %s' % (ax['Minimum'], ax['Maximum'], ticks))
        check(ticks and max(ticks) > top, 'no tick above the highest value %s: %s' % (top, ticks))


def numbered(spec, svg):
    words = [unescape(t) for t in texts(svg)]
    check(spec['Title']['Text'] in words, 'the title is not drawn')
    check(spec['BottomAxis']['Title']['Text'] in words, "the bottom axis' title is not drawn")
    check(spec['LeftAxis']['Title']['Text'] in words, "the left axis' title is not drawn")
    for s in spec.get('Series', []):
        check(s.get('Title', s['Name']) in words, 'the legend has no %r' % s.get('Title', s['Name']))
        if 'Color' in s:
            check(s['Color'] in svg, '%s: its colour %s is not drawn' % (s['Name'], s['Color']))
        if s.get('Kind') == 'Bar':
            ys = s['Data']['Y']
            filled = re.findall(r'<rect [^>]*fill="%s"' % s['Color'], svg)
            check(len(filled) == len(ys) + 1, '%s: %d bars and a swatch, not %d' % (s['Name'], len(filled) - 1, len(ys)))
            whisk = re.findall(r'<path d="M [-0-9.]+ [-0-9.]+ L [-0-9.]+ [-0-9.]+ M[^"]*" fill="none" stroke="#222"', svg)
            want = sum(1 for e in s['Data'].get('Error', []) if e is not None and e > 0)
            check(len(whisk) == want, "%s: %d of Plot's error bars, not %d" % (s['Name'], len(whisk), want))


def main():
    spec = build(sys.argv[1])
    svg = open(sys.argv[2], encoding='utf-8').read()
    check(svg.lstrip().startswith('<svg'), 'no SVG document')
    if sys.argv[3] == 'time':
        timed(spec, svg)
    else:
        numbered(spec, svg)
    if fail:
        print('figure draw (%s): FAIL' % sys.argv[3])
        for f in fail:
            print('  ' + f)
        sys.exit(1)
    print('figure draw (%s): %d checks' % (sys.argv[3], checks))


main()
