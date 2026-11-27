#!/bin/sh
# PermissionRequest hook: ask the chat through hc labels and return its answer.
# ruddr.ack.<id> says what it did: the answer it took, or "expired" when it
# gave up, after which Claude shows its own dialog (§10). A deny may carry its
# reason in ruddr.why.<id>, a coordinator's (S55), which Claude reads in place
# of the hook's own words. An agent started before the rename to Ruddr carries
# COMMAND_AGENT instead. Claude's alone, which names no RUDDR_AGENT_KIND: an
# agent that names another, as Cursor does, asks through hooks of its own
# (S187).
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${HC_TERMINAL_ID:-}" ] || { cat >/dev/null; exit 0; }
[ "${RUDDR_AGENT_KIND:-claude}" = claude ] || { cat >/dev/null; exit 0; }
j=$(cat)
id="a$(date +%s%N)"
ask=$(printf '%s' "$j" | jq -c '{tool: (.tool_name // "?"),
  what: ((.tool_input.command // .tool_input.file_path // .tool_input.url // "") | tostring | gsub("\n"; " ") | .[0:160])}')
hc label "$HC_TERMINAL_ID" "ruddr.ask.$id=$ask" >/dev/null 2>&1 || exit 0
labels() { hc get "$HC_TERMINAL_ID" --json 2>/dev/null; }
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
  hc label "$HC_TERMINAL_ID" "ruddr.ack.$id=expired" "ruddr.ask.$id=" >/dev/null 2>&1
  exit 0
fi
# Written with the reply, so the read that found it holds it too.
why=$(label "$now" "ruddr.why.$id")
hc label "$HC_TERMINAL_ID" "ruddr.ack.$id=$ans" "ruddr.ask.$id=" "ruddr.reply.$id=" "ruddr.why.$id=" >/dev/null 2>&1
case "$ans" in
  allow) echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ;;
  *)     jq -cn --arg m "${why:-Denied from the chat}" \
           '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "deny", message: $m}}}' ;;
esac
exit 0
