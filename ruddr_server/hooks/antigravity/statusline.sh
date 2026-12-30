#!/bin/sh
# Antigravity's status line (S259; other-agents.md, What each agent offers),
# for its session alone, as its launch names it in `--settings`, which agy
# never saves (AntigravityProgram.launchArgv). Its first argument is the
# conversation the launch resumes, none for a new one.
#
# In an agent the server launched, it tells the server of its conversation
# once agy names one, through hc, as Claude's SessionStart hook tells of
# Claude's session (on-session-start.sh, S268): the label
# `ruddr.s.<conversation>`, a session as that hook's input names one, its
# transcript its steps in agy's brain, its source `resume` for the
# conversation the launch resumes, else `startup`; and `ruddr.started`,
# which makes it the terminal's own. The server stamps it with the time it
# took it. A conversation is told once hc took it: one hc refused goes
# again at the next line. The stamp that says so is kept where no other
# account writes (S960): in the session's runtime folder, or, as on a Mac,
# which has none, in Ruddr's state folder. Then `ruddr hook statusline`, the
# CLI found as cli.sh finds it, runs your own status line, the one agy's
# settings set, with the same input, so the TUI looks as before. Neither jq
# nor GNU's date is on every machine: it reads its input's conversation
# alone, with what POSIX sh has (json.sh).
# Its input byte for byte: a command substitution drops trailing newlines,
# so one more character holds them, and goes.
input=$(cat; printf .)
input=${input%.}
resumed=${1:-}
. "${0%/*}/../json.sh"
. "${0%/*}/../cli.sh"

if [ "${RUDDR_AGENT:-}" = 1 ] && [ -n "${HC_TERMINAL_ID:-}" ] &&
  id=$(field "$input" conversation_id); then
  case $id in '' | *[!A-Za-z0-9_-]*) id= ;; esac
  kept=${XDG_RUNTIME_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/ruddr}
  stamp="$kept/ruddr-agy-session.${HC_SESSION:-}.$HC_TERMINAL_ID"
  if [ -n "$id" ] && [ "$id" != "$(cat "$stamp" 2>/dev/null)" ]; then
    path="$HOME/.gemini/antigravity-cli/brain/$id/.system_generated/logs/transcript_full.jsonl"
    source=startup
    [ "$id" = "$resumed" ] && source=resume
    # The path as a JSON string: its backslashes and quotes escaped.
    path=$(printf '%s\n' "$path" | sed 's/[\\"]/\\&/g')
    told="{\"session_id\":\"$id\",\"transcript_path\":\"$path\",\"source\":\"$source\"}"
    if "${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" \
      "ruddr.s.$id=$told" "ruddr.started=$id" >/dev/null 2>&1; then
      if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
        # No restart clears it: a month later, a terminal's goes.
        (umask 077 && mkdir -p "$kept") 2>/dev/null
        find "$kept" -name 'ruddr-agy-session.*' -mtime +30 \
          -exec rm -f {} + 2>/dev/null
      fi
      { printf '%s\n' "$id" > "$stamp"; } 2>/dev/null
    fi
  fi
fi

# Your own, as agy's settings set it.
printf '%s' "$input" | "$(ruddr_cli)" hook statusline
