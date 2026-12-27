"""globe.py OUT: test/globe.sh's oracle, PROJ's orthographic projection.

OUT is GlobeCheck's: for each view (its middle LON0 LAT0, the control W by
H, the zoom), places and the pixels MapDraw puts them at (with whether
they are seen), and pixels and the places MapDraw finds under them.
PROJ (+proj=ortho +lat_0=LAT0 +lon_0=LON0 +R=1, through its proj and
invproj) answers the same: a seen place within a millionth of a pixel,
a hidden one refused by PROJ too; a pixel's place within a ten-millionth
of a degree (its longitude not compared at a pole), one off the globe
refused by PROJ too.  The globe fills the smaller side of the control,
less a margin of 6 pixels, times the zoom (src/MapDraw.m9, Fitted).
"""
import subprocess
import sys

MARGIN = 6


def run(tool, args, pairs):
    text = ''.join('%r %r\n' % p for p in pairs)
    out = subprocess.run([tool, '-f', '%.12f'] + args, input=text, capture_output=True, text=True, check=True).stdout
    rows = []
    for line in out.splitlines():
        f = line.split()
        rows.append(None if f[0].startswith('*') or f[0] in ('inf', 'nan') else (float(f[0]), float(f[1])))
    return rows


def main():
    lines = open(sys.argv[1]).read().split('\n')
    views = []
    for l in lines:
        f = l.split()
        if not f:
            continue
        if f[0] == 'view':
            views.append({'v': [float(t) for t in f[1:]], 'at': [], 'under': []})
        else:
            views[-1][f[0]].append([float(t) for t in f[1:]])
    fail = []
    seen = hidden = on = off = 0
    for view in views:
        lon0, lat0, w, h, zoom = view['v']
        lat0 = max(-90.0, min(90.0, lat0))
        s = (min(w, h) / 2.0 - MARGIN) * max(zoom, 1.0)
        args = ['+proj=ortho', '+lat_0=%r' % lat0, '+lon_0=%r' % lon0, '+R=1']
        got = run('proj', args, [(a[0], a[1]) for a in view['at']])
        for a, p in zip(view['at'], got):
            lon, lat, x, y, ok = a
            if p is None:
                hidden += 1
                if ok:
                    fail.append('view %s: %s %s is seen by MapDraw, hidden for PROJ' % (view['v'], lon, lat))
                continue
            seen += 1
            if not ok:
                fail.append('view %s: %s %s is hidden by MapDraw, seen by PROJ' % (view['v'], lon, lat))
                continue
            px, py = w / 2.0 + p[0] * s, h / 2.0 - p[1] * s
            if abs(px - x) > 1e-6 or abs(py - y) > 1e-6:
                fail.append('view %s: %s %s at %s %s, PROJ %s %s' % (view['v'], lon, lat, x, y, px, py))
        back = run('invproj', args, [((u[0] - w / 2.0) / s, -(u[1] - h / 2.0) / s) for u in view['under']])
        for u, p in zip(view['under'], back):
            x, y, lon, lat, ok = u
            if p is None:
                off += 1
                if ok:
                    fail.append('view %s: pixel %s %s is on the globe for MapDraw, not for PROJ' % (view['v'], x, y))
                continue
            on += 1
            if not ok:
                fail.append('view %s: pixel %s %s is off the globe for MapDraw, on it for PROJ' % (view['v'], x, y))
                continue
            dlon = (lon - p[0] + 540.0) % 360.0 - 180.0
            if abs(lat - p[1]) > 1e-7 or (abs(lat) < 89.9999 and abs(dlon) > 1e-7):
                fail.append('view %s: pixel %s %s is %s %s, PROJ %s %s' % (view['v'], x, y, lon, lat, p[0], p[1]))
    if seen < 100 or hidden < 100 or on < 100 or off < 50:
        fail.append('too few cases: %d seen, %d hidden, %d on, %d off' % (seen, hidden, on, off))
    if fail:
        print('globe: FAIL')
        for f in fail[:20]:
            print('  ' + f)
        sys.exit(1)
    print('globe: %d views: %d places seen and %d hidden, %d pixels on the globe and %d off it, as PROJ has them'
          % (len(views), seen, hidden, on, off))


main()
