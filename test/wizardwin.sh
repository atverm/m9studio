#!/bin/sh
# wizardwin.sh RELEASE holds examples/Setup's windows on the Windows machine
# M9_WINVM names, driven there by test/winvm.sh (windrive, in the session
# of the user who is logged on), as test/wizard.sh does on Linux.  All four
# programs are built here by build-windows.sh and laid out as the release
# gives them.  The run's folder stands for the user's home: USERPROFILE,
# LOCALAPPDATA and APPDATA point into it, so the wizard's defaults land
# there, and the registry key is the run's own (M9SETUP_KEY):
#   wizard     Next through the pages, Install, "Open M9 Studio now"
#              unticked, Finish: installed.txt there, every entry in it
#              there, the shortcuts on the desktop and in the Start menu,
#              the key naming the uninstaller's window
#   remover    Uninstall.exe, started where it is installed (it moves its
#              own files aside first): Uninstall, Close: the home is as it
#              was but for the projects and the data folder, the key gone
# RELEASE is a folder with SHA256SUMS and the ready-built Studio for
# Windows.  M9_WIN_M9C names the m9c.exe there.  It deletes nothing there.
set -e
cd "$(dirname "$0")/.."
HOST=${M9_WINVM:?names the Windows machine, an ssh host}
R=$(realpath "${1:?the release folder}")
WM9C=${M9_WIN_M9C:-C:/m9/m9-0.34.0-windows-x86_64/bin/m9c.exe}
fail () { echo "wizardwin: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
on () { ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" "$@" 2>&1 | grep -v -E '^\*\*' | tr -d '\r'; }
Z=$(ls "$R"/m9studio-ide-windows-x86_64-*.zip 2> /dev/null | head -1)
[ -f "$R/SHA256SUMS" ] && [ -n "$Z" ] || fail "no SHA256SUMS or ready-built Studio for Windows in $R"
command -v x86_64-w64-mingw32-gcc > /dev/null || { echo "wizardwin: skipped: no MinGW for windrive"; exit 77; }
W=$(mktemp -d); ID=$$-$(date +%s); NAME=wizwin-$ID; C=C:/m9try/$NAME; HOMEW=$C/home
KEY="HKCU\\Software\\M9SetupTest\\$ID"

# the release's installer for Windows, one file: its folder unpacked here
# as Unwrap does (the trailer M9SETUP1 and the tar.gz's length)
unwrap () {      # unwrap EXE DIR
  python3 -I - "$1" "$2" << 'PY'
import io, sys, tarfile
b = open(sys.argv[1], "rb").read(); n = int(b[-16:])
assert b[-24:-16] == b"M9SETUP1"
t = tarfile.open(fileobj=io.BytesIO(b[-24 - n:-24]))
for m in t.getmembers():
    assert not m.name.startswith("/") and ".." not in m.name.split("/")
t.extractall(sys.argv[2])
PY
}
# ---- the release's installer, else built here and laid out as it gives them
L=$W/$NAME; mkdir -p "$L/uninstall" "$L/rel" "$L/home/Desktop" "$L/home/Documents" "$L/home/AppData/Local" "$L/home/AppData/Roaming"
E=$(ls "$R"/m9studio-setup-windows-x86_64-*.exe 2> /dev/null | head -1)
if [ -n "$E" ]; then
  unwrap "$E" "$W/pkg" > "$W/unwrap" 2>&1 || fail "the installer for Windows does not unpack" "$W/unwrap"
  cp -R "$W"/pkg/m9studio-setup-*/. "$L/"; cp "$E" "$L/M9StudioSetup.exe"; from="the release's M9StudioSetup"
else
  for p in Setup.project SetupCmd.m9 UninstallCmd.m9 Uninstall.project; do
    sh build-windows.sh examples/Setup/$p > "$W/$p.make" 2>&1 || fail "building $p for Windows" "$W/$p.make"
  done
  cp build/windows/Setup/* build/windows/SetupCmd/* build/windows/UninstallCmd/* "$L/"
  cp build/windows/Uninstall/* "$L/uninstall/"; from="built here"
fi
cp "$R/SHA256SUMS" "$Z" "$L/rel/"
x86_64-w64-mingw32-gcc -O1 -w test/windrive.c -lgdi32 -o "$L/windrive.exe" 2> "$W/windrive.make" || fail "building windrive" "$W/windrive.make"
printf '%s\n' "USERPROFILE=$HOMEW" "LOCALAPPDATA=$HOMEW/AppData/Local" "APPDATA=$HOMEW/AppData/Roaming" \
  "M9SETUP_KEY=$KEY" "M9SETUP_FROM=$C/rel" "M9C=$WM9C" | tr / '\\' > "$L/env.txt"

snap () { on "Get-ChildItem -Recurse -Force '$HOMEW' | ForEach-Object { \$_.FullName.Substring((Resolve-Path '$HOMEW').Path.Length).Replace('\\', '/') + \$(if (\$_.PSIsContainer) { '/' } else { ' ' + \$_.Length }) } | Sort-Object" > "$1"; }

# ---- the one file, as a double-click starts it: it unpacks the folder into
# the temporary folder and starts Setup there, whose window is seen (a
# window of the starter's child), and Cancel ends both; what Setup said
# comes back through the starter
if [ -f "$L/M9StudioSetup.exe" ]; then
  printf 'click 541 383\n' > "$W/start.steps"
  sh test/winvm.sh "$L" M9StudioSetup.exe "$W/start.steps" > "$W/start.out" 2> "$W/start.err" || fail "M9StudioSetup.exe on $HOST" "$W/start.err"
  grep -qx 'wizard: cancelled, nothing changed' "$W/start.out" || fail "M9StudioSetup.exe did not start Setup, or Cancel was not heard" "$W/start.out"
  said0="M9StudioSetup.exe unpacked the installer and started Setup, whose window took Cancel; "
fi

# ---- wizard
cat > "$W/wizard.steps" << 'EOF'
until wizard: page Welcome
click 441 383
until wizard: page Folders
click 441 383
until wizard: page What else
click 441 383
until wizard: page Installing
until wizard: SetupCmd ended with 0
click 441 383
until wizard: page Done
click 30 146
click 441 383
EOF
# the home as scp makes it, before the wizard runs: winvm copies L, then runs
first=yes
sh test/winvm.sh "$L" Setup.exe "$W/wizard.steps" > "$W/wizard.out" 2> "$W/wizard.err" || fail "the wizard on $HOST" "$W/wizard.err"
! grep -q 'wizard: M9 Studio started' "$W/wizard.out" || fail "the IDE was started, with Open M9 Studio now unticked" "$W/wizard.out"
I=$HOMEW/AppData/Local/Programs/M9Studio; DATA=$HOMEW/AppData/Local/M9Studio
got=$(on "\$bad = 0; \$nf = 0; \$nd = 0; foreach (\$l in Get-Content '$DATA/installed.txt') { \$k, \$p = \$l -split \"\`t\", 2;
            if (\$k -eq 'file') { \$nf++ }; if (\$k -eq 'folder') { \$nd++ };
            if ((\$k -eq 'file' -or \$k -eq 'folder') -and -not (Test-Path -LiteralPath \$p)) { \$bad++ } };
            if (\$nf -eq 0 -or \$nd -eq 0) { \$bad = \"none-checked\" }; \"missing=\$bad\";
          Test-Path '$HOMEW/Desktop/M9 Studio.lnk'; Test-Path '$HOMEW/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/M9 Studio.lnk';
          (reg query '$KEY' /v UninstallString | Select-String 'uninstall\\\\Uninstall.exe') -ne \$null")
[ "$(echo $got)" = "missing=0 True True True" ] || fail "after the wizard: the list's entries, the two shortcuts, the key: $(echo $got)" "$W/wizard.out"
said="on $HOST, $from: ${said0:-}the wizard, Next through its pages, installed into the run's home: every entry of installed.txt there, the desktop's and Start menu's shortcuts, the key naming the uninstaller's window; no IDE started"

# ---- remover, where it is installed
snap "$W/before"
M=$W/$NAME-r; mkdir -p "$M"; cp "$L/windrive.exe" "$M/"
cat > "$W/remover.steps" << 'EOF'
until remover: ready
click 441 383
until remover: UninstallCmd ended with 0
click 541 383
EOF
sh test/winvm.sh "$M" "$I/uninstall/Uninstall.exe" "$W/remover.steps" > "$W/remover.out" 2> "$W/remover.err" || fail "the uninstaller's window on $HOST" "$W/remover.err"
grep -q 'remover: moved aside' "$W/remover.out" || fail "the uninstaller's window did not move its files aside" "$W/remover.out"
snap "$W/after"
python3 -I - "$W/before" "$W/after" << 'PY' > "$W/same" || fail "after the uninstaller's window the home is not as it was" "$W/same"
import sys
# what the wizard installed goes, the projects and the data folder stay,
# but for the installer's list and sums in it
keep = ["/Documents/M9Studio", "/AppData/Local/M9Studio"]
def path(l): return l.rstrip("/") if l.endswith("/") else l.rsplit(" ", 1)[0]
def ours(p): return p.startswith("/AppData/Local/Programs") or p.endswith("M9 Studio.lnk")
def kept(p): return any(p == k or p.startswith(k + "/") for k in keep)
# the installer's own in the data folder, its list and the release's sums, go
def installers(p): return p == "/AppData/Local/M9Studio/installed.txt" or p.startswith("/AppData/Local/M9Studio/release")
b = open(sys.argv[1]).read().splitlines(); a = set(open(sys.argv[2]).read().splitlines())
left = sorted(l for l in a if ours(path(l)) or installers(path(l)))
lost = sorted(l for l in b if kept(path(l)) and not installers(path(l)) and l not in a)
for l in left[:10]: print("left:", l)
for l in lost[:10]: print("lost:", l)
sys.exit(1 if left or lost else 0)
PY
got=$(on "reg query '$KEY' 2>\$null; \"rc=\$LASTEXITCODE\"" | tail -1)
[ "$got" = rc=1 ] || fail "the key $KEY is still there after the uninstall" "$W/remover.out"
echo "wizardwin: $said; the uninstaller's window, where it is installed, moved its files aside, took away the Studio, its shortcuts and its list, kept the projects and the data folder, deleted the key"
