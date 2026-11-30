#!/bin/sh
# SessionStart hook: publish this session's transcript to hc as labels.
# An agent started before the rename to Ruddr carries COMMAND_AGENT instead.
# Claude's and Codex's alone: they name no RUDDR_AGENT_KIND, and an agent
# that names another, as Cursor does, labels its session through its own
# launch (S187).
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${HC_TERMINAL_ID:-}" ] || { cat >/dev/null; exit 0; }
case "${RUDDR_AGENT_KIND:-claude}" in claude | codex) ;; *) cat >/dev/null; exit 0 ;; esac
j=$(cat)
sid=$(printf '%s' "$j" | jq -r '.session_id // empty')
path=$(printf '%s' "$j" | jq -r '.transcript_path // empty')
# A session with no transcript is none Ruddr can read or resume, so never its
# terminal's: Codex starts its memory agent's in the agent's own process, and
# its labels would leave the chat following nothing (S225).
[ -n "$path" ] || exit 0
src=$(printf '%s' "$j" | jq -r '.source // "startup"')
# One label per session as well, so a snapshot after a missed event still lists
# every transcript (§9.1).
"${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" \
  "ruddr.session=$sid" "ruddr.transcript=$path" "ruddr.source=$src" \
  "ruddr.s.$sid=$(jq -cn --arg p "$path" --arg s "$src" --arg t "$(date +%s%3N)" \
    '{path: $p, source: $s, at: ($t | tonumber)}')" >/dev/null 2>&1
exit 0
