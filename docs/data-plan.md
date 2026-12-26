# Data in M9 Studio

A plan, for stage 4 of `docs/gui-plan.md` in `m9c`: "SQLite, data
controls, the web service". *Done when* one master-detail program runs
on the desktop and in the browser. It also sets what the IDE's palette
and inspector (stage 2 of `docs/ide-plan.md`) must allow for, since
those come first.

## What a Lazarus user knows

SQLdb puts five things in a form: a connection (`TPQConnection`,
`TSQLite3Connection`), a transaction, a query with its SQL, a
`TDataSource`, and the controls that show fields: `TDBGrid`, `TDBEdit`,
`TDBMemo`, `TDBCheckBox`, `TDBComboBox`, `TDBLookupComboBox`, `TDBText`,
`TDBNavigator`. At design time the query can be made active, and the
grid shows real rows in the designer. Master and detail: the detail
query's `DataSource` is the master's, and a parameter `:id` takes the
master's field of that name.

What bites Lazarus users, and what we can do better:

- Changes are lost without `ApplyUpdates` *and* the transaction's
  `Commit`. Here a post is written at once, in one transaction of its own.
- The password stands in the `.lfm`, and so in version control. Here a
  form names a connection, and the secret is never in a file of the
  project.
- A query that is active at design time opens again when the program
  starts, with the designer's settings. Here design-time rows are only
  in the designer.

## What a user writes

```
Connection Db
  Driver = Postgres
  Database = 'service=notes'
end
Query Notes
  Connection = Db
  SQL = ['SELECT id, title, body FROM note ORDER BY title']
end
Query Tags
  Connection = Db
  Master = Notes
  SQL = ['SELECT tag FROM tag WHERE note = :id']
end
DBGrid NotesGrid  Query = Notes  Align = Left  end
DBEdit TitleEdit  Query = Notes  Field = 'title'  end
DBMemo BodyMemo   Query = Notes  Field = 'body'  end
DBGrid TagsGrid   Query = Tags  end
DBNavigator Nav   Query = Notes  end
```

and in code, as now, only what is its own:

```
PROCEDURE NotesAfterPost (VAR f: Form) RAISES Gui.GuiError =
BEGIN
  Gui.SetText (f.ui.Status, 'saved')
END NotesAfterPost ;
```

`Connection` and `Query` stand in the tray, as `Timer` does. There is no
`DataSource` and no transaction: a control names its query, and a query
its master. The import from Lazarus folds a `TDataSource` into the query
it points to, and drops the transaction with a line in the report.

## How it works

- **A module `Data`** in `src/` keeps, for each query, its rows and the
  current row. It fills the controls that name it when the row moves,
  and on a post writes what they hold. The generated `Ui` module ties
  them together, as it does events now.
- **Opening answers later, on both sides.** A page cannot wait for the
  network, so `Data.Open (q)` returns at once, and `AfterOpen` comes
  when the rows are there. The desktop does the same, so that one
  program text means one thing. `ShowModal` was solved this way.
- **Writing.** A query can be changed when it reads one table and has
  that table's key among its columns. `Data` then writes the `UPDATE`,
  `INSERT` and `DELETE` itself, with parameters, never with the values
  in the text. Any other query is read-only, and the inspector says so.
- **Values are text** in the controls, as `Pg.Cell` gives them, and
  `NULL` is its own state, not `''`. A `DBCheckBox` reads `t`/`f` and
  `1`/`0`.
- **Errors.** A refused statement raises `Data.DataError` with the
  server's words, and the control keeps what the user typed.

### The database

- **PostgreSQL** through `Pg`, which is there and gated.
- **SQLite** needs a module `Sqlite` in `m9c`'s library: open, prepare,
  bind, step, columns, close. Its oracle is Python's `sqlite3` reading
  the same file.

  Part of this is there, in the `maps` project: `SqliteFile.m9` writes a
  whole SQLite file in plain M9, b-trees, overflow pages and all, and its
  gate has SQLite read 3,044 rows back. It never reads and runs no SQL,
  so it cannot be behind a query. What it gives: its `Value` (Null, Int,
  Real, Text, Blob) as the cell type of `Sqlite`, the test databases,
  written without SQLite, and its gate's way of holding a file to
  SQLite. It could move to `m9c`'s library beside `Sqlite`. *Recommended:* SQLite's own single C file, kept with
  an `ORIGIN.md`, compiled into the program. Then nothing has to be
  installed on Windows, and the page can have it too (below).

### In the browser

A page cannot open a database connection. **`m9serve` answers for it**:
the build writes, beside the page, the list of the form's queries with
their SQL, and the server runs exactly those, with the page's parameter
values, and the writes `Data` would make. A page that sends any other
SQL is refused. That list, not the page, says what can be done to the
database.

The server is M9 (`HttpServer`, `Pg`, `Sqlite`), takes the connection's
secret from its own environment, listens on loopback unless told
otherwise, and wants the session's token, as the designer does now.

A program whose data is not a database has a server half of its own:
`PROGServer.m9` beside it, a main module over `src/Serve.m9` (what
m9serve is made of: the page's files, the port, the token) with its own
handlers. `build-web.sh` builds it as `PROG.server` beside the page, and
`m9serve.sh` runs it in m9serve's place. Modules in `page/` beside the
program come before its own in the page's build. `examples/Curve` is
the first (docs/demo-plan.md).

Later, and not for 1.0: SQLite inside the page, on a file the browser
keeps, for programs that need no server.

### The secret

A connection's `Database` is a name: `service=notes` for PostgreSQL
(`pg_service.conf`, and `.pgpass` or `PGPASSWORD`), a file name for
SQLite. The form file never holds a password, and the import moves one
it finds into the report, not into the form.

## In the IDE

What this asks of stage 2, which comes first:

- **The tray** holds `Connection` and `Query`, as it does `Timer`.
- **References** are chosen from a list (`Query = Notes`), as `Action`
  is now; `Master` lists only the queries of the same connection.
- **A field** is chosen from the query's columns. The IDE asks the
  database for them with the query and no rows (`LIMIT 0`), when it can
  reach it, and takes typed text when it cannot.
- **SQL** is edited in a `CodeEdit` of its own, and checked by asking
  the database to prepare it, with the error at its place.
- **Live rows**: a query switched on in the designer fills its grid
  there, from the IDE's own connection. That is what convinces a
  Lazarus user, and it never goes into the form file.

So the inspector is built with a way to ask for a property's choices,
and the palette with a tab for data, before any of the data exists.

## Steps

1. `Sqlite` in `m9c`, gated against Python. *Done* (2026-12-25): it has
   `Pg`'s shape, text first, and each cell's storage class instead of
   `SqliteFile`'s `Value`. It links the system's SQLite. The Studio's
   builds are to compile SQLite's single source once into a library of
   their own and put it first, so that its programs carry one SQLite
   everywhere: a shim compiled at every link would cost half a minute
   each time.
2. `Connection`, `Query` and `Data` on the desktop, with a test database
   for each driver in the test container: a master-detail program that
   opens, moves, edits, posts, deletes and refuses. *Done for SQLite*
   (2026-12-25): `src/Data.m9`, its driver `src/DataSqlite.m9`, and
   `test/data.sh`, whose judge of the file is Python's sqlite3. A driver
   is a record of procedure values, so a program links only the database
   it uses. *And for PostgreSQL*: `src/DataPg.m9`, over `m9c`'s `Pg`,
   which gained `NullParam` for it. `test/data.sh` runs the same steps
   against a server where one answers, and `psql` reads the database
   back; only PostgreSQL's words for the refusal differ.
3. The data controls: `DBGrid`, `DBEdit`, `DBMemo`, `DBCheckBox`,
   `DBComboBox`, `DBText`, `DBNavigator`. `DBLookupComboBox` after.
   *Done*, on the desktop on Linux; `DBComboBox` since 2026-12-26, a
   field's value chosen from its Items or typed, in Notes as a note's
   kind, on the desktop, in a page and on PostgreSQL. They are the
   controls they look like, made by `Gui`; Data fills them. A program
   whose form has data gives Data every event first (`Data.Heard`), and
   the form's own handlers still run. Not yet: Windows (it needs the
   Studio's own build of SQLite), the page (step 4), the IDE's field
   list and live rows (step 5), and the navigator drawn in the designer.
4. The server for the page, and the same program and steps there, with
   the same expected lines. *Done* (2026-12-25). The generator writes
   `NAME.data`, the form's statements, and the page build puts them
   beside the page, out of what is served. In a page `Data` asks
   `m9serve` (`Gui.Fetch`, the answer an event `Answer`) and does what
   follows when the answer comes. `DataCore.Serve` runs only a statement
   of the list, and builds a write itself from it, of columns it reads,
   by its table's key. A request needs the session's token, from the
   address's fragment. The page takes `web/m9/DataSqlite.m9` and
   `DataPg.m9`, which ask the server, in place of the drivers.
   `DataCore` is what `Data` and the server share, and needs no window.
5. The import of SQLdb forms, and the IDE's field list, SQL check and
   live rows. *The IDE's part is done* (2026-12-25): a data control's
   Field is chosen from its query's columns, a query picked in the
   designer has its SQL run with no rows and the database's words for a
   mistake in the status line, and View > Show the data (Ctrl+Alt+D)
   fills the drawing's grids and fields with the first rows, a detail's
   from the master's first row, never into the form. A DBEdit and a
   DBText show their field's name until then, and a navigator its
   buttons, as in Lazarus. An SQLite file is looked for beside the form,
   and never made. `test/ide/data.steps`, in stage5. The import of SQLdb
   forms is still to do.

*Done when* the master-detail program prints the same lines on Linux,
in Chromium and on Windows, against PostgreSQL and against SQLite, and
the server refuses a statement that is not in the form.

## Gates

- The same steps and expected lines on every side, as now, with the
  database's state after them compared too (`pg_dump`, or the SQLite
  file read by Python).
- Sabotages: a statement not in the form sent to the server; a post
  without the key; a value with a quote in it; a password in a form
  file. Each must be refused by name.
- No password in any file the build or the designer writes.

## Honest limits

- Two databases. Others are left out until someone asks: each is a
  module like `Pg`.
- No cached updates, no transactions spanning several posts, no
  calculated fields in the form. A program that needs them uses `Pg` or
  `Sqlite` itself.
- A query that takes long holds the desktop window until it ends: `Pg`'s
  timeout limits it. Running it beside the window comes later.

## Decisions

1. **No `DataSource` and no transaction** in the form: a control names
   its query. *Recommended: yes.* The import folds them away.
2. **A post is written at once**, each in its own transaction.
   *Recommended: yes.*
3. **SQLite compiled in** from its single C file, on every side.
   *Recommended: yes.* The other way is the system's library on Linux
   and macOS and a DLL that is carried on Windows.
4. **The page's database goes through `m9serve`**, which runs only the
   form's own statements. *Recommended: yes.*
