/* macmouse PID X Y W H TEXT clicks at X, Y of the inside, W by H, of the
   window of the process PID, and types TEXT. */
#include <ApplicationServices/ApplicationServices.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

static void post (CGEventRef e) { CGEventPost (kCGHIDEventTap, e); CFRelease (e); usleep (40000); }

int main (int argc, char **argv)
{
  if (argc != 7) return 2;
  printf ("allowed to use the mouse: %d\n", (int) AXIsProcessTrusted ());
  CFArrayRef all = CGWindowListCopyWindowInfo (kCGWindowListOptionOnScreenOnly, kCGNullWindowID);
  CGRect at, best = CGRectZero;
  for (CFIndex i = 0; i < CFArrayGetCount (all); i++) {
    CFDictionaryRef w = CFArrayGetValueAtIndex (all, i);
    int pid = 0;
    CFNumberGetValue (CFDictionaryGetValue (w, kCGWindowOwnerPID), kCFNumberIntType, &pid);
    CGRectMakeWithDictionaryRepresentation (CFDictionaryGetValue (w, kCGWindowBounds), &at);
    if (pid == atoi (argv[1]) && at.size.width * at.size.height > best.size.width * best.size.height) best = at;
  }
  if (best.size.width == 0) { puts ("it has no window"); return 1; }
  printf ("window %g %g %g %g\n", best.origin.x, best.origin.y, best.size.width, best.size.height);
  /* what is above the inside is the title */
  CGPoint p = CGPointMake (best.origin.x + atoi (argv[2]),
                           best.origin.y + best.size.height - atoi (argv[5]) + atoi (argv[3]));
  post (CGEventCreateMouseEvent (NULL, kCGEventMouseMoved, p, kCGMouseButtonLeft));
  post (CGEventCreateMouseEvent (NULL, kCGEventLeftMouseDown, p, kCGMouseButtonLeft));
  post (CGEventCreateMouseEvent (NULL, kCGEventLeftMouseUp, p, kCGMouseButtonLeft));
  usleep (300000);
  for (const char *c = argv[6]; *c; c++)
    for (int down = 1; down >= 0; down--) {
      UniChar u = (UniChar) *c;
      CGEventRef e = CGEventCreateKeyboardEvent (NULL, 0, down);
      CGEventKeyboardSetUnicodeString (e, 1, &u);
      post (e);
    }
  return 0;
}
