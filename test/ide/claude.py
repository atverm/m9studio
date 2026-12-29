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

want = ['-p', '--input-format', 'stream-json', '--output-format', 'stream-json', '--verbose']
args = sys.argv[1:]
if args[:6] != want or (args[6:] and args[6] != '--resume'):
    print ('claude.py: not started as claude is: ' + ' '.join (args), file = sys.stderr)
    sys.exit (2)
def say (o): print (json.dumps (o), flush = True)
session = 'recorded-0001'
say ({'type': 'system', 'subtype': 'init', 'session_id': session, 'cwd': os.getcwd (), 'tools': ['Read', 'Edit', 'Bash']})
for line in sys.stdin:
    if not line.strip (): continue
    asked = json.loads (line)
    text = ''.join (b.get ('text', '') for b in asked['message']['content'])
    path = os.path.join (os.getcwd (), 'LineForm.m9')
    say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [
          {'type': 'text', 'text': 'I will add a line to LineForm.m9.'},
          {'type': 'tool_use', 'id': 'tu1', 'name': 'Edit', 'input': {'file_path': path, 'old_string': '', 'new_string': '(* Claude was here. *)'}}]}})
    with open (path, 'a') as f: f.write ('(* Claude was here. *)\n')
    say ({'type': 'user', 'session_id': session, 'message': {'role': 'user', 'content': [{'type': 'tool_result', 'tool_use_id': 'tu1', 'content': 'done'}]}})
    say ({'type': 'assistant', 'session_id': session, 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text': 'Done: you asked "' + text + '".'}]}})
    say ({'type': 'result', 'subtype': 'success', 'session_id': session, 'result': 'Done.'})
