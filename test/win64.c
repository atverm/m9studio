/* Does a call into m9gui.dll leave xmm6 to xmm15 as they were?  See
   native/m9gui_win64.c.  Prints what was lost, and exits with 1. */
#include <stdint.h>
#include <stdio.h>
#include <string.h>

int m9gui_open (const char *, int, int, int);
int m9gui_add (int, int, const char *, int, int, int, int, int);
int m9gui_set_str (int, int, int, int, const char *, int);
int m9gui_str_len (int, int, int, int);
int m9gui_show (void);

static const uint64_t pattern[2] = {0x1111222233334444ull, 0x5555666677778888ull};
static uint64_t after[20];
static int lost;

#define KEPT(what, call) do { \
  __asm__ volatile ("movdqu %0,%%xmm6\n movdqu %0,%%xmm7\n movdqu %0,%%xmm8\n movdqu %0,%%xmm9\n" \
                    "movdqu %0,%%xmm10\n movdqu %0,%%xmm11\n movdqu %0,%%xmm12\n movdqu %0,%%xmm13\n" \
                    "movdqu %0,%%xmm14\n movdqu %0,%%xmm15" : : "m" (pattern) : "xmm6", "xmm7", "xmm8", "xmm9", \
                    "xmm10", "xmm11", "xmm12", "xmm13", "xmm14", "xmm15"); \
  (void) (call); \
  __asm__ volatile ("movdqu %%xmm6,(%0)\n movdqu %%xmm7,16(%0)\n movdqu %%xmm8,32(%0)\n movdqu %%xmm9,48(%0)\n" \
                    "movdqu %%xmm10,64(%0)\n movdqu %%xmm11,80(%0)\n movdqu %%xmm12,96(%0)\n" \
                    "movdqu %%xmm13,112(%0)\n movdqu %%xmm14,128(%0)\n movdqu %%xmm15,144(%0)" \
                    : : "r" (after) : "memory"); \
  for (int i = 0; i < 10; i++) \
    if (memcmp (after + 2 * i, pattern, 16)) { printf ("%s: xmm%d is lost\n", what, 6 + i); lost = 1; } \
} while (0)

int main (void)
{
  int day = 0;
  KEPT ("open", m9gui_open ("M9 registers", 12, 300, 200));
  KEPT ("add", day = m9gui_add (12, 0, "2026-02-28", 10, 1, 30, 90, 24));
  KEPT ("set", m9gui_set_str (day, 0, 0, 0, "2024-02-29", 10));
  KEPT ("get", m9gui_str_len (day, 0, 0, 0));
  KEPT ("show", m9gui_show ());
  if (!lost) puts ("kept");
  return lost;
}
