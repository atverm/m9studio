# Where Curve's m9curve parts come from

The Curve demo's computation is m9curve's own: the ICOS Curve in M9
(github.com/atverm/m9curve, GPL-3.0, as M9 Studio is). These files are
copied, unchanged, from m9curve at commit
`6bacf020b67cc4fe66204cb3d4c8e4847de29260` (2026-12-26, "The figure by
m9c's Plot.Chart, with this page's stylesheet", branch plot-chart):

| here | in m9curve |
|---|---|
| `examples/Curve/Obs.m9`, `Product.m9`, `View.m9`, `Update.m9`, `Noaa.m9`, `Series.m9`, `Ccg.m9` | `src/` |
| `examples/Curve/web/index.html` (the About text) | `web/index.html` |
| `test/curve/fixture/` | `gate/fixture/` |
| `test/curve/golden/view/` (what m9curve's Python reference gives) | `gate/golden/view/` |

No data is copied. Curve reads its products from the ICOS ObsPack zarr
store (https://zarr.icos-cp.eu/icos-obspack.zarr) and NOAA's monthly
means, by m9curve's update (`Update.Run`), into the user's cache the first
time they are asked for (`CurveFetch.m9`). The gate (`test/curve.sh`)
uses the fixture instead, and needs no network.

To take a newer m9curve: change the commit in `curve.pin`, run
`sh examples/Curve/fetch.sh` with a checkout of m9curve, change the commit
above, and run `test/curve.sh`; a golden changes only with the reference
that writes it.
