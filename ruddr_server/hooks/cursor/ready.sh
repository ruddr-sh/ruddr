#!/bin/sh
# When a Cursor agent is ready (S187; other-agents.md, What each agent
# offers): Cursor reports no status to hc, and none of its hooks runs as
# its screen comes up on a resume, so its first status is this one. Cursor
# sets its title as its screen is up and its input ready (its chat's
# title, or "Cursor Agent" for a new one), which hc's events tell; on that
# first title it writes hc's status `idle`, an OSC 7501 record, to its
# terminal, RUDDR_TTY, as its hooks do theirs (`on-event.sh`). From then
# on its hooks write it. With no title, none is written: the chat reads as
# not started, and nothing is typed into it.
#
#   ready.sh <pid> <signal>
#
# <signal> is written once it follows hc's events for HC_TERMINAL_ID, or
# once it can't, so its launch starts Cursor only then (`launch.sh`). It
# ends at the title, as hc's events end, or at hc's next heartbeat once
# <pid>, the agent, has gone.
set -u
pid=$1
signal=$2
"${RUDDR_HC:-hc}" events --json --terminal "${HC_TERMINAL_ID:-}" 2>/dev/null | {
  # Its first line is hc's snapshot of the terminal: it follows from here.
  IFS= read -r _ || :
  printf '\n' >"$signal"
  while IFS= read -r line; do
    case $(printf '%s' "$line" |
      jq -r '"\(.method // "") \(.params.type // "")"' 2>/dev/null) in
      'event title')
        printf '\033]7501;state=idle:app=cursor\007' >>"${RUDDR_TTY:-/dev/null}" 2>/dev/null
        exit 0
        ;;
      'heartbeat '*) kill -0 "$pid" 2>/dev/null || exit 0 ;;
    esac
  done
}
exit 0
