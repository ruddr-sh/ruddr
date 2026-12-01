# Hooks

The agents' hooks (SPEC §5.2, §8.4). They act only in agents the server
launched, which carry `RUDDR_AGENT=1`; every other session ignores them.

- `claude-settings.json` loads per launch through `claude --settings`. Its
  commands find this folder through `RUDDR_HOOKS`, which the launch sets, so
  the file holds no absolute paths and no global Claude setting changes. It
  also lets the agent call the agents' CLI, `ruddr agent …`,
  `ruddr worktree …`, `ruddr decision …` and `ruddr state …` (SPEC §20),
  without asking you each time, and sets its status line,
  `statusline.sh`. A launch in a role that leaves out skills or tools
  (S121; the server README's roles) passes this file whole with them
  merged in, as one JSON in its place, as Claude takes one `--settings`.
- `plugin/` is the agents' plugin, which every Claude launch loads with
  `--plugin-dir`, for that session only. Its one skill,
  `plugin/skills/ruddr/SKILL.md`, is the agents' CLI's core (SPEC §20, S122):
  what the CLI's help can't say, and each unit's calls, a member's and a
  reviewer's; the rest is `ruddr --help`, by group and command, from
  `ruddr_client/lib/src/cli/usage.dart`. A change to it, as to the
  settings, is a change to the launch, so it bumps `LaunchRecipe.version`
  (SPEC §8.6).
- `quiet/` is the quiet skill's plugin (`docs/features/quiet.md`), which a
  Claude launch loads with a second `--plugin-dir` for the agent you talk to
  in a chat, and never for a member, whose coordinator's state holds its
  work. Its `quiet/skills/quiet/SKILL.md` is quiet.md's text in full, which a
  test keeps equal; a change to it bumps the launch too.
- Codex has no plugins: the server reads both skills' text from here and
  gives it a new Codex session in its developer instructions, after its
  role's body, the quiet skill to a chat's own agent only. A session that
  holds none, or older ones, is typed them once its agent is ready, in a
  `<ruddr-skills>` message, as Codex's resume keeps a session's first
  instructions; its chat keeps their hash.
- `on-session-start.sh` publishes the session's transcript to hc as labels:
  `ruddr.session`, `ruddr.transcript`, `ruddr.source` and one
  `ruddr.s.<session id>` per session (SPEC §7.4, §9.1).
- `on-permission.sh`, Claude's `PermissionRequest` hook, and Codex's for
  its shell (S189), asks the chat through labels (SPEC §8.4, §10): it sets
  `ruddr.ask.<id>`, waits for the server's `ruddr.reply.<id>`, then sets
  `ruddr.ack.<id>` to the answer it took and clears both. After 3500 s
  (`RUDDR_APPROVAL_TIMEOUT`) it acks `expired` and gives no decision, so
  Claude shows its own dialog, and Codex its own screen. Codex's entry
  runs it with the argument `codex`: Codex runs it before its own
  reviewer, so it asks only where the newest turn context in Codex's
  transcript names you that reviewer, and otherwise gives no decision, for
  Codex's auto-review to decide (other-agents/p12 A).
- `on-ask.sh`, Claude's `PreToolUse` hook on AskUserQuestion (S66;
  quiet.md, *Nothing in the state calls you*): it pipes the call's input
  to `ruddr decision ask`, with the chat's token, and the server opens a
  decision for each question, waiting in Needs you. The hook then denies
  the call with the server's words, which name the decisions, say their
  answers come typed into the chat, as lines of a `<ruddr-watch>`
  message, and that the agent asks nothing again, so Claude shows no
  dialog. A chat without a token, or a
  server that refuses, as it refuses a member, lets the dialog through
  as before: the hook prints nothing, the CLI's words go to its stderr,
  and the server logs its refusal.
- `on-artifact.sh`, Claude's `PreToolUse` hook on Artifact (L227;
  pages.md, *Ruddr pages first*): a session's first publish to claude.ai,
  a call whose action is absent or `publish`, is denied once with the
  ruddr skill's word, that a page goes on its chat, and every later call
  of that session goes, for when the owner asked for claude.ai by name.
  Reading, listing, opening and deleting pass, and so do ArtifactComments
  and ArtifactData, which the entry doesn't match. The once is an empty
  file per session id in `artifact-nudged/` of Ruddr's data folder, this
  folder's parent, so a resume keeps it; anything it can't read or keep
  lets the call through.
- `statusline.sh`, Claude's status line, which the settings set (SPEC §23):
  in an agent the server launched, it labels its terminal `ruddr.limits`
  with the input's usage windows, `{at, five_hour, seven_day,
  model_scoped}`, at most once a minute, and only as they change, `at`
  the time it first drew them (S222: a stamp per terminal in
  `XDG_RUNTIME_DIR` keeps what hc last took and when, and what it drew
  last and when it first did; one from before S222, the time alone, takes
  the rest from its terminal's own label, through `hc get`), so an idle
  chat's line drawn again labels nothing, a line with none changes
  nothing, and one hc refused goes again at the next line;
  `ruddr.model` and `ruddr.effort` with the input's
  `model.id` and `effort.level` at once when either changed (S48: Claude
  runs it at once on `/model` and `/effort`), an empty effort removing its
  label; and runs your own status line with the same input,
  the one Claude would pick (the project's local settings', the
  project's, then yours), so the TUI looks as before. The server takes the
  newest label among its Claude terminals for the machine's Remaining, and
  a chat's model and effort from its terminal's at each pause or relaunch.
  A subscription no chat runs on is read through it with no message
  (S223): a hidden terminal on its token, labelled `ruddr.read` in place
  of a chat, runs Claude with this script as its only status line, run
  again every 5 s (`refreshInterval`), and is stopped at its first
  `ruddr.limits`, which the request Claude sends of its own as it starts
  brings.
- Codex reads hooks from `~/.codex/hooks.json` only:
  `dart run bin/install_codex_hooks.dart` adds the `SessionStart` entry
  there, and the `PermissionRequest` one for `Bash` with an hour's timeout
  (S189), and has Codex's app server trust the latter: its hash goes under
  `[hooks.state]` in `config.toml`. Run it only with the owner's OK. The
  entries run `on-session-start.sh` and `on-permission.sh` from
  `RUDDR_HOOKS` too, so they name no folder, and in a Codex without it, one
  the server didn't launch, each reads the hook's input and does nothing.
- `cursor/` is Cursor's (S187; other-agents.md): its launch, `launch.sh`,
  which every Cursor terminal runs in place of `cursor-agent`, and its
  plugin, which the launch loads with `--plugin-dir` beside `plugin/` and,
  for the agent you talk to, `quiet/`. The launch makes a new chat's id
  and has Cursor resume it, which Cursor takes as a new chat's, so its id
  is known before it starts; labels its terminal with the chat's
  transcript as `on-session-start.sh` does, the lines file in
  `$XDG_STATE_HOME/ruddr/cursor/<id>.jsonl` that it starts the server's
  reader, `../cursor/reader.mjs`, to follow Cursor's store into, until
  Cursor ends; and gives its hooks its terminal in `RUDDR_TTY`, as they
  run with none, and `<id>.hooks.jsonl` beside it in
  `RUDDR_CURSOR_HOOK_LINES`, where they write their own lines, which the
  follower puts into the transcript where their times fall among the
  store's, so a turn's end follows its reply. The transcript has one
  writer at a time: before Cursor starts, the launch, which catches a
  resume's transcript up with a read of its own, then writes the model it
  runs on, so a pick its relaunch takes reads as what the chat runs on
  whenever a handover reads it; then the follower. A logged-out Cursor
  (`cursor-agent status` says `Not logged in`) ends its turn on the login
  in the transcript, hc's status `error`, and starts once Cursor's
  `auth.json` changes. As Cursor
  starts, `ready.sh` follows hc's events for its terminal, and Cursor's
  first title, set as its input is ready, writes hc's status `idle`:
  none of its hooks runs then. The plugin's `hooks/hooks.json` runs
  `on-event.sh` on each event it names: your message and each tool write
  hc's status `working`, as an OSC 7501 record to that terminal, and its
  turn's stop `idle`, as Cursor reports none to hc, writing to its lines
  what the turn ran on, then its end, which Cursor's store tells only
  once a later turn follows, with the turn's model and tokens, summed
  over its model's calls; before a summary, it labels
  `ruddr.summarized` with the time, so the server gives its chat's role
  again (other-agents/p8 B). As a shell command is about to run, it
  marks it, by its call's id, in the agent's folder in
  `$XDG_RUNTIME_DIR`, and starts `allow.sh`, one for the agent at a time,
  which reads hc's screen of the terminal every half second while a
  marked command hasn't ended: Cursor asks on its own screen, with no hook
  as it asks, for what your allowlist and approval mode don't let run,
  and its exact words, "Run this command?", write hc's status blocked on
  a permission, `approve Shell: <what the question shows>`, so the
  Allow? card shows the command Cursor asks about, of those running at
  once, your answer going in as Cursor's keys, `y`, or `n` with your
  reason (other-agents/p12 A); once they've gone, `working`. The question
  holds the agent's state until it goes: meanwhile no hook's event tells
  hc anything, a command's running beside it included, and after it the
  next event's state stands. Words Cursor changes read as running, never
  as asking with no card.
- Cursor runs the plugin's prompt and stop hooks only when your own
  `~/.cursor/hooks.json` names the same events (other-agents/p11 A):
  `dart run bin/install_cursor_hooks.dart` adds an entry for each there,
  answering as no hook would, beside the others' entries. Run it only
  with the owner's OK.

Each hook acts only in the agent it is for: Cursor runs the hooks of the
Claude plugins it loads too. Claude and Codex name no agent in
`RUDDR_AGENT_KIND`, so their hooks act when it is unset or theirs, and an
agent launched before it came runs them as before; Cursor's launch names
`cursor`, which its own hooks ask for and the others' skip.

An agent the server launched before the rename to Ruddr carries
`COMMAND_AGENT` and `COMMAND_HOOKS` instead, and runs these hooks through the
former service folder's `hooks`, a link here: each hook reads the `COMMAND_*`
one when the `RUDDR_*` one is missing, and so does the Codex entry.

The hooks call hc and the agents' CLI by the full paths each launch gives
them (S267; `docs/features/platform.md`, *What every machine needs*),
`RUDDR_HC` and `RUDDR_CLI`, never through PATH; an agent launched before
them calls each by its name, as before.

`start-core.sh` is no agent's hook: it starts hc's core when none answers
(S232; `docs/features/startup.md`), with hc's own `hc server start` in your
login shell with a clean environment, only where your systemd user manager
answers, so hc gives the core a unit of its own. The server runs it from
here at its start and on the foot's "start it", and the install from the
bundle's copy; it ships and swaps with this folder.

Dependencies: `sh`, `jq` and `hc`; Cursor's launch also Node, the one Cursor's CLI carries; `start-core.sh` also `busctl`.
