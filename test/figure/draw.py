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
      none: a circle's radius, a square's half width, a triangle's corners
      on the circle of that radius, a diamond's and a cross' arms that
      long), each on a point of the series' own line, as Plot drew it (a
      vertex of its path, within 0.15 pixels), or where the axes put the
      point when the line has no pen; filled with Pointer.Color (else the
      line's colour) and edged in Pointer.Pen's colour and width (else
      the surface, 1.5), a cross unfilled in its pen or its fill colour;
      and one in the legend on the middle of its line's swatch, at most 6
      across from its centre, unless Pointer.Legend is false;
    the frame (frame*.txt): the title's, the subtitle's, the axis
      titles', the tick labels' and the legend's Font (size and colour);
      SubTitle and the bottom axis' title drawn, a hidden subtitle not;
      Color as the background; the Frame round the plot's clip in its
      colour and width, none when hidden; the legend's titles above the
      plot, under it (Bottom) or right of it (Right), none when hidden;
    the first Band series as a band, and each series' title in the legend;
    a fixed left axis from Minimum to Maximum: no tick outside them, and
      one above the highest value;
  numbers (Plot.Render):
    the title, both axes' titles, each series' title, and a series'
    Color; a Bar series' bars in its Color and Plot's error bars where
    Error is above 0.
"""
import datetime
import math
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


SHAPES = {'Circle': 'circle', 'Rectangle': 'rect', 'Triangle': 'path',
          'Diamond': 'path', 'Cross': 'path', 'DiagCross': 'path'}
SURFACE = '#fcfcfb'                # Plot's light surface: a marker's edge where the spec has no Pen


def centre(tag, kind):
    # a marker's point and its Size: a circle's radius, a square's half
    # width, a triangle's corners on the circle of that radius about the
    # point (the circle through its three corners), a diamond's and a
    # cross' arms reaching that far from it
    num = lambda n: float(re.search(r' %s="([-0-9.]+)"' % n, tag).group(1))
    if kind == 'circle':
        return num('cx'), num('cy'), num('r')
    if kind == 'rect':
        return num('x') + num('width') / 2, num('y') + num('height') / 2, num('width') / 2
    pts = [float(v) for v in re.findall(r'[-0-9.]+', re.search(r' (?:points|d)="([^"]*)"', tag).group(1))]
    xs, ys = pts[0::2], pts[1::2]
    if len(xs) == 3:
        (ax, ay), (bx, by), (cx, cy) = zip(xs, ys)
        d = 2 * (ax * (by - cy) + bx * (cy - ay) + cx * (ay - by))
        ux = ((ax * ax + ay * ay) * (by - cy) + (bx * bx + by * by) * (cy - ay) + (cx * cx + cy * cy) * (ay - by)) / d
        uy = ((ax * ax + ay * ay) * (cx - bx) + (bx * bx + by * by) * (ax - cx) + (cx * cx + cy * cy) * (bx - ax)) / d
        return ux, uy, ((ax - ux) ** 2 + (ay - uy) ** 2) ** 0.5
    return (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, (max(xs) - min(xs)) / 2


def ink(s, key_hex, tag):
    # a marker's fill and edge: Pointer.Color, else the line's colour;
    # Pointer.Pen's colour and width, else the surface's and 1.5; a cross
    # has no fill and its edge, without a Pen, is its fill colour
    p = s.get('Pointer', {})
    attr = lambda n: (re.search(r' %s="([^"]*)"' % n, tag) or re.search('()', '')).group(1)
    fill = p.get('Color', key_hex)
    pen = p.get('Pen', {}).get('Color')
    width = float(p.get('Pen', {}).get('Width', 1.5))
    cross = p.get('Style') in ('Cross', 'DiagCross')
    want = ('none', pen or fill) if cross else (fill, pen or SURFACE)
    got = (attr('fill'), attr('stroke'))
    check(got == want and abs(float(attr('stroke-width') or 0) - width) < 0.01,
          '%s: a marker filled %s edged %s %s wide, not %s %s %s' % (s['Name'], got[0], got[1], attr('stroke-width'), want[0], want[1], width))


def legend(s, key, svg, pointer, key_hex=None):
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
    if key_hex:
        ink(s, key_hex, tags[0])
    size = min(pointer.get('Size', 2.8), 6)
    check(abs(r - size) < 0.11, '%s: the legend\'s marker %.2f from its centre to its edge, not %s' % (s['Name'], r, size))
    check(abs(x - float(sw.group(1)) - 11) <= 0.15 and abs(y - float(sw.group(2))) <= 0.15,
          '%s: the legend\'s marker off its swatch' % s['Name'])


def markers(s, key, lines, svg, key_hex=None, spec=None):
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
    legend(s, key, svg, pointer, key_hex)
    check(len(tags) == want, '%s: %d markers, not %d' % (s['Name'], len(tags), want))
    kind = SHAPES[pointer.get('Style', 'Circle')]
    check(all(k == kind for k in found), '%s: markers drawn as %s, not %s' % (s['Name'], sorted(set(found)), kind))
    size = pointer.get('Size', 2.8)            # Plot's own circle when the spec has no Size
    vertices = [(float(x), float(y)) for l in lines
                for x, y in re.findall(r'[ML]([-0-9.]+) ([-0-9.]+)', re.search(r'd="([^"]*)"', l).group(1))]
    if not lines and spec is not None:
        # no line to stand on: each point where the axes put it
        px, py = geo(spec, svg)
        vertices = [(px(days(x)), py(y)) for x, y in zip(s['Data']['X'], s['Data']['Y']) if y is not None]
    for t in tags:
        c = centre(t, kind) if t.startswith('<' + kind) else None
        if c is None:
            continue
        x, y, r = c
        check(abs(r - size) < 0.11, '%s: a marker %.2f from its centre to its edge, not %s' % (s['Name'], r, size))
        if key_hex:
            ink(s, key_hex, t)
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


def element(svg, cls):
    # the first element of a class, and its text
    m = re.search(r'<(\w+) [^>]*class="%s"[^>]*>([^<]*)' % cls, svg)
    return (m.group(0), m.group(2)) if m else (None, None)


def font(name, tag, f):
    # a Font as the spec says it: font-size in points, fill its colour
    if tag is None:
        check(False, '%s: not drawn' % name)
        return
    if 'Size' in f:
        got = re.search(r' font-size="([-0-9.]+)"', tag)
        check(got and float(got.group(1)) == f['Size'], '%s: font size %s, not %s' % (name, got and got.group(1), f['Size']))
    if 'Color' in f:
        got = re.search(r' fill="([^"]+)"', tag)
        check(got and got.group(1) == f['Color'], '%s: in %s, not %s' % (name, got and got.group(1), f['Color']))


def frame(spec, svg):
    # the chart's frame: what each key says, where the spec says it
    clip = re.search(r'<clipPath id="cv-clip"><rect x="([-0-9.]+)" y="([-0-9.]+)" width="([-0-9.]+)" height="([-0-9.]+)"', svg)
    l, t, w, h = (float(v) for v in clip.groups())
    tag, text = element(svg, 'cv-title')
    font('the title', tag, spec.get('Title', {}).get('Font', {}))
    sub = spec.get('SubTitle', {})
    tag, text = element(svg, 'cv-subtitle')
    if sub.get('Text') and sub.get('Visible', True):
        check(unescape(text or '') == sub['Text'], 'the subtitle %r, not %r' % (text, sub['Text']))
        font('the subtitle', tag, sub.get('Font', {}))
    else:
        check(tag is None, 'a subtitle the spec does not show')
    bt = spec.get('BottomAxis', {}).get('Title', {})
    tag, text = element(svg, 'cv-xlabel')
    if bt.get('Text') and bt.get('Visible', True):
        check(unescape(text or '') == bt['Text'], "the bottom axis' title %r, not %r" % (text, bt['Text']))
    lt = spec.get('LeftAxis', {}).get('Title', {}).get('Font', {})
    for cls in ('cv-ylabel', 'cv-xlabel'):
        tag, text = element(svg, cls)
        if tag is not None:
            font('the axis title ' + cls, tag, lt)
    # the tick labels: an axis' own Labels.Font, else the left axis', else
    # the bottom's (Plot's one tickFont); a label left of the plot is the
    # value axis'
    lf = spec.get('LeftAxis', {}).get('Labels', {}).get('Font')
    bf = spec.get('BottomAxis', {}).get('Labels', {}).get('Font')
    shared = lf if lf is not None else bf if bf is not None else {}
    rf = spec.get('RightAxis', {}).get('Labels', {}).get('Font')
    tf = spec.get('TopAxis', {}).get('Labels', {}).get('Font')
    for tag, x, y in re.findall(r'(<text x="([-0-9.]+)" y="([-0-9.]+)" [^>]*class="cv-tick"[^>]*>)', svg):
        x, y = float(x), float(y)
        own = lf if x < l else rf if x > l + w else tf if y < t else bf
        font('a tick label', tag, own if own is not None else shared)
    if 'Color' in spec:
        bg = re.search(r'<rect class="cv-bg" fill="([^"]+)"', svg)
        check(bg and bg.group(1) == spec['Color'], 'the background %s, not %s' % (bg and bg.group(1), spec['Color']))
    fr = spec.get('Frame', {})
    box = re.search(r'<rect class="cv-frame" fill="none" stroke="([^"]+)" stroke-width="([-0-9.]+)" x="([-0-9.]+)" y="([-0-9.]+)" width="([-0-9.]+)" height="([-0-9.]+)"', svg)
    if fr.get('Visible', True) is False:
        check(box is None, 'a frame the spec does not show')
    else:
        check(box is not None and [float(v) for v in box.groups()[2:]] == [l, t, w, h], 'no frame around the plot')
        if box is not None and 'Color' in fr:
            check(box.group(1) == fr['Color'], 'the frame in %s, not %s' % (box.group(1), fr['Color']))
        if box is not None and 'Width' in fr:
            check(float(box.group(2)) == fr['Width'], 'the frame %s wide, not %s' % (box.group(2), fr['Width']))
    lg = spec.get('Legend', {})
    head = svg.split('<g clip-path="url(#cv-clip)">', 1)[0]
    titles = [s.get('Title', s['Name']) for s in spec.get('Series', []) if s.get('Visible', True)]
    items = [(float(x), float(y), tag) for tag, x, y, txt in re.findall(r'(<text x="([-0-9.]+)" y="([-0-9.]+)"[^>]*>)([^<]*)</text>', head)
             if unescape(txt) in titles]
    if lg.get('Visible', True) is False:
        check(not items, 'a legend the spec does not show: %d items' % len(items))
        return
    check(len(items) == len(titles), 'the legend has %d of %d titles' % (len(items), len(titles)))
    at = lg.get('Alignment', 'Top')
    where = {'Bottom': lambda x, y: y > t + h, 'Right': lambda x, y: x > l + w}.get(at, lambda x, y: y < t)
    check(items and all(where(x, y) for x, y, _ in items), 'the legend not at the %s: %s' % (at, [(x, y) for x, y, _ in items]))
    for x, y, tag in items:
        font('a legend title', tag, lg.get('Font', {}))


AXIS_KEYS = ('Visible', 'Increment', 'Count', 'Ticks', 'Labels', 'Grid', 'MinorTickCount', 'MinorGrid', 'Logarithmic')
DASH = {'Solid': None, 'Dash': '7 5', 'Dot': '1 5', 'DashDot': '7 5 1 5'}
# the time tokens of Labels.Format (docs/chart-editor-plan.md) as strftime's
TOKENS = [('yyyy', '%Y'), ('mmm', '%b'), ('yy', '%y'), ('mm', '%m'), ('dd', '%d'), ('hh', '%H'), ('nn', '%M'), ('ss', '%S')]


def strftime(fmt, d):
    out, i = '', 0
    while i < len(fmt):
        for tok, py in TOKENS:
            if fmt.startswith(tok, i):
                out += d.strftime(py)
                i += len(tok)
                break
        else:
            out += fmt[i]
            i += 1
    return out


def instants(inc, d0, d1):
    # the times of an Increment between days d0 and d1: a whole number of
    # months from January (a count that divides 12), of years, or of days,
    # hours, minutes, seconds from the epoch
    m = re.fullmatch(r'P(?:(\d+)([YMD])|T(\d+)([HMS]))', inc)
    n, unit = (int(m.group(1)), m.group(2)) if m.group(1) else (int(m.group(3)), 'T' + m.group(4))
    if unit in ('Y', 'M'):
        step = n * 12 if unit == 'Y' else n
        if unit == 'M' and 12 % n:
            return None
        start = EPOCH + datetime.timedelta(days=d0)
        k = start.year * 12 + (start.month - 1)
        k -= k % step
        out = []
        while True:
            d = datetime.datetime(k // 12, k % 12 + 1, 1, tzinfo=datetime.timezone.utc)
            v = (d - EPOCH).total_seconds() / 86400
            if v > d1 + 1e-9:
                return out
            if v >= d0 - 1e-9:
                out.append(d)
            k += step
    secs = n * {'D': 86400, 'TH': 3600, 'TM': 60, 'TS': 1}[unit]
    k = -(-int(round(d0 * 86400)) // secs)
    out = []
    while k * secs <= d1 * 86400 + 1e-6:
        out.append(EPOCH + datetime.timedelta(seconds=k * secs))
        k += 1
    return out


VALUE_AXES = ['LeftAxis', 'RightAxis', 'LeftOuterAxis', 'RightOuterAxis']
VERT = ['Left', 'Right', 'LeftOuter', 'RightOuter']


def assign(spec):
    # each series' value axis, by the multi-domain viewer's rule (its
    # Graph.Assign): a named axis first, bars, bands and points on the
    # left; ByUnit: the first axis used with its Unit, else the first
    # free one, else the last
    ss = spec.get('Series', [])
    of, used, unit = [None] * len(ss), [False] * 4, [''] * 4
    for i, s in enumerate(ss):
        v = s.get('VertAxis', 'Left') if s.get('Kind', 'Line') == 'Line' else 'Left'
        if v == 'ByUnit':
            continue
        of[i] = VERT.index(v) if v in VERT else 0
        if not used[of[i]]:
            used[of[i]], unit[of[i]] = True, s.get('Unit', '')
    for i, s in enumerate(ss):
        if of[i] is None:
            u = s.get('Unit', '')
            k = next((k for k in range(4) if used[k] and unit[k] == u), None)
            if k is None:
                k = next((k for k in range(4) if not used[k]), 3)
            of[i] = k
            if not used[k]:
                used[k], unit[k] = True, u
    return of


def titles(spec, of):
    # each value axis' title: its own Title.Text, else, when a series goes
    # by its unit, its series' titles, each once, and the first one's unit
    out = []
    byunit = any(s.get('VertAxis') == 'ByUnit' for s in spec.get('Series', []))
    for k, name in enumerate(VALUE_AXES):
        own = spec.get(name, {}).get('Title', {}).get('Text')
        if own is not None or not byunit:
            out.append(own)
            continue
        mine = [s for s, a in zip(spec.get('Series', []), of) if a == k]
        names = []
        for s in mine:
            if s.get('Title', s['Name']) not in names:
                names.append(s.get('Title', s['Name']))
        t = ', '.join(names)
        if mine and mine[0].get('Unit'):
            t += ' [' + mine[0]['Unit'] + ']'
        out.append(t)
    return out


def outers(spec, svg, l, t, r, b, labels, olx, orx, of):
    # the four value axes: an axis drawn only when a line is on it (an
    # outer one on a line of its own, in its Color), its title, and, by a
    # fixed range, an outer axis' labels where they fall, in its Color
    h = b - t
    on = {k for s, k in zip(spec.get('Series', []), of) if s.get('Visible', True) and s.get('Kind', 'Line') == 'Line'}
    for k, x in ((2, olx), (3, orx)):
        check((k in on) == (x is not None), '%s %s, with %s on it' % (VALUE_AXES[k], 'drawn' if x is not None else 'not drawn', 'a line' if k in on else 'no line'))
    want = titles(spec, of)
    for k, cls in enumerate(['cv-ylabel', 'cv-ylabel cv-right', 'cv-ylabel cv-left cv-outer', 'cv-ylabel cv-right cv-outer']):
        tag, text = element(svg, cls)
        if (k in on or k == 0) and want[k]:
            check(unescape(text or '') == want[k], "%s' title %r, not %r" % (VALUE_AXES[k], text, want[k]))
    # each axis' labels: the left between the outer left line and the
    # plot, the outer left beyond its line; the right and its outer alike
    side = {1: [z for z in labels if z[0] > r and (orx is None or z[0] < orx)],
            2: [z for z in labels if olx is not None and z[0] < olx],
            3: [z for z in labels if orx is not None and z[0] > orx]}
    for k in (1, 2, 3):
        a = spec.get(VALUE_AXES[k], {})
        if k not in on:
            continue
        if 'Color' in a:
            for z in side[k]:
                check(' fill="%s"' % a['Color'] in z[2], '%s: a label not in %s: %s' % (VALUE_AXES[k], a['Color'], z[2][:80]))
            if k >= 2 and (olx if k == 2 else orx) is not None:
                x = olx if k == 2 else orx
                line = re.search(r'<line class="cv-axis" stroke="([^"]+)" stroke-width="[-0-9.]+" x1="%.1f"' % x, svg)
                check(line is not None and line.group(1) == a['Color'], '%s: its line in %s, not %s' % (VALUE_AXES[k], line and line.group(1), a['Color']))
        if k >= 2 and a.get('Automatic', True) is False and 'Increment' in a:
            lo, hi, st = a['Minimum'], a['Maximum'], a['Increment']
            exp = [j * st for j in range(math.ceil(lo / st - 1e-9), math.floor(hi / st + 1e-9) + 1)]
            try:
                got = sorted((float(z[3]), z) for z in side[k])
            except ValueError:
                got = []
                check(False, '%s: a label not a number' % VALUE_AXES[k])
            check([round(v, 9) for v, z in got] == [round(e, 9) for e in exp], '%s: labels %s, not %s' % (VALUE_AXES[k], [v for v, z in got], exp))
            for v, z in got:
                yk = b - (v - lo) / (hi - lo) * h
                check(abs(z[1] - 4.0 - yk) <= 0.15, '%s: %s at %.1f, not %.1f' % (VALUE_AXES[k], z[3], z[1] - 4.0, yk))


def seconds(spec, svg, l, t, r, b, ttick, rtick, toplabels, rlabels, styled, X, Y, of):
    # the right value axis and the top time axis: drawn when a line is on
    # them, with their title, labels (where a fixed range puts them, in
    # their format and font), ticks and grid
    h = b - t
    num = lambda n, tag: float(re.search(r' %s="([-0-9.]+)"' % n, tag).group(1))
    series = [s for s in spec['Series'] if s.get('Visible', True) and s.get('Kind', 'Line') == 'Line']
    ra, ta = spec.get('RightAxis', {}), spec.get('TopAxis', {})
    onr = any(k == 1 for s, k in zip(spec.get('Series', []), of) if s.get('Visible', True) and s.get('Kind', 'Line') == 'Line')
    ont = any(s.get('HorizAxis') == 'Top' for s in series)
    tag, text = element(svg, 'cv-ylabel cv-right')
    if onr and ra.get('Title', {}).get('Text'):
        check(unescape(text or '') == ra['Title']['Text'], "the right axis' title %r, not %r" % (text, ra['Title']['Text']))
    elif not onr:
        check(tag is None and not rlabels and not rtick, 'a right axis with no line on it')
    tag, text = element(svg, 'cv-xlabel cv-top')
    if ont and ta.get('Title', {}).get('Text'):
        check(unescape(text or '') == ta['Title']['Text'], "the top axis' title %r, not %r" % (text, ta['Title']['Text']))
    elif not ont:
        check(tag is None and not toplabels and not ttick, 'a top axis with no line on it')
    if onr and ra.get('Automatic', True) is False and 'Increment' in ra:
        lo, hi, st = ra['Minimum'], ra['Maximum'], ra['Increment']
        Yr = lambda v: b - (v - lo) / (hi - lo) * h
        exp = [k * st for k in range(math.ceil(lo / st - 1e-9), math.floor(hi / st + 1e-9) + 1)]
        lab = ra.get('Labels', {})
        try:
            got = sorted((float(z[3]), z) for z in rlabels)
        except ValueError:
            got = []
            check(False, 'right axis: a label not a number: %s' % [z[3] for z in rlabels])
        check([round(v, 9) for v, z in got] == [round(e, 9) for e in exp], 'right axis: labels %s, not %s' % ([v for v, z in got], exp))
        for v, z in got:
            check(abs(z[1] - 4.0 - Yr(v)) <= 0.15 and z[0] > r, 'right axis: %s at %.1f, not right of the plot at %.1f' % (z[3], z[1] - 4.0, Yr(v)))
            font('a right label', z[2], lab.get('Font', {}))
        fm = lab.get('Format')
        if fm and re.fullmatch(r'\.\d+', fm):
            dec = int(fm[1:])
            check(all(re.fullmatch(r'-?\d+\.\d{%d}' % dec, z[3]) for z in rlabels), 'right axis: labels %s not with %d decimals' % ([z[3] for z in rlabels], dec))
        tk = ra.get('Ticks', {})
        if tk.get('Visible') is True:
            n = tk.get('Length', 5)
            at = [q for q in rtick if any(abs(q[1] - Yr(e)) <= 0.15 for e in exp)]
            check(len(at) == len(exp) and all(abs(min(q[0], q[2]) - r) <= 0.15 and abs(max(q[0], q[2]) - r - n) <= 0.15 for q in at),
                  'right axis: %d ticks from %.1f to %.1f, not %d' % (len(at), r, r + n, len(exp)))
    if ont and ta.get('Automatic', True) is False and 'Increment' in ta:
        t0, t1 = days(ta['Minimum']), days(ta['Maximum'])
        Xt = lambda d: l + (d - t0) / (t1 - t0) * (r - l)
        want = instants(ta['Increment'], t0, t1) or []
        at = [Xt((d - EPOCH).total_seconds() / 86400) for d in want]
        got = sorted(toplabels)
        check(len(got) == len(want) and all(abs(z[0] - a) <= 0.15 for z, a in zip(got, at)),
              'top axis: labels at %s, not %s' % ([z[0] for z in got], ['%.1f' % a for a in at]))
        fm = ta.get('Labels', {}).get('Format')
        if fm:
            check([z[3] for z in got] == [strftime(fm, d) for d in want], 'top axis: labels %s, not %s' % ([z[3] for z in got], [strftime(fm, d) for d in want]))
        tk = ta.get('Ticks', {})
        if tk.get('Visible', True) is not False:
            n = tk.get('Length', 5)
            hit = [q for q in ttick if any(abs(q[0] - a) <= 0.15 for a in at)]
            check(len(hit) == len(at) and all(abs(min(q[1], q[3]) - t + n) <= 0.15 and abs(max(q[1], q[3]) - t) <= 0.15 for q in hit),
                  'top axis: %d ticks from %.1f up to %.1f, not %d' % (len(hit), t, t - n, len(at)))
    # a second axis' grid: none where the spec hides it
    vg = [num('x1', tag) for cls, tag in re.findall(r'<line class="(cv-grid[^"]*)"([^>]*)/>', svg) if num('x1', tag) == num('x2', tag)]
    hg = [num('y1', tag) for cls, tag in re.findall(r'<line class="(cv-grid[^"]*)"([^>]*)/>', svg) if num('y1', tag) == num('y2', tag)]
    if onr and ra.get('Grid', {}).get('Visible') is False:
        # every level line is the left axis', at one of its labels
        lefts = [float(y) - 4.0 for x, y in re.findall(r'<text x="([-0-9.]+)" y="([-0-9.]+)" class="cv-tick"', svg) if float(x) < l]
        stray = [y for y in hg if not any(abs(y - q) <= 0.15 for q in lefts)]
        check(not stray, 'right axis: %d grid lines the spec does not show' % len(stray))
    if ont and ta.get('Grid', {}).get('Visible') is False and ta.get('Automatic', True) is False and 'Increment' in ta:
        t0, t1 = days(ta['Minimum']), days(ta['Maximum'])
        xs = [l + ((d - EPOCH).total_seconds() / 86400 - t0) / (t1 - t0) * (r - l) for d in instants(ta['Increment'], t0, t1) or []]
        stray = [x for x in vg if any(abs(x - q) <= 0.15 for q in xs) and not any(abs(x - q) <= 0.15 for q in [l, r])]
        check(not stray, 'top axis: %d grid lines the spec does not show' % len(stray))


def axes(spec, svg):
    # each axis as its keys say: where its lines, ticks and labels are,
    # their text, angle, length, colour and dash
    clip = re.search(r'<clipPath id="cv-clip"><rect x="([-0-9.]+)" y="([-0-9.]+)" width="([-0-9.]+)" height="([-0-9.]+)"', svg)
    l, t, w, h = (float(v) for v in clip.groups())
    r, b = l + w, t + h
    num = lambda n, tag: float(re.search(r' %s="([-0-9.]+)"' % n, tag).group(1))
    root = svg[:svg.index('>')]
    y0, y1 = num('data-y0', root), num('data-y1', root)
    ba, la = spec.get('BottomAxis', {}), spec.get('LeftAxis', {})
    log = la.get('Logarithmic', False)
    bottom = [s for s in spec['Series'] if s.get('Visible', True) and s.get('HorizAxis') != 'Top']
    xs = [days(x) for s in (bottom or spec['Series']) for x in s['Data']['X']]
    d0, d1 = min(xs), max(xs)
    X = lambda d: l + (d - d0) / (d1 - d0) * (r - l)
    if log and (y0 <= 0 or y1 <= 0):
        check(False, 'value axis: %s..%s, no range of powers of ten' % (y0, y1))
        return
    if log:
        Y = lambda v: b - (math.log10(v) - math.log10(y0)) / (math.log10(y1) - math.log10(y0)) * h
    else:
        Y = lambda v: b - (v - y0) / (y1 - y0) * h
    lines = [(cls, tag) for cls, tag in re.findall(r'<line class="([^"]+)"([^>]*)/>', svg)]
    seg = lambda tag: tuple(num(k, tag) for k in ('x1', 'y1', 'x2', 'y2'))
    vgrid = [(cls, tag) for cls, tag in lines if cls.startswith('cv-grid') and seg(tag)[0] == seg(tag)[2]]
    hgrid = [(cls, tag) for cls, tag in lines if cls.startswith('cv-grid') and seg(tag)[1] == seg(tag)[3]]
    # the short tick lines of each edge: those that touch it
    touches = lambda a, c, e: min(a, c) - 0.15 <= e <= max(a, c) + 0.15
    vticks = [seg(tag) for cls, tag in lines if cls == 'cv-axis' and seg(tag)[0] == seg(tag)[2] and abs(seg(tag)[1] - seg(tag)[3]) <= 20]
    hticks = [seg(tag) for cls, tag in lines if cls == 'cv-axis' and seg(tag)[1] == seg(tag)[3] and abs(seg(tag)[0] - seg(tag)[2]) <= 20]
    vtick = [q for q in vticks if touches(q[1], q[3], b)]
    htick = [q for q in hticks if touches(q[0], q[2], l)]
    ttick = [q for q in vticks if touches(q[1], q[3], t)]
    rtick = [q for q in hticks if touches(q[0], q[2], r)]
    labels = [(float(x), float(y), tag, unescape(txt)) for tag, x, y, txt in
              re.findall(r'(<text x="([-0-9.]+)" y="([-0-9.]+)" class="cv-tick"[^>]*>)([^<]*)</text>', svg)]
    tlabels = [z for z in labels if z[1] > b and l - 0.15 <= z[0] <= r + 2.15]   # under the plot (a turned label starts 2 right of its tick)
    # an outer axis' line: a full-height axis line left or right of the plot
    full = [seg(tag)[0] for cls, tag in lines if cls == 'cv-axis' and seg(tag)[0] == seg(tag)[2] and abs(abs(seg(tag)[1] - seg(tag)[3]) - h) <= 0.15]
    olx = next((x for x in full if x < l - 0.15), None)
    orx = next((x for x in full if x > r + 0.15), None)
    of = assign(spec)
    vlabels = [z for z in labels if z[0] < l and (olx is None or z[0] > olx)]
    toplabels = [z for z in labels if z[1] < t]
    rlabels = [z for z in labels if z[0] > r and (orx is None or z[0] < orx)]

    def styled(name, tags, g):
        for tag in tags:
            if 'Color' in g:
                check(' stroke="%s"' % g['Color'] in tag, '%s: not in %s: %s' % (name, g['Color'], tag))
            if 'Width' in g:
                check(abs(num('stroke-width', tag) - g['Width']) < 1e-9, '%s: not %s wide' % (name, g['Width']))
            dash = DASH.get(g.get('Style', 'Solid'))
            got = re.search(r' stroke-dasharray="([^"]+)"', tag)
            check((got and got.group(1)) == dash, '%s: dashed %s, not %s' % (name, got and got.group(1), dash))

    # the time axis
    if ba.get('Visible', True) is False:
        check(not tlabels and not vgrid and not vtick, 'a hidden time axis drawn: %d labels, %d lines, %d ticks' % (len(tlabels), len(vgrid), len(vtick)))
    elif 'Increment' in ba:
        want = instants(ba['Increment'], d0, d1)
        check(want is not None, 'the oracle has no rule for the increment %r' % ba['Increment'])
        want = want or []
        at = [X((d - EPOCH).total_seconds() / 86400) for d in want]
        major = sorted(seg(tag)[0] for cls, tag in vgrid if 'cv-minor' not in cls)
        if ba.get('Grid', {}).get('Visible', True) is False:
            check(not major, 'time axis: %d grid lines the spec does not show' % len(major))
        else:
            check(len(major) == len(at) and all(abs(a - g) <= 0.15 for a, g in zip(at, major)),
                  'time axis: grid lines at %s, not at %s' % (major, ['%.1f' % a for a in at]))
            styled('a time grid line', [tag for cls, tag in vgrid if 'cv-minor' not in cls], ba.get('Grid', {}))
        lab = ba.get('Labels', {})
        if lab.get('Visible', True) is False:
            check(not tlabels, 'time axis: %d labels the spec hides' % len(tlabels))
        else:
            check(len(tlabels) == len(want), 'time axis: %d labels, not %d' % (len(tlabels), len(want)))
            if 'Format' in lab:
                got = [z[3] for z in sorted(tlabels)]
                exp = [strftime(lab['Format'], d) for d in want]
                check(got == exp, 'time axis: labels %s, not %s' % (got, exp))
            ang = lab.get('Angle', 0)
            for x, y, tag, txt in tlabels:
                rot = re.search(r'rotate\(([-0-9.]+) ', tag)
                check((float(rot.group(1)) if rot else 0.0) == -ang, 'time axis: %r turned %s, not %s' % (txt, rot and rot.group(1), -ang))
        tk = ba.get('Ticks', {})
        majors = [s4 for s4 in vtick if any(abs(s4[0] - a) <= 0.15 for a in at)]
        if tk.get('Visible', True) is False:
            check(not vtick, 'time axis: %d ticks the spec hides' % len(vtick))
        else:
            check(len(majors) == len(at), 'time axis: %d ticks at the labels, not %d' % (len(majors), len(at)))
            n = tk.get('Length', 5)
            lo, hi = (b - n, b) if tk.get('Inner') else (b, b + n)
            check(all(abs(min(s4[1], s4[3]) - lo) <= 0.15 and abs(max(s4[1], s4[3]) - hi) <= 0.15 for s4 in majors),
                  'time axis: ticks not from %.1f to %.1f: %s' % (lo, hi, majors[:3]))
        mc = ba.get('MinorTickCount', 0)
        minors = sorted(s4[0] for s4 in vtick if s4 not in majors)
        exp = [a + (c - a) * k / (mc + 1) for a, c in zip(at, at[1:]) for k in range(1, mc + 1)]
        if tk.get('Visible', True) is not False:
            check(len(minors) == len(exp) and all(abs(m - e) <= 0.15 for m, e in zip(minors, exp)),
                  'time axis: minor ticks at %s, not %s' % (minors, ['%.1f' % e for e in exp]))
            check(all(abs(s4[1] - s4[3]) < tk.get('Length', 5) for s4 in vtick if s4 not in majors), 'time axis: a minor tick as long as a major')
        mg = sorted(seg(tag)[0] for cls, tag in vgrid if 'cv-minor' in cls)
        if ba.get('MinorGrid', {}).get('Visible'):
            check(len(mg) == len(exp) and all(abs(m - e) <= 0.15 for m, e in zip(mg, exp)), 'time axis: minor grid at %s, not %s' % (mg, exp))
        else:
            check(not mg, 'time axis: %d minor grid lines the spec does not show' % len(mg))

    # the value axis
    lab = la.get('Labels', {})
    values = []
    if lab.get('Visible', True) is False:
        check(not vlabels, 'value axis: %d labels the spec hides' % len(vlabels))
    elif any(k in la for k in ('Increment', 'Logarithmic', 'Labels', 'Ticks')):
        try:
            values = sorted(float(z[3]) for z in vlabels)
        except ValueError:
            check(False, 'value axis: a label not a number: %s' % [z[3] for z in vlabels])
        data = [y for s, k in zip(spec['Series'], of) if s.get('Visible', True) and k == 0
                for y in s['Data']['Y'] if y is not None and (y > 0 or not log)]   # the left axis' series
        if log:
            check(values and all(v > 0 and abs(math.log10(v) - round(math.log10(v))) < 1e-12 for v in values)
                  and all(a > 0 and abs(math.log10(c) - math.log10(a) - 1) < 1e-12 for a, c in zip(values, values[1:])),
                  'value axis: labels %s, not the powers of ten one after another' % values)
            check(values and values[0] / 10 < y0 and values[-1] * 10 > y1, 'value axis: a power of ten in the range unlabelled: %s in %s..%s' % (values, y0, y1))
        elif 'Increment' in la:
            st = la['Increment']
            check(values and all(abs(v / st - round(v / st)) < 1e-9 for v in values)
                  and all(abs(c - a - st) < 1e-9 for a, c in zip(values, values[1:])),
                  'value axis: labels %s, not one step %s apart' % (values, st))
            exp = [k * st for k in range(math.ceil(y0 / st - 1e-9), math.floor(y1 / st + 1e-9) + 1)]
            check(len(values) == len(exp) and all(abs(v - e) < 1e-9 for v, e in zip(values, exp)),
                  'value axis: labels %s, not every step in %s..%s: %s' % (values, y0, y1, exp))
            check(y0 <= min(data) and y1 >= max(data), 'value axis: %s..%s does not take in the values' % (y0, y1))
        fm = lab.get('Format')
        if fm and re.fullmatch(r'\.\d+', fm):
            dec = int(fm[1:])
            check(all(re.fullmatch(r'-?\d+' + (r'\.\d{%d}' % dec if dec else ''), z[3]) for z in vlabels),
                  'value axis: labels %s not with %d decimals' % ([z[3] for z in vlabels], dec))
        elif fm == '0':
            check(all(re.fullmatch(r'-?\d+', z[3]) for z in vlabels), 'value axis: labels %s not whole' % [z[3] for z in vlabels])
    tk = la.get('Ticks', {})
    majors = [s4 for s4 in htick if any(abs(s4[1] - Y(v)) <= 0.15 for v in values)]
    # a value axis has no ticks unless its Ticks say Visible (Plot's '' is none there)
    if values and tk.get('Visible') is True:
        check(len(majors) == len(values), 'value axis: %d ticks at the %d labels, where the values put them' % (len(majors), len(values)))
    elif values:
        check(not majors, 'value axis: %d ticks the spec hides' % len(majors))
    if tk.get('Visible') is True and values:
        n = tk.get('Length', 5)
        lo, hi = (l, l + n) if tk.get('Inner') else (l - n, l)
        check(all(abs(min(s4[0], s4[2]) - lo) <= 0.15 and abs(max(s4[0], s4[2]) - hi) <= 0.15 for s4 in majors),
              'value axis: ticks not from %.1f to %.1f: %s' % (lo, hi, majors[:3]))
    if log and la.get('MinorTickCount', 0):
        exp = sorted(Y(k * 10.0 ** e) for e in range(math.floor(math.log10(y0)) - 1, math.ceil(math.log10(y1)) + 1)
                     for k in range(2, 10) if y0 <= k * 10.0 ** e <= y1)
        minors = sorted(s4[1] for s4 in htick if s4 not in majors)
        check(len(minors) == len(exp) and all(abs(m - e) <= 0.15 for m, e in zip(minors, exp)),
              'value axis: minor ticks at %s, not at the 2 to 9 of each decade %s' % (minors, ['%.1f' % e for e in exp]))
    g = la.get('Grid', {})
    if g.get('Visible', True) is False:
        check(not hgrid, 'value axis: %d grid lines the spec does not show' % len(hgrid))
    else:
        styled('a value grid line', [tag for cls, tag in hgrid], g)
        if 'Count' in la and 'Increment' not in la:
            check(la['Count'] - 1 <= len(hgrid) <= la['Count'] + 2, 'value axis: %d grid lines for about %d' % (len(hgrid), la['Count']))
    seconds(spec, svg, l, t, r, b, ttick, rtick, toplabels, rlabels, styled, X, Y, of)
    outers(spec, svg, l, t, r, b, labels, olx, orx, of)
    # the line's points where the axes put them (a log axis: in powers of
    # ten; a line on the right or the top axis by that axis)
    ta = spec.get('TopAxis', {})
    fixed = [spec.get(n, {}) for n in VALUE_AXES]
    def Yk(k, v):
        if k == 0:
            return Y(v)
        a = fixed[k]
        return b - (v - a['Minimum']) / (a['Maximum'] - a['Minimum']) * h
    if ta.get('Automatic', True) is False:
        t0, t1 = days(ta['Minimum']), days(ta['Maximum'])
        Xt = lambda d: l + (d - t0) / (t1 - t0) * (r - l)
    for s, k in zip(spec['Series'], of):
        if s.get('Kind', 'Line') != 'Line' or not s.get('Visible', True) or s.get('Stairs') \
                or s.get('LinePen', {}).get('Visible') is False:
            continue                       # no line, or one not through its points
        path = [p for p in re.findall(r'<path class="cv-line [^"]*"[^>]*d="([^"]*)"', svg) if 'h22' not in p]
        verts = [(float(a), float(c)) for a, c in re.findall(r'[ML]([-0-9.]+) ([-0-9.]+)', ' '.join(path))]
        ont = s.get('HorizAxis') == 'Top'
        if (k > 0 and fixed[k].get('Automatic', True) is not False) or (ont and ta.get('Automatic', True) is not False):
            continue                       # the oracle places a second axis' line only by a fixed range
        for x, v in zip(s['Data']['X'], s['Data']['Y']):
            if v is None or (log and v <= 0):
                continue
            px = Xt(days(x)) if ont else X(days(x))
            py = Yk(k, v)
            check(any(abs(a - px) <= 0.15 and abs(c - py) <= 0.15 for a, c in verts),
                  '%s: no point of its line at %s %s (%.1f %.1f)' % (s['Name'], x, v, px, py))


def timed(spec, svg):
    words = [unescape(t) for t in texts(svg)]
    frame(spec, svg)
    if any(k in ax for ax in (spec.get('BottomAxis', {}), spec.get('LeftAxis', {})) for k in AXIS_KEYS) \
            or any(n in spec for n in ('RightAxis', 'TopAxis', 'LeftOuterAxis', 'RightOuterAxis')):
        axes(spec, svg)
    check(spec['Title']['Text'] in words, 'the title is not drawn')
    if 'Text' in spec.get('LeftAxis', {}).get('Title', {}):    # else made by unit (outers)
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
        if spec.get('Legend', {}).get('Visible', True) is not False:
            check(title in words, 'the legend has no %r' % title)
        if kind == 'Line':
            ys = s['Data']['Y']
            if spec.get('LeftAxis', {}).get('Logarithmic'):
                ys = [y if y is not None and y > 0 else None for y in ys]   # not drawn, as a missing value
            runs = sum(1 for i, y in enumerate(ys) if y is not None and (i == 0 or ys[i - 1] is None))
            if s.get('TreatNulls') == 'Join':
                runs = 1 if any(y is not None for y in ys) else 0
            if s.get('LinePen', {}).get('Visible') is False:
                runs = 0                       # its markers alone
            # the line, not its swatch in the legend (a stroke 22 long); a
            # piece starts at each move (M) of its path
            lines = [l for l in re.findall(r'<path class="cv-line %s"[^>]*>' % key, svg)
                     if not re.search(r'd="M[-0-9.]+ [-0-9.]+h22"', l)]
            pieces = sum(re.search(r'd="([^"]*)"', l).group(1).count('M') for l in lines)
            check(pieces == runs, '%s: %d pieces of line, not %d' % (s['Name'], pieces, runs))
            if s.get('LinePen', {}).get('Style') == 'Dash':
                check(all('stroke-dasharray="7 5"' in l for l in lines) and lines,
                      '%s: not dashed 7 5' % s['Name'])
            hexes = s.get('Color') if 'Color' in s and not named else PALETTE.get(s.get('Color')) if named else SLOT_HEX[slot]
            markers(s, key, lines, svg, hexes, spec)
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
        # the left axis' labels (an outer left axis' stand 58 further out)
        left = float(re.search(r'<clipPath id="cv-clip"><rect x="([-0-9.]+)"', svg).group(1))
        ticks = [float(t) for x, t in re.findall(r'<text x="([-0-9.]+)" [^>]*class="cv-tick"[^>]*text-anchor="end">([-0-9.]+)<', svg)
                 if float(x) > left - 50]
        top = max(y for s, a in zip(spec['Series'], assign(spec)) if s.get('Visible', True) and a == 0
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
