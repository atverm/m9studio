"""make.py FILE makes the database of test/data: notes and their tags.
test/data.sh and test/ide/data.steps use it."""
import sqlite3, sys
c = sqlite3.connect (sys.argv[1])
c.executescript ('''
  CREATE TABLE note (id INTEGER PRIMARY KEY, title TEXT NOT NULL, body TEXT, done INTEGER NOT NULL DEFAULT 0, kind TEXT);
  CREATE TABLE tag (note INTEGER REFERENCES note (id), tag TEXT NOT NULL);
''')
c.executemany ('INSERT INTO note VALUES (?, ?, ?, ?, ?)',
               [(1, 'Shopping', 'milk\nbread', 0, 'later'), (2, 'Ideas', 'M9 Studio', 1, 'someday'), (3, 'Ünïcode ✓', None, 0, 'later')])
c.executemany ('INSERT INTO tag VALUES (?, ?)', [(1, 'home'), (1, 'food'), (2, 'work')])
c.commit ()
