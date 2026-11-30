#!/bin/sh
# Cursor's hooks (S187; other-agents.md, What each agent offers): Cursor
# reports no status to hc, so each of its hooks tells hc what it does, as
# Claude and Codex report theirs, in an OSC 7501 record written to its
# terminal, which its launch gives in RUDDR_TTY (`hooks/cursor/launch.sh`),
# as its hooks run with no terminal of their own: working from your
# message on, through each tool, and idle once its turn stops. The event
# is its argument, as `hooks/hooks.json` names it.
#
# A turn's stop names what it ran on, its model's slug with its effort
# (`gpt-5.6-luna-low`), which its chat's store doesn't: a `runsOn` line by
# its generation's id (CursorAdapter); then the turn's end, a `turnEnded`
# line at the stop, which the store tells only once a later turn follows,
# with its model and the turn's tokens, in, out, read from the cache and
# written to it, summed over its model's calls, both at the stop's time.
# Its lines go to the file its launch names, RUDDR_CURSOR_HOOK_LINES,
# whose lines the follower puts into the chat's transcript where their
# times fall among the store's (`cursor/reader.mjs`), so its end comes
# after its reply.
#
# Before a summary, its own or one Ruddr asked for (`preCompact`), it
# labels its terminal `ruddr.summarized` with when, in milliseconds, so
# the server gives the chat's role again once it's done (other-agents/p8
# B; AgentService's typed role); writes the summary's `compacted` line
# there too, as its chat's store keeps nothing of it; and tells hc it's
# working until its stop.
#
# As a shell command is about to run (`beforeShellExecution`), it keeps a
# mark of it, by its tool call's id, in the agent's folder, and starts the
# agent's watcher (`allow.sh`), which brings Cursor's own question, when
# it asks, to your Allow? (other-agents/p12 A), while any command's mark
# is there; the command's end (`afterShellExecution`) takes its own mark
# away, and the turn's stop every one. While that question shows, no
# event tells hc anything, those of commands running beside it included,
# so the agent stays blocked on it until it goes.
#
# It acts only in a Cursor agent the server launched, RUDDR_AGENT_KIND
# cursor, and answers each event as no hook would, so Cursor goes on as
# it does on its own. Of the event's input it reads a stop's model,
# generation and tokens, and a shell call's id, alone: it holds your
# email, which goes nowhere.
event=${1:-}
input=$(cat)
here=$(cd "$(dirname "$0")" && pwd)
case $event in
  beforeSubmitPrompt) answer='{"continue":true}' ;;
  *) answer='{}' ;;
esac
if [ "${RUDDR_AGENT:-}" = 1 ] && [ "${RUDDR_AGENT_KIND:-}" = cursor ]; then
  case $event in
    beforeSubmitPrompt | preToolUse | postToolUse | postToolUseFailure | afterAgentThought | preCompact | beforeShellExecution | afterShellExecution)
      state=working ;;
    stop) state=idle ;;
    *) state= ;;
  esac
  lines=${RUDDR_CURSOR_HOOK_LINES:-}
  if [ "$event" = stop ] && [ -n "$lines" ]; then
    at=$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)
    printf '%s' "$input" | jq -c --arg at "$at" 'select((.model | type) == "string" and (.generation_id | type) == "string")
      | {type: "runsOn", id: "runsOn:\(.generation_id)", at: $at, model: .model}' \
      >>"$lines" 2>/dev/null
    ended=$(printf '%s' "$input" | jq -c --arg at "$at" '{
        type: "turnEnded",
        id: "stop:\(.generation_id | if type == "string" and test("^[0-9A-Za-z-]+$") then . else $at end)",
        at: $at,
        model: (.model | if type == "string" then . else null end),
        tokens: ({input: .input_tokens, output: .output_tokens,
            cacheRead: .cache_read_tokens, cacheWrite: .cache_write_tokens}
          | with_entries(select(.value | type == "number"))
          | if . == {} then null else . end)
      }' 2>/dev/null)
    # Its input unread, the turn still ended.
    [ -n "$ended" ] ||
      ended=$(printf '{"type":"turnEnded","id":"stop:%s","at":"%s"}' "$at" "$at")
    printf '%s\n' "$ended" >>"$lines" 2>/dev/null
  fi
  # Its summary leaves nothing in its chat's store: its line goes in as it
  # starts, and its turn's stop says it's done.
  if [ "$event" = preCompact ] && [ -n "$lines" ]; then
    at=$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)
    printf '{"type":"compacted","id":"compacted:%s","at":"%s"}\n' "$at" "$at" \
      >>"$lines" 2>/dev/null
  fi
  # The agent's folder, its watcher's (`allow.sh`): its commands on their
  # way, and the question it told while it shows.
  folder=${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/ruddr-cursor.${RUDDR_CURSOR_PID:-}
  # Cursor's question holds the agent's state from when its watcher tells
  # it until it goes: no event tells hc anything meanwhile, another
  # command's end included, and once it's gone, the next event's state
  # stands. Each status told counts in `told`, so a watcher whose question
  # one passed by as it came tells it again.
  if [ -n "$state" ] && [ -n "${RUDDR_TTY:-}" ] && [ ! -e "$folder/asked" ]; then
    printf '\033]7501;state=%s:app=cursor\007' "$state" >>"$RUDDR_TTY" 2>/dev/null
    [ -d "$folder" ] && printf . >>"$folder/told"
  fi
  # Each command's mark is its own, by its tool call's id, else this
  # hook's process; the watcher starts once the hook's own status is
  # written, which its question's follows.
  call=$(printf '%s' "$input" | jq -r '.tool_use_id | strings' 2>/dev/null)
  case $call in *[!0-9A-Za-z-]*) call= ;; esac
  case $event in
    beforeShellExecution)
      if [ -n "${RUDDR_CURSOR_PID:-}" ] && [ -n "${HC_TERMINAL_ID:-}" ]; then
        mkdir -p "$folder/commands" && : >"$folder/commands/${call:-$$}"
        "$here/allow.sh" "$RUDDR_CURSOR_PID" "$folder" </dev/null >/dev/null 2>&1 &
      fi
      ;;
    afterShellExecution) [ -n "$call" ] && rm -f "$folder/commands/$call" ;;
    stop) rm -f "$folder/commands/"* ;;
  esac
  if [ "$event" = preCompact ] && [ -n "${HC_TERMINAL_ID:-}" ]; then
    "${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" "ruddr.summarized=$(date +%s%3N)" >/dev/null 2>&1
  fi
fi
printf '%s\n' "$answer"
exit 0
