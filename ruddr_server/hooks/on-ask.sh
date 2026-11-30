#!/bin/sh
# PreToolUse hook on AskUserQuestion (S66; quiet.md, Nothing in the state
# calls you): sends the call's input to the server with the chat's token,
# through `ruddr decision ask`, which opens a decision for each question it
# holds, and denies the call with the server's words, which name them. A
# chat without a token, or a server that refuses, lets Claude's own dialog
# through: the hook prints no decision, and the CLI's words go to stderr.
# An agent started before the rename to Ruddr carries COMMAND_AGENT instead.
# Claude's alone, which names no RUDDR_AGENT_KIND (S187).
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${RUDDR_TOKEN:-}" ] || { cat >/dev/null; exit 0; }
[ "${RUDDR_AGENT_KIND:-claude}" = claude ] || { cat >/dev/null; exit 0; }
j=$(cat)
[ "$(printf '%s' "$j" | jq -r '.tool_name // empty' 2>/dev/null)" = AskUserQuestion ] || exit 0
if why=$(printf '%s' "$j" | jq -c '.tool_input // {}' 2>/dev/null | "${RUDDR_CLI:-ruddr}" decision ask 2>&1); then
  jq -cn --arg m "$why" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $m}}'
else
  printf '%s\n' "$why" >&2
fi
exit 0
