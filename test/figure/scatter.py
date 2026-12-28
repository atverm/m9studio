"""scatter.py OPS SVG: test/scatter.sh's oracle for a figure's regressions.

It builds the spec from OPS with ops.py's rules (Python's json), and works
out with numpy and scipy what src/Figure.m9 says Draw draws:
  - a Scatter: the X and Y series' values paired by Pair (the instant, the
    day, or the month, as Python's datetime reads the times), each a mean
    over its period, joined on the periods both have; one dot a pair; their
    least-squares fit (scipy.stats.linregress) in the legend;
  - any other series with Regression.Visible: the fit of its own points.
The legend reads 'y = SLOPE x + INTERCEPT, r² = R2, n = N, p = P': the two
coefficients to three significant digits, r squared to three decimals, p
to three decimals, or as 1.2e-05 below 0.001.
"""
import datetime
import math
import re
import sys

import numpy as np
from scipy import stats

here = sys.argv[0].rsplit('/', 1)[0]
src = open(here + '/ops.py', encoding='utf-8').read().replace('\nmain()\n', '\n')
ops = {}
exec(compile(src, 'ops.py', 'exec'), ops)

fail = []
checks = 0


def check(ok, what):
    global checks
    checks += 1
    if not ok:
        fail.append(what)


def sig(v):
    if v == 0:
        return '0'
    d = max(2 - math.floor(math.log10(abs(v))), 0)
    return '%.*f' % (d, v)


def label(x, y):
    r = stats.linregress(x, y)
    t = 'y = %s x ' % sig(r.slope) + ('- %s' % sig(-r.intercept) if r.intercept < 0 else '+ %s' % sig(r.intercept))
    p = '= %.1e' % r.pvalue if r.pvalue < 0.001 else '= %.3f' % r.pvalue
    return '%s, r² = %.3f, n = %d, p %s' % (t, r.rvalue ** 2, len(x), p)


def period(t, pair):
    d = datetime.datetime.fromisoformat(t.replace('Z', '+00:00'))
    if pair == 'Month':
        return d.year * 12 + d.month
    if pair == 'Day':
        return d.date().toordinal()
    return d.timestamp()


def means(s, pair):
    groups = {}
    for t, v in zip(s['Data']['X'], s['Data']['Y']):
        if v is not None:
            groups.setdefault(period(t, pair), []).append(v)
    return {k: float(np.mean(vs)) for k, vs in groups.items()}


def texts(svg):
    return [t.replace('&lt;', '<').replace('&amp;', '&') for t in re.findall(r'>([^<>]+)</text>', svg)]


def main():
    spec = {}
    for line in open(sys.argv[1], encoding='utf-8'):
        line = line.rstrip('\n')
        if line and not line.startswith('#'):
            ops['apply'](spec, line)
    svg = open(sys.argv[2], encoding='utf-8').read()
    words = texts(svg)
    series = {s['Name']: s for s in spec.get('Series', [])}
    if 'Scatter' in spec:
        sc = spec['Scatter']
        pair = sc.get('Pair', 'Instant')
        mx, my = means(series[sc['X']], pair), means(series[sc['Y']], pair)
        keys = sorted(set(mx) & set(my))
        x, y = [mx[k] for k in keys], [my[k] for k in keys]
        dots = len(re.findall(r'<circle ', svg))
        check(dots == len(keys), 'scatter: %d dots, not %d pairs' % (dots, len(keys)))
        if sc.get('Regression', {}).get('Visible', True):
            want = label(x, y)
            check(want in words, 'scatter: no legend %r among %r' % (want, [w for w in words if w.startswith('y =')]))
    for s in spec.get('Series', []):
        if s.get('Regression', {}).get('Visible'):
            pts = [(a, b) for a, b in zip(s['Data']['X'], s['Data']['Y']) if a is not None and b is not None]
            want = label([a for a, _ in pts], [b for _, b in pts])
            check(want in words, '%s: no legend %r among %r' % (s['Name'], want, [w for w in words if w.startswith('y =')]))
    if fail:
        print('scatter: FAIL')
        for f in fail:
            print('  ' + f)
        sys.exit(1)
    print('scatter: %s, %d checks' % (sys.argv[1].rsplit('/', 1)[-1], checks))


main()
