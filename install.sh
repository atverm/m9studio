#!/bin/sh
# install.sh installs M9 Studio on Linux or macOS from a release, with the
# release's own installer (examples/Setup, docs/installer-plan.md):
#
#   curl -fsSL https://raw.githubusercontent.com/atverm/m9studio/main/install.sh | sh
#
# or, with options, save it and run  sh install.sh [options]
#
#   1. the release's SHA256SUMS, and its installer for this system:
#      m9studio-setup-PLATFORM-VERSION, a tarball on Linux and a disk image
#      on a Mac, held to the SHA-256 SHA256SUMS states.  One that differs
#      is refused, and nothing is installed.
#   2. the installer's SetupCmd, with the options given: it checks for m9c
#      (0.34.0 or later; it says how to get one when there is none), fetches
#      the ready-built Studio and holds it to its SHA-256, installs it, the
#      examples in the projects folder, M9 Studio on the desktop and in the
#      menu, the command m9ide (and with --designer the designer in a
#      browser, m9studio), and writes the list the uninstaller takes back.
#      Its lines begin "setup: ".  The folders, unless given:
#        Linux  ~/.local/share/m9studio, data ~/.config/m9studio
#        macOS  ~/Library/M9Studio, data ~/Library/Application Support/M9Studio
#        both   projects ~/Documents/M9Studio, commands ~/.local/bin
#   To take it away again: INSTALL/UninstallCmd (--remove-data the settings
#   too), or "Uninstall M9 Studio": in the menu on Linux, in INSTALL on a Mac.
#
# Options, given to SetupCmd: --install DIR, --data DIR, --projects DIR,
# --bin DIR, --designer, --desktop DIR, --no-desktop, --no-menu, --m9c PATH.
# M9STUDIO_FROM names where the release's files are, an address or a
# folder; else the latest release on GitHub.  A Studio that the install
# scripts before 0.2.1 put in ~/.m9studio is named, and left as it is.
set -e
FROM=${M9STUDIO_FROM:-https://github.com/atverm/m9studio/releases/latest/download}
say () { echo "install: $*"; }
die () { echo "install: $*" >&2; exit 1; }
usage="usage: install.sh [--install DIR] [--data DIR] [--projects DIR] [--bin DIR] [--designer] [--desktop DIR] [--no-desktop] [--no-menu] [--m9c PATH]"
n=$#; i=0
while [ $i -lt $n ]; do
  case $1 in
  --install|--data|--projects|--bin|--desktop|--m9c)
    [ $i -lt $((n - 1)) ] || die "$usage"
    set -- "$@" "$1" "$2"; shift 2; i=$((i + 2)) ;;
  --designer|--no-desktop|--no-menu|--yes)
    set -- "$@" "$1"; shift; i=$((i + 1)) ;;
  *) die "$usage" ;;
  esac
done

case $(uname -s) in Darwin) OS=macos ;; Linux) OS=linux ;; *) die "this script is for Linux and macOS; on Windows, install.ps1" ;; esac
case $(uname -m) in x86_64|amd64) ARCH=x86_64 ;; arm64|aarch64) ARCH=arm64 ;; *) ARCH=$(uname -m) ;; esac
P=$OS-$ARCH
[ ! -d "$HOME/.m9studio" ] ||
  say "an M9 Studio of the earlier install scripts is in $HOME/.m9studio; it is left as it is (rm -rf $HOME/.m9studio removes it)"

W=$(mktemp -d); M=
trap '[ -z "$M" ] || hdiutil detach -quiet "$M" 2> /dev/null || :; rm -rf "$W"' EXIT
fetch () {       # fetch NAME: from FROM into W
  case $FROM in
  http://*|https://*)
    if command -v curl > /dev/null; then curl -fsSL -o "$W/$1" "$FROM/$1" || die "$1 cannot be fetched from $FROM"
    elif command -v wget > /dev/null; then wget -q -O "$W/$1" "$FROM/$1" || die "$1 cannot be fetched from $FROM"
    else die "there is no curl and no wget to fetch the release with"; fi ;;
  *) [ -f "$FROM/$1" ] || die "$1 is not in $FROM"; cp "$FROM/$1" "$W/$1" ;;
  esac
}
sha256 () { if command -v sha256sum > /dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }

# ---- 1. the installer
say "M9 Studio for $P, from $FROM"
fetch SHA256SUMS
case $OS in macos) KIND=dmg ;; *) KIND=tar.gz ;; esac
NAME=$(awk -v p="m9studio-setup-$P-" -v k=".$KIND" '{ n = $2; sub(/^\*/, "", n); if (index(n, p) == 1 && substr(n, length(n) - length(k) + 1) == k) { print n; exit } }' "$W/SHA256SUMS")
[ -n "$NAME" ] || die "the release has no installer for $P"
SUM=$(awk -v n="$NAME" '{ m = $2; sub(/^\*/, "", m); if (m == n) { print tolower($1); exit } }' "$W/SHA256SUMS")
fetch "$NAME"
[ "$(sha256 "$W/$NAME")" = "$SUM" ] || die "$NAME is not what SHA256SUMS states: refused, nothing is installed"
say "$NAME: SHA-256 as stated"
case $OS in
macos)
  M=$W/dmg; mkdir "$M"
  hdiutil attach -quiet -nobrowse -readonly -mountpoint "$M" "$W/$NAME" || { M=; die "$NAME does not open"; }
  S="$M/M9 Studio Setup.app/Contents/MacOS" ;;
*)
  tar -C "$W" -xzf "$W/$NAME" || die "$NAME cannot be unpacked"
  S=$(ls -d "$W"/m9studio-setup-*/ | head -1); S=${S%/} ;;
esac
[ -x "$S/SetupCmd" ] || die "$NAME has no SetupCmd"

# ---- 2. the install, by the installer
rc=0; "$S/SetupCmd" --from "$FROM" "$@" || rc=$?
[ $rc = 0 ] || die "the installer stopped (its last line says why)"
