#!/bin/sh
# PreToolUse hook on AskUserQuestion (S66; quiet.md, Nothing in the state
# calls you): sends the call's input, whole, as it came, to the server with
# the chat's token, through `ruddr hook ask`, which opens a decision for
# each question it holds, and denies the call with the server's words,
# which name them (S268: the server reads the call, as neither jq nor GNU's
# date is on every machine), the CLI found as cli.sh finds it. A chat
# without a token, or a server that refuses, lets Claude's own dialog
# through: the hook prints no decision, and the CLI's words go to stderr.
# An agent started before the rename to Ruddr carries COMMAND_AGENT instead.
# Claude's alone, which names no RUDDR_AGENT_KIND (S187).
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${RUDDR_TOKEN:-}" ] || { cat >/dev/null; exit 0; }
[ "${RUDDR_AGENT_KIND:-claude}" = claude ] || { cat >/dev/null; exit 0; }
. "${0%/*}/cli.sh"
if said=$("$(ruddr_cli)" hook ask 2>&1); then
  printf '%s\n' "$said"
else
  printf '%s\n' "$said" >&2
fi
exit 0
