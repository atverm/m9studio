#!/bin/sh
# installwin.sh RELEASE M9ZIP holds install.ps1 on the Windows machine
# M9_WINVM names (an ssh host whose shell is PowerShell), with Git for
# Windows there.  RELEASE is a folder with SHA256SUMS, the source tarball
# and the Windows libraries; M9ZIP is m9's Windows zip, its .receipt beside it.
#   named      -M9C names m9c: the release's files are kept, the IDE is
#              built, m9ide.cmd names that m9c
#   zip        no m9c to be found and -M9Zip: m9 is held to its receipt,
#              installed from the zip, and the Studio with it
#   tarball    a source tarball changed by one byte is refused, and nothing
#              is installed
#   receipt    an m9 zip changed by one byte is refused against its receipt
# Every install has -NoPath -NoMenu -NoStart: nothing outside the run's
# folder changes.  It deletes nothing there: each run has its own id.
set -e
cd "$(dirname "$0")/.."
HOST=${M9_WINVM:?names the Windows machine, an ssh host}
R=${1:?the release folder}; Z=${2:?m9 Windows zip}
WM9C=${M9_WIN_M9C:-C:/m9/m9-0.33.0-dev-windows-x86_64/bin/m9c.exe}
fail () { echo "installwin: FAIL: $1"; [ ! -f "${2:-}" ] || tail -15 "$2"; exit 1; }
on () { ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" "$@" 2>&1 | grep -v -E '^\*\*' | tr -d '\r'; }
[ -f "$R/SHA256SUMS" ] && [ -f "$Z" ] && [ -f "$Z.receipt" ] || fail "no release in $R, or no zip and receipt at $Z"
ID=$$-$(date +%s); C=C:/m9try/installwin-$ID; W=$(mktemp -d)
ZN=$(basename "$Z")
on "New-Item -ItemType Directory -Force '$C/rel','$C/bad','$C/zip','$C/badzip' | Out-Null" > /dev/null
scp -q -o BatchMode=yes install.ps1 "$HOST:$C/" || fail "copying install.ps1 to $HOST"
for f in "$R"/SHA256SUMS "$R"/m9studio-*.tar.gz; do scp -q -o BatchMode=yes "$f" "$HOST:$C/rel/"; done
scp -q -o BatchMode=yes "$Z" "$Z.receipt" "$HOST:$C/zip/"
# the changed copies, made there
on "Copy-Item '$C/rel/*' '$C/bad/'; \$s = (Get-ChildItem '$C/bad/m9studio-[0-9]*.tar.gz').FullName; Add-Content -Path \$s -Value 'x' -NoNewline;
    Copy-Item '$C/zip/*' '$C/badzip/'; Add-Content -Path '$C/badzip/$ZN' -Value 'x' -NoNewline" > /dev/null
ps () {          # ps NAME ARGS: install.ps1 there, its output in W/NAME, its exit code echoed
  on "\$env:Path = (\$env:Path -split ';' | Where-Object { \$_ -notmatch '\\\\m9' }) -join ';'; Remove-Item Env:M9C -ErrorAction Ignore;
      powershell -NoProfile -ExecutionPolicy Bypass -File '$C/install.ps1' $2 -NoPath -NoMenu -NoStart > '$C/$1.log' 2>&1; \"rc=\$LASTEXITCODE\"" | tail -1
  scp -q -o BatchMode=yes "$HOST:$C/$1.log" "$W/$1" 2> /dev/null || : > "$W/$1"
  # PowerShell 5 writes a redirection in UTF-16
  if [ "$(head -c 2 "$W/$1" | od -An -tx1 | tr -d ' ')" = fffe ]; then iconv -f UTF-16 -t UTF-8 "$W/$1" > "$W/$1.u"; else cp "$W/$1" "$W/$1.u"; fi
  tr -d '\r' < "$W/$1.u" > "$W/$1"
}
V=$(sed -n 's/.* \**m9studio-\([0-9][0-9.]*\)\.tar\.gz$/\1/p' "$R/SHA256SUMS" | head -1)

rc=$(ps named "-From $C/rel -Prefix $C/p1 -M9C $WM9C")
[ "$rc" = rc=0 ] || fail "install.ps1 with -M9C" "$W/named"
grep -q "the IDE builds: .*Ide.exe" "$W/named" || fail "the IDE was not said to build" "$W/named"
got=$(on "Test-Path '$C/p1/$V/build/native/Ide.exe'; Test-Path '$C/p1/$V/release/SHA256SUMS'; Get-Content '$C/p1/current.txt'; Select-String -Path '$C/p1/bin/m9ide.cmd' -SimpleMatch '$WM9C' -Quiet")
[ "$(echo $got)" = "True True $V True" ] || fail "after the install with -M9C: Ide.exe, the receipt, current.txt, m9ide.cmd's m9c: $(echo $got)"
said="with -M9C: the IDE built, the release kept, m9ide.cmd names $WM9C"

rc=$(ps zip "-From $C/rel -Prefix $C/p2 -M9Zip $C/zip/$ZN -Yes")
[ "$rc" = rc=0 ] || fail "install.ps1 with -M9Zip" "$W/zip"
grep -q "$ZN: SHA-256 as its receipt states" "$W/zip" || fail "the zip was not held to its receipt" "$W/zip"
got=$(on "Test-Path '$C/p2/$V/build/native/Ide.exe'; Select-String -Path '$C/p2/bin/m9ide.cmd' -SimpleMatch 'p2/m9/' -Quiet")
[ "$(echo $got)" = "True True" ] || fail "after the install from m9's zip: Ide.exe, m9ide.cmd's m9c: $(echo $got)" "$W/zip"
said="$said; from m9's zip, held to its receipt: m9 and the IDE"

rc=$(ps tarball "-From $C/bad -Prefix $C/p3 -M9C $WM9C")
[ "$rc" != rc=0 ] && grep -q "is not what SHA256SUMS states: refused" "$W/tarball" || fail "a changed tarball was not refused" "$W/tarball"
[ "$(on "Test-Path '$C/p3/$V'")" = False ] || fail "a changed tarball left $C/p3/$V"
said="$said; a changed tarball refused"

rc=$(ps receipt "-From $C/rel -Prefix $C/p4 -M9Zip $C/badzip/$ZN -Yes")
[ "$rc" != rc=0 ] && grep -q "is not what its receipt states: refused" "$W/receipt" || fail "a changed zip was not refused" "$W/receipt"
said="$said; a changed zip refused"
echo "installwin: on $HOST, $said"
