#!/bin/sh
# m9win.sh puts the OpenSSL and Blosc of m9's Windows package, at the
# version tools/m9win.pin names, in build/m9win/: include/ (openssl,
# blosc.h), lib/ (libssl.a, libcrypto.a, libblosc.dll.a) and bin/ (Blosc's
# DLL and the DLLs it loads).  The package is fetched once and held to the
# SHA-256 that the pin copies from the release's receipt.
set -e
cd "$(dirname "$0")/.."
U=$(awk '$1 == "url" { print $2 }' tools/m9win.pin)
H=$(awk '$1 == "sha256" { print $2 }' tools/m9win.pin)
B=build/m9win; Z=$B/$(basename "$U"); mkdir -p "$B"
[ -f "$B/done" ] && [ "$(cat "$B/done")" = "$H" ] && exit 0
if [ ! -f "$Z" ]; then
  curl -fsSL -o "$Z.part" "$U" || { echo "m9win: $U cannot be fetched"; exit 1; }
  mv "$Z.part" "$Z"
fi
got=$(python3 -I -c 'import hashlib, sys; print (hashlib.sha256 (open (sys.argv[1], "rb").read ()).hexdigest ())' "$Z")
[ "$got" = "$H" ] || { echo "m9win: $Z is not what tools/m9win.pin states"; exit 1; }
# the libraries only; Blosc's DLL with every DLL it loads, which a program
# carries beside it (build-windows.sh copies bin/)
python3 -I - "$Z" "$B" << 'EOF'
import os, sys, zipfile
z = zipfile.ZipFile (sys.argv[1]); out = sys.argv[2]
want = ('lib/libssl.a', 'lib/libcrypto.a', 'lib/libblosc.dll.a', 'include/blosc.h', 'include/blosc-export.h')
dlls = ('libblosc.dll', 'liblz4.dll', 'libsnappy.dll', 'libzstd.dll', 'zlib1.dll',
        'libwinpthread-1.dll', 'libstdc++-6.dll', 'libgcc_s_seh-1.dll')
n = 0
for name in z.namelist ():
    if '/ucrt64/' not in name or name.endswith ('/'): continue
    rel = name.split ('/ucrt64/', 1)[1]
    if rel in want or rel.startswith ('include/openssl/') or (rel.startswith ('bin/') and rel[4:] in dlls):
        path = os.path.join (out, rel); os.makedirs (os.path.dirname (path), exist_ok = True)
        open (path, 'wb').write (z.read (name)); n += 1
print ('m9win: %d files from %s' % (n, os.path.basename (sys.argv[1])))
EOF
for f in lib/libssl.a lib/libcrypto.a lib/libblosc.dll.a include/openssl/ssl.h include/blosc.h bin/libblosc.dll; do
  [ -f "$B/$f" ] || { echo "m9win: no $f in $Z"; exit 1; }
done
echo "$H" > "$B/done"
