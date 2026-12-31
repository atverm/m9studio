#!/bin/sh
# icon.sh [png|icns] makes M9 Studio's icon files from ide/icon/m9studio.svg,
# beside it:
#   png   m9studio.png (256 pixels, for Linux) and m9studio.ico (16 to 256,
#         for Windows), rendered in Chromium by tools/icon.mjs (PLAYWRIGHT
#         names the playwright module) and packed by ImageMagick; it also
#         keeps the PNGs of every size in build/icon, for icns.
#   icns  m9studio.icns (for macOS) from build/icon, by iconutil, on a Mac.
# The three files are committed; run this again after changing the SVG:
# png where Playwright is, then icns on a Mac with build/icon copied over.
set -e
cd "$(dirname "$0")/.."
I=ide/icon; B=build/icon
case ${1:-png} in
png)
  mkdir -p "$B"
  node tools/icon.mjs "$I/m9studio.svg" "$B"
  cp "$B/icon-256.png" "$I/m9studio.png"
  magick "$B/icon-16.png" "$B/icon-24.png" "$B/icon-32.png" "$B/icon-48.png" \
         "$B/icon-64.png" "$B/icon-128.png" "$B/icon-256.png" "$I/m9studio.ico"
  echo "icon: $I/m9studio.png, $I/m9studio.ico"
  ;;
icns)
  S=$B/m9studio.iconset; mkdir -p "$S"
  for n in 16 32 128 256 512; do
    cp "$B/icon-$n.png" "$S/icon_${n}x${n}.png"
    cp "$B/icon-$((n * 2)).png" "$S/icon_${n}x${n}@2x.png"
  done
  iconutil -c icns -o "$I/m9studio.icns" "$S"
  echo "icon: $I/m9studio.icns"
  ;;
*) echo "usage: icon.sh [png|icns]"; exit 2 ;;
esac
