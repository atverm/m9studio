"""oracle.py FILE.md prints FILE.md as src/Markdown.m9's contract shows it,
from markdown-it-py's CommonMark parse: the lines, each after a "|", then
"spans:" and a line "row col len ink" for each run of one ink in a line.
The parse is markdown-it's; only the showing is written here, by the
contract in Markdown.m9's definition.  Run with python3 -I."""

import sys
from markdown_it import MarkdownIt

BAR, DOT, RULE = "\u2502", "\u2022", "\u2500"


class Out:
    def __init__(self):
        self.lines = []          # each a list of (char, ink)
        self.pre = []            # [first, rest, ink, fresh]
        self.cur = []

    def put(self, text, ink):
        for c in text:
            if c == "\n":
                self.end()
            else:
                self.cur.append((c, ink))

    def end(self):
        line = []
        for p in self.pre:
            s = p[0] if p[3] else p[1]
            for c in s:
                line.append((c, "Plain" if c == " " else p[2]))
        if not self.cur:
            while line and line[-1][0] == " ":
                line.pop()
        line += self.cur
        self.lines.append(line)
        for p in self.pre:
            p[3] = False
        self.cur = []


def inline(out, tok, base, end=True):
    stack = [base]
    links = []                   # [href, text said, autolink]
    for t in tok.children or []:
        ink = stack[-1]
        if t.type == "text" or t.type == "html_inline":
            out.put(t.content, ink)
            for l in links:
                l[1] += t.content
        elif t.type in ("softbreak", "hardbreak"):
            out.put("\n", ink)
        elif t.type == "code_inline":
            out.put(t.content, "Code")
            for l in links:
                l[1] += t.content
        elif t.type == "em_open":
            stack.append("Emphasis")
        elif t.type == "strong_open":
            stack.append("Strong")
        elif t.type in ("em_close", "strong_close"):
            stack.pop()
        elif t.type == "link_open":
            stack.append("Link")
            links.append([t.attrGet("href"), "", t.markup == "autolink"])
        elif t.type == "link_close":
            stack.pop()
            href, said, auto = links.pop()
            if not auto and href != said:
                out.put(" (" + href + ")", "Plain")
        elif t.type == "image":
            sub = type("T", (), {"children": t.children})
            mark = len(out.cur)
            inline(out, sub, "Link", end=False)
            said = "".join(c for c, _ in out.cur[mark:])
            src = t.attrGet("src")
            if src != said:
                out.put(" (" + src + ")", "Plain")
        else:
            raise SystemExit("oracle: no rule for " + t.type)
    if end:
        out.end()


def blocks(out, toks, i, stop, tight):
    first = True
    while i < len(toks) and toks[i].type != stop:
        t = toks[i]
        if not first and not tight:
            out.end()
        first = False
        if t.type == "paragraph_open":
            inline(out, toks[i + 1], "Plain")
            i += 3
        elif t.type == "heading_open":
            inline(out, toks[i + 1], "Heading")
            i += 3
        elif t.type in ("fence", "code_block"):
            for l in t.content.split("\n")[:-1]:
                out.put(l, "Code")
                out.end()
            i += 1
        elif t.type == "hr":
            out.put(RULE * 16, "Quote")
            out.end()
            i += 1
        elif t.type == "html_block":
            for l in t.content.split("\n")[:-1]:
                out.put(l, "Plain")
                out.end()
            i += 1
        elif t.type == "blockquote_open":
            out.pre.append([BAR + " ", BAR + " ", "Quote", True])
            i = blocks(out, toks, i + 1, "blockquote_close", False) + 1
            out.pre.pop()
        elif t.type in ("bullet_list_open", "ordered_list_open"):
            close = t.type.replace("_open", "_close")
            # tight when its items' own paragraphs are hidden
            j, depth, loose = i + 1, 0, False
            while not (toks[j].type == close and depth == 0):
                if toks[j].type in ("bullet_list_open", "ordered_list_open"):
                    depth += 1
                elif toks[j].type in ("bullet_list_close", "ordered_list_close"):
                    depth -= 1
                elif toks[j].type == "paragraph_open" and depth == 0 and not toks[j].hidden:
                    loose = True
                j += 1
            start = int(t.attrGet("start") or 1)
            n = 0
            i += 1
            while toks[i].type == "list_item_open":
                if n > 0 and loose:
                    out.end()
                if t.type == "bullet_list_open":
                    marker = DOT + " "
                else:
                    marker = str(start + n) + toks[i].markup + " "
                out.pre.append([marker, " " * len(marker), "Plain", True])
                if toks[i + 1].type == "list_item_close":
                    out.end()
                    i += 2
                else:
                    i = blocks(out, toks, i + 1, "list_item_close", not loose) + 1
                out.pre.pop()
                n += 1
            i += 1
        else:
            raise SystemExit("oracle: no rule for " + t.type)
    return i


def main():
    text = open(sys.argv[1], encoding="utf-8").read()
    out = Out()
    blocks(out, MarkdownIt("commonmark").parse(text), 0, None, False)
    for line in out.lines:
        print("|" + "".join(c for c, _ in line))
    print("spans:")
    for r, line in enumerate(out.lines, 1):
        k = 0
        while k < len(line):
            if line[k][1] == "Plain":
                k += 1
                continue
            at = k
            while k < len(line) and line[k][1] == line[at][1]:
                k += 1
            print(r, at + 1, k - at, line[at][1])


main()
