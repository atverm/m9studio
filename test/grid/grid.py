"""grid.py OUT: test/grid.sh's oracle, Python's zarr reading June 2020 of
socat-gridded.zarr's fco2_ave_unwtd: the same shape, the same number of
cells with a value, and each of them the same value (float32 as
the store has it; NaN as NaN)."""
import math
import sys

import zarr

g = zarr.open_group('https://zarr.icos-cp.eu/socat-gridded.zarr', mode='r', zarr_format=2)
times = [str(t)[:7] for t in g['time'][:]]
v = g['fco2_ave_unwtd'][times.index('2020-06')]
fail = []
lines = [l.split() for l in open(sys.argv[1]) if l.strip()]
nlat, nlon, n = map(int, lines[0][1:])
finite = int((~__import__('numpy').isnan(v)).sum())
if (nlat, nlon, n) != (v.shape[0], v.shape[1], finite):
    fail.append('shape %s %s, finite %s; zarr %s, %s' % (nlat, nlon, n, v.shape, finite))
checked = 0
for f in lines[1:]:
    r, c, x = int(f[1]), int(f[2]), float(f[3])
    want = float(v[r, c])
    checked += 1
    if not ((math.isnan(x) and math.isnan(want)) or x == want):
        fail.append('cell %d %d: %r, zarr %r' % (r, c, x, want))
if fail:
    print('grid: FAIL')
    for f in fail[:10]:
        print('  ' + f)
    sys.exit(1)
if checked != n:
    print('grid: FAIL: %d cells printed, %d with a value' % (checked, n))
    sys.exit(1)
print('grid: June 2020, %d by %d cells, the %d with a value each as Python\'s zarr reads it' % (nlat, nlon, n))
