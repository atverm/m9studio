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
JS ("width")    int js_width (int c);
JS ("height")   int js_height (int c);
JS ("set_str")  int js_set_str (int c, int prop, int i, int j, const void *text, int n);
JS ("str_len")  int js_str_len (int c, int prop, int i, int j);
JS ("str")      int js_str (int c, int prop, int i, int j, void *buf, int cap);
JS ("set_int")  int js_set_int (int c, int prop, int i, int v);
JS ("int")      int js_int (int c, int prop, int i);
JS ("draw")     int js_draw (int c, int what, int x1, int y1, int x2, int y2, const void *text, int n);
JS ("window")   int js_window (int c, int what, int by);
JS ("show")     int js_show (void);
JS ("park")     void js_park (void);

int m9gui_open (const void *title, int n, int w, int h) { return js_open (title, n, w, h); }
int m9gui_add (int kind, int parent, const void *text, int n, int x, int y, int w, int h)
{ return js_add (kind, parent, text, n, x, y, w, h); }
int m9gui_bounds (int c, int x, int y, int w, int h) { return js_bounds (c, x, y, w, h); }
int m9gui_width (int c) { return js_width (c); }
int m9gui_height (int c) { return js_height (c); }
int m9gui_set_str (int c, int prop, int i, int j, const void *text, int n) { return js_set_str (c, prop, i, j, text, n); }
int m9gui_str_len (int c, int prop, int i, int j) { return js_str_len (c, prop, i, j); }
int m9gui_str (int c, int prop, int i, int j, void *buf, int cap) { return js_str (c, prop, i, j, buf, cap); }
int m9gui_set_int (int c, int prop, int i, int v) { return js_set_int (c, prop, i, v); }
int m9gui_int (int c, int prop, int i) { return js_int (c, prop, i); }
int m9gui_draw (int c, int what, int x1, int y1, int x2, int y2, const void *text, int n)
{ return js_draw (c, what, x1, y1, x2, y2, text, n); }
int m9gui_window (int c, int what, int by) { return js_window (c, what, by); }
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
