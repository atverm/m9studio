/* The calls into m9gui.dll on 64-bit Windows, with xmm6 to xmm15 kept.

   A function there has to leave those registers as it found them.  Free
   Pascal 3.2.2 saves all 16 bytes of each and sets 8 aside, so that a
   variable beside them may be written over the upper half, and the
   caller, which had a string's address and length in one, finds the
   string gone.  In the LCL that happens in setting a DateEdit, among
   others.  test/win64.sh holds this file to it.

   Naming the registers as clobbered has GCC save them on the way in and
   put them back on the way out.  The program is linked with this file,
   and so finds these functions before those of the library, which are
   behind __imp_. */
#include <stdint.h>

#define TOUCH __asm__ volatile ("" : : : "xmm6", "xmm7", "xmm8", "xmm9", "xmm10", \
                                "xmm11", "xmm12", "xmm13", "xmm14", "xmm15")
#define KEEP(name, params, args) \
  extern int32_t (*__imp_##name) params; \
  int32_t name params { TOUCH; int32_t r = __imp_##name args; TOUCH; return r; }

typedef int32_t I;
typedef const void *P;

KEEP (m9gui_open, (P title, I n, I w, I h), (title, n, w, h))
KEEP (m9gui_add, (I kind, I parent, P text, I n, I x, I y, I w, I h), (kind, parent, text, n, x, y, w, h))
KEEP (m9gui_bounds, (I c, I x, I y, I w, I h), (c, x, y, w, h))
KEEP (m9gui_width, (I c), (c))
KEEP (m9gui_height, (I c), (c))
KEEP (m9gui_window, (I c, I what, I by), (c, what, by))
KEEP (m9gui_set_str, (I c, I prop, I i, I j, P text, I n), (c, prop, i, j, text, n))
KEEP (m9gui_str_len, (I c, I prop, I i, I j), (c, prop, i, j))
KEEP (m9gui_str, (I c, I prop, I i, I j, void *buf, I cap), (c, prop, i, j, buf, cap))
KEEP (m9gui_set_int, (I c, I prop, I i, I v), (c, prop, i, v))
KEEP (m9gui_int, (I c, I prop, I i), (c, prop, i))
KEEP (m9gui_draw, (I c, I what, I x1, I y1, I x2, I y2, P text, I n), (c, what, x1, y1, x2, y2, text, n))
KEEP (m9gui_show, (void), ())
KEEP (m9gui_next, (void *control), (control))

extern void (*__imp_m9gui_park) (void);
void m9gui_park (void) { TOUCH; __imp_m9gui_park (); TOUCH; }
