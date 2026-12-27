#!/bin/sh
# keywords.sh holds the IDE's keyword help (ide/Keywords.m9) to the
# language report that m9c installs: the same keywords as the report's
# grammar and as many as it says, each a keyword of m9c's lexer, each
# section one of the report's headings (test/keywords/compare.py).
# M9REPORT names the report when it is not beside m9c, in
# ../share/doc/m9/M9-report.md (or .md.gz, as Debian keeps it).
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
D=$(dirname "$(dirname "$(realpath "$(command -v "$M9C")")")")/share/doc/m9
R=${M9REPORT:-$D/M9-report.md}
[ -f "$R" ] || [ -n "${M9REPORT:-}" ] || R=$D/M9-report.md.gz        # Debian's
[ -f "$R" ] || { echo "keywords: FAIL: no report at $R: name it with M9REPORT"; exit 1; }
W=$(mktemp -d)
cp test/keywords/KeywordsDump.m9 "$W/"
(cd "$W" && "$M9C" -I "$OLDPWD/ide" --make -o dump KeywordsDump.m9 > build.log 2>&1) ||
  { echo "keywords: FAIL: building the dump"; tail -5 "$W/build.log"; exit 1; }
"$W/dump" > "$W/table" || { echo "keywords: FAIL: the dump"; exit 1; }
python3 -I test/keywords/compare.py "$R" "$W/table"
