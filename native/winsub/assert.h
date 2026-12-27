/* assert.h for a native Windows build with m9's gcc subset, which carries
   only the headers m9c's own builds open (2026-12-27).  SQLite's
   amalgamation includes it; the Studio builds SQLite with NDEBUG, where
   assert does nothing, as here. */
#ifndef M9_WINSUB_ASSERT_H
#define M9_WINSUB_ASSERT_H
#define assert(e) ((void) 0)
#endif
