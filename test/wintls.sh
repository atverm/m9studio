#!/bin/sh
# wintls.sh holds a Windows program of the Studio to https and Blosc, which
# Curve needs to read the ICOS ObsPack zarr store (build-windows.sh, with
# tools/m9win.sh).  test/wintls/WinTls.m9 reads three values of one array
# of the store, NOAA's status, and is refused by a server whose
# certificate is its own (openssl s_server, started here on a fresh
# self-signed certificate).  Built here with m9c, on this system's OpenSSL
# and Blosc, it must say all of that; built for Windows and run on the
# Windows that M9_WINVM names, with only Windows' own folders on PATH (an
# m9 installed there brings the same DLLs), it must print the same lines.
#
# It needs the network: the store and NOAA, and the Windows must reach
# this machine.  Without M9_WINVM, MinGW or openssl it exits 77.
set -e
cd "$(dirname "$0")/.."
M9C=${M9C:-m9c}
fail () { echo "wintls: FAIL: $1"; [ -z "${2:-}" ] || sed -n 1,30p "$2"; exit 1; }
if [ -z "${M9_WINVM:-}" ] || ! command -v x86_64-w64-mingw32-gcc > /dev/null || ! command -v openssl > /dev/null; then
  echo "wintls: skipped: no M9_WINVM, MinGW or openssl here"; exit 77
fi
W=build/wintls.$$; mkdir -p "$W"
# the server with the wrong certificate, on this machine's address towards the Windows
VM=$(getent ahostsv4 "${M9_WINVM#*@}" | awk 'NR == 1 { print $1 }')
ME=$(ip -4 route get "$VM" | sed -n 's/.* src \([0-9.]*\).*/\1/p')
[ -n "$ME" ] || fail "no address of this machine towards $M9_WINVM"
PORT=$((20000 + $$ % 20000))
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=wintls -keyout "$W/key.pem" -out "$W/cert.pem" > /dev/null 2>&1
openssl s_server -quiet -www -accept "$PORT" -cert "$W/cert.pem" -key "$W/key.pem" > "$W/server.log" 2>&1 &
SERVER=$!; trap 'kill $SERVER 2> /dev/null' EXIT
BAD=https://$ME:$PORT/
sleep 1
( cd "$W" && $M9C --make -o WinTls ../../test/wintls/WinTls.m9 ) > "$W/here.log" 2>&1 ||
  fail "building WinTls here" "$W/here.log"
"$W/WinTls" "$BAD" > "$W/here.out" 2>&1 || fail "WinTls here" "$W/here.out"
# what the lines must say, here first: else the comparison holds nothing
grep -q '^zarr ARN10/co2\[1000\] = [0-9]' "$W/here.out" || fail "no value of the store read here" "$W/here.out"
grep -q '^noaa: status 200$' "$W/here.out" || fail "NOAA not read here" "$W/here.out"
grep -q "^$BAD: refused\$" "$W/here.out" || fail "a wrong certificate was not refused here" "$W/here.out"

sh build-windows.sh test/wintls/WinTls.m9 > "$W/win.log" 2>&1 || fail "building WinTls for Windows" "$W/win.log"
# a folder of its own on Windows each run: a DLL left by an earlier run
# would hide one this build did not bring
B=build/windows/WinTls; R=C:/m9try/wintls.$(date +%Y%m%d%H%M%S).$$
S="ssh -n -o BatchMode=yes -o LogLevel=ERROR"
$S "$M9_WINVM" "New-Item -ItemType Directory -Force $R | Out-Null" > /dev/null
scp -q -o BatchMode=yes -o LogLevel=ERROR "$B"/* "$M9_WINVM:$R/"
$S "$M9_WINVM" "cd $R; \$env:PATH = 'C:\\Windows\\System32;C:\\Windows'; .\\WinTls.exe $BAD" | tr -d '\r' > "$W/win.out" 2> "$W/win.err" ||
  fail "running WinTls.exe on $M9_WINVM" "$W/win.err"
diff "$W/here.out" "$W/win.out" > "$W/diff" || fail "Windows printed other lines than here" "$W/diff"
echo "wintls: $(wc -l < "$W/win.out" | tr -d ' ') lines the same here and on $M9_WINVM: 3 values of the store (Blosc), NOAA 200, a wrong certificate refused"
echo "wintls: ok"
