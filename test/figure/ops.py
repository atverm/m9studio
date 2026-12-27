"""ops.py OPS OUT: the oracle of test/figure.sh.

It does each operation of OPS on a figure spec with Python's json, as
dicts and lists, and compares the spec after each with the line FigureOps
printed for it in OUT, by parsed value and by member order.  A refused
operation must be refused on both sides (the reason is FigureOps' own and
is not compared) and must leave the spec as it was.

The rules it holds Figure to (src/Figure.m9):
  put makes the objects on the way, never a list item; a value that is no
    JSON is refused; a step below a value that is no object is refused;
  drop takes the member away, and an object or list that is left empty
    goes too, up the path; dropping what is not there changes nothing;
  add appends {"Name": N, "Kind": K} to Series;
  swap exchanges two series; one that is not there is refused;
  get answers the text (else -), the number (else -1), the truth value
    (else FALSE), and whether there is a value;
  an overlay (mark, delta, fresh) is the spec's shape with Series an
    object by Name and null for what was taken away: delta is what changed
    since mark, merged into the overlay (its members win, objects merged);
    fresh lays the overlay on a new spec (null takes away, a series by its
    Name, one the spec lacks added when the overlay has it whole, with Kind).
"""
import copy
import json
import re
import sys


class Bad(Exception):
    pass


def steps(path):
    out = []
    for part in path.split('.'):
        m = re.fullmatch(r'([^\[\]]+)\[(.*)\]', part)
        if m:
            if not re.fullmatch(r'[0-9]+', m.group(2)):
                raise Bad(path)
            out.append((m.group(1), int(m.group(2))))
        elif '[' in part or ']' in part:
            raise Bad(path)
        else:
            out.append((part, None))
    return out


def change(node, st, value, drop):
    """node changed in place; answers whether node is now empty"""
    if not isinstance(node, dict):
        raise Bad('no object')
    (name, index), rest = st[0], st[1:]
    if name not in node:
        if drop:
            return len(node) == 0
        if index is not None:
            raise Bad('no item')
        node[name] = {}
    if index is None:
        if not rest:
            if drop:
                del node[name]
            else:
                node[name] = value
        else:
            if change(node[name], rest, value, drop):
                del node[name]
    else:
        arr = node[name]
        if not isinstance(arr, list):
            raise Bad('no list')
        if index >= len(arr):
            raise Bad('no item')
        if not rest:
            if drop:
                del arr[index]
            else:
                arr[index] = value
        elif change(arr[index], rest, value, drop):
            # an item left empty goes, as an empty object member does
            del arr[index]
        if not arr:
            del node[name]
    return len(node) == 0


def text(v):
    return v if isinstance(v, str) else None


def get(spec, path):
    try:
        st = steps(path)
    except Bad:
        return '-', -1, False, False
    node = spec
    for name, index in st:
        if not isinstance(node, dict) or name not in node:
            return '-', -1, False, False
        node = node[name]
        if index is not None:
            if not isinstance(node, list) or index >= len(node):
                return '-', -1, False, False
            node = node[index]
    s = node if isinstance(node, str) else '-'
    n = node if isinstance(node, (int, float)) and not isinstance(node, bool) else -1
    b = node if isinstance(node, bool) else False
    return s, n, b, True


def short(x):
    """Fmt.Short of a number: the shortest text that reads back, as
    Python's repr of a float (12.0, -1.0, 0.1)"""
    return repr(float(x))


def apply(spec, line):
    op, _, rest = line.partition(' ')
    if op in ('put', 'str'):
        path, _, val = rest.partition(' ')
        if op == 'put':
            try:
                value = json.loads(val)
            except ValueError:
                raise Bad(path)
        else:
            value = val
        change(spec, steps(path), value, False)
    elif op == 'drop':
        change(spec, steps(rest), None, True)
    elif op == 'add':
        name, _, kind = rest.partition(' ')
        spec.setdefault('Series', []).append({'Name': name, 'Kind': kind})
    elif op == 'swap':
        i, j = (int(t) for t in rest.split())
        s = spec.get('Series', [])
        if not (0 <= i < len(s) and 0 <= j < len(s)):
            raise Bad('Series')
        s[i], s[j] = s[j], s[i]
    else:
        raise SystemExit('ops.py: no operation ' + op)


def delta(a, b):
    out = {}
    for k, v in b.items():
        if k in a:
            if k == 'Series' and isinstance(a[k], list) and isinstance(v, list):
                t = series_delta(a[k], v)
            elif isinstance(a[k], dict) and isinstance(v, dict):
                t = delta(a[k], v)
            elif json.dumps(a[k], separators=(',', ':')) != json.dumps(v, separators=(',', ':')):
                t = v
            else:
                t = None
            if t is not None and t != {}:
                out[k] = t
        else:
            out[k] = v
    for k in a:
        if k not in b:
            out[k] = 'NULL'
    return out


def by_name(arr):
    return {x.get('Name', ''): x for x in arr}


def series_delta(a, b):
    out = {}
    na = by_name(a)
    for it in b:
        n = it.get('Name', '')
        t = delta(na[n], it) if n in na else it
        if t != {}:
            out[n] = t
    nb = by_name(b)
    for it in a:
        if it.get('Name', '') not in nb:
            out[it.get('Name', '')] = 'NULL'
    return out


def merged(o, m):
    out = {}
    for k, v in o.items():
        if k in m:
            out[k] = merged(v, m[k]) if isinstance(v, dict) and isinstance(m[k], dict) else m[k]
        else:
            out[k] = v
    for k, v in m.items():
        if k not in o:
            out[k] = v
    return out


def plain(v):
    if isinstance(v, dict):
        return {k: plain(x) for k, x in v.items() if x != 'NULL'}
    return v


def laid(s, o):
    out = {}
    for k, v in s.items():
        if k in o:
            m = o[k]
            if m == 'NULL':
                continue
            if k == 'Series' and isinstance(v, list) and isinstance(m, dict):
                out[k] = laid_series(v, m)
            elif isinstance(v, dict) and isinstance(m, dict):
                out[k] = laid(v, m)
            else:
                out[k] = plain(m)
        else:
            out[k] = v
    for k, m in o.items():
        if k not in s and m != 'NULL':
            out[k] = laid_series([], m) if k == 'Series' and isinstance(m, dict) else plain(m)
    return out


def laid_series(arr, o):
    out = []
    for it in arr:
        n = it.get('Name', '')
        if n in o:
            if o[n] == 'NULL':
                continue
            if isinstance(o[n], dict):
                it = laid(it, o[n])
        out.append(it)
    names = {x.get('Name', '') for x in arr}
    for n, m in o.items():
        if n not in names and isinstance(m, dict) and 'Kind' in m:
            out.append(plain(m))
    return out


def nulls(v):
    """the overlay as JSON has it: 'NULL' is null"""
    if v == 'NULL':
        return None
    if isinstance(v, dict):
        return {k: nulls(x) for k, x in v.items()}
    return v


def denull(v):
    if v is None:
        return 'NULL'
    if isinstance(v, dict):
        return {k: denull(x) for k, x in v.items()}
    if isinstance(v, list):
        return [denull(x) for x in v]
    return v


def pairs(v):
    """v with every object as its list of members, so order compares"""
    if isinstance(v, dict):
        return [[k, pairs(x)] for k, x in v.items()]
    if isinstance(v, list):
        return [pairs(x) for x in v]
    return v


def main():
    ops = [l for l in open(sys.argv[1], encoding='utf-8').read().split('\n')
           if l and not l.startswith('#')]
    out = open(sys.argv[2], encoding='utf-8').read().split('\n')
    if out and out[-1] == '':
        out.pop()
    spec = {}
    marked = {}
    overlay = {}
    at = 0
    checks = refused = 0
    fail = []

    def take():
        nonlocal at
        if at >= len(out):
            fail.append('FigureOps printed too few lines')
            return ''
        at += 1
        return out[at - 1]

    for line in ops:
        op = line.split(' ')[0]
        if op == 'mark':
            marked = copy.deepcopy(spec)
            got = take()
            checks += 1
            if got != 'mark':
                fail.append('mark: Figure says %r' % got)
            continue
        if op == 'delta':
            d = delta(marked, spec)
            overlay = merged(overlay, d)
            for word, want in (('delta ', d), ('overlay ', overlay)):
                got = take()
                checks += 1
                if not got.startswith(word):
                    fail.append('%s: Figure printed %r' % (line, got))
                    continue
                if pairs(denull(json.loads(got[len(word):]))) != pairs(want):
                    fail.append('%s: Figure %s\n  json   %s' % (line, got, json.dumps(nulls(want), ensure_ascii=False)))
            continue
        if op == 'fresh':
            spec = laid(json.loads(line[6:]), overlay)
            got = take()
            checks += 1
            if pairs(json.loads(got)) != pairs(spec):
                fail.append('%s:\n  Figure %s\n  json   %s' % (line, got, json.dumps(spec, ensure_ascii=False)))
            continue
        if op == 'get':
            path = line[4:]
            s, n, b, has = get(spec, path)
            want = 'got %s %s %s %s' % (s, short(n), 'TRUE' if b else 'FALSE', 'TRUE' if has else 'FALSE')
            got = take()
            checks += 1
            if got != want:
                fail.append('%s: Figure says %r, json %r' % (line, got, want))
            continue
        before = copy.deepcopy(spec)
        bad = False
        try:
            apply(spec, line)
        except Bad:
            bad = True
            spec = before
        got = take()
        if got.startswith('bad '):
            refused += 1
            if not bad:
                fail.append('%s: Figure refused it (%s), json did not' % (line, got))
            got = take()
        elif bad:
            fail.append('%s: json refused it, Figure did not' % line)
        try:
            mine = json.loads(got) if got else {}
        except ValueError:
            fail.append('%s: Figure printed no JSON: %r' % (line, got))
            continue
        checks += 1
        if pairs(mine) != pairs(spec):
            fail.append('%s:\n  Figure %s\n  json   %s' % (line, got, json.dumps(spec, ensure_ascii=False)))
    if at != len(out):
        fail.append('FigureOps printed %d lines more' % (len(out) - at))
    if fail:
        print('figure: FAIL')
        for f in fail:
            print('  ' + f)
        sys.exit(1)
    print('figure: %d operations, %d specs and values as json has them, %d refused on both sides'
          % (len(ops), checks, refused))


main()
