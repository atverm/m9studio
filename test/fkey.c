/* fkey N [ctrl] [shift] presses and lets go of F1 to F12 by its keycode,
   holding Control or Shift when asked and no other key.  xdotool 3.2016
   holds Alt down for an F key when the keymap gives the F keys seven
   levels (xkb-data 2.46, Ubuntu 26.04). */
#include <X11/Xlib.h>
#include <X11/keysym.h>
#include <X11/extensions/XTest.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main (int argc, char **argv) {
  int n = argc >= 2 ? atoi (argv[1]) : 0;
  if (n < 1 || n > 12) { fprintf (stderr, "usage: fkey 1..12 [ctrl] [shift]\n") ; return 2 ; }
  Display *d = XOpenDisplay (NULL) ;
  if (!d) { fprintf (stderr, "fkey: no display\n") ; return 1 ; }
  KeyCode held[2] ; int h = 0 ;
  for (int i = 2; i < argc; i++) {
    KeySym s = !strcmp (argv[i], "ctrl") ? XK_Control_L : !strcmp (argv[i], "shift") ? XK_Shift_L : NoSymbol ;
    if (s == NoSymbol || h == 2) { fprintf (stderr, "fkey: no such modifier: %s\n", argv[i]) ; return 2 ; }
    held[h++] = XKeysymToKeycode (d, s) ;
  }
  KeyCode k = XKeysymToKeycode (d, XK_F1 + n - 1) ;
  if (!k) { fprintf (stderr, "fkey: no key F%d\n", n) ; return 1 ; }
  for (int i = 0; i < h; i++) XTestFakeKeyEvent (d, held[i], True, 0) ;
  XTestFakeKeyEvent (d, k, True, 0) ;
  XTestFakeKeyEvent (d, k, False, 0) ;
  for (int i = h - 1; i >= 0; i--) XTestFakeKeyEvent (d, held[i], False, 0) ;
  XCloseDisplay (d) ;
  return 0 ;
}
