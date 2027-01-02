#!/bin/sh
# release.sh WHAT... makes the files of a release of M9 Studio in
# build/release/VERSION/, VERSION being the file VERSION's:
#   source    m9studio-VERSION.tar.gz, the sources of HEAD (git archive)
#             and build/mapdata, the map files
#   lib       m9studio-lib-PLATFORM-VERSION.tar.gz, the desktop libraries
#             of this system built with Free Pascal: lib/PLATFORM/libm9gui
#             and, where SynEdit is, libm9code
#   windows   m9studio-lib-windows-x86_64-VERSION.tar.gz, the same for
#             Windows, built on Linux with MinGW (as build-windows.sh does)
#   ide       m9studio-ide-PLATFORM-VERSION.tar.gz, the Studio ready to
#             run on this system: the sources, lib/PLATFORM, and the IDE,
#             ClaudeTools and m9form built in build/; it needs m9c only
#   apps      m9studio-apps-PLATFORM-VERSION.tar.gz, the examples ($APPS)
#             as programs of this system, a folder each with its library,
#             and CurveServer, the server of Curve's page; they need no m9c
#   winide    m9studio-ide-windows-x86_64-VERSION.zip, as ide, for Windows,
#             built on Linux with MinGW; m9ide.cmd starts it
#   winapps   m9studio-apps-windows-x86_64-VERSION.zip, as apps, for Windows
#   web       m9studio-web-VERSION.tar.gz, the examples ($PAGES) as web
#             pages, a folder each, for any web server
#   setup     the installer of this system (examples/Setup): Setup with its
#             library, SetupCmd and UninstallCmd beside it, the
#             uninstaller's window in uninstall/; on Linux
#             m9studio-setup-PLATFORM-VERSION.tar.gz, on macOS
#             m9studio-setup-PLATFORM-VERSION.dmg with M9 Studio Setup.app
#   winsetup  m9studio-setup-windows-x86_64-VERSION.exe, one file: the
#             starter (examples/Setup/Unwrap.m9), the installer's folder as
#             a tar.gz after it, and a trailer, M9SETUP1 and its length
#   sums      SHA256SUMS of all the files there
# A tree with lib/PLATFORM/ in it builds programs without Free Pascal
# (build-native.sh, build-windows.sh); install.sh puts it there.
# test/release.sh holds what this makes.  .github/workflows/release.yml
# runs it on each system.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
VERSION=$(cat VERSION)
R=$HERE/build/release/$VERSION
mkdir -p "$R"
# the examples given as programs, and as pages (Grid's page is not built:
# its data module reaches the network, which a page cannot)
APPS="examples/Notes.project examples/Mean.form examples/GuiMean.m9 examples/Grid/Grid.form examples/Curve/Curve.form examples/Flock/Flock.form"
PAGES="examples/Notes.project examples/Mean.form examples/GuiMean.m9 examples/Curve/Curve.form examples/Flock/Flock.form"
name () { _n=$(basename "$1"); echo "${_n%.*}"; }
say () { echo "release: $*"; }

# a tar.gz with the same bytes for the same files, where GNU tar is
pack () {        # pack ARCHIVE DIR PATH...
  _a=$1; _d=$2; shift 2
  if tar --version 2> /dev/null | grep -q GNU; then
    tar -C "$_d" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - "$@" | gzip -n > "$_a"
  else
    # the Mac's tar: no ._ files and no extended attributes, which a Linux
    # tar unpacks as clutter or warns of, one line for each file
    COPYFILE_DISABLE=1 tar --no-xattrs --no-mac-metadata -C "$_d" -cf - "$@" | gzip -n > "$_a"
  fi
}

libs () {        # libs PLATFORM BUILD-SCRIPT DIR NAME...
  _p=$1; _b=$2; _from=$3; shift 3
  T=$(mktemp -d)
  mkdir -p "$T/lib/$_p"
  M9STUDIO_FROM_SOURCE=1 M9STUDIO_OUT=$T/out sh "$_b" test/Draw.m9 > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
  if M9STUDIO_FROM_SOURCE=1 M9STUDIO_OUT=$T/out sh "$_b" test/Tools.m9 > "$T/log2" 2>&1; then :
  else say "no code editor for $_p: $(grep -m1 -i 'synedit\|fail' "$T/log2")"; fi
  for n in "$@"; do
    f=$(ls "$_from"/$n 2> /dev/null | head -1)
    [ -z "$f" ] || cp "$f" "$T/lib/$_p/"
  done
  [ -n "$(ls "$T/lib/$_p")" ] || { say "FAIL: no library was built for $_p"; exit 1; }
  pack "$R/m9studio-lib-$_p-$VERSION.tar.gz" "$T" "lib/$_p"
  say "lib/$_p: $(ls "$T/lib/$_p" | tr '\n' ' ')"
  rm -rf "$T"
}

# zipped where Windows' Explorer opens it, packed as pack does elsewhere
zipup () {       # zipup ARCHIVE DIR PATH
  ( cd "$2" && find "$3" -exec touch -h -d @315532800 {} + 2> /dev/null; rm -f "$1"; find "$3" | LC_ALL=C sort | zip -X -q -@ "$1" )
}

# the map files a program's maps draw with (Curve's): build/mapdata, which
# tools/mapdata.sh fills from the viewer kit; ci/release.sh brings them
maps () {
  [ -f "$HERE/build/mapdata/mapdata.pin" ] || { say "FAIL: no build/mapdata: tools/mapdata.sh fills it"; exit 1; }
}

# the Studio of HEAD, put in T/m9studio-VERSION, for ide and winide,
# with the map files, which the IDE's builds copy from it; built with
# this tree's Lazarus unless LAZARUS names one
tree () {
  maps
  T=$(mktemp -d); S=$T/m9studio-$VERSION
  # HEAD's files; on a CI host the tree is HEAD's git archive, no repository
  if git rev-parse --git-dir > /dev/null 2>&1; then
    git archive --format=tar --prefix="m9studio-$VERSION/" HEAD | tar -C "$T" -xf -
  else
    mkdir "$S"; tar -cf - --exclude=./build --exclude=./out . | tar -C "$S" -xf -
  fi
  mkdir -p "$S/build"; cp -R "$HERE/build/mapdata" "$S/build/"
  LAZARUS=${LAZARUS:-$HERE/build/lazarus}; export LAZARUS
}

# keep only what a user runs: the programs, their libraries and pictures,
# not the objects the build left (BUILD-DIR/NAME.d, m9form.d.*)
trim () {        # trim DIR
  find "$1" -depth -type d \( -name '*.d' -o -name '*.d.*' \) -exec rm -rf {} +
}

for what in "$@"; do
  case $what in
  source)
    [ -z "$(git status --porcelain -- . ':!build' 2> /dev/null)" ] || say "the tree has changes that are not committed: the tarball is HEAD's"
    # HEAD's files and the map files, which the installed Studio's builds
    # copy beside a program with a map (Curve); no repository has them
    tree
    if tar --version 2> /dev/null | grep -q GNU; then ( cd "$T" && tar -cf - "m9studio-$VERSION" ) | gzip -n > "$R/m9studio-$VERSION.tar.gz"
    else ( cd "$T" && COPYFILE_DISABLE=1 tar --no-xattrs --no-mac-metadata -cf - "m9studio-$VERSION" ) | gzip -n > "$R/m9studio-$VERSION.tar.gz"
    fi
    rm -rf "$T"
    say "m9studio-$VERSION.tar.gz of $(git rev-parse --short HEAD), with build/mapdata" ;;
  lib)
    P=$(platform)
    case $P in macos-*) SO=dylib ;; *) SO=so ;; esac
    libs "$P" build-native.sh "$HERE/build/native" "libm9gui.$SO" "libm9code.$SO" ;;
  windows)
    libs windows-x86_64 build-windows.sh "$HERE/build/windows.d/lib" m9gui.dll m9code.dll ;;
  ide)
    P=$(platform); case $P in macos-*) SO=dylib ;; *) SO=so ;; esac
    tree
    ( cd "$S" && sh build-native.sh ide/Ide.project && sh build-native.sh ide/ClaudeTools.m9 ) > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
    mkdir -p "$S/lib/$P"
    for n in libm9gui.$SO libm9code.$SO; do cp "$S/build/native/$n" "$S/lib/$P/"; done
    [ -x "$S/build/tools/m9form" ] || { say "FAIL: no m9form was built"; exit 1; }
    trim "$S/build"
    pack "$R/m9studio-ide-$P-$VERSION.tar.gz" "$T" "m9studio-$VERSION"
    say "m9studio-ide-$P: $(cd "$S/build" && ls native tools | grep -v ':' | tr '\n' ' ')"
    rm -rf "$T" ;;
  winide)
    tree
    # test/Draw.m9, a program without a code editor, has m9gui.dll built,
    # which the IDE's own builds of such programs take from lib/
    for p in ide/Ide.project ide/ClaudeTools.m9 tools/m9form.m9 test/Draw.m9; do
      ( cd "$S" && sh build-windows.sh $p ) > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
    done
    mkdir -p "$S/build/native" "$S/build/tools" "$S/lib/windows-x86_64"
    cp -R "$S/build/windows/Ide/." "$S/build/native/"
    cp "$S/build/windows/ClaudeTools/ClaudeTools.exe" "$S/build/native/"
    cp "$S/build/windows/m9form/m9form.exe" "$S/build/tools/"
    cp "$S/build/windows.d/lib/m9gui.dll" "$S/build/windows.d/lib/m9code.dll" "$S/lib/windows-x86_64/"
    cp "$S/build/windows.d/lib/m9gui.dll" "$S/build/native/"
    # not the cross build's own: m9's Windows package, SQLite's source, a Linux m9form
    mkdir "$T/aside"; for d in windows windows.d m9win sqlite tools/m9form; do [ ! -e "$S/build/$d" ] || mv "$S/build/$d" "$T/aside/"; done
    trim "$S/build"
    # m9ide.cmd: the m9c of M9C, else the one on PATH, else the one install.ps1 put in place
    printf '@echo off\r\nrem M9 Studio %s, ready built: the IDE needs m9c (m9'"'"'s Windows package, 0.34.0 or later) and Git for Windows\r\nif not defined M9C for /f "delims=" %%%%i in ('"'"'where m9c.exe 2^>nul'"'"') do if not defined M9C set "M9C=%%%%i"\r\nif not defined M9C for /d %%%%d in ("%%LOCALAPPDATA%%\\M9Studio\\m9\\m9-*") do if exist "%%%%d\\bin\\m9c.exe" set "M9C=%%%%d\\bin\\m9c.exe"\r\nif not defined M9C (echo m9ide: there is no m9c.exe: install m9'"'"'s Windows package, or name its m9c.exe in M9C & pause & exit /b 1)\r\nstart "" "%%~dp0build\\native\\Ide.exe" %%*\r\n' "$VERSION" > "$S/m9ide.cmd"
    zipup "$R/m9studio-ide-windows-x86_64-$VERSION.zip" "$T" "m9studio-$VERSION"
    say "m9studio-ide-windows-x86_64: $(cd "$S/build" && ls native tools | grep -v ':' | tr '\n' ' ')"
    rm -rf "$T" ;;
  apps|winapps)
    maps; T=$(mktemp -d); A=$T/m9studio-apps-$VERSION; mkdir -p "$A"
    for p in $APPS examples/Curve/CurveServer.m9; do
      n=$(name "$p"); mkdir "$A/$n"
      if [ $what = apps ]; then
        M9STUDIO_OUT=$T/out sh build-native.sh "$p" > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
        cp "$T/out/native/$n" "$A/$n/"
        # the library beside each program: on macOS a server names it too
        for l in "$T/out/native"/libm9gui.* "$T/out/native/map"; do [ ! -e "$l" ] || cp -R "$l" "$A/$n/"; done
      else
        M9STUDIO_OUT=$T/out sh build-windows.sh "$p" > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
        cp -R "$T/out/windows/$n/." "$A/$n/"
      fi
    done
    if [ $what = apps ]; then
      P=$(platform); pack "$R/m9studio-apps-$P-$VERSION.tar.gz" "$T" "m9studio-apps-$VERSION"
    else
      P=windows-x86_64; zipup "$R/m9studio-apps-$P-$VERSION.zip" "$T" "m9studio-apps-$VERSION"
    fi
    say "m9studio-apps-$P: $(ls "$A" | tr '\n' ' ')"
    rm -rf "$T" ;;
  web)
    maps; T=$(mktemp -d); A=$T/m9studio-web-$VERSION; mkdir -p "$A"
    for p in $PAGES; do
      n=$(name "$p")
      M9STUDIO_OUT=$T/out sh build-web.sh "$p" > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
      cp -R "$T/out/web/$n" "$A/"
      [ ! -f "$T/out/web/$n.data" ] || cp "$T/out/web/$n.data" "$A/"
    done
    pack "$R/m9studio-web-$VERSION.tar.gz" "$T" "m9studio-web-$VERSION"
    say "m9studio-web: $(ls "$A" | tr '\n' ' ')"
    rm -rf "$T" ;;
  setup)
    P=$(platform); T=$(mktemp -d)
    for p in Setup Uninstall; do
      M9STUDIO_OUT=$T/out sh build-native.sh examples/Setup/$p.project > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
    done
    case $P in
    macos-*) A="$T/dmg/M9 Studio Setup.app"; D=$A/Contents/MacOS ;;
    *) D=$T/m9studio-setup-$VERSION ;;
    esac
    mkdir -p "$D/uninstall" "$T/cmd"
    cp "$T/out/native/Setup" "$T/out/native"/libm9gui.* "$D/"
    cp "$T/out/native/Uninstall" "$T/out/native"/libm9gui.* "$D/uninstall/"
    for p in SetupCmd UninstallCmd; do
      ( cd "$T/cmd" && "${M9C:-m9c}" --make -I "$HERE/examples/Setup" -o $p "$HERE/examples/Setup/$p.m9" ) > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
      cp "$T/cmd/$p" "$D/"
    done
    case $P in
    macos-*)
      mkdir -p "$A/Contents/Resources"; cp ide/icon/m9studio.icns "$A/Contents/Resources/"
      printf '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0">\n<dict>\n  <key>CFBundleName</key><string>M9 Studio Setup</string>\n  <key>CFBundleIdentifier</key><string>io.github.atverm.m9studio.setup</string>\n  <key>CFBundleExecutable</key><string>Setup</string>\n  <key>CFBundleIconFile</key><string>m9studio</string>\n  <key>CFBundlePackageType</key><string>APPL</string>\n  <key>CFBundleShortVersionString</key><string>%s</string>\n  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>\n</dict>\n</plist>\n' "$VERSION" > "$A/Contents/Info.plist"
      rm -f "$R/m9studio-setup-$P-$VERSION.dmg"
      COPYFILE_DISABLE=1 hdiutil create -quiet -volname "M9 Studio $VERSION" -srcfolder "$T/dmg" -format UDZO "$R/m9studio-setup-$P-$VERSION.dmg"
      say "m9studio-setup-$P-$VERSION.dmg: M9 Studio Setup.app" ;;
    *)
      pack "$R/m9studio-setup-$P-$VERSION.tar.gz" "$T" "m9studio-setup-$VERSION"
      say "m9studio-setup-$P: $(ls "$D" | tr '\n' ' ')" ;;
    esac
    rm -rf "$T" ;;
  winsetup)
    T=$(mktemp -d); D=$T/m9studio-setup-$VERSION; mkdir -p "$D/uninstall"
    for p in Setup.project SetupCmd.m9 UninstallCmd.m9 Uninstall.project; do
      M9STUDIO_OUT=$T/out sh build-windows.sh examples/Setup/$p > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
    done
    cp -R "$T/out/windows/Setup/." "$T/out/windows/SetupCmd/." "$T/out/windows/UninstallCmd/." "$D/"
    cp -R "$T/out/windows/Uninstall/." "$D/uninstall/"
    # the starter, which opens no console
    M9STUDIO_OUT=$T/out M9WIN_WINDOWED=yes sh build-windows.sh examples/Setup/Unwrap.m9 > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
    pack "$T/payload.tar.gz" "$T" "m9studio-setup-$VERSION"
    n=$(wc -c < "$T/payload.tar.gz" | tr -d ' ')
    { cat "$T/out/windows/Unwrap/Unwrap.exe" "$T/payload.tar.gz"; printf 'M9SETUP1%016d' "$n"; } > "$R/m9studio-setup-windows-x86_64-$VERSION.exe"
    say "m9studio-setup-windows-x86_64-$VERSION.exe: the starter and $(ls "$D" | tr '\n' ' ')"
    rm -rf "$T" ;;
  sums)
    cd "$R"
    # the kinds there are: a host makes only some (ls fails on the others)
    F=$(ls m9studio-*.tar.gz m9studio-*.zip m9studio-*.exe m9studio-*.dmg 2> /dev/null || :)
    if command -v sha256sum > /dev/null; then sha256sum $F > SHA256SUMS
    else shasum -a 256 $F > SHA256SUMS; fi
    say "SHA256SUMS of $(wc -l < SHA256SUMS | tr -d ' ') files" ;;
  *) echo "usage: release.sh source | lib | windows | ide | apps | winide | winapps | web | sums ..."; exit 2 ;;
  esac
done
