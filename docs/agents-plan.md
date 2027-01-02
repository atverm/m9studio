# Other agents in the assistant pane

A plan, for option 1 of the answer of 2027-01-01: a small adapter for each
agent program, so that the pane can talk to OpenAI's Codex CLI or
Google's Gemini CLI as it talks to Claude Code now.  Nothing of it is
built.

## The aim

A person chooses which agent the pane uses, per project: Claude Code,
Codex or Gemini.  The pane then looks and behaves the same, whichever
agent it is:

- the status line;
- the tool lines and their outcomes;
- Allow and Deny before a file changes or a command runs;
- Allow all and Stop;
- the Markdown, and the conversation resumed when the project is opened
  again.

The IDE's own tools (check, errors, form, form_classes) are offered to
every agent, as they are to Claude now.  The rule that nothing is written
without the user's Allow holds for every agent.  An agent that cannot ask
first is offered for questions only, not for changes (see "Honest limits").

## What is there already

- **ide/Assist.m9** (1359 lines) is the pane.  Most of it knows nothing of
  Claude.  These parts lay out and show the conversation, and stay as
  they are:
  - Width, Lay, Put, Wrote, Inked (the layout);
  - Tool and Unfold (a folded command);
  - Status, Tick, Finish;
  - Keep and Opened (the conversation kept and restored);
  - Answer, AllowAll and Give (the buttons).
- **Claude Code's parts** are in a few places:
  - **Ask** starts `claude` with its options: stream-json both ways,
    `--permission-prompt-tool stdio`, `--include-partial-messages`,
    `--mcp-config`, `--allowedTools` and `--resume`.  It also writes the
    `initialize` control request.
  - **Line** reads one event of claude's stream: system, assistant,
    stream_event, user with tool_result, control_request can_use_tool, and
    result.
  - **Asked** and **Give** read a permission request and write the
    control_response.
  - **Doing**, **About** and **Outcome** read claude's tool names
    (Bash, Edit, Write, Read...) and their inputs.
  - **Check**, **Login** and **Exe** use `claude auth status` and `claude`'s
    login, and M9IDE_CLAUDE for the tests.
  - **Skilled** writes the skills to `.claude/skills`.
  - **Stop** sends an interrupt.
- **ClaudeTools** is an MCP server.  MCP is a standard, so any agent that
  speaks MCP can use the tools unchanged; only the way each agent is told
  about the server differs.
- **The tests:** test/ide/claude.py is a stand-in for claude that replays
  recorded streams, and test/assist.sh drives the pane with it
  (45 sabotages).

## The approach

**One list of events between the pane and the adapters.**  The pane
reacts to these events only:

| event | what it carries |
|---|---|
| Session | the conversation's id, to resume it |
| Thinking, Writing | what the status line says |
| Piece | a piece of text as it is written |
| Text | a whole message, in Markdown |
| ToolStarted | the tool, what it is about (a file, a command), what it is doing |
| ToolEnded | ok, or the error's first line |
| Asked | a request before a tool: its id, the tool, the change (old and new lines) or the command |
| Ended | done, stopped, or an error with its words |

**Each adapter translates between its agent and these events.**  It reads
its agent's stream into events, and turns the pane's requests (start,
ask, allow or deny, stop) into what its agent reads.  Each adapter is its
own module:

- **ClaudeWire** holds what Line, Asked, Doing, About and Outcome read now,
  and what Ask and Give write.
- **CodexWire** and **GeminiWire** are new.

**The pane chooses the adapter with a CASE on one enumeration**,
`Agent = (Claude, Codex, Gemini)`.  It does not use procedure variables:
a CASE reads as the table it is, and the checker makes it total, so a
fourth agent cannot be half added.

**Each adapter also knows:**

- how to start its agent, how to resume a conversation, and how to stop
  one;
- how to hand it the MCP server:
  - Claude: `--mcp-config` with a file in Work.Channel;
  - Codex: its configuration (`mcp_servers`, as I understand it);
  - Gemini: a project settings file (`mcpServers`, as I understand it);
- where its instructions go:
  - Claude: `.claude/skills`;
  - Codex: `AGENTS.md`;
  - Gemini: `GEMINI.md`.

  One pointer file per agent is enough for the last two: it names the
  skills the Studio already writes, so the text of the skills is kept
  once;
- how to ask whether it is installed and logged in, and how its login
  starts;
- the words the pane says before the first question: whose servers the
  question goes to (Anthropic, OpenAI or Google).

## Stages

**0. Probes: record each agent's stream.**

For each agent, one short real session, with the user's leave, since the
sessions run on the user's accounts.  Each session covers:

- a question answered in text;
- a file read;
- a file changed, which needs an Allow;
- a command run;
- a call to one of the IDE's tools;
- a Stop in the middle;
- a resume.

The streams are kept as the stand-ins' recordings.  The probe settles
what this plan can only assume:

- each agent's event names;
- whether it can ask the host before a change while it runs headless:
  - Codex: its exec mode's JSON events, or its app-server's JSON-RPC
    approval requests;
  - Gemini: its `--output-format stream-json`, or ACP;
- how it is interrupted;
- how it is resumed.

The versions are written down, as Assist's comment does now for
claude 2.1.358.

**1. ClaudeWire, with nothing changed.**

The Claude parts of Assist move into ClaudeWire, and the pane reacts to
the events.  This is a change of place only.  test/assist.sh passes
unchanged and its 45 sabotages stay red.  The sabotages are moved with
the code they break, and each is still red for the reason it names.

**2. The choice.**

- A Tools ▸ Assistant menu (or a field in the project's settings) chooses
  the agent.  It is kept per project, beside the session in
  `.claude/m9studio-session`, which becomes `.m9studio/assistant`.
- The pane's header names the agent and its account.
- Only the agents that are installed are offered.
- A conversation is resumed only by the agent that had it.

**3. CodexWire, with test/ide/codex.py.**

- codex.py is a stand-in that replays stage 0's recording, as claude.py
  does.
- test/assist.sh runs its steps a second time with Codex chosen.
- The same layout lines are expected, except for the words that name the
  agent.
- The adapter gets its own sabotages: an event misread, an Allow not
  sent, a Stop not passed on.

**4. GeminiWire, with test/ide/gemini.py**, in the same way as stage 3.

**5. The real agents, once each, with the user's leave.**  The same
questions as stage 0 are asked in the IDE, and what the pane shows is
looked at.

Stages 1 and 2 are worth doing even if only one other agent follows.
Stage 1 is mostly moving code: about 500 of Assist's lines go to
ClaudeWire.  Each adapter after it should be 300 to 500 lines and a
stand-in of about 200.

## How it is tested

- **The stand-ins are the oracles.**  Each replays what its real agent
  wrote in stage 0, not what the adapter expects, so a misread event shows
  as a wrong line in the pane.  A recording is made again only with a new
  version of its agent, and the commit says so.
- **Stage 1 is held by the gate that exists**, test/assist.sh and its 45
  sabotages, run before and after.  The files each equal the copy the
  gate tested.
- **Each adapter has sabotages of its own**, red for their own reason.
- **One control per stand-in:** a recording with one event changed must
  turn the run red.

## Honest limits

- **The protocols change often.**  Codex and Gemini have each changed
  their headless output in the last year.  An adapter is kept in step by
  its recording, and a new version of an agent means a new probe.
- **Asking before a change may not exist headless.**  If an agent can only
  ask in its own terminal, the pane cannot show Allow and Deny.  Then the
  adapter starts it read-only (Codex's and Gemini's sandbox or approval
  modes), and the pane says that this agent answers questions but changes
  nothing.  The pane never starts an agent in a mode that writes without
  asking.
- **Tools differ.**  Each agent names its tools its own way, and the
  commands differ (Codex runs `shell`, Gemini `run_shell_command`).  The
  adapter maps them onto ToolStarted.  A tool it does not know shows by
  its own name, with no file.
- **Logins differ.**  Some agents use an API key instead of an account.
  The pane only says whether the agent is ready, and how to make it so.
- **What each agent does with the question is its vendor's business.**
  The line before the first question names where it goes, as it does for
  Claude now.

## Decisions

1. **Which agents first:** Codex, then Gemini (recommended), or only one
   of them.
2. **Where the choice is kept:** per project (recommended), or once for
   the IDE.
3. **An agent that cannot ask before a change:** offered read-only
   (recommended), or not offered at all.
4. **Whether to do stage 1 now,** before any other agent is wanted.  It
   costs little, and keeps Claude's path as it is (recommended).
