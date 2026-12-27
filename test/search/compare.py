"""compare.py EXPECTED GOT CASES: each answer of SearchRun against Python's,
by parsed JSON value; prints the first differences and the counts."""
import json
import sys

exp = [json.loads(x) for x in open(sys.argv[1], encoding="utf-8") if x.strip()]
got = [json.loads(x) for x in open(sys.argv[2], encoding="utf-8") if x.strip()]
cases = [json.loads(x) for x in open(sys.argv[3], encoding="utf-8") if x.strip()]
bad = [i for i in range(min(len(exp), len(got))) if exp[i] != got[i]]
for i in bad[:8]:
    c = cases[i]
    print(f"search: case {i + 1}: {json.dumps(c, ensure_ascii=False)}")
    print(f"  Python: {json.dumps(exp[i], ensure_ascii=False)}")
    print(f"  Search: {json.dumps(got[i], ensure_ascii=False)}")
kinds = {}
for a in exp:
    kinds[a[0]] = kinds.get(a[0], 0) + 1
if len(exp) != len(got):
    print(f"search: FAIL: {len(got)} answers for {len(exp)} cases")
    sys.exit(1)
if bad:
    print(f"search: FAIL: {len(bad)} of {len(exp)} answers differ from Python's")
    sys.exit(1)
print("search: %d answers as Python's (%s)" % (len(exp), ", ".join(f"{k} {v}" for k, v in sorted(kinds.items()))))
