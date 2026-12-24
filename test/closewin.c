/* closewin WINDOW asks a window to close as a window manager does: a
   WM_DELETE_WINDOW message.  xdotool can only destroy one, which a
   program sees as its display going away. */
#include <stdlib.h>
#include <string.h>
#include <X11/Xlib.h>
int main (int argc, char **argv)
{
  Display *d = XOpenDisplay (NULL);
  XEvent e;
  if (d == NULL || argc != 2) return 1;
  memset (&e, 0, sizeof e);
  e.xclient.type = ClientMessage;
  e.xclient.window = strtoul (argv[1], NULL, 0);
  e.xclient.message_type = XInternAtom (d, "WM_PROTOCOLS", False);
  e.xclient.format = 32;
  e.xclient.data.l[0] = (long) XInternAtom (d, "WM_DELETE_WINDOW", False);
  XSendEvent (d, e.xclient.window, False, NoEventMask, &e);
  XCloseDisplay (d);
  return 0;
}
