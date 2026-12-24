/* gui_web.c is Gui's window in a web page: its C names, each
   handed on to web/gui.js, and the two calls the page makes.  It has
   no state; the page has it. */

#include <stdint.h>
#include "m9rt.h"
#include "Gui.h"

#define JS(name) __attribute__ ((import_module ("m9gui"), import_name (name)))
#define PAGE(name) __attribute__ ((export_name (name)))

JS ("open")     int js_open (const void *title, int n, int w, int h);
JS ("add")      int js_add (int kind, int parent, const void *text, int n, int x, int y, int w, int h);
JS ("bounds")   int js_bounds (int c, int x, int y, int w, int h);
JS ("width")    int js_width (void);
JS ("height")   int js_height (void);
JS ("set_text") int js_set_text (int c, const void *text, int n);
JS ("text_len") int js_text_len (int c);
JS ("text")     int js_text (int c, void *buf, int cap);
JS ("show")     int js_show (void);
JS ("park")     void js_park (void);

int m9gui_open (const void *title, int n, int w, int h) { return js_open (title, n, w, h); }
int m9gui_add (int kind, int parent, const void *text, int n, int x, int y, int w, int h)
{ return js_add (kind, parent, text, n, x, y, w, h); }
int m9gui_bounds (int c, int x, int y, int w, int h) { return js_bounds (c, x, y, w, h); }
int m9gui_width (void) { return js_width (); }
int m9gui_height (void) { return js_height (); }
int m9gui_set_text (int c, const void *text, int n) { return js_set_text (c, text, n); }
int m9gui_text_len (int c) { return js_text_len (c); }
int m9gui_text (int c, void *buf, int cap) { return js_text (c, buf, cap); }
int m9gui_show (void) { return js_show (); }
int m9gui_next (void *control) { (void) control; return -1; }   /* the page delivers */

/* js_park throws, and gui.js catches what it threw outside m9gui_main.
   The program's stack is left as it stands, so what lies on it lives. */
void m9gui_park (void) { js_park (); __builtin_unreachable (); }

int main (int argc, char **argv);

PAGE ("m9gui_main") int m9gui_main (void)
{
  static char name[] = "page";
  static char *argv[] = { name, NULL };
  return main (1, argv);
}

/* 0, or 1 when the program let something escape, which Gui.Deliver is
   written not to do. */
PAGE ("m9gui_event") int m9gui_event (int control, int event)
{
  m9_state err = {0};
  m9_pool frame = {0};
  err.res = &frame;
  Gui_Deliver (control, event, &err);
  m9_pool_free (&frame);
  return err.exc != NULL;
}
