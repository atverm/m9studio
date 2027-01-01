"""claude.py stands for Claude Code in the IDE's tests (test/ide/assist.steps):
a session recorded as claude -p --input-format stream-json --output-format
stream-json --verbose writes it, so that the test needs no account and says
the same every time.  It refuses other arguments.  For each question it
answers with a line of text, edits LineForm.m9 in the folder it runs in, as
Claude's Edit tool would, and ends the turn with a result.

`claude auth status --json` answers as Claude Code does, logged in or not:
not when the file M9IDE_LOGIN names says "out", which `claude auth login`
turns to "in" (as the browser's login would).  Without M9IDE_LOGIN it is
logged in.

Started with --mcp-config, it starts the IDE's own tools (ClaudeTools) as
claude does, and a question that asks to check uses them: errors and check,
or check alone when it says "again".  It reports what the IDE answered,
told short ("1 error, in LineForm.m9.").  A tool that --allowedTools does
not name it asks for first, so that the IDE would show the question.

Started with --include-partial-messages (as the IDE starts it), the text of
its first answer comes in pieces first, as stream events.  A question with
"slow" in it runs a tool until the host's interrupt, one with "stubborn"
runs it and never stops (the host ends it), one with "fail" runs a tool
that fails."""
import json, os, sys

login = os.environ.get('M9IDE_LOGIN', '')
if sys.argv[1:] == ['auth', 'status', '--json']:
    state = open(login).read().strip() if login and os.path.exists(login) else 'in'
    if state == 'in':
        print(json.dumps({'loggedIn': True, 'authMethod': 'claude.ai', 'email': 'someone@example.org', 'subscriptionType': 'pro'}))
    else:
        print(json.dumps({'loggedIn': False}))
        sys.exit(1)
    sys.exit(0)
if sys.argv[1:] == ['auth', 'login']:
    if login:
        open(login, 'w').write('in\n')
    print('Logged in.')
    sys.exit(0)

want = ['-p', '--input-format', 'stream-json', '--output-format', 'stream-json', '--verbose', '--permission-prompt-tool', 'stdio',
        '--include-partial-messages']
args = sys.argv[1:]
if args[:9] != want:
    print ('claude.py: not started as claude is: ' + ' '.join (args), file = sys.stderr)
    sys.exit (2)
# --mcp-config JSON (the IDE's own tools, an MCP server), --allowedTools
# NAMES (a tool so named is used without asking), --resume SESSION
config, allowed, rest, resumed = None, [], args[9:], None
while rest:
    # a file, as M9 Studio gives it: Windows takes the quotes out of JSON
    # given inline, so the stand-in takes only a file
    if rest[0] == '--mcp-config' and len (rest) > 1:
        if not os.path.isfile (rest[1]):
            # as claude 2.1 on Windows said, given JSON with its quotes taken out
            print ('Error: Invalid MCP configuration:\nMCP config file not found: ' + rest[1], file = sys.stderr)
            sys.exit (1)
        config = json.load (open (rest[1]))
    elif rest[0] == '--allowedTools' and len (rest) > 1: allowed = rest[1].replace (',', ' ').split ()
    elif rest[0] == '--resume' and len (rest) > 1: resumed = rest[1]
    elif rest[0] != '--resume' or len (rest) < 2:
        print ('claude.py: not started as claude is: ' + ' '.join (args), file = sys.stderr)
        sys.exit (2)
    rest = rest[2:]
def say (o): print (json.dumps (o), flush = True)
# a tool's result once the host's interrupt stopped it, as claude 2.1.358 wrote it
STOPPED = "The user doesn't want to proceed with this tool use. The tool use was rejected (eg. if it was a file edit, the new_string was NOT written to the file). STOP what you are doing and wait for the user to tell you how to proceed. Correction to the text above: this call was stopped while running, not refused before it ran. It may have run in part or in full, and its changes may have been written. No permission prompt was involved. Work it started elsewhere (a remote command, a background process) may still be running, so check before starting the same work again. The instruction to stop and wait still stands."
session = resumed or 'recorded-0001'

# The MCP server, started as claude starts one from --mcp-config: JSON-RPC
# 2.0 a line each on its standard input and output, initialize first.
import subprocess
server, ids = None, 0
def rpc (method, params):
    global ids
    ids += 1
    server.stdin.write (json.dumps ({'jsonrpc': '2.0', 'id': ids, 'method': method, 'params': params}) + '\n')
    server.stdin.flush ()
    while True:
        line = server.stdout.readline ()
        if not line:
            print ('claude.py: the MCP server ended before it answered ' + method, file = sys.stderr)
            sys.exit (3)
        got = json.loads (line)
        if got.get ('id') == ids: break
    if got.get ('jsonrpc') != '2.0' or 'result' not in got:
        print ('claude.py: the MCP server answered ' + method + ' with ' + line, file = sys.stderr)
        sys.exit (3)
    return got['result']
tools = []
if config:
    spec = config['mcpServers']['m9studio']
    server = subprocess.Popen ([spec['command']] + spec.get ('args', []), stdin = subprocess.PIPE, stdout = subprocess.PIPE, text = True)
    hello = rpc ('initialize', {'protocolVersion': '2025-06-18', 'capabilities': {}, 'clientInfo': {'name': 'claude-code', 'version': '2.1.358'}})
    if hello.get ('protocolVersion') != '2025-06-18' or 'tools' not in hello.get ('capabilities', {}):
        print ('claude.py: the MCP server introduced itself as ' + json.dumps (hello), file = sys.stderr)
        sys.exit (3)
    server.stdin.write (json.dumps ({'jsonrpc': '2.0', 'method': 'notifications/initialized'}) + '\n')
    server.stdin.flush ()
    tools = ['mcp__m9studio__' + t['name'] for t in rpc ('tools/list', {})['tools']]

# what the IDE says, told short: the errors counted, by file
def told (text):
    text = text.strip ()
    if text in ('No errors.', 'M9 Studio has not checked the project yet.') or text.startswith ('M9 Studio'): return text
    lines = [l for l in text.split ('\n') if l.strip ()]
    files = sorted (set (l.split (':')[0] for l in lines))
    return '%d error%s, in %s.' % (len (lines), '' if len (lines) == 1 else 's', ', '.join (files))
say ({'type': 'system', 'subtype': 'init', 'session_id': session, 'cwd': os.getcwd (), 'tools': ['Read', 'Edit', 'Bash']})
# Before the edit it asks the host, as Claude Code does in stream-json
# (the Agent SDK's control protocol): a control_request can_use_tool,
# answered by a control_response on stdin with the same request_id, allow
# (with updatedInput) or deny.  The host says initialize first.
asked = 0
lines = iter (sys.stdin)
for line in lines:
    if not line.strip (): continue
    msg = json.loads (line)
    if msg.get ('type') == 'control_request':
        if msg['request'].get ('subtype') == 'initialize':
            say ({'type': 'control_response', 'response': {'subtype': 'success', 'request_id': msg['request_id'], 'response': {}}})
        continue
    if msg.get ('type') != 'user': continue
    text = ''.join (b.get ('text', '') for b in msg['message']['content'])
    if 'session' in text:
        # which session it goes on with: --resume's, or none
        say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text': 'resumed: ' + (resumed or 'none')}]}})
        say ({'type': 'result', 'subtype': 'success', 'session_id': session, 'result': 'Done.'})
        continue
    if 'long' in text:
        # a paragraph longer than the pane is wide
        say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text':
              'This answer is long on purpose, so that the pane breaks it at the spaces and goes on under the text of the first line, as a hanging indent.'}]}})
        say ({'type': 'result', 'subtype': 'success', 'session_id': session, 'result': 'Done.'})
        continue
    if 'stubborn' in text:
        # a claude that does not stop when asked: the host ends it
        asked += 1
        say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [
              {'type': 'tool_use', 'id': 'tu%d' % asked, 'name': 'Bash', 'input': {'command': 'sleep 600'}}]}})
        for line in lines: pass
        sys.exit (0)
    if 'slow' in text:
        # a tool that runs long, stopped by the host's interrupt (the Agent
        # SDK's control_request subtype interrupt): acknowledged, and the
        # turn ends with a result; what follows the interrupt as the real
        # claude 2.1.358 wrote it (2027-01-01)
        asked += 1
        say ({'type': 'stream_event', 'session_id': session, 'event': {'type': 'content_block_start', 'index': 0, 'content_block': {'type': 'thinking', 'thinking': ''}}})
        say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [
              {'type': 'tool_use', 'id': 'tu%d' % asked, 'name': 'Bash', 'input': {'command': 'sleep 600'}}]}})
        for line in lines:
            if not line.strip (): continue
            got = json.loads (line)
            if got.get ('type') == 'control_request' and got['request'].get ('subtype') == 'interrupt':
                say ({'type': 'control_response', 'response': {'subtype': 'success', 'request_id': got['request_id'], 'response': {'still_queued': []}}})
                break
        say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'tu%d' % asked, 'content': STOPPED, 'is_error': True}]}})
        say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'text', 'text': '[Request interrupted by user for tool use]'}]}})
        say ({'type': 'result', 'subtype': 'error_during_execution', 'is_error': True, 'stop_reason': 'tool_use', 'terminal_reason': 'aborted_tools', 'session_id': session})
        continue
    if 'fail' in text:
        # a tool that fails: its result an error, whose first line the host shows
        asked += 1
        say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [
              {'type': 'tool_use', 'id': 'tu%d' % asked, 'name': 'Bash', 'input': {'command': 'make all\nmake check'}}]}})
        say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'tu%d' % asked,
              'content': 'Exit code 2\nmake: *** No targets specified and no makefile found.  Stop.', 'is_error': True}]}})
        say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text': 'make found nothing to build.'}]}})
        say ({'type': 'result', 'subtype': 'success', 'session_id': session, 'result': 'Done.'})
        continue
    if '.form' in text:
        # a question about a form: the classes, the form read, the control
        # whose Caption is 'Go' found in it, and an edit of its Caption to
        # 'Jump' (asked first, unless allowed)
        def use (name, arguments):
            global asked
            tool = 'mcp__m9studio__' + name
            asked += 1
            say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [
                  {'type': 'tool_use', 'id': 'tu%d' % asked, 'name': tool, 'input': arguments}]}})
            if tool not in tools:
                return None
            if tool not in allowed:
                rid = 'e019bf01-a6bd-4e26-9742-32d49266%04d' % asked
                say ({'type': 'control_request', 'request_id': rid, 'request': {'subtype': 'can_use_tool', 'tool_name': tool,
                      'display_name': name, 'input': arguments, 'description': name, 'tool_use_id': 'tu%d' % asked, 'permission_suggestions': []}})
                answer = None
                for line in lines:
                    if not line.strip (): continue
                    got = json.loads (line)
                    if got.get ('type') == 'control_response' and got['response'].get ('request_id') == rid:
                        answer = got['response']['response']; break
                if answer is None or answer.get ('behavior') != 'allow':
                    say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'tu%d' % asked, 'content': 'denied', 'is_error': True}]}})
                    return None
                arguments = answer.get ('updatedInput', arguments)
            result = rpc ('tools/call', {'name': name, 'arguments': arguments})
            out = ''.join (c.get ('text', '') for c in result.get ('content', []) if c.get ('type') == 'text')
            say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'tu%d' % asked, 'content': out, 'is_error': bool (result.get ('isError'))}]}})
            return out
        def tell (t): say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text': t}]}})
        classes = use ('form_classes', {})
        if classes is not None:
            tell ('M9 Studio, form_classes: Button among them: %s.' % any (c['name'] == 'Button' for c in json.loads (classes)))
        model = use ('form', {'form': 'Line.form'})
        go = None
        if model is not None:
            try: controls = json.loads (model)
            except ValueError: controls = []; tell ('M9 Studio, form: ' + model)
            go = next ((c['name'] for c in controls if ['Caption', 'Go'] == [p[0] for p in c['props'] if p[0] == 'Caption'] + [p[1] for p in c['props'] if p[0] == 'Caption']), None)
            if controls: tell ('M9 Studio, form: %d controls in Line.form, %s says Go.' % (len (controls), go))
        if go:
            done = use ('form_edit', {'form': 'Line.form', 'op': 'SetProp', 'name': go, 'prop': 'Caption', 'value': 'Jump'})
            tell ('M9 Studio, form_edit: ' + (done if done is not None else 'not allowed.'))
        say ({'type': 'result', 'subtype': 'success', 'session_id': session, 'result': 'Done.'})
        continue
    if 'heck' in text:
        # a question about the errors: the IDE's own tools, errors and
        # check (only check when asked "again"), each used without asking
        # only when allowed, as claude does; else it asks, and waits
        for name in (['check'] if 'again' in text else ['errors', 'check']):
            tool = 'mcp__m9studio__' + name
            asked += 1
            say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [
                  {'type': 'tool_use', 'id': 'tu%d' % asked, 'name': tool, 'input': {}}]}})
            if tool not in tools:
                say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'tu%d' % asked, 'content': 'No such tool available: ' + tool, 'is_error': True}]}})
                say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text': 'I have no tool ' + tool + '.'}]}})
                continue
            if tool not in allowed:
                rid = 'e019bf01-a6bd-4e26-9742-32d49266%04d' % asked
                say ({'type': 'control_request', 'request_id': rid, 'request': {'subtype': 'can_use_tool', 'tool_name': tool,
                      'display_name': name, 'input': {}, 'description': name, 'tool_use_id': 'tu%d' % asked, 'permission_suggestions': []}})
                for line in lines:
                    if line.strip () and json.loads (line).get ('type') == 'control_response': break
            result = rpc ('tools/call', {'name': name, 'arguments': {}})
            answer = ''.join (c.get ('text', '') for c in result.get ('content', []) if c.get ('type') == 'text')
            say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'tu%d' % asked, 'content': answer, 'is_error': bool (result.get ('isError'))}]}})
            say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text': 'M9 Studio, ' + name + ': ' + told (answer)}]}})
        say ({'type': 'result', 'subtype': 'success', 'session_id': session, 'result': 'Done.'})
        continue
    path = os.path.join (os.getcwd (), 'LineForm.m9')
    edit = {'file_path': path, 'old_string': '', 'new_string': '(* Claude was here. *)'}
    asked += 1
    # with --include-partial-messages the text comes in pieces first, as
    # stream events, then the whole message
    say ({'type': 'stream_event', 'session_id': session, 'event': {'type': 'content_block_start', 'index': 0, 'content_block': {'type': 'thinking', 'thinking': ''}}})
    say ({'type': 'stream_event', 'session_id': session, 'event': {'type': 'content_block_start', 'index': 1, 'content_block': {'type': 'text', 'text': ''}}})
    for piece in ('I will add a line ', 'to **LineForm.m9**.'):
        say ({'type': 'stream_event', 'session_id': session, 'event': {'type': 'content_block_delta', 'index': 1, 'delta': {'type': 'text_delta', 'text': piece}}})
    # as the real claude 2.1.358 does (2026-12-29): the tool first, then the
    # question (a UUID for its id, a description), then the result
    say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [
          {'type': 'text', 'text': 'I will add a line to **LineForm.m9**.'},
          {'type': 'tool_use', 'id': 'tu%d' % asked, 'name': 'Edit', 'input': edit}]}})
    rid = 'e019bf01-a6bd-4e26-9742-32d49266%04d' % asked
    say ({'type': 'control_request', 'request_id': rid, 'request': {'subtype': 'can_use_tool', 'tool_name': 'Edit',
          'display_name': 'Edit', 'input': edit, 'description': 'LineForm.m9', 'tool_use_id': 'tu%d' % asked,
          'permission_suggestions': [{'type': 'setMode', 'mode': 'acceptEdits', 'destination': 'session'}]}})
    answer = None
    for line in lines:
        if not line.strip (): continue
        got = json.loads (line)
        if got.get ('type') == 'control_response' and got['response'].get ('request_id') == rid:
            answer = got['response']['response']
            break
    if answer is not None and answer.get ('behavior') == 'allow' and answer.get ('updatedInput') == edit:
        with open (path, 'a') as f: f.write ('(* Claude was here. *)\n')
        say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'tu%d' % asked, 'content': 'done'}]}})
        say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text': 'Done: you asked "' + text + '".'}]}})
    else:
        say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'tu%d' % asked, 'content': (answer or {}).get ('message', 'denied'), 'is_error': True}]}})
        say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text': 'You did not allow it: LineForm.m9 is as it was.'}]}})
    say ({'type': 'result', 'subtype': 'success', 'session_id': session, 'result': 'Done.'})
