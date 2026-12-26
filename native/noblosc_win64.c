/* noblosc_win64.c: what a Windows program of the Studio has in the place
   of the Blosc library, which ZarrStore links on Linux and macOS and which
   the Studio's Windows build has not.  A program that names ZarrStore --
   m9curve's Product does, for its hourly data -- links, and a chunk packed
   with Blosc is refused when it is read (a negative answer is Blosc's own
   way of saying it could not), as here: on Windows such data cannot be
   read yet.  Chunks not packed with Blosc are read as everywhere. */
#include <stddef.h>

int blosc_decompress_ctx (const void *src, void *dest, size_t destsize, int numinternalthreads)
{
  (void) src ; (void) dest ; (void) destsize ; (void) numinternalthreads ;
  return -1 ;
}
