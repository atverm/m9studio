/* nopq_win64.c: what a Windows program of the Studio has in the place of
   libpq, which the cross build has no Windows build of.  A connection is
   refused, with the reason as the error, so a program that names Pg (the
   IDE does, for its data controls) builds and runs, and says why it
   cannot reach a PostgreSQL server.  SQLite is compiled in (tools/sqlite.sh). */
#include <stddef.h>

static const char why[] = "PostgreSQL is not in this Windows build of the Studio (no libpq): use SQLite";

void *PQconnectdb (const char *info) { (void) info ; return NULL ; }
int PQstatus (void *c) { (void) c ; return 1 ; }                   /* CONNECTION_BAD */
int PQconsumeInput (void *c) { (void) c ; return 0 ; }
void PQfinish (void *c) { (void) c ; }
const char *PQerrorMessage (void *c) { (void) c ; return why ; }
void *m9_pq_exec (void *c, const void *sql, const void *block, int n) { (void) c ; (void) sql ; (void) block ; (void) n ; return NULL ; }
void *m9_pq_exec_timed (void *c, const void *sql, const void *block, int n, int ms, void *how)
{ (void) c ; (void) sql ; (void) block ; (void) n ; (void) ms ; (void) how ; return NULL ; }
void *PQexec (void *c, const char *sql) { (void) c ; (void) sql ; return NULL ; }
int PQresultStatus (void *r) { (void) r ; return 7 ; }              /* PGRES_FATAL_ERROR */
const char *PQresultErrorMessage (void *r) { (void) r ; return why ; }
const char *PQcmdTuples (void *r) { (void) r ; return "" ; }
int PQntuples (void *r) { (void) r ; return 0 ; }
int PQnfields (void *r) { (void) r ; return 0 ; }
const char *PQfname (void *r, int col) { (void) r ; (void) col ; return "" ; }
const char *PQgetvalue (void *r, int row, int col) { (void) r ; (void) row ; (void) col ; return "" ; }
int PQgetlength (void *r, int row, int col) { (void) r ; (void) row ; (void) col ; return 0 ; }
int PQgetisnull (void *r, int row, int col) { (void) r ; (void) row ; (void) col ; return 1 ; }
void PQclear (void *r) { (void) r ; }
