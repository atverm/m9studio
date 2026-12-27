#!/bin/sh
# sqlite.sh puts SQLite's amalgamation, at the version tools/sqlite.pin
# names, in build/sqlite/ (sqlite3.c, sqlite3.h): fetched from sqlite.org
# once, and held to the SHA3-256 sqlite.org publishes, which the pin has.
set -e
cd "$(dirname "$0")/.."
U=$(awk '$1 == "url" { print $2 }' tools/sqlite.pin)
H=$(awk '$1 == "sha3" { print $2 }' tools/sqlite.pin)
B=build/sqlite; Z=$B/$(basename "$U"); mkdir -p "$B"
[ -f "$Z" ] || curl -fsSL -o "$Z" "$U" || { echo "sqlite: $U cannot be fetched"; exit 1; }
# Python where it runs; else OpenSSL (Git Bash on Windows has it) and a
# tar that reads zip (Windows' own, bsdtar)
PY=; python3 -I -c 'import hashlib' > /dev/null 2>&1 && PY=yes
if [ -n "$PY" ]; then got=$(python3 -I -c 'import hashlib, sys; print (hashlib.sha3_256 (open (sys.argv[1], "rb").read ()).hexdigest ())' "$Z")
else got=$(openssl dgst -sha3-256 -r "$Z" | cut -d' ' -f1); fi
[ "$got" = "$H" ] || { echo "sqlite: $Z is not what tools/sqlite.pin states"; exit 1; }
D=$(basename "$Z" .zip)
if [ -n "$PY" ]; then
  python3 -I -c 'import zipfile, sys; z = zipfile.ZipFile (sys.argv[1]); [open (sys.argv[2] + "/" + n.split ("/")[-1], "wb").write (z.read (n)) for n in z.namelist () if n.endswith (("/sqlite3.c", "/sqlite3.h"))]' "$Z" "$B"
else
  T=$(command -v bsdtar || echo /c/Windows/System32/tar.exe)
  ( cd "$B" && "$T" -xf "$(basename "$Z")" "$D/sqlite3.c" "$D/sqlite3.h" && cp "$D/sqlite3.c" "$D/sqlite3.h" . )
fi
[ -f "$B/sqlite3.c" ] && [ -f "$B/sqlite3.h" ] || { echo "sqlite: no sqlite3.c in $Z"; exit 1; }
