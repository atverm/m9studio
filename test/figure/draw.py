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
    a marker for each value of a series with Pointer.Visible;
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
            marks = len(re.findall(r'<circle class="cv-mark %s"' % key, svg))
            want = sum(1 for y in ys if y is not None) if s.get('Pointer', {}).get('Visible') else 0
            check(marks == want, '%s: %d markers, not %d' % (s['Name'], marks, want))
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
