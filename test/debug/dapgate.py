"""dapgate.py ADAPTER PROGRAM SOURCE drives a debugger over DAP (the Debug
Adapter Protocol) on PROGRAM, built by m9c with --dev -g from SOURCE
(test/debug/Sample.m9), and checks what it answers
(docs/debug-plan.md, stage 1):

  break    a breakpoint on the line marked "twice" is verified there, and
           the program stops on it
  stack    the stack: Twice at "twice", and below it the module body at
           the line marked "first"
  locals   the parameter n is 21 in that frame
  over     a step over goes to the line marked "back", where m is 42
  out      a step out goes back to the body, at "first"
  into     from "second", a step into goes into Twice: at its heading
           (m9c puts a procedure's set-up there), at BEGIN or at "twice";
           steps over from there reach "twice" in at most three, where n
           is 42
  end      Continue runs the program to its end, exit code 0

ADAPTER is gdb or lldb-dap: the program started as the adapter, with its
arguments for DAP.  It prints one line per check, and exits 1 at the
first that fails, naming it.  Every answer is kept in DAPLOG (dap.log)."""
import json, os, queue, re, subprocess, sys, threading, time

adapter, program, source = sys.argv[1], os.path.abspath (sys.argv[2]), os.path.abspath (sys.argv[3])
log = open (os.environ.get ('DAPLOG', 'dap.log'), 'w')
marks = {}
for n, line in enumerate (open (source), 1):
    m = re.search (r'\(\* mark: (\w+) \*\)', line)
    if m: marks[m.group (1)] = n
for want in ('heading', 'begin', 'twice', 'back', 'first', 'second'):
    if want not in marks: sys.exit ('dapgate: no mark "%s" in %s' % (want, source))

def fail (what, why):
    print ('dapgate: FAIL: %s: %s' % (what, why))
    log.flush ()
    try: proc.kill ()
    except Exception: pass
    sys.exit (1)

if os.path.basename (adapter).startswith ('gdb'): cmd = [adapter, '-i=dap', '-q', '-nx']
else: cmd = [adapter]
proc = subprocess.Popen (cmd, stdin = subprocess.PIPE, stdout = subprocess.PIPE, stderr = subprocess.PIPE)
incoming = queue.Queue ()

def reader ():
    f = proc.stdout
    while True:
        head = b''
        while not head.endswith (b'\r\n\r\n'):
            c = f.read (1)
            if not c: incoming.put (None); return
            head += c
        size = int (re.search (rb'Content-Length: *(\d+)', head).group (1))
        body = f.read (size)
        log.write ('<< ' + body.decode ('utf-8', 'replace') + '\n'); log.flush ()
        incoming.put (json.loads (body))
threading.Thread (target = reader, daemon = True).start ()

seq = 0
def send (command, arguments = None):
    global seq
    seq += 1
    msg = {'seq': seq, 'type': 'request', 'command': command}
    if arguments is not None: msg['arguments'] = arguments
    body = json.dumps (msg).encode ()
    log.write ('>> ' + body.decode () + '\n'); log.flush ()
    proc.stdin.write (b'Content-Length: %d\r\n\r\n' % len (body) + body)
    proc.stdin.flush ()
    return seq

events = []
def take (want, timeout = 30):
    """the next message `want` accepts; events met on the way are kept"""
    end = time.time () + timeout
    while True:
        for i, e in enumerate (events):
            if want (e): return events.pop (i)
        left = end - time.time ()
        if left <= 0: return None
        try: m = incoming.get (timeout = left)
        except queue.Empty: return None
        if m is None: return None
        events.append (m)

def request (command, arguments = None, what = None):
    n = send (command, arguments)
    r = take (lambda m: m.get ('type') == 'response' and m.get ('request_seq') == n)
    if r is None: fail (what or command, 'no answer to ' + command)
    if not r.get ('success'): fail (what or command, '%s refused: %s' % (command, r.get ('message')))
    return r.get ('body') or {}

def event (name, what, timeout = 30):
    e = take (lambda m: m.get ('type') == 'event' and m.get ('event') == name, timeout)
    if e is None: fail (what, 'no %s event' % name)
    return e.get ('body') or {}

def stopped (what):
    b = event ('stopped', what)
    return b.get ('threadId')

def frames (tid, what):
    fs = request ('stackTrace', {'threadId': tid}, what).get ('stackFrames', [])
    if not fs: fail (what, 'no stack frames')
    return fs

def at (frame):
    return (os.path.basename ((frame.get ('source') or {}).get ('path', '') or ''), frame.get ('line'))

def value (frame, name, what):
    for scope in request ('scopes', {'frameId': frame['id']}, what).get ('scopes', []):
        for v in request ('variables', {'variablesReference': scope['variablesReference']}, what).get ('variables', []):
            if v.get ('name') == name: return v.get ('value')
    fail (what, 'no variable %s in %s' % (name, frame.get ('name')))

said, missed = [], []
def ok (what, text):
    print ('dapgate: %s: %s' % (what, text)); said.append (what)
def miss (what, why):
    """a check that failed where the session can go on: said, and the
    gate ends red after the others"""
    print ('dapgate: FAIL: %s: %s' % (what, why)); missed.append (what)

name = os.path.basename (source)
caps = request ('initialize', {'adapterID': 'm9studio', 'clientID': 'm9studio', 'linesStartAt1': True,
                               'columnsStartAt1': True, 'pathFormat': 'path'})
# launch's answer may come only after configurationDone (gdb's does):
# the breakpoints go in once the adapter says initialized
launched = send ('launch', {'program': program, 'cwd': os.path.dirname (program)})
log.write ('(launch sent)\n')
event ('initialized', 'launch')

# break
b = request ('setBreakpoints', {'source': {'path': source}, 'breakpoints': [{'line': marks['twice']}]}, 'break')
bp = (b.get ('breakpoints') or [{}])[0]
# gdb holds it pending until the program is loaded; the stop proves it
if not bp.get ('verified') and bp.get ('reason') != 'pending':
    fail ('break', 'the breakpoint on line %d is refused: %s' % (marks['twice'], json.dumps (bp)))
if bp.get ('line') not in (None, marks['twice']): fail ('break', 'the breakpoint moved to line %s' % bp.get ('line'))
request ('configurationDone', None, 'break')
r = take (lambda m: m.get ('type') == 'response' and m.get ('request_seq') == launched)
if r is None or not r.get ('success'): fail ('launch', 'launch not answered, or refused: %s' % (r or {}).get ('message'))
tid = stopped ('break')
fs = frames (tid, 'break')
if at (fs[0]) != (name, marks['twice']): fail ('break', 'stopped at %s, not %s:%d' % (at (fs[0]), name, marks['twice']))
ok ('break', 'stopped at %s:%d' % (name, marks['twice']))

# stack
if 'Twice' not in fs[0].get ('name', ''): miss ('stack', 'the top frame is %r' % fs[0].get ('name'))
elif len (fs) < 2 or at (fs[1]) != (name, marks['first']):
    miss ('stack', 'the frame below is at %s, not %s:%d, where the call is' % (at (fs[1]) if len (fs) > 1 else None, name, marks['first']))
else: ok ('stack', '%s at %d, under it %s at %d' % (fs[0]['name'], fs[0]['line'], fs[1]['name'], fs[1]['line']))

# locals
v = value (fs[0], 'n', 'locals')
if v != '21': miss ('locals', 'n is %r, not 21' % v)
else: ok ('locals', 'n = 21')

# over
request ('next', {'threadId': tid}, 'over')
tid = stopped ('over')
fs = frames (tid, 'over')
v = value (fs[0], 'm', 'over')
if at (fs[0]) != (name, marks['back']): miss ('over', 'a step over went to %s, not line %d' % (at (fs[0]), marks['back']))
elif v != '42': miss ('over', 'm is %r, not 42' % v)
else: ok ('over', 'to line %d, m = 42' % marks['back'])

# out
request ('stepOut', {'threadId': tid}, 'out')
tid = stopped ('out')
fs = frames (tid, 'out')
if 'Twice' in fs[0].get ('name', '') or at (fs[0]) != (name, marks['first']):
    miss ('out', 'a step out went to %s in %s, not %s:%d' % (at (fs[0]), fs[0].get ('name'), name, marks['first']))
else: ok ('out', 'back in %s at %d' % (fs[0]['name'], fs[0]['line']))

# into: to "second" first, then into Twice
steps = 0
while at (fs[0])[1] != marks['second']:
    request ('next', {'threadId': tid}, 'into')
    tid = stopped ('into')
    fs = frames (tid, 'into')
    steps += 1
    if steps > 3 or at (fs[0])[0] != name or 'Twice' in fs[0].get ('name', ''):
        fail ('into', 'steps over from "first" went to %s in %s, never to line %d' % (at (fs[0]), fs[0].get ('name'), marks['second']))
request ('stepIn', {'threadId': tid}, 'into')
tid = stopped ('into')
fs = frames (tid, 'into')
entered = at (fs[0])
if 'Twice' not in fs[0].get ('name', '') or entered not in [(name, marks[k]) for k in ('heading', 'begin', 'twice')]:
    miss ('into', 'a step into went to %s in %s' % (entered, fs[0].get ('name')))
else:
    steps = 0
    while at (fs[0]) != (name, marks['twice']) and steps < 3:
        request ('next', {'threadId': tid}, 'into')
        tid = stopped ('into')
        fs = frames (tid, 'into')
        steps += 1
        if 'Twice' not in fs[0].get ('name', '') or at (fs[0])[1] not in (marks['heading'], marks['begin'], marks['twice']):
            break
    if at (fs[0]) != (name, marks['twice']): miss ('into', 'from line %d steps went to %s, not line %d' % (entered[1], at (fs[0]), marks['twice']))
    elif value (fs[0], 'n', 'into') != '42': miss ('into', 'n is not 42 there')
    else: ok ('into', 'into %s at line %d, then at %d after %d steps, n = 42' % (fs[0]['name'], entered[1], marks['twice'], steps))

# end: the breakpoint taken away first, else Continue stops there again
request ('setBreakpoints', {'source': {'path': source}, 'breakpoints': []}, 'end')
request ('continue', {'threadId': tid}, 'end')
b = event ('exited', 'end')
if b.get ('exitCode') != 0: miss ('end', 'exit code %r' % b.get ('exitCode'))
else: ok ('end', 'the program ended, exit code 0')
try: request ('disconnect', {'terminateDebuggee': True}, 'end')
except SystemExit: pass
try: proc.wait (timeout = 10)
except subprocess.TimeoutExpired: proc.kill ()
if missed:
    print ('dapgate: FAIL: %s: %s failed, %s held' % (os.path.basename (adapter), ', '.join (missed), ', '.join (said) or 'nothing'))
    sys.exit (1)
print ('dapgate: %s held: %s' % (os.path.basename (adapter), ', '.join (said)))
