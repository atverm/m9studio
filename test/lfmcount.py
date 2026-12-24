#!/usr/bin/env python3
"""lfmcount.py LFM DIR holds an import to the file it was made of.

It reads the .lfm with a parser of its own, which shares nothing with
src/Lfm.m9, and the form and the report as text, and asks:

  - every component is in the form or in the report;
  - every property is accounted for: those in the report's Lost and Say
    nothing are in the file, as often, and the numbers add up;
  - what is not in the report is in the form, with the value it had:
    Left, Top, Width, Height, Align, Caption, Text and the events.
"""
import collections, re, sys

TOKEN = re.compile(r"\s+|((?:'(?:[^'\n]|'')*'|#\d+)+)|([\w.\u0080-\uffff]+)|(.)")

# an & marks a key in these, and && is one &
Marked = ('Label', 'Button', 'CheckBox', 'RadioButton', 'GroupBox', 'RadioGroup', 'MenuItem', 'Action', 'ToolButton')

def tokens(text):
    out, at = [], 0
    while at < len(text):
        m = TOKEN.match(text, at)
        at = m.end()
        if m[1] or m[2] or m[3]:
            out.append((m[1] or m[2] or m[3], 's' if m[1] else 'w' if m[2] else 'p'))
    return out

def said(s):
    r = ''.join(p[1:-1].replace("''", "'") if p[0] == "'" else chr(int(p[1:]))
                for p in re.findall(r"'(?:[^']|'')*'|#\d+", s))
    return r.replace('\r', '')

class Reader:
    def __init__(self, text):
        self.t, self.i, self.nodes = tokens(text), 0, []
        self.object(None)
    def object(self, parent):
        self.i += 1
        name = self.t[self.i][0] ; self.i += 1
        cls = name
        if self.t[self.i][0] == ':':
            cls = self.t[self.i + 1][0] ; self.i += 2
        else: name = ''
        if self.t[self.i][0] == '[': self.i += 3
        node = dict(name=name, cls=cls, parent=parent, props=[])
        self.nodes.append(node)
        while self.t[self.i][0].lower() != 'end':
            if self.t[self.i][0].lower() in ('object', 'inherited', 'inline') and self.t[self.i + 1][0] != '=':
                self.object(node)
            else:
                prop = self.t[self.i][0] ; self.i += 2
                node['props'].append((prop, self.value()))
        self.i += 1
    def value(self):
        w, k = self.t[self.i]
        shut = {'(': ')', '[': ']', '<': '>', '{': '}'}.get(w) if k == 'p' else None
        if shut:
            depth, from_ = 0, self.i
            while True:
                x, k = self.t[self.i]
                if k == 'p' and x == w: depth += 1
                if k == 'p' and x == shut: depth -= 1
                self.i += 1
                if depth == 0: return ('many', [y[0] for y in self.t[from_ + 1:self.i - 1]])
        if w in '+-' and k == 'p':
            self.i += 1 ; w += self.t[self.i][0]
        self.i += 1
        # 1.5E-3, and 'a long' + 'string'
        while self.i + 1 < len(self.t) and self.t[self.i][0] in '+-' and self.t[self.i][1] == 'p':
            w += (self.t[self.i][0] if k != 's' else '') + self.t[self.i + 1][0] ; self.i += 2
        return (k, w)

def form(text):
    """name -> (class, {property: value}) of an m9 form file with a property a line"""
    out, stack = {}, []
    for line in text.split('\n'):
        s = line.strip()
        m = re.match(r"([\w.]+) = (.*)$", s)
        if m: out[stack[-1]][1][m[1]] = m[2] ; continue
        m = re.match(r"(\w+) (\w+)$", s)
        if m: stack.append(m[2]) ; out[m[2]] = (m[1], {})
        elif s == 'end': stack.pop()
    return out

def plain(value):
    """what an M9 string expression says"""
    return ''.join('\n' if p == '0AC' else p[1:-1] for p in re.findall(r"'[^']*'|\"[^\"]*\"|0AC", value))

def main(lfm, folder):
    import glob, os
    raw = open(lfm, 'rb').read()
    try: text = raw.decode()
    except UnicodeDecodeError: text = raw.decode('latin-1')
    nodes = Reader(text).nodes
    report = open(glob.glob(folder + '/*.import.txt')[0], encoding='utf8').read()
    it = form(open(glob.glob(folder + '/*.form')[0], encoding='utf8').read())
    wrong = []
    head = re.search(r'^(\d+) components?: (\d+) here, (\d+) left out\.\n'
                     r'(\d+) propert(?:y|ies): (\d+) brought over, (\d+) that say nothing here, (\d+) lost\.', report, re.M)
    n = [int(x) for x in head.groups()]
    parts = {p.split('\n')[0]: p.split('\n')[1:] for p in report.split('\n\n')[2:]}
    def part(start): return next((v for k, v in parts.items() if k.startswith(start)), [])
    total = sum(len(x['props']) for x in nodes)
    if n[0] != len(nodes) or n[1] + n[2] != n[0]: wrong.append(f'{len(nodes)} components, and the report has {n[:3]}')
    if n[3] != total or n[4] + n[5] + n[6] != total: wrong.append(f'{total} properties, and the report has {n[3:]}')

    label = lambda x: x['name'] or 'a ' + x['cls']
    out = re.findall(r'^  (.*?): (\S+) +left out, with (\d+) ', '\n'.join(part('Components')), re.M)
    left = collections.Counter((a.split(' in line')[0], b, int(c)) for a, b, c in out)
    names = collections.defaultdict(list)
    for a, b in re.findall(r'^  (\w+) +(\w+)$', '\n'.join(part('Names')), re.M): names[a].append(b)
    seen = set()
    lost = collections.Counter(re.findall(r'^  (.*?)\.([\w.]+) = ', '\n'.join(part('Lost')), re.M))
    altered = set(re.findall(r'^  (.*?)\.([\w.]+) = ', '\n'.join(part('Brought')), re.M))
    idle = {a.lower(): int(b) for a, b in re.findall(r'^  (\S+) (\d+)$', '\n'.join(part('Say')), re.M)}
    if len(out) != n[2]: wrong.append(f'{len(out)} components are listed as left out, of {n[2]}')
    if sum(idle.values()) != n[5]: wrong.append('what says nothing does not add up')
    if sum(lost.values()) + sum(int(c) for _, _, c in out) != n[6]: wrong.append('the lost do not add up')

    there, brought = collections.Counter(), 0
    for x in nodes:
        key = (label(x), x['cls'], len(x['props']))
        if left[key] > 0: left[key] -= 1 ; continue
        # the first of a name keeps it, when it is one in M9
        name = x['name']
        if names[name] and (name.lower() in seen or not re.fullmatch('[A-Za-z][A-Za-z0-9]*', name) or name not in it): name = names[name].pop(0)
        seen.add(x['name'].lower())
        if x['name'] and name not in it: wrong.append(f"{x['name']} is neither in the form nor in the report") ; continue
        mine = it.get(name, ('', {}))[1]
        given = {p.lower() for p, _ in x['props']}
        for p, (kind, v) in x['props']:
            where = next((k for k in lost if k[1] == p and k[0].split(' in line')[0] == label(x) and lost[k] > 0), None)
            if where: lost[where] -= 1 ; continue
            there[p.lower()] += 1
            if not x['name'] or (label(x), p) in altered or x['cls'] == 'TToolButton': continue
            low, want = p.lower(), None
            if x is nodes[0] and low in ('width', 'height', 'clientwidth', 'clientheight'):
                if low[:6] != 'client' and 'client' + low in given: continue
                low = low.replace('client', '')
                want, p = str(int(v)), 'Client' + low.capitalize()
            elif low in ('left', 'top', 'width', 'height') and 'Width' in {q.capitalize() for q in given} and it[name][0][0:5] not in ('Timer', 'OpenD', 'SaveD', 'MainM', 'Popup', 'Actio', 'MenuI'):
                want, p = str(int(v)), low.capitalize()
            elif low == 'align': want, p = v[2:], 'Align'
            elif low in ('caption', 'text') and kind == 's': want, p = said(v), p.capitalize()
            elif low.startswith('on') and kind == 'w': want = v
            if want is None: continue
            got = mine.get(next((q for q in mine if q.lower() == p.lower()), p), {'Align': 'None', 'Caption': "''", 'Text': "''"}.get(p, '0'))
            if p in ('Caption', 'Text'): got = plain(got)
            if p == 'Caption' and it[name][0] in Marked and got != want:
                want = want.replace('&&', '\1').replace('&', '').replace('\1', '&')
            if got != want: wrong.append(f"{x['name']}.{p} is {want!r} there and {got!r} here")
    for k, v in lost.items():
        if v: wrong.append(f'the report has {k[0]}.{k[1]}, and the file has not')
    for k, v in idle.items():
        if there[k] < v: wrong.append(f'{k} is said {v} times to say nothing, and is there {there[k]} times')
    for w in wrong[:5]: print(f'{lfm}: {w}')
    return total, n[4], n[5], n[6], len(wrong)

if __name__ == '__main__':
    sums, bad = [0] * 5, 0
    pairs = [l.split('\t') for l in open(sys.argv[2])] if sys.argv[1] == '--list' else [sys.argv[1:3]]
    for lfm, folder in pairs:
        try: got = main(lfm, folder.strip())
        except Exception as e: print(f'{lfm}: {type(e).__name__}: {e}') ; bad += 1 ; continue
        sums = [a + b for a, b in zip(sums, got)] ; bad += got[4] > 0
    print(f'lfmcount: {len(pairs)} forms, {sums[0]} properties: {sums[1]} brought, {sums[2]} that say nothing, {sums[3]} lost and listed; {bad} forms wrong')
    sys.exit(bad > 0)
