#!/bin/sh
# bootstrap.sh puts Bootstrap's CSS, at the version tools/bootstrap.pin
# names, in build/bootstrap/bootstrap.min.css: npm's package, held to the
# SHA-256 the pin states.  It is the oracle of test/bootcss.mjs, and in no
# program.  It exits 77 when npm is not here.
set -e
cd "$(dirname "$0")/.."
V=$(awk '$1 == "version" { print $2 }' tools/bootstrap.pin)
S=$(awk '$1 == "sha256" { print $2 }' tools/bootstrap.pin)
B=build/bootstrap; mkdir -p "$B"
if [ ! -f "$B/bootstrap-$V.tgz" ]; then
  command -v npm > /dev/null || { echo "bootstrap: no npm to fetch Bootstrap $V"; exit 77; }
  ( cd "$B" && npm pack "bootstrap@$V" > /dev/null 2>&1 ) || { echo "bootstrap: npm could not fetch bootstrap@$V"; exit 1; }
fi
got=$(sha256sum "$B/bootstrap-$V.tgz" | cut -d' ' -f1)
[ "$got" = "$S" ] || { echo "bootstrap: bootstrap-$V.tgz is not what tools/bootstrap.pin states"; exit 1; }
tar -xzOf "$B/bootstrap-$V.tgz" package/dist/css/bootstrap.min.css > "$B/bootstrap.min.css"
echo "bootstrap: $B/bootstrap.min.css, Bootstrap $V"
