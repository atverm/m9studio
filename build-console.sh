#!/bin/sh
# build-console.sh is the IDE's builder: one shell that stays, and builds
# whenever a line comes on its input,
#   SCRIPT <tab> OUT <tab> PROGRAM [<tab> debug]
# where SCRIPT is build-native.sh or build-web.sh, OUT the folder for
# what is built (M9STUDIO_OUT) and PROGRAM the .m9, .form or .project;
# debug builds for the debugger (M9STUDIO_DEBUG).
# The script is read in a subshell of this one, not started as a new
# shell, and m9env.sh's own work is done once.  On Windows each shell or
# program started costs a tenth of a second or more in Git Bash, and a
# build started from nothing started dozens.  After each build it writes
# its last line, "m9studio: built N", N the script's exit status.  It
# ends when its input ends.
case $0 in */*) cd "${0%/*}" ;; esac
M9STUDIO_CONSOLE=1
. ./m9env.sh
TAB=$(printf '\t'); CR=$(printf '\r')
while IFS= read -r line; do
  line=${line%"$CR"}
  case $line in
  build-native.sh"$TAB"*|build-web.sh"$TAB"*)
    script=${line%%"$TAB"*}; rest=${line#*"$TAB"}
    out=${rest%%"$TAB"*}; prog=${rest#*"$TAB"}; dbg=
    case $prog in *"$TAB"debug) prog=${prog%"$TAB"debug}; dbg=1 ;; esac
    ( M9STUDIO_OUT=$out; M9STUDIO_DEBUG=$dbg; export M9STUDIO_OUT M9STUDIO_DEBUG; set -- "$prog"; . "./$script" ) 2>&1
    echo "m9studio: built $?" ;;
  '') ;;
  *) echo "build-console.sh: not a build: $line"; echo "m9studio: built 2" ;;
  esac
done
