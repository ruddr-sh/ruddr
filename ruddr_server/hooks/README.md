# Hooks

The agents' hooks (SPEC §5.2, §8.4). They act only in agents the server
launched, which carry `COMMAND_AGENT=1`; every other session ignores them.

- `claude-settings.json` loads per launch through `claude --settings`. Its
  commands find this folder through `COMMAND_HOOKS`, which the launch sets, so
  the file holds no absolute paths and no global Claude setting changes.
- `on-session-start.sh` publishes the session's transcript to hc as labels:
  `command.session`, `command.transcript`, `command.source` and one
  `command.s.<session id>` per session (SPEC §7.4, §9.1).
- `on-permission.sh`, Claude's `PermissionRequest` hook, asks the chat
  through labels (SPEC §8.4, §10): it sets `command.ask.<id>`, waits for the
  server's `command.reply.<id>`, then sets `command.ack.<id>` to the answer it
  took and clears both. After 3500 s (`COMMAND_APPROVAL_TIMEOUT`) it acks
  `expired` and gives no decision, so Claude shows its own dialog.
- Codex reads hooks from `~/.codex/hooks.json` only:
  `dart run bin/install_codex_hooks.dart` adds the `SessionStart` entry there.
  Run it only with the owner's OK. The entry runs `on-session-start.sh` from
  `COMMAND_HOOKS` too, so it names no folder, and in a Codex without it, one
  the server didn't launch, it reads the hook's input and does nothing.

Dependencies: `sh`, `jq` and `hc`.
