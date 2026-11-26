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
- `on-permission.sh`, Claude's `PermissionRequest` hook, asks the chat
  through labels (SPEC §8.4, §10): it sets `ruddr.ask.<id>`, waits for the
  server's `ruddr.reply.<id>`, then sets `ruddr.ack.<id>` to the answer it
  took and clears both. After 3500 s (`RUDDR_APPROVAL_TIMEOUT`) it acks
  `expired` and gives no decision, so Claude shows its own dialog.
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
  model_scoped}`, at most once a minute (a stamp per terminal in
  `XDG_RUNTIME_DIR`); `ruddr.model` and `ruddr.effort` with the input's
  `model.id` and `effort.level` at once when either changed (S48: Claude
  runs it at once on `/model` and `/effort`), an empty effort removing its
  label; and runs your own status line with the same input,
  the one Claude would pick (the project's local settings', the
  project's, then yours), so the TUI looks as before. The server takes the
  newest label among its Claude terminals for the machine's Remaining, and
  a chat's model and effort from its terminal's at each pause or relaunch.
- Codex reads hooks from `~/.codex/hooks.json` only:
  `dart run bin/install_codex_hooks.dart` adds the `SessionStart` entry there.
  Run it only with the owner's OK. The entry runs `on-session-start.sh` from
  `RUDDR_HOOKS` too, so it names no folder, and in a Codex without it, one
  the server didn't launch, it reads the hook's input and does nothing.

An agent the server launched before the rename to Ruddr carries
`COMMAND_AGENT` and `COMMAND_HOOKS` instead, and runs these hooks through the
former service folder's `hooks`, a link here: each hook reads the `COMMAND_*`
one when the `RUDDR_*` one is missing, and so does the Codex entry.

Dependencies: `sh`, `jq` and `hc`.
