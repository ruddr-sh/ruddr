# Hooks

The agents' hooks (SPEC §5.2, §8.4). They act only in agents the server
launched, which carry `COMMAND_AGENT=1`; every other session ignores them.

- `claude-settings.json` loads per launch through `claude --settings`. Its
  commands find this folder through `COMMAND_HOOKS`, which the launch sets, so
  the file holds no absolute paths and no global Claude setting changes.
- `on-session-start.sh` publishes the session's transcript to hc as labels:
  `command.session`, `command.transcript`, `command.source` and one
  `command.s.<session id>` per session (SPEC §7.4, §9.1).
- Codex reads hooks from `~/.codex/hooks.json` only:
  `dart run bin/install_codex_hooks.dart` adds the `SessionStart` entry there.
  Run it only with the owner's OK.

Dependencies: `sh`, `jq` and `hc`.
