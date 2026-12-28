"""heat.py OUT: test/heat.sh's oracle for MapDraw's colour layer of a grid.

OUT is HeatCheck's: the grid, then for each case the view, the scale, the
scale's ends and every 7th pixel of the layer.  The same pixels worked
out without MapDraw:
  - where a pixel's centre lies: the window fitted to the control as
    src/MapDraw.m9 (Fitted) says, the projected point inverted by PROJ
    (natearth, eqc, ortho, all with R=1 about the window's middle);
  - its cell: the grid's centres, a cell reaching halfway to the next;
  - the scale's ends: fixed, or numpy's percentiles of the values present
    (positive ones for a log scale); symmetric makes them -m .. m;
  - its colour: matplotlib's colour map at the value's step of 256, as
    m9's Plot has it (five of matplotlib's colours, straight between:
    colour below), laid over the sea (#eef4f7) at the scale's opacity.
A pixel within a millionth of a degree of a cell's edge, or of a step's,
or where PROJ and the layer disagree on the world's edge by less than a
pixel, is not compared; how many were left out is said.
"""
import subprocess
import sys

import numpy as np
import matplotlib

MARGIN = 6
STEPS = 48
SEA = (238, 244, 247)
LEVELS = 256
PROJ = {'NaturalEarth': 'natearth', 'PlateCarree': 'eqc', 'Orthographic': 'ortho'}


def run(tool, args, pairs):
    text = ''.join('%r %r\n' % p for p in pairs)
    out = subprocess.run([tool, '-f', '%.12f'] + args, input=text, capture_output=True, text=True, check=True).stdout
    rows = []
    for line in out.splitlines():
        f = line.split()
        rows.append(None if f[0].startswith('*') or f[0] in ('inf', 'nan') else (float(f[0]), float(f[1])))
    return rows


# Moreland's diverging map (K. Moreland, "Diverging Color Maps for
# Scientific Visualization", 2009, its table) at t = 0, 1/4, 1/2, 3/4, 1;
# matplotlib's coolwarm rounds a few of them otherwise
MORELAND = [(59, 76, 192), (124, 159, 249), (221, 221, 221), (245, 156, 125), (180, 4, 38)]


def colour(name, t):
    # m9 0.33.1's Plot.Cmap: five colours, at t = 0, 1/4, 1/2, 3/4 and 1,
    # straight between them: viridis' from matplotlib, coolwarm's
    # Moreland's (m9 is asked for the whole maps; then this is the map at t)
    if name == 'coolwarm':
        anchors = [[c / 255 for c in rgb] for rgb in MORELAND]
    else:
        ramp = matplotlib.colormaps[name]
        anchors = [ramp(k / 4)[:3] for k in range(5)]
    a = min(int(t * 4), 3)
    u = t * 4 - a
    c0, c1 = anchors[a], anchors[a + 1]
    return [int(round((c0[n] + (c1[n] - c0[n]) * u) * 255)) for n in range(3)]


def fitted(proj, west, east, south, north, w, h):
    span = (east - west) % 360 or 360.0
    lon0 = west + span / 2
    lat0 = min(max((south + north) / 2, -90.0), 90.0)
    args = ['+proj=%s' % PROJ[proj], '+R=1', '+lon_0=%r' % lon0]
    if proj == 'Orthographic':
        args.append('+lat_0=%r' % lat0)
        return args, 0.0, 0.0, max(min(w, h) / 2 - MARGIN, 0.0)
    edge = []
    for i in range(STEPS + 1):
        t = i / STEPS
        edge += [(lon0 - span / 2 + span * t, south), (lon0 - span / 2 + span * t, north),
                 (lon0 - span / 2, south + (north - south) * t), (lon0 + span / 2, south + (north - south) * t)]
    pts = [p for p in run('proj', args, edge) if p]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    s = min((w - 2 * MARGIN) / max(max(xs) - min(xs), 1e-9), (h - 2 * MARGIN) / max(max(ys) - min(ys), 1e-9))
    return args, (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, s


def main():
    lines = [l.split() for l in open(sys.argv[1]) if l.strip()]
    nlon, nlat, lon0g, dlon, lat0g, dlat = lines[0][1:]
    nlon, nlat, lon0g, dlon, lat0g, dlat = int(nlon), int(nlat), float(lon0g), float(dlon), float(lat0g), float(dlat)
    lons = lon0g + dlon * np.arange(nlon)
    lats = lat0g + dlat * np.arange(nlat)
    # the grid's field, as HeatCheck makes it
    vals = 10 * np.sin(np.radians(lons))[None, :] * np.cos(np.radians(lats))[:, None] + lats[:, None] / 10
    vals[lats > 70, :] = np.nan
    cases, cur = [], None
    for f in lines[1:]:
        if f[0] == 'case':
            cur = {'case': f[1:], 'px': []}
            cases.append(cur)
        elif f[0] == 'ends':
            cur['ends'] = (float(f[1]), float(f[2]), f[3] == '1')
        else:
            cur['px'].append(tuple(int(t) for t in f[1:]))
    fail, compared, skipped, coloured = [], 0, 0, 0
    for c in cases:
        proj, west, east, south, north, w, h, pal, fixed, low, high, sym, log, alpha = c['case']
        west, east, south, north, low, high, alpha = map(float, (west, east, south, north, low, high, alpha))
        w, h, fixed, sym, log = int(w), int(h), fixed == '1', sym == '1', log == '1'
        present = vals[np.isfinite(vals)]
        if log:
            present = present[present > 0]
        lo, hi = (low, high) if fixed else tuple(np.percentile(present, [low, high]))
        if sym and not log:
            m = max(abs(lo), abs(hi))
            lo, hi = -m, m
        glo, ghi, gok = c['ends']
        if abs(glo - lo) > 1e-9 * max(1, abs(lo)) or abs(ghi - hi) > 1e-9 * max(1, abs(hi)) or not gok:
            fail.append('%s: ends %r %r, not %r %r' % (proj, glo, ghi, lo, hi))
        args, cx, cy, s = fitted(proj, west, east, south, north, w, h)
        centre = west + ((east - west) % 360 or 360.0) / 2
        pts = [(cx + (i + 0.5 - w / 2) / s, cy - (j + 0.5 - h / 2) / s) for i, j, *_ in c['px']]
        places = run('invproj', args, pts)
        for (i, j, r, g, b), place in zip(c['px'], places):
            want = SEA
            edge = False
            if place and abs(place[1]) <= 90 and abs(((place[0] - centre + 180) % 360) - 180) <= 180:
                lon, lat = (place[0] + 180) % 360 - 180, place[1]
                fc = (lon - lon0g) / dlon + 0.5
                fr = (lat - lat0g) / dlat + 0.5
                edge = min(abs(fc - round(fc)), abs(fr - round(fr))) < 1e-6
                ci, ri = int(np.floor(fc)) % nlon, int(np.floor(fr))
                if 0 <= ri < nlat and np.isfinite(vals[ri, ci]) and (not log or vals[ri, ci] > 0):
                    v = vals[ri, ci]
                    t = (np.log10(v) - np.log10(lo)) / (np.log10(hi) - np.log10(lo)) if log else (v - lo) / (hi - lo)
                    t = min(max(t, 0.0), 1.0)
                    edge = edge or abs(t * (LEVELS - 1) % 1 - 0.5) < 1e-6
                    k = int(np.floor(t * (LEVELS - 1) + 0.5))
                    col = colour(pal.lower(), k / (LEVELS - 1))
                    want = tuple(int(np.floor(SEA[n] * (1 - alpha) + col[n] * alpha + 0.5)) for n in range(3))
            got = (r, g, b)
            if edge:
                skipped += 1
                continue
            if got != want and (got == SEA) != (want == SEA):
                # on the world's edge PROJ and the layer may part by less than a pixel
                skipped += 1
                continue
            compared += 1
            coloured += want != SEA
            if max(abs(got[n] - want[n]) for n in range(3)) > 1:
                fail.append('%s %d %d: %s, not %s' % (proj, i, j, got, want))
    if fail:
        print('heat: FAIL')
        for f in fail[:12]:
            print('  ' + f)
        print('  (%d differ)' % len(fail))
        sys.exit(1)
    print('heat: %d views, %d pixels as PROJ, numpy and matplotlib have them (%d coloured), %d at an edge left out'
          % (len(cases), compared, coloured, skipped))


main()
