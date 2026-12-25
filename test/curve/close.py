"""close.py WANT.json GOT.lines [TOLERANCE]

Holds the lines CurveLines prints (examples/Curve/CurveLines.m9) to a
reference the demo's gate/ref.py wrote with numpy, pandas and NOAA's
ccg_filter (gate/golden/ref in the demo).  Numbers within TOLERANCE
(default 0.001, the demo's own: two sound Fourier filters differ in
the last digits), everything else exactly: the station, the flag, the
counts, the lengths, the times, and where a null is.  Prints one line a
difference, then a summary; exit 0 only when nothing differs.
"""
import json
import math
import sys


def main():
    want = json.load(open(sys.argv[1]))
    tol = float(sys.argv[3]) if len(sys.argv) > 3 else 0.001
    got = {"daily": [], "monthly": [], "curve": [], "fit": None, "head": None}
    for line in open(sys.argv[2], encoding="utf-8"):
        f = line.split()
        if not f:
            continue
        if f[0] == "station":
            got["head"] = f
        elif f[0] in ("daily", "monthly", "curve"):
            got[f[0]].append(f[1:])
        elif f[0] == "fit":
            got["fit"] = f[1:]
    bad = []
    worst = 0.0

    def num(where, w, g):
        nonlocal worst
        if w is None or g == "null":
            if not (w is None and g == "null"):
                bad.append(f"{where}: want {w}, got {g}")
            return
        d = abs(float(g) - w)
        worst = max(worst, d)
        if not d <= tol:
            bad.append(f"{where}: want {w}, got {g}")

    def exact(where, w, g):
        if str(w) != g:
            bad.append(f"{where}: want {w}, got {g}")

    h = got["head"]
    if h is None or len(h) != 6:
        bad.append("no station line")
    else:
        exact("station", want["station"], h[1])
        exact("good", int(want["good"]), h[3])
        exact("kept", want["kept"], h[5])

    def rows(name, w, cols, kinds):
        g = got[name]
        if len(g) != len(w[cols[0]]):
            bad.append(f"{name}: want {len(w[cols[0]])} rows, got {len(g)}")
            return
        for i, row in enumerate(g):
            if len(row) != len(cols):
                bad.append(f"{name} {i}: {len(row)} values")
                continue
            for c, k, v in zip(cols, kinds, row):
                (exact if k == "x" else num)(f"{name} {i} {c}", w[c][i], v)

    rows("daily", want["daily"], ["t", "mean"], "xn")
    rows("monthly", want["monthly"], ["t", "mean", "n"], "xnx")
    fit = want["fit"]
    if fit is None:
        if got["fit"] != ["none"]:
            bad.append(f"fit: want none, got {got['fit']}")
    elif got["fit"] is None or len(got["fit"]) != 4:
        bad.append(f"fit: want four numbers, got {got['fit']}")
    else:
        for c, v in zip(["years", "per_year", "total", "amplitude"], got["fit"]):
            num(f"fit {c}", fit[c], v)
        rows("curve", fit, ["t", "smooth", "trend"], "xnn")
    for b in bad[:20]:
        print(b)
    n = sum(len(got[k]) for k in ("daily", "monthly", "curve"))
    if bad:
        print(f"differ: {len(bad)} differences in {n} rows")
        return 1
    print(f"same: {n} rows within {tol}, the largest difference {worst:.2e}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
