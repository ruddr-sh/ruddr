#!/bin/sh
# SessionStart hook: publish this session's transcript to hc as labels.
# An agent started before the rename to Ruddr carries COMMAND_AGENT instead.
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${HC_TERMINAL_ID:-}" ] || { cat >/dev/null; exit 0; }
j=$(cat)
sid=$(printf '%s' "$j" | jq -r '.session_id // empty')
path=$(printf '%s' "$j" | jq -r '.transcript_path // empty')
src=$(printf '%s' "$j" | jq -r '.source // "startup"')
# One label per session as well, so a snapshot after a missed event still lists
# every transcript (§9.1).
hc label "$HC_TERMINAL_ID" \
  "ruddr.session=$sid" "ruddr.transcript=$path" "ruddr.source=$src" \
  "ruddr.s.$sid=$(jq -cn --arg p "$path" --arg s "$src" --arg t "$(date +%s%3N)" \
    '{path: $p, source: $s, at: ($t | tonumber)}')" >/dev/null 2>&1
exit 0
