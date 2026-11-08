#!/bin/sh
# PermissionRequest hook: ask the chat through hc labels and return its answer.
# ruddr.ack.<id> says what it did: the answer it took, or "expired" when it
# gave up, after which Claude shows its own dialog (§10). An agent started
# before the rename to Ruddr carries COMMAND_AGENT instead.
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${HC_TERMINAL_ID:-}" ] || { cat >/dev/null; exit 0; }
j=$(cat)
id="a$(date +%s%N)"
ask=$(printf '%s' "$j" | jq -c '{tool: (.tool_name // "?"),
  what: ((.tool_input.command // .tool_input.file_path // .tool_input.url // "") | tostring | gsub("\n"; " ") | .[0:160])}')
hc label "$HC_TERMINAL_ID" "ruddr.ask.$id=$ask" >/dev/null 2>&1 || exit 0
reply() { hc get "$HC_TERMINAL_ID" --json 2>/dev/null | jq -r --arg k "ruddr.reply.$id" '.labels[$k] // empty'; }
deadline=$(( $(date +%s) + ${RUDDR_APPROVAL_TIMEOUT:-3500} ))
ans=""
while [ -z "$ans" ] && [ "$(date +%s)" -lt "$deadline" ]; do
  ans=$(reply)
  [ -n "$ans" ] || sleep 0.3
done
if [ -z "$ans" ]; then
  # Giving up: an answer written from here on finds the ack and is reported expired.
  hc label "$HC_TERMINAL_ID" "ruddr.ack.$id=expired" "ruddr.ask.$id=" >/dev/null 2>&1
  exit 0
fi
hc label "$HC_TERMINAL_ID" "ruddr.ack.$id=$ans" "ruddr.ask.$id=" "ruddr.reply.$id=" >/dev/null 2>&1
case "$ans" in
  allow) echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ;;
  *)     echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"Denied from the chat"}}}' ;;
esac
exit 0
