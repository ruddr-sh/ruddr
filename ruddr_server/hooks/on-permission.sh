#!/bin/sh
# PermissionRequest hook: ask the chat through hc labels and return its answer.
# ruddr.ack.<id> says what it did: the answer it took, or "expired" when it
# gave up, after which Claude shows its own dialog (§10). A deny may carry its
# reason in ruddr.why.<id>, a coordinator's (S55), which Claude reads in place
# of the hook's own words. An agent started before the rename to Ruddr carries
# COMMAND_AGENT instead. Claude's, and Codex's, whose entry names it with
# the argument `codex` (S189): each names no RUDDR_AGENT_KIND, and an agent
# that names another, as Cursor does, asks through hooks of its own (S187).
# Codex runs this hook before its own reviewer, so it asks only where that
# reviewer is you, as its transcript's newest turn context says, which
# Codex writes before it runs the hook; elsewhere it gives no decision, and
# Codex's reviewer decides as without it (other-agents/p12 A).
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${HC_TERMINAL_ID:-}" ] || { cat >/dev/null; exit 0; }
[ "${RUDDR_AGENT_KIND:-claude}" = claude ] || { cat >/dev/null; exit 0; }
j=$(cat)
if [ "${1:-}" = codex ]; then
  t=$(printf '%s' "$j" | jq -r '.transcript_path // empty' 2>/dev/null)
  [ -n "$t" ] && [ -f "$t" ] || exit 0
  reviewer=$(grep -F '"type":"turn_context"' "$t" 2>/dev/null | tail -n 1 |
    jq -r '.payload.approvals_reviewer // empty' 2>/dev/null)
  [ "$reviewer" = user ] || exit 0
fi
id="a$(date +%s%N)"
ask=$(printf '%s' "$j" | jq -c '{tool: (.tool_name // "?"),
  what: ((.tool_input.command // .tool_input.file_path // .tool_input.url // "") | tostring | gsub("\n"; " ") | .[0:160])}')
"${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" "ruddr.ask.$id=$ask" >/dev/null 2>&1 || exit 0
labels() { "${RUDDR_HC:-hc}" get "$HC_TERMINAL_ID" --json 2>/dev/null; }
label() { printf '%s' "$1" | jq -r --arg k "$2" '.labels[$k] // empty' 2>/dev/null; }
deadline=$(( $(date +%s) + ${RUDDR_APPROVAL_TIMEOUT:-3500} ))
ans=""
now=""
while [ -z "$ans" ] && [ "$(date +%s)" -lt "$deadline" ]; do
  now=$(labels)
  ans=$(label "$now" "ruddr.reply.$id")
  [ -n "$ans" ] || sleep 0.3
done
if [ -z "$ans" ]; then
  # Giving up: an answer written from here on finds the ack and is reported expired.
  "${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" "ruddr.ack.$id=expired" "ruddr.ask.$id=" >/dev/null 2>&1
  exit 0
fi
# Written with the reply, so the read that found it holds it too.
why=$(label "$now" "ruddr.why.$id")
"${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" "ruddr.ack.$id=$ans" "ruddr.ask.$id=" "ruddr.reply.$id=" "ruddr.why.$id=" >/dev/null 2>&1
case "$ans" in
  allow) echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ;;
  *)     jq -cn --arg m "${why:-Denied from the chat}" \
           '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "deny", message: $m}}}' ;;
esac
exit 0
