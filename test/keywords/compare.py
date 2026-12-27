"""compare.py REPORT DUMP holds the IDE's keyword table (DUMP, as
KeywordsDump prints it) to the language report (REPORT, M9-report.md):

  words     the table's keywords are the quoted capitalised terminals of
            the report's grammar (par 10), less INRANGE, which note 2
            there makes an attribute, a plain ident, and with POOL, a
            keyword written where a type is (par 4.3), which no
            production names; and there are as
            many as the report says ("Sixty-three keywords")
  lexer     m9c's lexer takes each for a keyword
  sections  each section named is the number and the start of the title
            of one of the report's headings
  texts     each keyword has a text

Each failure is printed with its kind; the exit status is 1 if any.
"""
import gzip
import re
import sys

report, dump = sys.argv[1], sys.argv[2]
text = (gzip.open(report, "rt", encoding="utf-8") if report.endswith(".gz") else open(report, encoding="utf-8")).read()
bad = []

# the grammar: the first ``` block after the heading of par 10
at = text.index("\n## 10. Grammar")
start = text.index("```", at) + 3
grammar = text[start:text.index("```", start)]
terminals = (set(re.findall(r'"([A-Z]{2,})"', grammar)) - {"INRANGE"}) | {"POOL"}

said = re.search(r"\b(\w+)-(\w+) keywords", text[at:at + 2000])
words = {"one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
         "sixty": 60, "fifty": 50, "seventy": 70}
count = words[said.group(1).lower()] + words[said.group(2).lower()] if said else -1

headings = []
for line in text.splitlines():
    m = re.match(r"#{2,4} (\d+(?:\.\d+)*)\.? (.*)", line)
    if m:
        headings.append((m.group(1), m.group(2)))

table = []
for line in open(dump, encoding="utf-8").read().splitlines():
    parts = line.split("\t")
    if len(parts) != 4:
        bad.append(("dump", line))
        continue
    table.append(parts)

names = [p[0] for p in table]
if len(set(names)) != len(names):
    bad.append(("words", "a keyword twice in the table"))
for w in sorted(terminals - set(names)):
    bad.append(("words", f"{w}: in the report's grammar, not in the table"))
for w in sorted(set(names) - terminals):
    bad.append(("words", f"{w}: in the table, not in the report's grammar"))
if len(names) != count:
    bad.append(("words", f"the report says {count} keywords, the table has {len(names)}"))

for w, lexed, section, length in table:
    if lexed != "keyword":
        bad.append(("lexer", f"{w}: m9c's lexer says {lexed}"))
    m = re.match(r"(\d+(?:\.\d+)*) (.*)", section)
    if not m or not any(n == m.group(1) and t.startswith(m.group(2)) for n, t in headings):
        bad.append(("sections", f"{w}: no heading '{section}' in the report"))
    if int(length) < 10:
        bad.append(("texts", f"{w}: no text"))

for kind, what in bad:
    print(f"keywords: FAIL ({kind}): {what}")
if bad:
    sys.exit(1)
print(f"keywords: {len(names)} keywords, as the report's grammar and count; each a keyword of m9c's lexer, "
      f"each in one of the report's {len(headings)} headings, each with a text")
