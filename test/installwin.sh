#!/bin/sh
# installwin.sh RELEASE M9ZIP holds install.ps1, the small script, on the
# Windows machine M9_WINVM names (an ssh host whose shell is PowerShell),
# with Git for Windows there.  RELEASE is a folder with SHA256SUMS, the
# installer for Windows (m9studio-setup-windows-x86_64-VERSION.exe) and the
# ready-built Studio for Windows; M9ZIP is m9's Windows zip, its .receipt
# beside it.  SetupCmd itself is held by test/setupwin.sh; this holds what
# the script adds:
#   named      -M9C names m9c: the installer is held to its SHA-256, unpacks
#              itself and its SetupCmd installs with every folder given:
#              installed.txt, Ide.exe, m9ide.cmd naming that m9c in -Bin,
#              the desktop's shortcut; Curve builds in the installed Studio
#              with its map/; the uninstaller then deletes the key
#   path       without -NoPath, the commands' folder goes on the person's
#              PATH (here a variable of the run's own, M9SETUP_PATHVAR),
#              and the uninstaller takes it off again
#   zip        no m9c to be found and -M9Zip: m9 is held to its receipt and
#              installed from the zip into -M9Home, and the Studio with it
#   refused    an installer changed by one byte is refused, and nothing is
#              installed
#   receipt    an m9 zip changed by one byte is refused against its receipt
# Every install has -NoMenu and the folders of the run's own, a registry key
# of its own (M9SETUP_KEY): nothing outside the run's folder changes.  It
# deletes nothing there: each run has its own id.
set -e
cd "$(dirname "$0")/.."
HOST=${M9_WINVM:?names the Windows machine, an ssh host}
R=${1:?the release folder}; Z=${2:?m9 Windows zip}
WM9C=${M9_WIN_M9C:-C:/m9/m9-0.34.0-windows-x86_64/bin/m9c.exe}
fail () { echo "installwin: FAIL: $1"; [ ! -f "${2:-}" ] || tail -15 "$2"; exit 1; }
on () { ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" "$@" 2>&1 | grep -v -E '^\*\*' | tr -d '\r'; }
X=$(ls "$R"/m9studio-setup-windows-x86_64-*.exe 2> /dev/null | head -1)
IDE=$(ls "$R"/m9studio-ide-windows-x86_64-*.zip 2> /dev/null | head -1)
[ -f "$R/SHA256SUMS" ] && [ -n "$X" ] && [ -n "$IDE" ] && [ -f "$Z" ] && [ -f "$Z.receipt" ] ||
  fail "no SHA256SUMS, installer and Studio for Windows in $R, or no zip and receipt at $Z"
V=$(basename "$X" .exe); V=${V#m9studio-setup-windows-x86_64-}
ID=$$-$(date +%s); C=C:/m9try/installwin-$ID; W=$(mktemp -d)
KEY="HKCU\\Software\\M9SetupTest\\installwin-$ID"; PV=M9TestPath$$
ZN=$(basename "$Z")
on "New-Item -ItemType Directory -Force '$C/rel','$C/bad','$C/zip','$C/badzip','$C/desk' | Out-Null" > /dev/null
scp -q -o BatchMode=yes install.ps1 "$HOST:$C/" || fail "copying install.ps1 to $HOST"
scp -q -o BatchMode=yes "$R/SHA256SUMS" "$X" "$IDE" "$HOST:$C/rel/" || fail "copying the release to $HOST"
scp -q -o BatchMode=yes "$Z" "$Z.receipt" "$HOST:$C/zip/"
# the changed copies, made there
on "Copy-Item '$C/rel/*' '$C/bad/'; \$f = (Get-ChildItem '$C/bad/*.exe').FullName; \$b = [IO.File]::ReadAllBytes(\$f); \$b[1000] = \$b[1000] -bxor 1; [IO.File]::WriteAllBytes(\$f, \$b);
    Copy-Item '$C/zip/*' '$C/badzip/'; Add-Content -Path '$C/badzip/$ZN' -Value 'x' -NoNewline" > /dev/null
ps () {          # ps NAME ARGS: install.ps1 there, with the run's key and PATH variable; its output in W/NAME, its exit code echoed
  on "\$env:Path = (\$env:Path -split ';' | Where-Object { \$_ -notmatch '\\\\m9' }) -join ';'; Remove-Item Env:M9C -ErrorAction Ignore;
      \$env:M9SETUP_KEY = '$KEY'; \$env:M9SETUP_PATHVAR = '$PV';
      powershell -NoProfile -ExecutionPolicy Bypass -File '$C/install.ps1' $2 -NoMenu > '$C/$1.log' 2>&1; \"rc=\$LASTEXITCODE\"" | tail -1
  scp -q -o BatchMode=yes "$HOST:$C/$1.log" "$W/$1" 2> /dev/null || : > "$W/$1"
  # PowerShell 5 writes a redirection in UTF-16
  if [ "$(head -c 2 "$W/$1" | od -An -tx1 | tr -d ' ')" = fffe ]; then iconv -f UTF-16 -t UTF-8 "$W/$1" > "$W/$1.u"; else cp "$W/$1" "$W/$1.u"; fi
  tr -d '\r' < "$W/$1.u" > "$W/$1"
}
un () {          # un NAME INSTALL: its uninstaller there, with the run's key and PATH variable; its exit code echoed
  on "\$env:M9SETUP_KEY = '$KEY'; \$env:M9SETUP_PATHVAR = '$PV'; cmd /c '$(echo "$2" | tr / '\\')\\UninstallCmd.exe > $C/$1.log 2>&1'; \"rc=\$LASTEXITCODE\"" | tail -1
}

# ---- named
rc=$(ps named "-From $C/rel -M9C $WM9C -Install $C/i1 -Data $C/d1 -Projects $C/j1 -Bin $C/b1 -Desktop $C/desk -NoPath")
[ "$rc" = rc=0 ] || fail "install.ps1 with -M9C" "$W/named"
grep -q "$(basename "$X"): SHA-256 as stated" "$W/named" || fail "the installer was not held to its SHA-256" "$W/named"
grep -q "setup: M9 Studio $V is installed" "$W/named" || fail "the installer's SetupCmd did not install" "$W/named"
got=$(on "Test-Path '$C/d1/installed.txt'; Test-Path '$C/i1/$V/build/native/Ide.exe'; Select-String -Path '$C/b1/m9ide.cmd' -SimpleMatch '$WM9C' -Quiet; Test-Path '$C/desk/M9 Studio.lnk'; Test-Path '$C/j1/examples/Mean.form'")
[ "$(echo $got)" = "True True True True True" ] || fail "after the install with -M9C: installed.txt, Ide.exe, m9ide.cmd's m9c, the shortcut, the examples: $(echo $got)" "$W/named"
said="with -M9C: the installer held to its SHA-256 and run, every folder given, m9ide.cmd names $WM9C"
# Curve, as the installed IDE builds it: its map files from build/mapdata,
# and its folder, map/ in it, into build/native
got=$(on "\$env:M9C = '$WM9C'; & 'C:\Program Files\Git\bin\sh.exe' -c 'cd $C/i1/$V && FPC=false sh build-native.sh examples/Curve/Curve.form > curve.log 2>&1; echo rc=\$?'; Test-Path '$C/i1/$V/build/native/Curve.exe'; Test-Path '$C/i1/$V/build/native/map/lines10.csv.gz'; Select-String -Path '$C/i1/$V/curve.log' -SimpleMatch 'is not in build/mapdata' -Quiet")
scp -q -o BatchMode=yes "$HOST:$C/i1/$V/curve.log" "$W/curve" 2> /dev/null || : > "$W/curve"
[ "$(echo $got)" = "rc=0 True True False" ] || fail "Curve in the installed Studio: the build, Curve.exe, its map/, no map file missing: $(echo $got)" "$W/curve"
said="$said; Curve built there with its map files"
rc=$(un un1 "$C/i1")
[ "$rc" = rc=0 ] || [ "$rc" = rc=3 ] || fail "the uninstaller after install.ps1 ended $rc"
[ "$(on "reg query '$KEY' 2>\$null; \"rc=\$LASTEXITCODE\"" | tail -1)" = rc=1 ] || fail "the key is still there after the uninstall"
said="$said; the uninstaller deleted the key"

# ---- path, and zip: no m9c, m9's zip into -M9Home
rc=$(ps zip "-From $C/rel -M9Zip $C/zip/$ZN -M9Home $C/m9home -Yes -Install $C/i2 -Data $C/d2 -Projects $C/j2 -NoDesktop")
[ "$rc" = rc=0 ] || fail "install.ps1 with -M9Zip" "$W/zip"
grep -q "$ZN: SHA-256 as its receipt states" "$W/zip" || fail "the zip was not held to its receipt" "$W/zip"
got=$(on "Test-Path '$C/i2/$V/build/native/Ide.exe'; Select-String -Path '$C/i2/bin/m9ide.cmd' -SimpleMatch 'm9home' -Quiet;
          ([Environment]::GetEnvironmentVariable('$PV', 'User') -split ';') -contains ('$C/i2/bin' -replace '/', '\\')")
[ "$(echo $got)" = "True True True" ] || fail "after the install from m9's zip: Ide.exe, m9ide.cmd's m9c in -M9Home, INSTALL/bin on the PATH: $(echo $got)" "$W/zip"
said="$said; from m9's zip, held to its receipt, into -M9Home: m9 and the Studio, INSTALL/bin put on the PATH"
rc=$(un un2 "$C/i2")
got=$(on "([Environment]::GetEnvironmentVariable('$PV', 'User') -split ';') -contains ('$C/i2/bin' -replace '/', '\\'); [Environment]::SetEnvironmentVariable('$PV', \$null, 'User')")
[ "$(echo $got)" = False ] || fail "the uninstaller left INSTALL/bin on the PATH ($rc)"
said="$said; the uninstaller took it off"

# ---- refused
rc=$(ps refused "-From $C/bad -M9C $WM9C -Install $C/i3 -Data $C/d3 -Projects $C/j3 -NoDesktop -NoPath")
[ "$rc" != rc=0 ] && grep -q "is not what SHA256SUMS states: refused" "$W/refused" || fail "a changed installer was not refused" "$W/refused"
[ "$(on "Test-Path '$C/i3'; Test-Path '$C/d3'" | tr '\n' ' ')" = "False False " ] || fail "a changed installer left something in $C/i3 or $C/d3"
said="$said; a changed installer refused, nothing installed"

rc=$(ps receipt "-From $C/rel -M9Zip $C/badzip/$ZN -M9Home $C/m9home2 -Yes -Install $C/i4 -Data $C/d4 -Projects $C/j4 -NoDesktop -NoPath")
[ "$rc" != rc=0 ] && grep -q "is not what its receipt states: refused" "$W/receipt" || fail "a changed zip was not refused" "$W/receipt"
said="$said; a changed zip refused"
on "reg delete '$KEY' /f 2>\$null | Out-Null" > /dev/null
echo "installwin: on $HOST, $said"
