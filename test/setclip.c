/* setclip FILE puts the text of FILE on the X clipboard, as a user's copy
   in another program does, and answers for it until another program takes
   the clipboard over, or 30 seconds have gone.  The steps of a test start
   it in the background with `shell', before a paste.  No error is quiet:
   it ends with status 1 and says why. */
#include <X11/Xlib.h>
#include <X11/Xatom.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

int main (int argc, char **argv) {
  if (argc != 2) { fprintf (stderr, "usage: setclip FILE\n") ; return 2 ; }
  FILE *f = fopen (argv[1], "rb") ;
  if (!f) { perror (argv[1]) ; return 1 ; }
  static char text[1 << 20] ;
  size_t n = fread (text, 1, sizeof text, f) ;
  fclose (f) ;
  Display *d = XOpenDisplay (NULL) ;
  if (!d) { fprintf (stderr, "setclip: no display\n") ; return 1 ; }
  Window w = XCreateSimpleWindow (d, DefaultRootWindow (d), 0, 0, 1, 1, 0, 0, 0) ;
  Atom clip = XInternAtom (d, "CLIPBOARD", False), utf8 = XInternAtom (d, "UTF8_STRING", False) ;
  Atom targets = XInternAtom (d, "TARGETS", False), plain = XInternAtom (d, "text/plain;charset=utf-8", False) ;
  XSetSelectionOwner (d, clip, w, CurrentTime) ;
  if (XGetSelectionOwner (d, clip) != w) { fprintf (stderr, "setclip: the clipboard was not given\n") ; return 1 ; }
  XFlush (d) ;
  time_t end = time (NULL) + 30 ;
  while (time (NULL) < end) {
    if (!XPending (d)) { usleep (10000) ; continue ; }
    XEvent e ;
    XNextEvent (d, &e) ;
    if (e.type == SelectionClear) break ;
    if (e.type != SelectionRequest) continue ;
    XSelectionRequestEvent *r = &e.xselectionrequest ;
    XSelectionEvent s = { .type = SelectionNotify, .display = d, .requestor = r->requestor,
                          .selection = r->selection, .target = r->target, .property = r->property,
                          .time = r->time } ;
    if (r->target == targets) {
      Atom have[] = { targets, utf8, plain, XA_STRING } ;
      XChangeProperty (d, r->requestor, r->property, XA_ATOM, 32, PropModeReplace, (unsigned char *) have, 4) ;
    } else if (r->target == utf8 || r->target == plain || r->target == XA_STRING) {
      XChangeProperty (d, r->requestor, r->property, r->target, 8, PropModeReplace, (unsigned char *) text, (int) n) ;
    } else
      s.property = None ;
    XSendEvent (d, r->requestor, False, 0, (XEvent *) &s) ;
    XFlush (d) ;
  }
  XCloseDisplay (d) ;
  return 0 ;
}
