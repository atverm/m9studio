/* windrive PROG STEPS [SHOT] is native.sh for Windows itself: it starts
   PROG, feeds it STEPS with the mouse and the keyboard, closes its window
   and prints what it printed.  native.sh says what the steps are.  SHOT.bmp
   and SHOT2.bmp are pictures of the screen.

   Places are of the window's inside, which begins below the menu here, so
   that `offset' says nothing.

   UNTIL TEXT and WHEEL X Y N are native.sh's.

   MOVETO X Y puts the window the steps are in at X Y on the screen, above
   the others, so that a picture shows it whole.

   ARGS.TXT beside STEPS, when there is one, is the program's command line
   after its name, and the program starts in that folder: so a program that
   reads files named by its arguments (examples/Curve) finds them there.
   Without one the program starts as it always did. */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <tlhelp32.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static PROCESS_INFORMATION child;
static char out[MAX_PATH], dir[MAX_PATH], saved[MAX_PATH], shot[MAX_PATH];
static HWND win, main_win, found;
static const char *titled;            /* the window `window NAME' looks for */
static int shots;
static int since;                     /* where the next `until' looks from */

static char *slurp (const char *name, DWORD *n)
{
  HANDLE f = CreateFileA (name, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, 0, NULL);
  char *b; DWORD size;
  *n = 0;
  if (f == INVALID_HANDLE_VALUE) return NULL;
  size = GetFileSize (f, NULL); b = calloc (size + 1, 1);
  ReadFile (f, b, size, n, NULL); CloseHandle (f);
  return b;
}

/* what the program printed, with the line ends of the other sides */
static void print (const char *name)
{
  DWORD n; char *b = slurp (name, &n);
  for (DWORD i = 0; i < n; i++) if (b[i] != '\r') fputc (b[i], stdout);
  free (b);
}

static void picture (const char *name)
{
  int w = GetSystemMetrics (SM_CXSCREEN), h = GetSystemMetrics (SM_CYSCREEN);
  HDC screen = GetDC (NULL), mem = CreateCompatibleDC (screen);
  BITMAPINFO bi = {{sizeof (BITMAPINFOHEADER), w, h, 1, 32, BI_RGB}};
  BITMAPFILEHEADER bf = {0x4D42, 54 + w * h * 4, 0, 0, 54};
  void *bits; HBITMAP bmp = CreateDIBSection (screen, &bi, DIB_RGB_COLORS, &bits, NULL, 0);
  FILE *f = fopen (name, "wb");
  SelectObject (mem, bmp); BitBlt (mem, 0, 0, w, h, screen, 0, 0, SRCCOPY); GdiFlush ();
  if (f) { fwrite (&bf, 1, 14, f); fwrite (&bi, 1, 40, f); fwrite (bits, 4, w * h, f); fclose (f); }
}

static void fail (const char *what, const char *arg)
{
  char name[MAX_PATH + 8];
  fprintf (stderr, "windrive: FAIL: %s %s\n", what, arg);
  if (*shot) { sprintf (name, "%s-failed.bmp", shot); picture (name); }
  TerminateProcess (child.hProcess, 1); Sleep (200);
  print (out); exit (1);
}

/* the program's, or of a program it started: a starter that unpacks the
   real one and starts it (examples/Setup/Unwrap.m9) */
static int ours (DWORD pid)
{
  HANDLE snap; PROCESSENTRY32 e; DWORD parent = 0;
  if (pid == child.dwProcessId) return 1;
  snap = CreateToolhelp32Snapshot (TH32CS_SNAPPROCESS, 0);
  if (snap == INVALID_HANDLE_VALUE) return 0;
  e.dwSize = sizeof e;
  if (Process32First (snap, &e)) do { if (e.th32ProcessID == pid) { parent = e.th32ParentProcessID; break; } } while (Process32Next (snap, &e));
  CloseHandle (snap);
  return parent == child.dwProcessId;
}

static BOOL CALLBACK look (HWND h, LPARAM dialog)
{
  DWORD pid; char s[32];
  GetWindowThreadProcessId (h, &pid);
  if (!IsWindowVisible (h) || !ours (pid)) return TRUE;
  if (dialog) { GetClassNameA (h, s, sizeof s); if (strcmp (s, "#32770")) return TRUE; }
  else if (titled) { char t[256]; GetWindowTextA (h, t, sizeof t); if (strcmp (t, titled)) return TRUE; }
  else { GetWindowTextA (h, s, sizeof s); if (strncmp (s, "M9", 2)) return TRUE; }
  found = h; return FALSE;
}

static HWND window (int dialog)
{
  for (int i = 0; i < 300; i++) {
    found = NULL; EnumWindows (look, dialog);
    if (found) return found;
    Sleep (50);
  }
  fail ("no window", dialog ? "of a dialog" : titled ? titled : "");
  return NULL;
}

static void mouse (DWORD what, int x, int y)
{
  INPUT in = {INPUT_MOUSE};
  POINT p = {x, y};
  if (what == MOUSEEVENTF_MOVE) {
    ClientToScreen (win, &p);
    in.mi.dx = (p.x * 65536 + 32768) / GetSystemMetrics (SM_CXSCREEN);
    in.mi.dy = (p.y * 65536 + 32768) / GetSystemMetrics (SM_CYSCREEN);
    what |= MOUSEEVENTF_ABSOLUTE;
  }
  in.mi.dwFlags = what; SendInput (1, &in, sizeof in); Sleep (40);
}

static void key (int vk, int up)
{
  INPUT in = {INPUT_KEYBOARD};
  in.ki.wVk = vk; in.ki.wScan = MapVirtualKey (vk, MAPVK_VK_TO_VSC);
  in.ki.dwFlags = up ? KEYEVENTF_KEYUP : 0;
  if (vk >= VK_PRIOR && vk <= VK_DELETE) in.ki.dwFlags |= KEYEVENTF_EXTENDEDKEY;
  SendInput (1, &in, sizeof in); Sleep (20);
}

/* code is VkKeyScan's: 100 shift, 200 control, 400 alt */
static void press (int code)
{
  static const int held[3] = {VK_SHIFT, VK_CONTROL, VK_MENU};
  for (int i = 0; i < 3; i++) if (code >> (8 + i) & 1) key (held[i], 0);
  key (code & 255, 0); key (code & 255, 1);
  for (int i = 2; i >= 0; i--) if (code >> (8 + i) & 1) key (held[i], 1);
}

static void type (const char *s) { for (; *s; s++) press (VkKeyScanA (*s)); }

static void named (const char *s)
{
  static const struct { const char *name; int vk; } names[] = {
    {"Tab", VK_TAB}, {"Enter", VK_RETURN}, {"Return", VK_RETURN}, {"space", VK_SPACE}, {"End", VK_END}, {"Home", VK_HOME},
    {"ArrowUp", VK_UP}, {"ArrowDown", VK_DOWN}, {"ArrowLeft", VK_LEFT}, {"ArrowRight", VK_RIGHT},
    {"Up", VK_UP}, {"Down", VK_DOWN}, {"Left", VK_LEFT}, {"Right", VK_RIGHT},          /* xdotool's names, as native.sh's steps say them */
    {"Escape", VK_ESCAPE}, {"Delete", VK_DELETE}, {"Backspace", VK_BACK}};
  int held = 0;
  if (!strncmp (s, "Control+", 8)) { held = 0x200; s += 8; }
  else if (!strncmp (s, "Shift+", 6)) { held = 0x100; s += 6; }
  for (size_t i = 0; i < sizeof names / sizeof *names; i++)
    if (!strcmp (s, names[i].name)) { press (held | names[i].vk); return; }
  if (s[0] == 'F' && atoi (s + 1) >= 1 && atoi (s + 1) <= 12) { press (held | (VK_F1 + atoi (s + 1) - 1)); return; }
  if (s[0] && !s[1]) { press (held | VkKeyScanA (*s)); return; }
  fail ("no such key:", s);
}

static void dialog (const char *folder, const char *file)
{
  char path[MAX_PATH * 2];
  HWND d = window (1);
  Sleep (1000); SetForegroundWindow (d);
  sprintf (path, "%s\\%s", folder, file);
  press (0x200 | 'A'); type (path); Sleep (300); press (VK_RETURN);
  /* a folder picker goes into the folder on Return and stays: the second
     Return is its button, which takes the folder it is in */
  for (int i = 0; i < 20 && IsWindow (d) && IsWindowVisible (d); i++) Sleep (50);
  if (IsWindow (d) && IsWindowVisible (d)) { SetForegroundWindow (d); Sleep (300); press (VK_RETURN); }
  for (int i = 0; IsWindow (d) && IsWindowVisible (d); i++) { if (i == 100) fail ("the dialog stays:", path); Sleep (50); }
  Sleep (300); SetForegroundWindow (win);
}

/* the line `want' among those printed, from line `from' on: its place, or -1 */
static int seen (const char *want, int from)
{
  DWORD size; int n = 0, at = -1; char *b = slurp (out, &size), *l;
  if (!b) return -1;
  l = b;
  for (DWORD i = 0; i <= size && at < 0; i++)
    if (i == size || b[i] == '\n') {
      int len = (int) (b + i - l); if (len > 0 && l[len - 1] == '\r') len--;
      if (n >= from && len == (int) strlen (want) && !strncmp (l, want, len)) at = n;
      n++; l = b + i + 1;
    }
  free (b); return at;
}

/* the wheel turned n times at x, y: away from the user for n > 0 */
static void wheel (int x, int y, int n)
{
  INPUT in = {INPUT_MOUSE};
  mouse (MOUSEEVENTF_MOVE, x, y);
  for (int i = 0; i < abs (n); i++) {
    in.mi.dwFlags = MOUSEEVENTF_WHEEL; in.mi.mouseData = (DWORD) (n > 0 ? WHEEL_DELTA : -WHEEL_DELTA);
    SendInput (1, &in, sizeof in); Sleep (150);
  }
}

static int lines (void)
{
  DWORD size; int n = 0; char *b = slurp (out, &size);
  for (DWORD i = 0; i < size; i++) n += b[i] == '\n';
  free (b); return n;
}

int main (int argc, char **argv)
{
  char line[512], step[32], *arg, *p, name[MAX_PATH * 2], cmd[MAX_PATH * 4], *more, *in = NULL;
  SECURITY_ATTRIBUTES sa = {sizeof sa, NULL, TRUE};
  STARTUPINFOA si = {sizeof si};
  int n, a[4]; DWORD rc; FILE *f;

  if (argc < 3) return 2;
  if (argc > 3) strcpy (shot, argv[3]);
  GetFullPathNameA (argv[2], MAX_PATH, dir, NULL); *strrchr (dir, '\\') = 0;
  GetTempPathA (MAX_PATH, name); GetLongPathNameA (name, name, MAX_PATH);
  sprintf (saved, "%sm9-%lu", name, GetCurrentProcessId ()); CreateDirectoryA (saved, NULL);
  sprintf (out, "%s.txt", saved);
  si.dwFlags = STARTF_USESTDHANDLES;
  si.hStdOutput = CreateFileA (out, GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, &sa, CREATE_ALWAYS, 0, NULL);
  DuplicateHandle (GetCurrentProcess (), GetStdHandle (STD_ERROR_HANDLE), GetCurrentProcess (), &si.hStdError, 0, TRUE, DUPLICATE_SAME_ACCESS);
  sprintf (cmd, "\"%s\"", argv[1]);
  sprintf (name, "%s\\args.txt", dir);
  { DWORD m; if ((more = slurp (name, &m)) != NULL) {
      more[strcspn (more, "\r\n")] = 0;
      if (strlen (cmd) + strlen (more) + 2 < sizeof cmd) { strcat (cmd, " ") ; strcat (cmd, more) ; }
      in = dir;
    } }
  /* the pointer where no window is: Windows tells a new window of a move
     at the pointer's place, which was the last program's last step */
  SetCursorPos (0, 0);
  if (!CreateProcessA (NULL, cmd, NULL, NULL, TRUE, 0, NULL, in, &si, &child)) { fprintf (stderr, "windrive: cannot start %s\n", argv[1]); return 1; }
  CloseHandle (si.hStdOutput);
  win = main_win = window (0);
  SetWindowPos (win, HWND_TOPMOST, 20, 20, 0, 0, SWP_NOSIZE); SetForegroundWindow (win); Sleep (300);

  if (!(f = fopen (argv[2], "r"))) fail ("no", argv[2]);
  while (fgets (line, sizeof line, f)) {
    line[strcspn (line, "\r\n")] = 0; p = line;
    if (!strncmp (p, "page ", 5) || !strncmp (p, "linux ", 6)) continue;
    if (!strncmp (p, "desktop ", 8) || !strncmp (p, "windows ", 8)) p += 8;
    arg = strchr (p, ' '); n = arg ? (int) (arg - p) : (int) strlen (p);
    sprintf (step, "%.*s", n, p); arg = arg ? arg + 1 : "";
    memset (a, 0, sizeof a); sscanf (arg, "%d %d %d %d", a, a + 1, a + 2, a + 3);
    /* a program the steps closed may end before a last wait */
    if (WaitForSingleObject (child.hProcess, 0) == WAIT_OBJECT_0) {
      if (!strcmp (step, "wait")) continue;
      fail ("the program ended before", line);
    }
    if (!strcmp (step, "offset") || !*step) ;
    else if (!strcmp (step, "move")) { mouse (MOUSEEVENTF_MOVE, a[0], a[1]); Sleep (200); }
    else if (!strcmp (step, "click")) { mouse (MOUSEEVENTF_MOVE, a[0], a[1]); mouse (MOUSEEVENTF_LEFTDOWN, 0, 0); mouse (MOUSEEVENTF_LEFTUP, 0, 0); }
    else if (!strcmp (step, "sclick")) { key (VK_SHIFT, 0); mouse (MOUSEEVENTF_MOVE, a[0], a[1]); mouse (MOUSEEVENTF_LEFTDOWN, 0, 0); mouse (MOUSEEVENTF_LEFTUP, 0, 0); key (VK_SHIFT, 1); }
    else if (!strcmp (step, "rclick")) { mouse (MOUSEEVENTF_MOVE, a[0], a[1]); mouse (MOUSEEVENTF_RIGHTDOWN, 0, 0); mouse (MOUSEEVENTF_RIGHTUP, 0, 0); Sleep (300); }
    else if (!strcmp (step, "dblclick")) {
      mouse (MOUSEEVENTF_MOVE, a[0], a[1]);
      for (int i = 0; i < 2; i++) { mouse (MOUSEEVENTF_LEFTDOWN, 0, 0); mouse (MOUSEEVENTF_LEFTUP, 0, 0); }
    }
    else if (!strcmp (step, "drag")) {
      mouse (MOUSEEVENTF_MOVE, a[0], a[1]); mouse (MOUSEEVENTF_LEFTDOWN, 0, 0);
      mouse (MOUSEEVENTF_MOVE, (a[0] + a[2]) / 2, (a[1] + a[3]) / 2); Sleep (100);
      mouse (MOUSEEVENTF_MOVE, a[2], a[3]); Sleep (100); mouse (MOUSEEVENTF_LEFTUP, 0, 0); Sleep (100);
    }
    else if (!strcmp (step, "wait")) Sleep ((DWORD) (atof (arg) * 1000));
    else if (!strcmp (step, "choose")) dialog (dir, arg);
    else if (!strcmp (step, "save")) dialog (saved, arg);
    else if (!strcmp (step, "type")) type (arg);
    else if (!strcmp (step, "key")) named (arg);
    else if (!strcmp (step, "all")) press (0x200 | 'A');
    /* another window of the program, by its title, or the main one again;
       gone waits until it is no longer seen; close asks it to close */
    else if (!strcmp (step, "window")) {
      if (!*arg) win = main_win;
      else { titled = arg; win = window (0); titled = NULL; }
      SetForegroundWindow (win); Sleep (300);
    }
    else if (!strcmp (step, "gone")) {
      for (int i = 0; IsWindow (win) && IsWindowVisible (win); i++) { if (i == 100) fail ("a window is still seen", ""); Sleep (50); }
      win = main_win; Sleep (200); SetForegroundWindow (win);
    }
    else if (!strcmp (step, "close")) PostMessage (win, WM_CLOSE, 0, 0);
    else if (!strcmp (step, "resize")) {
      RECT r = {0, 0, a[0], a[1]};
      AdjustWindowRect (&r, GetWindowLong (win, GWL_STYLE), GetMenu (win) != NULL);
      SetWindowPos (win, NULL, 0, 0, r.right - r.left, r.bottom - r.top, SWP_NOMOVE | SWP_NOZORDER); Sleep (300);
    }
    else if (!strcmp (step, "lines")) { for (int i = 0; lines () < a[0]; i++) { if (i == 100) fail ("no line", arg); Sleep (50); } }
    else if (!strcmp (step, "until")) {           /* as native.sh: from the line after the last until's */
      int at;
      for (int i = 0; (at = seen (arg, since)) < 0; i++) { if (i == 900) fail ("it never said:", arg); Sleep (100); }
      since = at + 1;
    }
    else if (!strcmp (step, "wheel")) wheel (a[0], a[1], a[2]);
    else if (!strcmp (step, "moveto")) { SetWindowPos (win, HWND_TOPMOST, a[0], a[1], 0, 0, SWP_NOSIZE); SetForegroundWindow (win); Sleep (300); }
    else if (!strcmp (step, "shot")) { if (*shot) { Sleep (300); sprintf (name, "%s%s.bmp", shot, shots++ ? "2" : ""); picture (name); } }
    else fail ("no such step:", line);
  }
  fclose (f);
  if (WaitForSingleObject (child.hProcess, 0) != WAIT_OBJECT_0) PostMessage (win, WM_CLOSE, 0, 0);
  if (WaitForSingleObject (child.hProcess, 5000) != WAIT_OBJECT_0) fail ("closing the window did not end the program", "");
  GetExitCodeProcess (child.hProcess, &rc);
  print (out); DeleteFileA (out);
  { WIN32_FIND_DATAA d; HANDLE h;
    sprintf (name, "%s\\*", saved); h = FindFirstFileA (name, &d);
    if (h != INVALID_HANDLE_VALUE) do if (!(d.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)) {
      DWORD k; char *b; sprintf (name, "%s\\%s", saved, d.cFileName); b = slurp (name, &k);
      while (k && (b[k - 1] == '\n' || b[k - 1] == '\r')) b[--k] = 0;
      printf ("file %s: %s\n", d.cFileName, b); DeleteFileA (name);
    } while (FindNextFileA (h, &d));
    RemoveDirectoryA (saved); }
  if (rc) { fprintf (stderr, "windrive: exit status %lu\n", rc); return 1; }
  return 0;
}
