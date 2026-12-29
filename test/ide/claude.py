"""claude.py stands for Claude Code in the IDE's tests (test/ide/assist.steps):
a session recorded as claude -p --input-format stream-json --output-format
stream-json --verbose writes it, so that the test needs no account and says
the same every time.  It refuses other arguments.  For each question it
answers with a line of text, edits LineForm.m9 in the folder it runs in, as
Claude's Edit tool would, and ends the turn with a result.

`claude auth status --json` answers as Claude Code does, logged in or not:
not when the file M9IDE_LOGIN names says "out", which `claude auth login`
turns to "in" (as the browser's login would).  Without M9IDE_LOGIN it is
logged in."""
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

want = ['-p', '--input-format', 'stream-json', '--output-format', 'stream-json', '--verbose', '--permission-prompt-tool', 'stdio']
args = sys.argv[1:]
if args[:8] != want or (args[8:] and args[8] != '--resume'):
    print ('claude.py: not started as claude is: ' + ' '.join (args), file = sys.stderr)
    sys.exit (2)
def say (o): print (json.dumps (o), flush = True)
session = 'recorded-0001'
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
    path = os.path.join (os.getcwd (), 'LineForm.m9')
    edit = {'file_path': path, 'old_string': '', 'new_string': '(* Claude was here. *)'}
    asked += 1
    # as the real claude 2.1.358 does (2026-12-29): the tool first, then the
    # question (a UUID for its id, a description), then the result
    say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [
          {'type': 'text', 'text': 'I will add a line to LineForm.m9.'},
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
