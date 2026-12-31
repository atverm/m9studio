#!/bin/sh
# macedit.sh holds that an Edit on a Mac can be seen when it is empty:
# test/macedit's window, three empty Edits (two in a panel, 22 and 28
# pixels high, one outside it), run with M9_THEME=dark and then light, and
# a picture of that window taken half a second after it is seen (before
# the library's once-a-second look, so the frame put on as the window is
# shown is what is held):
#   look     the window's background is dark, then light: M9_THEME is
#            heard on a Mac (it was not until 2026-12-31)
#   frames   down a column through the Edits, each one's top and bottom
#            edge differs from the background (native/m9gui.lpr, MacField)
#   control  the label shows in the picture: one taken without the screen
#            recording permission is blank, and the gate says so and fails
# Only on a Mac (exit 77 elsewhere).  It opens a window for a few seconds.
set -e
[ "$(uname)" = Darwin ] || { echo "macedit: skipped: only on a Mac"; exit 77; }
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d); P=
trap '[ -z "$P" ] || kill $P 2> /dev/null || :; rm -rf "$W"' EXIT
fail () { echo "macedit: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
M9STUDIO_OUT=$W sh build-native.sh test/macedit/MacEdit.form > "$W/build" 2>&1 || fail "building MacEdit" "$W/build"
cc -O1 -o "$W/winid" test/macwinid.c -framework CoreGraphics -framework CoreFoundation 2> "$W/cc" || fail "building macwinid" "$W/cc"
said=
for look in dark light; do
  ( cd "$W/native" && exec env M9_THEME=$look ./MacEdit ) > "$W/$look.out" 2>&1 & P=$!
  i=0; until id=$("$W/winid" 'M9 mac edit'); do i=$((i+1)); [ $i -lt 100 ] || fail "the window did not open ($look)" "$W/$look.out"; sleep 0.1; done
  sleep 0.5
  screencapture -x -o -l "$id" "$W/$look.png" || fail "screencapture ($look)"
  kill $P; wait $P 2> /dev/null || :; P=
  python3 -I - "$W/$look.png" $look << 'PY' > "$W/$look.check" 2>&1 || fail "$look" "$W/$look.check"
import sys, zlib, struct
def png(p):
    b = open(p, "rb").read(); i = 8; idat = b""
    while i < len(b):
        n = struct.unpack(">I", b[i:i+4])[0]; t = b[i+4:i+8]; d = b[i+8:i+8+n]
        if t == b"IHDR": w, h, bd, ct = struct.unpack(">IIBB", d[:10])
        if t == b"IDAT": idat += d
        i += 12 + n
    raw = zlib.decompress(idat); bpp = {6: 4, 2: 3}[ct]; stride = w * bpp; rows = []; prev = bytearray(stride); o = 0
    for y in range(h):
        f = raw[o]; line = bytearray(raw[o+1:o+1+stride]); o += 1 + stride
        for x in range(stride):
            a = line[x-bpp] if x >= bpp else 0; up = prev[x]; c = prev[x-bpp] if x >= bpp else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + up) & 255
            elif f == 3: line[x] = (line[x] + (a + up) // 2) & 255
            elif f == 4:
                pa = abs(up - c); pb = abs(a - c); pc = abs(a + up - 2 * c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else up if pb <= pc else c)) & 255
        rows.append(line); prev = line
    return w, h, bpp, rows
w, h, bpp, rows = png(sys.argv[1]); look = sys.argv[2]
s = w / 400.0; top = h - round(220 * s)                    # the title bar above the inside
def px(x, y): r = rows[top + round(y * s)]; i = round(x * s) * bpp; return tuple(r[i:i+3])
def far(a, b, d): return sum(abs(p - q) for p, q in zip(a, b)) >= d
bg = px(390, 140)
if look == "dark" and sum(bg) > 240: sys.exit("the background is not dark: %s (M9_THEME=dark not heard)" % (bg,))
if look == "light" and sum(bg) < 600: sys.exit("the background is not light: %s (M9_THEME=light not heard)" % (bg,))
if not any(far(px(x, y), bg, 120) for x in range(10, 60) for y in range(196, 212)):
    sys.exit("the label does not show: the picture is blank (screen recording not allowed?), nothing can be held")
bad = []
for name, y0, hh in [("Short", 10, 22), ("Tall", 60, 28), ("Outside", 160, 26)]:
    ys = [y0 + d for d in (-1, 0, 1)], [y0 + hh + d for d in (-2, -1, 0)]
    for edge, band in zip(("top", "bottom"), ys):
        if not any(far(px(250, y), bg, 45) for y in band): bad.append("%s's %s edge" % (name, edge))
if bad: sys.exit("no frame: " + ", ".join(bad) + " not seen against %s" % (bg,))
print("%s: background %s, frames on 3 Edits, the label seen" % (look, bg))
PY
  said="$said $(cat "$W/$look.check");"
done
echo "macedit:$said empty Edits seen in the dark and in the light"
