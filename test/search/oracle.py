"""oracle.py DIR: the cases for src/Search.m9 and what Python finds.

Writes DIR/cases.jsonl (one case a line) and DIR/expected.jsonl (one
answer a line), from written cases and from random ones of a fixed seed.
The answers are Python's own: re for a regular expression (with re.ASCII
and re.MULTILINE, as M9's Regex), a scan character by character for
plain text, and match.expand for what replaces a group.  The rules that
are the editor's, not re's, are written here from Search.m9's
definition, not from its code: whole word is no \\w (Unicode) just
before or after; Next skips an empty match where the last ended when
`moved'; Previous is the last match that begins before `before'.

Offsets in the files are BYTES of the UTF-8 text, as the editor's; here
they are characters, and converted at the edge.
"""
import json
import random
import re
import sys

WORD = re.compile(r"\w")      # Unicode, as Search's \w under the flag u


def isword(ch):
    return ch != "" and WORD.fullmatch(ch) is not None


def bytes_at(text, i):
    return len(text[:i].encode())


def chars_at(text, b):
    return len(text.encode()[:b].decode())


def unescape(s):
    """Extended text: \\n \\r \\t \\0 \\\\ \\xHH \\uHHHH, as Notepad++."""
    out, i = [], 0
    while i < len(s):
        if s[i] == "\\" and i + 1 < len(s):
            c = s[i + 1]
            simple = {"n": "\n", "r": "\r", "t": "\t", "0": "\0", "\\": "\\"}
            if c in simple:
                out.append(simple[c]); i += 2; continue
            if c in "xu":
                n = 2 if c == "x" else 4
                h = s[i + 2:i + 2 + n]
                if len(h) < n or any(d not in "0123456789abcdefABCDEF" for d in h):
                    raise ValueError("bad hex")
                out.append(chr(int(h, 16))); i += 2 + n; continue
            out.append(s[i:i + 2]); i += 2; continue
        out.append(s[i]); i += 1
    return "".join(out)


class Finder:
    """the matches of one case, as Search.m9 defines them"""

    def __init__(self, c):
        self.c = c
        self.text = c["text"]
        mode = c["mode"]
        if mode == 2:
            flags = re.ASCII | re.MULTILINE
            if not c["case"]:
                flags |= re.IGNORECASE
            if c["dot"]:
                flags |= re.DOTALL
            self.rx = re.compile(c["what"], flags)
            self.lit = None
        else:
            self.rx = None
            self.lit = unescape(c["what"]) if mode == 1 else c["what"]

    def same(self, t, w):
        if t == w:
            return True
        if self.c["case"]:
            return False
        lo, up = w.lower(), w.upper()
        return (len(lo) == 1 and len(up) == 1 and lo != up and t in (lo, up))

    def search(self, k):
        """the first match at or after character k: (at, past) or None"""
        if self.rx is not None:
            m = self.rx.search(self.text, k)
            return (m.start(), m.end()) if m else None
        L = len(self.lit)
        for i in range(k, len(self.text) - L + 1):
            if all(self.same(self.text[i + j], self.lit[j]) for j in range(L)):
                return (i, i + L)
        return None

    def stands(self, at, past):
        if not self.c["word"]:
            return True
        before = self.text[at - 1] if at > 0 else ""
        after = self.text[past] if past < len(self.text) else ""
        return not isword(before) and not isword(after)

    def first(self, k, upto, moved):
        start = k
        while k <= len(self.text):
            p = self.search(k)
            if p is None:
                return None
            at, past = p
            if at > upto:
                return None
            if (moved and at == start and past == start) or not self.stands(at, past):
                if at >= len(self.text):
                    return None
                k = at + 1
            else:
                return p
        return None

    def next(self, frm, moved, wrap):
        p = self.first(frm, len(self.text), moved)
        if p is None and wrap:
            p = self.first(0, frm, False)
        return p

    def previous(self, before, wrap):
        found, k = None, 0
        while True:
            q = self.first(k, len(self.text), False)
            if q is None or q[0] >= before:
                break
            found = q
            if q[0] >= len(self.text):
                break
            k = q[0] + 1
        if found is not None or not wrap:
            return found
        k = 0
        while True:
            q = self.first(k, len(self.text), False)
            if q is None:
                break
            found = q
            if q[0] >= len(self.text):
                break
            k = q[0] + 1
        return found

    def all(self):
        """finditer's matches, or the plain text's, left to right"""
        if self.rx is not None:
            return [(m.start(), m.end(), m) for m in self.rx.finditer(self.text)]
        out, k, L = [], 0, len(self.lit)
        while True:
            p = self.search(k)
            if p is None:
                return out
            out.append((p[0], p[1], None))
            k = p[1] if L > 0 else p[0] + 1

    def replacing(self, m, by):
        mode = self.c["mode"]
        if mode == 0:
            return by
        if mode == 1:
            return unescape(by)
        return m.expand(by)

    def replace_all(self, lo, hi, by):
        out, kept, n = [], 0, 0
        for at, past, m in self.all():
            if at >= lo and past <= hi and self.stands(at, past):
                out.append(self.text[kept:at])
                out.append(self.replacing(m, by))
                kept, n = past, n + 1
        out.append(self.text[kept:])
        return n, "".join(out)


def answer(c):
    text = c["text"]
    try:
        f = Finder(c)
        op = c["op"]
        if op == "next":
            p = f.next(chars_at(text, c["from"]), c["moved"], c["wrap"])
        elif op == "prev":
            p = f.previous(chars_at(text, c["from"]), c["wrap"])
        elif op == "all":
            n, t = f.replace_all(chars_at(text, c["lo"]), chars_at(text, c["hi"]), c["by"])
            return ["all", n, t]
        elif op == "rep":
            p = f.next(0, False, False)
            if p is None:
                return ["none"]
            m = f.rx.match(text, p[0]) if f.rx is not None else None
            return ["rep", f.replacing(m, c["by"])]
        if p is None:
            return ["none"]
        return [op, bytes_at(text, p[0]), bytes_at(text, p[1])]
    except (re.error, ValueError, IndexError):
        return ["error"]


TEXTS = [
    "foo bar foobar Foo FOO fooé éfoo foo_ _foo foo1\nfoo\n",
    "line one\nline two\n\nline four",
    "été Été ÉTÉ ete straße STRASSE Σσς ü Ü\n",
    "a1 b22 c333 🙂x 🙂 x🙂\ttab\there\n",
    "(a+b)*[c] {d} $e ^f |g| \\h. a.b a\nb",
    "",
    "x",
    "aaa aa a\n\naaaa",
]

WRITTEN = [
    # (mode, what, case, word, dot)
    (0, "foo", True, False, False), (0, "foo", False, False, False), (0, "foo", False, True, False),
    (0, "é", False, False, False), (0, "ÉTÉ", False, True, False), (0, "σ", False, False, False),
    (0, "a.b", True, False, False), (0, "(a+b)", True, False, False), (0, "🙂", True, False, False),
    (0, "ß", False, False, False), (0, "aa", True, False, False), (0, "\\h", True, False, False),
    (1, "\\n", True, False, False), (1, "\\t", True, False, False), (1, "foo\\nfoo", False, False, False),
    (1, "\\x41", False, False, False), (1, "\\u00e9", False, False, False), (1, "\\xZZ", True, False, False),
    (1, "a\\\\h", True, False, False), (1, "\\q", True, False, False),
    (2, "foo", True, False, False), (2, "FOO", False, False, False), (2, r"\bfoo\b", True, False, False),
    (2, r"f(o+)", True, False, False), (2, r"(?P<w>\w+)", True, False, False), (2, r"x*", True, False, False),
    (2, r"^", True, False, False), (2, r"$", True, False, False), (2, r"^line", True, False, False),
    (2, r".", True, False, True), (2, r"a.b", True, False, True), (2, r"a.b", True, False, False),
    (2, r"\d+", True, True, False), (2, r"a|b", True, False, False), (2, r"(a)|(b)", True, False, False),
    (2, r"[", True, False, False), (2, r"(", True, False, False), (2, r"\w+", True, True, False),
    (2, r"é", False, False, False), (2, r"\s+", True, False, False), (2, r"a*?", True, False, False),
]

BYS = ["X", "", r"\1", r"\g<0>", r"<\g<0>>", r"\g<w>", r"[\2]", r"\n", r"\\", r"\q", r"\.", r"\101",
       r"\g<9>", r"\0", "é🙂", r"\t\x41"]


def cases():
    out = []
    # the written ones: every text, every op on a few places
    for text in TEXTS:
        nb = len(text.encode())
        cuts = sorted({0, len(text) // 3, len(text) // 2, len(text)})
        for mode, what, case, word, dot in WRITTEN:
            base = dict(text=text, what=what, mode=mode, case=case, word=word, dot=dot)
            for k in cuts:
                b = bytes_at(text, k)
                for moved in (False, True):
                    out.append(dict(base, op="next", **{"from": b}, moved=moved, wrap=False))
                out.append(dict(base, op="next", **{"from": b}, moved=True, wrap=True))
                out.append(dict(base, op="prev", **{"from": b}, moved=False, wrap=k == cuts[len(cuts) // 2]))
            for by in BYS:
                out.append(dict(base, op="all", lo=0, hi=nb, by=by))
                out.append(dict(base, op="rep", by=by))
            out.append(dict(base, op="all", lo=bytes_at(text, cuts[len(cuts) // 2]), hi=bytes_at(text, cuts[-1]), by="#"))
    # random ones, of a fixed seed
    rnd = random.Random(20261227)
    alphabet = list("abxyz _01\n") + ["é", "É", "ß", "σ", "Σ", "🙂", "."]
    pats = [r"a", r"ab", r"x+", r"[ab]", r"\w+", r"\b\w", r"z*", r"(a)(b)?", r"^\w", r"\w$", r"é+", r".b",
            r"(?i:x)", r"\d", r"[^a ]+"]
    for _ in range(1500):
        text = "".join(rnd.choice(alphabet) for _ in range(rnd.randint(0, 24)))
        mode = rnd.choice([0, 0, 1, 2, 2, 2])
        if mode == 2:
            what = rnd.choice(pats)
        else:
            what = "".join(rnd.choice(alphabet[:-1]) for _ in range(rnd.randint(1, 3)))
            if mode == 1 and rnd.random() < 0.3:
                what += rnd.choice([r"\n", r"\t", r"\x61"])
        base = dict(text=text, what=what, mode=mode, case=rnd.random() < 0.5, word=rnd.random() < 0.3,
                    dot=rnd.random() < 0.3)
        k = rnd.randint(0, len(text))
        op = rnd.choice(["next", "next", "prev", "all", "rep"])
        if op in ("next", "prev"):
            out.append(dict(base, op=op, **{"from": bytes_at(text, k)}, moved=rnd.random() < 0.5,
                            wrap=rnd.random() < 0.5))
        elif op == "all":
            lo = rnd.randint(0, len(text)); hi = rnd.randint(lo, len(text))
            out.append(dict(base, op="all", lo=bytes_at(text, lo), hi=bytes_at(text, hi),
                            by=rnd.choice(BYS[:8])))
        else:
            out.append(dict(base, op="rep", by=rnd.choice(BYS)))
    return out


def main():
    d = sys.argv[1]
    cs = cases()
    with open(f"{d}/cases.jsonl", "w", encoding="utf-8") as fc, open(f"{d}/expected.jsonl", "w", encoding="utf-8") as fe:
        for c in cs:
            fc.write(json.dumps(c, ensure_ascii=False) + "\n")
            fe.write(json.dumps(answer(c), ensure_ascii=False) + "\n")
    print(f"oracle: {len(cs)} cases, Python {sys.version.split()[0]}")


main()
