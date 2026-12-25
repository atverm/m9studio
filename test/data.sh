#!/bin/sh
# data.sh [SHOT] holds Data, its drivers and the data controls (test/data):
# Python makes notes.db, a master and a detail table; Notes takes the steps
# of Notes.steps in it, printing what the user sees; its lines must be
# Notes.expect, and what Python then reads from the file notes.want.
# Python's sqlite3 is the judge of the file, Data's own reading of none.
# The same steps then run in a page, which asks m9serve, with the same
# lines and file; m9serve must refuse five requests the program does not
# make.  And on the desktop against PostgreSQL where a server answers,
# psql the judge.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "data: FAIL: $1"; [ ! -f "${2:-}" ] || cat "$2"; exit 1; }
command -v python3 > /dev/null || { echo "data: SKIP -- no python3"; exit 77; }
[ -f "$M9LIBRARY/Sqlite.m9" ] || { echo "data: SKIP -- this m9c's library has no Sqlite (m9c 0.33)"; exit 77; }
if ! sh build-native.sh test/data/Notes.form > "$W/b" 2>&1; then
  ! grep -q -- "-lsqlite3" "$W/b" || { echo "data: SKIP -- no libsqlite3 to link (libsqlite3-dev)"; exit 77; }
  fail "building Notes" "$W/b"
fi
cat > "$W/make.py" <<'PY'
import sqlite3, sys
c = sqlite3.connect (sys.argv[1])
c.executescript ('''
  CREATE TABLE note (id INTEGER PRIMARY KEY, title TEXT NOT NULL, body TEXT, done INTEGER NOT NULL DEFAULT 0);
  CREATE TABLE tag (note INTEGER REFERENCES note (id), tag TEXT NOT NULL);
''')
c.executemany ('INSERT INTO note VALUES (?, ?, ?, ?)',
               [(1, 'Shopping', 'milk\nbread', 0), (2, 'Ideas', 'M9 Studio', 1), (3, 'Ünïcode ✓', None, 0)])
c.executemany ('INSERT INTO tag VALUES (?, ?)', [(1, 'home'), (1, 'food'), (2, 'work')])
c.commit ()
PY
python3 -I - "$W/notes.db" < "$W/make.py"
cat > "$W/read.py" <<'PY'
import sqlite3, sys
c = sqlite3.connect (sys.argv[1])
for row in c.execute ('SELECT id, title, body, done FROM note ORDER BY id'): print (repr (row))
for row in c.execute ('SELECT note, tag FROM tag ORDER BY note, tag'): print (repr (row))
PY
cp test/data/Notes.steps "$W/"
( cd "$W" && sh "$HERE/test/native.sh" "$HERE/build/native/Notes" Notes.steps ${1:-} ) > "$W/out" 2> "$W/err" || fail "Notes" "$W/err"
diff test/data/Notes.expect "$W/out" > "$W/d" || fail "Notes: not what Notes.expect says" "$W/d"
python3 -I "$W/read.py" "$W/notes.db" > "$W/file"
diff test/data/notes.want "$W/file" > "$W/d" || fail "notes.db: not what notes.want says" "$W/d"
said="$(wc -l < test/data/Notes.expect) lines of a master and its detail in SQLite, and the file as expected"

# ---- the same in a page, which asks m9serve ----
if command -v node > /dev/null; then
  sh build-web.sh test/data/Notes.form > "$W/bw" 2>&1 || fail "building Notes for the page" "$W/bw"
  grep -q '"sql"' build/web/Notes.data || fail "no statements beside the page" build/web/Notes.data
  mkdir "$W/web"
  python3 -I - "$W/web/notes.db" < "$W/make.py"
  TOKEN=$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n')
  ( cd "$W/web" && M9SERVE_TOKEN=$TOKEN M9STUDIO_BROWSER=none exec sh "$HERE/m9serve.sh" "$HERE/build/web/Notes" ) > "$W/serve" 2>&1 & SP=$!
  trap 'kill $SP 2> /dev/null || :; rm -rf "$W"' EXIT
  i=0
  until URL=$(sed -n 2p "$W/serve" | grep '^http') ; do
    i=$((i+1)); [ $i -lt 300 ] || fail "m9serve does not start" "$W/serve"; sleep 0.1
  done
  BASE=${URL%%#*}; BASE=${BASE%/}
  node test/browser.mjs "$URL" test/data/Notes.steps > "$W/out.web" 2> "$W/err" || fail "Notes in the page" "$W/err"
  diff test/data/Notes.expect "$W/out.web" > "$W/d" || fail "Notes in the page: not what Notes.expect says" "$W/d"
  python3 -I "$W/read.py" "$W/web/notes.db" > "$W/file"
  diff test/data/notes.want "$W/file" > "$W/d" || fail "the page's notes.db: not what notes.want says" "$W/d"
  # what the program never asks is refused: without the token, a statement of its own, a column its query reads
  code () { curl -s -o "$W/body" -w '%{http_code}' -X POST -H 'Content-Type: application/json' "$@"; }
  [ "$(code -d '{"sql":"SELECT tag FROM tag WHERE note = :id ORDER BY tag","params":["1"]}' "$BASE/data/query")" = 403 ] ||
    fail "a request without the token is answered" "$W/body"
  [ "$(code -H "X-M9-Token: $TOKEN" -d '{"sql":"SELECT * FROM note","params":[]}' "$BASE/data/query")" = 403 ] ||
    fail "a statement that is not the program's is run" "$W/body"
  [ "$(code -H "X-M9-Token: $TOKEN" -d '{"sql":"SELECT id, title, body, done FROM note ORDER BY id","op":"update","cols":["id\" = 9 --"],"values":["x"],"key":"1","params":[]}' "$BASE/data/write")" = 403 ] ||
    fail "a column the query does not read is written" "$W/body"
  [ "$(code -H "X-M9-Token: $TOKEN" -d '{"sql":"SELECT tag FROM tag WHERE note = :id ORDER BY tag","op":"delete","cols":[],"values":[],"key":"1","params":["1"]}' "$BASE/data/write")" = 403 ] ||
    fail "a table without a key here is written" "$W/body"
  [ "$(code -H "X-M9-Token: $TOKEN" -H 'Origin: http://example.org' -d '{"sql":"SELECT tag FROM tag WHERE note = :id ORDER BY tag","params":["1"]}' "$BASE/data/query")" = 403 ] ||
    fail "another page is answered" "$W/body"
  python3 -I "$W/read.py" "$W/web/notes.db" > "$W/file"
  diff test/data/notes.want "$W/file" > "$W/d" || fail "a refused request changed notes.db" "$W/d"
  kill $SP 2> /dev/null || :
  said="$said; the same in a page through m9serve, which refused five requests the program does not make"
else
  said="$said; the page skipped -- no node"
fi

# ---- the same in PostgreSQL, where a server answers (PG* name it) ----
if ! command -v psql > /dev/null || ! psql -d postgres -Atqc 'SELECT 1' > /dev/null 2>&1; then
  echo "data: $said; PostgreSQL skipped -- no server answers"; exit 0
fi
DB=m9data$$
psql -d postgres -qc "DROP DATABASE IF EXISTS $DB" -c "CREATE DATABASE $DB" > "$W/pg" 2>&1 || fail "a database" "$W/pg"
trap 'psql -d postgres -qc "DROP DATABASE IF EXISTS $DB" > /dev/null 2>&1; rm -rf "$W"' EXIT
psql -d $DB -qv ON_ERROR_STOP=1 > "$W/pg" 2>&1 <<'SQL' || fail "the schema" "$W/pg"
CREATE TABLE note (id serial PRIMARY KEY, title text NOT NULL, body text, done integer NOT NULL DEFAULT 0);
CREATE TABLE tag (note integer REFERENCES note (id), tag text NOT NULL);
INSERT INTO note VALUES (1, 'Shopping', E'milk\nbread', 0), (2, 'Ideas', 'M9 Studio', 1), (3, 'Ünïcode ✓', NULL, 0);
SELECT setval ('note_id_seq', 3);
INSERT INTO tag VALUES (1, 'home'), (1, 'food'), (2, 'work');
SQL
# the form, with its Connection's Driver and Database the server's; its program made beside it
mkdir "$W/p"
sed -e "s/^    Driver = SQLite$/    Driver = Postgres/" -e "s/^    Database = 'notes.db'$/    Database = 'dbname=$DB'/" test/data/Notes.form > "$W/p/Notes.form"
grep -q "Driver = Postgres" "$W/p/Notes.form" || fail "the form for PostgreSQL" "$W/p/Notes.form"
cp test/data/NotesForm.m9 test/data/Notes.steps "$W/p/"
M9STUDIO_OUT=$W/pgbuild sh build-native.sh "$W/p/Notes.form" > "$W/b" 2>&1 || fail "building Notes for PostgreSQL" "$W/b"
( cd "$W/p" && sh "$HERE/test/native.sh" "$W/pgbuild/native/Notes" Notes.steps ) > "$W/out.pg" 2> "$W/err" || fail "Notes on PostgreSQL" "$W/err"
sed 's/^refused: .*/refused: null value in column "title" of relation "note" violates not-null constraint/' test/data/Notes.expect > "$W/pg.expect"
diff "$W/pg.expect" "$W/out.pg" > "$W/d" || fail "Notes on PostgreSQL: not what Notes.expect says, PostgreSQL's words for the refusal" "$W/d"
psql -d $DB -Atq -c "SELECT json_build_array (id, title, body, done) FROM note ORDER BY id" \
                -c "SELECT json_build_array (note, tag) FROM tag ORDER BY note, tag" > "$W/file" 2>&1
diff test/data/pg.want "$W/file" > "$W/d" || fail "the database: not what pg.want says" "$W/d"
echo "data: $said; the same in PostgreSQL $(psql -d postgres -Atqc 'SHOW server_version' | cut -d' ' -f1), read back by psql"
