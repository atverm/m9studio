# Debugging in M9 Studio

A plan. Stage 1 is built (2027-01-01): test/debug.sh drives gdb 17.1
on Linux and lldb-dap on macOS over DAP, and both hold a breakpoint, the
stack, the locals, step over, out and into, and the end in M9's lines.
It needs m9c 0.34.1: the gate found that 0.34.0's `-g` spread a
statement over several C lines under one `#line`, so the stack and the
steps were a line or more off, and m9 fixed it (11b0f9f4). m9 0.34.1
also brings the place to stop at every raise (`m9_raised`, a5f788f6)
and gdb in its Windows package. The four decisions at the end were
taken as recommended; the debugger scripts go in m9's package.

Stage 3 is built (2027-01-01): Debug in the IDE (ide/Debug.m9) speaks
DAP to gdb on Linux and lldb-dap on macOS, starts a program built by
build-native.sh with M9STUDIO_DEBUG=1 in the project's build/debug/,
and loads m9's debugger scripts when m9c --debug-scripts names them.
F5 sets a breakpoint on the cursor's line (shaded), Ctrl+Shift+F9 or
the Debug button starts it, the stopped line is shaded and opened, the
Stack page has the calls in M9's names and the Variables page the
parameters, locals and module variables, the runtime's left out; a call
chosen shows its line and variables, a record opens by a double click;
F8, F7, Shift+F8 step, F9 goes on, Ctrl+F2 ends it; the program's output
is on the Output page. test/debugide.sh holds it with gdb on arm64
Linux (15 sabotages red). Windows waits for m9 0.34.1's gdb. Lazarus'
keys were kept rather than the plan's F5 for Debug: F5 toggles a
breakpoint there.

Then (2027-01-02): the Variables page groups a module's variables under
it (Sample ▸ k; Gui_Props_Items as Gui ▸ Props ▸ Items); a hover shows a
variable's value, opening rows to reach f.ui.Gas, and chooses it there;
F2 (Run) or a click on the tip opens the Value window, and DAP's
setVariable sets it; a step into stays in M9 (gdb's skip -rfunction ^m9,
lldb's step-avoid-regexp, and a stop in C stepped out of), with Run ▸
Step into C code (Shift+Ctrl+F7) for experts; Help ▸ Debugging keys
lists the keys.  An enumeration's member is no variable (C keeps it as
a #define): a hover on it keeps Insight's tip.

And (2027-01-02): a hover on a slice or a record opens it and lists its
members in the tip (r = SLICE (3), then [0] = 1 ...), and F2 or a click
on the tip does not change a slice or a record as a whole, nor an RO
parameter or any part of it (read from the procedure's heading in its
source); the status line says why.  The module body is "Sample (the
module body)" on the Stack page, as m9's scripts name it.  A slice's
elements need m9's debugger scripts (m9c --debug-scripts): without them
gdb shows its C fields, p and len, and test/debugide.sh refuses such an
m9c.

## The aim

A person sets a breakpoint by clicking beside an M9 line, and runs the
program with Debug instead of Run. The program stops on that line, and
the editor shows it. The IDE shows the call stack in M9's names
(`Dbg.Div`, not `Dbg_Div`). It shows the variables as M9 values: a STR
as its text, a slice as its length and first elements, a record by its
fields, an OPT as NONE or what it holds, an enumeration by its name.
Step over, step into, step out, Continue and Stop work as in any IDE.
The program can also stop where an exception is raised, with the
exception's name, its fields and the line that raised it. That last
one matters most in M9: a program rarely crashes, but it often ends in
a handler far from the line that went wrong.

The same works for a form program, on Linux, macOS and Windows.

## What is there already

Found on 2027-01-01, with a small program: a procedure that writes a
slice element and divides, called twice from the module body.

- **m9c writes `#line` markers.** The generated C names the M9 file and
  line before each statement. With `-g`, a debugger maps the machine
  code back to M9 lines. (In 0.34.0 a statement's C ran over several
  lines under one marker, so the lines after the first counted as the
  next M9 lines; 0.34.1 writes each statement on one line.)
- **gdb already stops on an M9 line.** `gdb -ex "break Dbg.m9:7"` on
  arm64vm (gdb 17.1) stopped in `Dbg_Div (a=1, b=2)` at `Dbg.m9:7`,
  showed the source line, the stack down to `main` at `Dbg.m9:12`, and
  the parameters and locals by their M9 names.
- **The raw view is noisy.** Beside the M9 locals, gdb shows the
  runtime's own: `m9frame`, `m9pn` (the procedure's M9 name),
  `m9ln`, `m9res`, `m9ret`, `m9v`, `m9n__`, and `err`, the exception
  record. A slice shows as `{p = 0x0, len = 0}`, and a STR the same
  way. Names are C names: `Module_Proc`.
- **The runtime knows where an exception was raised.** The exception
  record holds the file, the line, the procedure (`err->file`,
  `err->line`, `err->sproc`, `err->sline`) and the payload
  (`err->i`, `err->d`, `err->s`). But `m9_raise` is a `static inline`
  function in `m9rt.h`, compiled into every place that raises. There
  is no single function to stop on.
- **`-g` alone keeps `-O2` and `-flto`.** Stepping through optimised
  code jumps around and loses variables. `--dev -g` builds at `-O0`.
- **Debuggers, with DAP.** DAP (the Debug Adapter Protocol) is the JSON
  protocol editors use to drive a debugger.
  - Linux: gdb 17.1 answers DAP (`gdb -i=dap`, tried on arm64vm).
  - macOS: the Command Line Tools have `lldb` and `lldb-dap`. Running a
    program under lldb asks for the "Developer Tools Access" permission
    once (the probe stopped at that prompt).
  - Windows: m9's package (`ucrt64\bin`) has `gcc.exe` but no `gdb.exe`
    in 0.34.0, and Git for Windows has none either. m9 0.34.1 adds gdb.
- **The IDE.** Build, Run and Stop run the program as a process whose
  output goes to the Output page. The editor already draws marks in its
  margin (the Errors list uses them). The Below page control has the
  Errors and Output pages, and room for more.

## The approach

**One DAP client in the IDE, a debugger per system.** The IDE speaks
DAP, which it can do with what it has: a process with input and output,
and Json. It starts `gdb -i=dap` on Linux and `lldb-dap` on macOS. On
Windows it uses a gdb that m9's package or the Studio brings (stage 2).
DAP rather than gdb's MI, because both debuggers speak DAP and one
client covers both.

**The M9 view lives in m9, as debugger scripts.** m9 ships a gdb Python
file and an lldb script that show the runtime's types as M9 values (STR,
SLICE, GRID, OPT, records, enumerations) and hide the runtime's locals.
They work in the IDE and in a terminal debugger alike. The IDE adds only
what is its own: M9 names for C names (`Dbg_Div` as `Dbg.Div`) and the
order of what it shows.

**A debug build is its own build.** Debug builds with `--dev -g` into a
folder of its own, so that Run keeps its optimised program and neither
rebuilds the other.

## Stages

1. **The gate first, without a window.** A script drives the real
   debugger over DAP on a small M9 program, in its own language
   (Python), and checks every answer:
   - a breakpoint on an M9 line stops there;
   - the stack has the M9 procedures and lines;
   - the parameters and locals have their values;
   - step over, into and out go to the M9 lines expected;
   - the program ends with its exit code and its output.

   It runs on Linux (gdb) and macOS (lldb-dap, after the permission is
   given once), and on Windows once stage 2 brings a debugger. It says
   which debugger it held and fails when the debugger does not answer.
2. **m9's part** (through the m9 session):
   - **a place to stop on a raise**: with `-g`, `m9_raise` calls a
     function that is not inlined, `m9_raised (err, e)`, in the runtime.
     A breakpoint there stops at every raise, with the raising line one
     frame up;
   - **the debugger scripts**: STR as text, slices and grids as their
     lengths and elements, OPT, records, enumerations by name, the
     runtime's locals hidden, `err` shown as the exception and its
     fields;
   - **gdb in the Windows package**: the UCRT64 gdb beside its gcc,
     since the IDE on Windows builds with m9's gcc already;
   - **library modules with `-g`**: stepping into `Text` or `Json` needs
     their objects built with debug information, under `--make --dev
     -g`.
3. **Debug in the IDE**:
   - a breakpoint set or cleared by a click in the margin, kept in the
     session;
   - Debug (F5) beside Run; Continue, Step over (F10), Step into (F11),
     Step out (Shift+F11) and Stop on the tool bar while stopped;
   - the stopped line marked in the editor, the file opened if needed;
   - two pages in the Below control: Stack (a click goes to that
     frame's line) and Variables (locals and parameters of the chosen
     frame, records and slices opened on a click);
   - the program's output on the Output page, as with Run.
4. **Exceptions**: a Stop on raise switch, for all exceptions or for
   the ones named. When the program stops there, the IDE shows the
   exception's name, its fields and the raising line.
5. **Form programs**: Debug on a form project builds it with
   build-native.sh in debug mode and runs it under the debugger. The M9
   handlers can be stepped. The LCL's Pascal code has no debug
   information and is stepped over.
6. **Claude, later**: while the program is stopped, the IDE's own tools
   could give Claude the stack and the variables
   (`mcp__m9studio__stack`), so that one can ask "why is n 0 here?".
   Only after stages 1 to 4 work.

## How it is tested

- **The live gate of stage 1**, per system, against the real debugger,
  kept as the proof that each debugger still does what the IDE needs.
- **A recorded adapter for the IDE's window tests**, as
  `test/ide/claude.py` stands for Claude Code: a small DAP server that
  answers as the real gdb answered in stage 1, recorded from it, so that
  the window test needs no debugger and says the same every time. The
  steps click in the margin, press F5, wait for the stop, read the
  Stack and Variables pages, step, and stop.
- **The debugger scripts**, held against m9's own values: a program
  prints a STR, a slice, a record and an OPT, and the debugger must show
  the same.
- **Sabotages** for each property: a breakpoint on the wrong line, a
  frame's name left in C, a runtime local shown, a step that goes too
  far, a raise not stopped on.

## Honest limits

- **M9 THREADs** are operating system threads, and DAP shows them. An
  HttpServer with `tasks` runs tasks on a few threads: a task is not a
  thread, and the debugger will not show one task's stack apart from the
  others.
- **Optimised programs** are not debugged: Debug builds its own program
  at `-O0`, which is slower.
- **On a Mac** the first debug run needs the Developer Tools permission
  (a prompt, or `DevToolsSecurity -enable` once by an administrator).
- **Windows** depends on stage 2: until m9's package has gdb, Debug
  there says so.

## Decisions

1. **DAP, not gdb's MI.** Recommended: one protocol for gdb and lldb,
   JSON, which the IDE reads already.
2. **The M9 view as debugger scripts in m9.** Recommended: they serve a
   terminal debugger too, and m9 knows its own types best. The other
   way, formatting in the IDE, would tie the view to the Studio.
3. **gdb on Windows from m9's package.** Recommended: the same UCRT64
   toolchain as its gcc. The other way is for the Studio's installer to
   fetch a gdb.
4. **Claude's debugging tools** (stage 6): later, or not at all.
