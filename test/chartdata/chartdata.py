"""chartdata.py OPS OUT: what test/chartdata.sh holds src/ChartData.m9 to.

It does test/chartdata/DataOps.m9's operations (its header says them) on
the chart editor's table, by the rules ChartData's definition states,
written again here in Python on Python's json, and compares what it
gets with OUT, DataOps' output: the spec by value, every other line as
text.  The spec's own operations (put, drop, add) are test/figure/ops.py's.

The rules, as the definition has them: the index column, then one per
series of Kind Line, Points or Bar; the rows every index once, in order;
at most 256 shown, the row after them Limited when there are more, empty
to add a row when there are fewer; a series the program feeds, or one
with Data.Error, shown and not edited; a value a number or '' (missing);
an index a time (RFC 3339, or YYYY-MM-DD) or a number, moving its row,
'' taking it away, in the empty row adding one (kept until it has a
value); a title cut at 64 characters, '' taken away.
"""
import datetime
import json
import math
import re
import sys

here = sys.argv[0].rsplit('/', 1)[0]
src = open(here + '/../figure/ops.py', encoding='utf-8').read().replace('\nmain()\n', '\n')
ops = {}
exec(compile(src, 'ops.py', 'exec'), ops)

MAX_ROWS, MAX_TITLE = 256, 64
LIMITED = 'Rows display and editing limited to 256'
FED = 'the program gives its values: shown, not edited'
ERRS = 'its error bars would not follow: shown, not edited'
EPOCH = datetime.datetime(1970, 1, 1, tzinfo=datetime.timezone.utc)
RFC3339 = re.compile(r'(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(\.\d{1,9})?(Z|[+-]\d{2}:\d{2})')
NUMBER = re.compile(r'[-+]?(\d+(\.\d*)?|\.\d+)([eE][-+]?\d+)?')


class Refused(Exception):
    pass


def short(v):
    return repr(float(v))


def nanos(text):
    m = RFC3339.fullmatch(text)
    if not m:
        raise ValueError(text)
    d = datetime.datetime(*(int(m.group(k)) for k in range(1, 7)), tzinfo=datetime.timezone.utc)
    off = m.group(8)
    secs = int((d - EPOCH).total_seconds())
    if off != 'Z':
        sign = 1 if off[0] == '+' else -1
        secs -= sign * (int(off[1:3]) * 3600 + int(off[4:6]) * 60)
    frac = int((m.group(7) or '.0')[1:].ljust(9, '0'))
    return secs * 10**9 + frac


def iso(v):
    secs = math.floor(v / 1e9)
    frac = min(max(round(v - secs * 1e9), 0), 999999999)
    s = (EPOCH + datetime.timedelta(seconds=secs)).strftime('%Y-%m-%dT%H:%M:%S')
    if frac:
        f = '%09d' % frac
        s += '.' + (f[:3] if f.endswith('000000') else f[:6] if f.endswith('000') else f)
    return s + 'Z'


def get(spec, path, default=None):
    s, n, b, has = ops['get'](spec, path)
    if not has:
        return default
    node = spec
    for name, index in ops['steps'](path):
        node = node[name]
        if index is not None:
            node = node[index]
    return node


def cut(s):
    return s[:MAX_TITLE]


def column(spec, path, time):
    arr = get(spec, path)
    if not isinstance(arr, list):
        return []
    out = []
    try:
        for v in arr:
            if v is None:
                out.append(float('nan'))
            elif time:
                out.append(float(nanos(v)))
            else:
                out.append(float(v))
    except (ValueError, TypeError):
        return []
    return out


def build(spec, data, keep):
    time = get(spec, 'BottomAxis.DateTime') is True
    cols = [{'series': -1, 'title': cut(get(spec, 'BottomAxis.Title.Text', '') or ''), 'why': '', 'pts': []}]
    for i, s in enumerate(spec.get('Series', [])):
        if s.get('Kind', 'Line') not in ('Line', 'Points', 'Bar'):
            continue
        name = s.get('Name', '')
        c = {'series': i, 'title': cut(s.get('Title', name)), 'why': ''}
        if name in data:
            xs, ys = data[name]
            c['why'] = FED
        else:
            xs = column(spec, 'Series[%d].Data.X' % i, time)
            ys = column(spec, 'Series[%d].Data.Y' % i, False)
            if get(spec, 'Series[%d].Data.Error' % i) is not None:
                c['why'] = ERRS
        c['pts'] = list(zip(xs, ys + [float('nan')] * (len(xs) - len(ys))))
        cols.append(c)
    xs = sorted({x for x in keep if x == x} | {x for c in cols[1:] for x, _ in c['pts'] if x == x})
    for c in cols:
        c['has'] = [False] * len(xs)
        c['y'] = [float('nan')] * len(xs)
        for x, y in c['pts']:
            if x == x:
                r = xs.index(x)
                if not c['has'][r]:
                    c['has'][r] = True
                    c['y'][r] = y
    return {'time': time, 'x': xs, 'cols': cols}


def rows(t):
    return min(len(t['x']), MAX_ROWS) + 1


def cell(t, col, row):
    n = len(t['x'])
    if row >= n or row >= MAX_ROWS:
        return LIMITED if row == MAX_ROWS and n > MAX_ROWS and col == 0 else ''
    if col == 0:
        return iso(t['x'][row]) if t['time'] else short(t['x'][row])
    c = t['cols'][col]
    return short(c['y'][row]) if c['has'][row] and c['y'][row] == c['y'][row] else ''


def number(text):
    s = text.strip()
    if not NUMBER.fullmatch(s):
        raise Refused(text + ' is not a number (a decimal point, no thousands)')
    v = float(s)
    if math.isinf(v):
        raise Refused(text + ' is not a finite number')
    return v


def index(t, text):
    if not t['time']:
        return number(text)
    s = text.strip()
    if len(s.encode()) == 10:
        s += 'T00:00:00Z'
    try:
        return float(nanos(s))
    except ValueError:
        raise Refused(text + ' is not a time: 2024-06-01 or 2024-06-01T12:00:00Z')


def written(spec, t, k):
    c = t['cols'][k]
    xs = [(iso(x) if t['time'] else x) for x, h in zip(t['x'], c['has']) if h]
    ys = [(y if y == y else None) for y, h in zip(c['y'], c['has']) if h]
    ops['change'](spec, ops['steps']('Series[%d].Data.X' % c['series']), xs, False)
    ops['change'](spec, ops['steps']('Series[%d].Data.Y' % c['series']), ys, False)


def edit(spec, t, col, row, text):
    n = len(t['x'])
    if col < 0 or col >= len(t['cols']):
        raise Refused('no such column')
    if row < 0 or row >= rows(t):
        raise Refused('no such row')
    if row >= MAX_ROWS:
        raise Refused(LIMITED)
    if col > 0:
        c = t['cols'][col]
        if c['why']:
            raise Refused(c['why'])
        if row >= n:
            raise Refused('give the row its index first')
        if not text.strip():
            if not c['has'][row]:
                return
            c['y'][row] = float('nan')
        else:
            c['y'][row] = number(text)
            c['has'][row] = True
        written(spec, t, col)
        return
    if row >= n:
        if not text.strip():
            return
        v = index(t, text)
        if v in t['x']:
            raise Refused(text + ' is a row already')
        t['x'].append(v)
        for c in t['cols']:
            c['has'].append(False)
            c['y'].append(float('nan'))
        reorder(t)
        return
    for c in t['cols'][1:]:
        if c['has'][row] and c['why']:
            raise Refused('the row has values of ' + c['title'] + ', which ' + c['why'])
    hit = [c['has'][row] for c in t['cols']]
    if not text.strip():
        del t['x'][row]
        for c in t['cols']:
            del c['has'][row]
            del c['y'][row]
    else:
        v = index(t, text)
        if v == t['x'][row]:
            return
        if v in t['x']:
            raise Refused(text + ' is a row already')
        t['x'][row] = v
        reorder(t)
    for k, c in enumerate(t['cols']):
        if k > 0 and hit[k] and not c['why']:
            written(spec, t, k)


def reorder(t):
    order = sorted(range(len(t['x'])), key=lambda j: t['x'][j])
    t['x'] = [t['x'][j] for j in order]
    for c in t['cols']:
        c['has'] = [c['has'][j] for j in order]
        c['y'] = [c['y'][j] for j in order]


def kept(t):
    return [x for j, x in enumerate(t['x']) if not any(c['has'][j] for c in t['cols'][1:])]


def retitle(spec, t, col, title):
    if col < 0 or col >= len(t['cols']):
        raise Refused('no such column')
    path = 'BottomAxis.Title.Text' if col == 0 else 'Series[%d].Title' % t['cols'][col]['series']
    s = cut(title.strip())
    if not s:
        if get(spec, path) is not None:
            ops['change'](spec, ops['steps'](path), None, True)
        return
    ops['change'](spec, ops['steps'](path), s, False)


def addcol(spec):
    names = {s.get('Name') for s in spec.get('Series', [])}
    k = len(spec.get('Series', [])) + 1
    while 'Series%d' % k in names:
        k += 1
    spec.setdefault('Series', []).append({'Name': 'Series%d' % k, 'Kind': 'Line', 'Data': {'X': [], 'Y': []}})


def show(spec, t):
    out = ['spec', 'titles ' + '|'.join(c['title'] for c in t['cols']),
           'why ' + '|'.join(c['why'] for c in t['cols']), 'rows %d' % rows(t)]
    for r in range(rows(t)):
        out.append('row %d %s' % (r, '|'.join(cell(t, k, r) for k in range(len(t['cols'])))))
    return [json.dumps(spec)] + out


def main():
    lines = open(sys.argv[1], encoding='utf-8').read().split('\n')
    got = open(sys.argv[2], encoding='utf-8').read().split('\n')
    spec, data, keep = {}, {}, []
    t = build(spec, data, keep)
    want = []
    for line in lines:
        if not line or line.startswith('#'):
            continue
        op, _, rest = line.partition(' ')
        want.append(('text', 'op ' + line))
        before = json.loads(json.dumps(spec))
        try:
            if op == 'spec':
                spec, data, keep = json.loads(rest), {}, []
            elif op == 'data':
                name, _, js = rest.partition(' ')
                d = json.loads(js)
                time = get(spec, 'BottomAxis.DateTime') is True
                data[name] = (column({'D': d}, 'D.X', time), column({'D': d}, 'D.Y', False))
            elif op == 'rows':
                n = int(rest)
                spec = {'Series': [{'Name': 'Big', 'Data': {'X': list(range(n)), 'Y': [k / 2 for k in range(n)]}}]}
                data, keep = {}, []
            elif op == 'edit':
                a, _, r2 = rest.partition(' ')
                b, _, text = r2.partition(' ')
                edit(spec, t, int(a), int(b), text)
                keep = kept(t)
            elif op == 'title':
                a, _, text = rest.partition(' ')
                retitle(spec, t, int(a), text)
            elif op == 'addcol':
                addcol(spec)
            t = build(spec, data, keep)
        except Refused as e:
            want.append(('text', 'refused ' + str(e)))
            spec = before
            t = build(spec, data, keep)
        shown = show(spec, t)
        want.append(('spec', shown[0]))
        want.extend(('text', s) for s in shown[2:])
    got = [g for g in got if g != '']
    fails, checks = [], 0
    for i, (kind, w) in enumerate(want):
        g = got[i] if i < len(got) else '<nothing>'
        checks += 1
        if kind == 'spec':
            ok = g.startswith('spec ') and json.loads(g[5:] or '{}') == json.loads(w)
        else:
            ok = g == w
        if not ok:
            fails.append('line %d: got %r, want %r' % (i + 1, g[:300], (w if kind == 'text' else 'spec ' + w)[:300]))
            if len(fails) >= 8:
                break
    if len(got) != len(want):
        fails.append('%d lines, not %d' % (len(got), len(want)))
    if fails:
        print('chartdata: FAIL')
        for f in fails:
            print('  ' + f)
        sys.exit(1)
    print('chartdata: %d lines as chartdata.py has them' % checks)


main()
