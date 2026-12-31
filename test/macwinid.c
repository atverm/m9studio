/* macwinid TITLE: the CGWindowID of the first on-screen window whose
   title begins with TITLE, for screencapture -l; exit 1 when there is
   none (test/macedit.sh). */
#include <CoreGraphics/CoreGraphics.h>
#include <stdio.h>
#include <string.h>

int main (int argc, char **argv) {
  if (argc != 2) return 2;
  CFArrayRef list = CGWindowListCopyWindowInfo (kCGWindowListOptionOnScreenOnly, kCGNullWindowID);
  if (!list) return 1;
  for (CFIndex i = 0; i < CFArrayGetCount (list); i++) {
    CFDictionaryRef w = CFArrayGetValueAtIndex (list, i);
    CFStringRef name = CFDictionaryGetValue (w, kCGWindowName);
    char buf[256];
    if (name && CFStringGetCString (name, buf, sizeof buf, kCFStringEncodingUTF8) && strncmp (buf, argv[1], strlen (argv[1])) == 0) {
      int id = 0;
      CFNumberGetValue (CFDictionaryGetValue (w, kCGWindowNumber), kCFNumberIntType, &id);
      printf ("%d\n", id);
      return 0;
    }
  }
  return 1;
}
