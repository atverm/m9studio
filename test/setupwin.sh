#!/bin/sh
# setupwin.sh RELEASE holds examples/Setup without its window (SetupCmd,
# UninstallCmd; docs/installer-plan.md, stage 2) on the Windows machine
# M9_WINVM names (an ssh host whose shell is PowerShell).  Both are built
# here by build-windows.sh, as the release builds its Windows programs:
# its TLS (Http) is linked there, which m9c --make on Windows leaves out.
# M9_WIN_M9C names the m9c.exe the IDE is installed with.  RELEASE is a folder
# with SHA256SUMS and the ready-built Studio for Windows.  Every folder is
# one of the run's own: the desktop and the Start menu (APPDATA) too, and
# the registry key is one of the run's (M9SETUP_KEY), so nothing of a real
# installation is touched:
#   installed  every entry of installed.txt is there; m9studio.conf names
#              the folders; the examples copied; the desktop's and the
#              Start menu's shortcuts start launch.cmd with the icon, in
#              the projects folder; the key names the uninstaller
#   removed    a file put in the installation folder: the uninstaller, run
#              from there (so from a copy of itself), keeps it and names
#              it, exits 3; the run's folder is as it was but for the
#              projects, the data folder and that file; the key is gone
#   refused    the ready-built Studio with one octet changed: refused, and
#              nothing is written (the control)
# It deletes nothing there: each run has its own id.
set -e
cd "$(dirname "$0")/.."
HOST=${M9_WINVM:?names the Windows machine, an ssh host}
R=$(realpath "${1:?the release folder}")
WM9C=${M9_WIN_M9C:-C:/m9/m9-0.34.0-windows-x86_64/bin/m9c.exe}
fail () { echo "setupwin: FAIL: $1"; [ ! -f "${2:-}" ] || tail -15 "$2"; exit 1; }
on () { ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" "$@" 2>&1 | grep -v -E '^\*\*' | tr -d '\r'; }
Z=$(ls "$R"/m9studio-ide-windows-x86_64-*.zip 2> /dev/null | head -1)
[ -f "$R/SHA256SUMS" ] && [ -n "$Z" ] || fail "no SHA256SUMS or ready-built Studio for Windows in $R"
ID=$$-$(date +%s); C=C:/m9try/setupwin-$ID; X=$C/x; W=$(mktemp -d)
KEY="HKCU\\Software\\M9SetupTest\\$ID"
on "New-Item -ItemType Directory -Force '$C/src','$C/rel','$C/bad','$X/desk','$X/appdata' | Out-Null" > /dev/null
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
E=$(ls "$R"/m9studio-setup-windows-x86_64-*.exe 2> /dev/null | head -1)
if [ -n "$E" ]; then
  unwrap "$E" "$W/pkg" > "$W/unwrap" 2>&1 || fail "the installer for Windows does not unpack" "$W/unwrap"
  scp -q -o BatchMode=yes -r "$W"/pkg/m9studio-setup-*/. "$HOST:$C/src/" || fail "copying the installer to $HOST"
  from="from the release's M9StudioSetup"
else
  for p in SetupCmd UninstallCmd; do
    sh build-windows.sh examples/Setup/$p.m9 > "$W/$p.make" 2>&1 || fail "building $p for Windows" "$W/$p.make"
    scp -q -o BatchMode=yes build/windows/$p/* "$HOST:$C/src/" || fail "copying $p to $HOST"
  done
  from="built here for Windows"
fi
scp -q -o BatchMode=yes "$R/SHA256SUMS" "$Z" "$HOST:$C/rel/" || fail "copying the release to $HOST"
on "Copy-Item '$C/rel/*' '$C/bad/'; \$f = (Get-ChildItem '$C/bad/*.zip').FullName; \$b = [IO.File]::ReadAllBytes(\$f); \$b[100] = \$b[100] -bxor 1; [IO.File]::WriteAllBytes(\$f, \$b)" > /dev/null

# every file and folder under X, relative, / between parts
snap () { on "Get-ChildItem -Recurse -Force '$X' | ForEach-Object { \$_.FullName.Substring((Resolve-Path '$X').Path.Length).Replace('\\', '/') + \$(if (\$_.PSIsContainer) { '/' } else { ' ' + \$_.Length }) } | Sort-Object" > "$1"; }
run () {         # run NAME PROGRAM ARGS: there, with the run's APPDATA and key; its output in W/NAME, its exit code echoed
  # through cmd, whose redirection keeps the program's lines as they are
  # (PowerShell's wraps a line of stderr at its width)
  _p=$(echo "$2" | tr / '\\')
  on "\$env:APPDATA = (Resolve-Path '$X/appdata').Path; \$env:M9SETUP_KEY = '$KEY';
      cmd /c '$_p $3 > $C/$1.log 2>&1'; \"rc=\$LASTEXITCODE\"" | tail -1
  scp -q -o BatchMode=yes "$HOST:$C/$1.log" "$W/$1" 2> /dev/null || : > "$W/$1"
  if [ "$(head -c 2 "$W/$1" | od -An -tx1 | tr -d ' ')" = fffe ]; then iconv -f UTF-16 -t UTF-8 "$W/$1" > "$W/$1.u"; else cp "$W/$1" "$W/$1.u"; fi
  tr -d '\r' < "$W/$1.u" > "$W/$1"
}

# ---- installed
snap "$W/before"
rc=$(run install "$C/src/SetupCmd.exe" "--from $C/rel --install $X/inst --data $X/data --projects $X/proj --desktop $X/desk --m9c $WM9C")
[ "$rc" = rc=0 ] || fail "SetupCmd" "$W/install"
got=$(on "\$bad = 0; \$nf = 0; \$nd = 0; foreach (\$l in Get-Content '$X/data/installed.txt') { \$k, \$p = \$l -split \"\`t\", 2;
            if (\$k -eq 'file') { \$nf++ }; if (\$k -eq 'folder') { \$nd++ };
            if ((\$k -eq 'file' -or \$k -eq 'folder') -and -not (Test-Path -LiteralPath \$p)) { \$bad++ } };
            if (\$nf -eq 0 -or \$nd -eq 0) { \$bad = \"none-checked\" }; \"missing=\$bad\";
          (Get-Content '$X/data/installed.txt').Count")
[ "$(echo "$got" | head -1)" = missing=0 ] || fail "installed.txt names what is not there: $got" "$W/install"
n=$(echo "$got" | tail -1)
got=$(on "Select-String -Path '$X/inst/m9studio.conf' -Pattern '^data=$X/data\$' -Quiet; Select-String -Path '$X/inst/m9studio.conf' -Pattern '^projects=$X/proj\$' -Quiet;
          Test-Path '$X/proj/examples/Mean.form'")
[ "$(echo $got)" = "True True True" ] || fail "m9studio.conf's folders, the examples: $(echo $got)" "$W/install"
for lnk in "$X/desk/M9 Studio.lnk" "$X/appdata/Microsoft/Windows/Start Menu/Programs/M9 Studio.lnk"; do
  got=$(on "\$s = (New-Object -ComObject WScript.Shell).CreateShortcut((Resolve-Path '$lnk').Path);
            \$s.TargetPath -like '*\\inst\\launch.cmd'; \$s.IconLocation -like '*\\ide\\icon\\m9studio.ico,0'; Test-Path (\$s.IconLocation -replace ',0\$', '');
            (Resolve-Path \$s.WorkingDirectory).Path -eq (Resolve-Path '$X/proj').Path")
  [ "$(echo $got)" = "True True True True" ] || fail "$lnk: its target, icon and folder: $(echo $got)" "$W/install"
done
# Uninstall runs the uninstaller's window when it came with the installer,
# else UninstallCmd; its quiet form always UninstallCmd
want=UninstallCmd.exe; [ -z "$E" ] || want='uninstall\\Uninstall.exe'
got=$(on "(reg query '$KEY' /v UninstallString | Select-String '$want') -ne \$null; (reg query '$KEY' /v QuietUninstallString | Select-String 'UninstallCmd.exe') -ne \$null")
[ "$(echo $got)" = "True True" ] || fail "the key does not name the uninstallers: $(echo $got)" "$W/install"
said="on $HOST, $from: $n entries in installed.txt, each there; m9studio.conf names the folders; the examples copied; the desktop's and Start menu's shortcuts start launch.cmd with the icon, in the projects folder; the key names the uninstallers"

# ---- removed, from the installation folder
on "Set-Content -Path '$X/inst/mine.txt' -Value mine" > /dev/null
rc=$(run uninstall "$X/inst/UninstallCmd.exe" "")
[ "$rc" = rc=3 ] || fail "the uninstaller, with a file of the user's in the installation folder, ended $rc, not rc=3" "$W/uninstall"
grep -q "the installer did not put there mine.txt" "$W/uninstall" || fail "the uninstaller did not name the file it kept" "$W/uninstall"
snap "$W/after"
python3 -I - "$W/before" "$W/after" << 'PY' > "$W/same" || fail "after the uninstall the run's folder is not as it was" "$W/same"
import sys
keep = ["/proj", "/data", "/inst/mine.txt"]
def path(l): return l.rsplit(" ", 1)[0].rstrip("/") if not l.endswith("/") else l.rstrip("/")
def allowed(p): return any(p == k or p.startswith(k + "/") or k.startswith(p + "/") for k in keep)
b = set(open(sys.argv[1]).read().splitlines()); a = set(open(sys.argv[2]).read().splitlines())
gone = sorted(b - a); new = sorted(l for l in a - b if not allowed(path(l)))
for l in gone[:10]: print("gone or changed:", l)
for l in new[:10]: print("left:", l)
sys.exit(1 if gone or new else 0)
PY
got=$(on "reg query '$KEY' 2>\$null; \"rc=\$LASTEXITCODE\"" | tail -1)
[ "$got" = rc=1 ] || fail "the key $KEY is still there after the uninstall" "$W/uninstall"
got=$(on "Test-Path '$X/data/installed.txt'" | tail -1 | tr -d '\r')
[ "$got" = False ] || fail "the uninstaller left the installer's list: installing again is refused" "$W/uninstall"
said="$said; the uninstaller, run from there, kept and named a file of the user's, took back its list, left the folder as it was but for the projects, the data folder and that file, and deleted the key"

# ---- refused
on "New-Item -ItemType Directory -Force '$C/y' | Out-Null" > /dev/null
rc=$(run refused "$C/src/SetupCmd.exe" "--from $C/bad --install $C/y/inst --data $C/y/data --projects $C/y/proj --no-desktop --no-menu --m9c $WM9C")
[ "$rc" != rc=0 ] && grep -q "is not what SHA256SUMS states: refused" "$W/refused" || fail "a changed Studio was not refused" "$W/refused"
[ "$(on "(Get-ChildItem -Force '$C/y').Count")" = 0 ] || fail "a refused install wrote something in $C/y"
echo "setupwin: $said; a changed Studio refused, nothing written"
