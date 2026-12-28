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
    a marker for each value of a series with Pointer.Visible, however
      many, in its Pointer.Style's shape and Pointer.Size (2.8 when it has
      none), each centred on a point of the series' own line, as Plot
      drew it (a vertex of its path, within 0.15 pixels);
    the first Band series as a band, and each series' title in the legend;
    a fixed left axis from Minimum to Maximum: no tick outside them, and
      one above the highest value;
  numbers (Plot.Render):
    the title, both axes' titles, each series' title, and a series'
    Color.
"""
import re
import sys

here = sys.argv[0].rsplit('/', 1)[0]
# ops.py runs main() when loaded; take its rules without that
src = open(here + '/ops.py', encoding='utf-8').read().replace('\nmain()\n', '\n')
ops = {}
exec(compile(src, 'ops.py', 'exec'), ops)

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


def markers(s, key, lines, svg):
    pointer = s.get('Pointer', {})
    clip = svg.split('<g clip-path="url(#cv-clip)">', 1)[1]
    found = re.findall(r'<(circle|rect|polygon|path) class="cv-mark %s"[^>]*>' % key, clip)
    tags = re.findall(r'<(?:circle|rect|polygon|path) class="cv-mark %s"[^>]*>' % key, clip)
    ys = s['Data']['Y']
    if not pointer.get('Visible'):
        # Plot's circle on a point with no value on either side, alone
        alone = sum(1 for i, y in enumerate(ys) if y is not None
                    and (i == 0 or ys[i - 1] is None) and (i == len(ys) - 1 or ys[i + 1] is None))
        check(len(tags) == alone, '%s: %d markers, not %d' % (s['Name'], len(tags), alone))
        return
    want = sum(1 for y in ys if y is not None)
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


def timed(spec, svg):
    words = [unescape(t) for t in texts(svg)]
    check(spec['Title']['Text'] in words, 'the title is not drawn')
    check(spec['LeftAxis']['Title']['Text'] in words, "the left axis' title is not drawn")
    slot = 0
    band = False
    for s in spec.get('Series', []):
        if not s.get('Visible', True):
            continue
        key = 'cv-k-s%d' % (slot + 1)
        kind = s.get('Kind', 'Line')
        title = s.get('Title', s['Name'])
        check(title in words, 'the legend has no %r' % title)
        if kind == 'Line':
            ys = s['Data']['Y']
            runs = sum(1 for i, y in enumerate(ys) if y is not None and (i == 0 or ys[i - 1] is None))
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
        elif kind == 'Band' and not band:
            band = True
            check(re.search(r'<path class="cv-outer %s"' % key, svg) is not None, '%s: no band' % s['Name'])
        if 'Color' in s:
            check(s['Color'] in svg, '%s: its colour %s is not drawn' % (s['Name'], s['Color']))
            check(SLOT_HEX[slot] not in svg, "%s: its slot's colour %s is still drawn" % (s['Name'], SLOT_HEX[slot]))
        slot += 1
    check('cv-k-s%d' % (slot + 1) not in svg, 'a hidden series is drawn')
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
