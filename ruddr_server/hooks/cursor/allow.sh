#!/bin/sh
# When a Cursor agent asks to run a command (S187; other-agents/p12 A):
# Cursor asks on its own screen, with no hook of its own as it asks, for
# what your allowlist and its approval mode don't let run. Its shell's hook
# starts this as a command is about to run (`on-event.sh`), and one runs
# for the agent at a time: it reads hc's screen of its terminal every
# RUDDR_ALLOW_EVERY seconds, half of one unless given, while any command
# of the agent's hasn't ended, and once Cursor's own words show on a line
# of their own, "Run this command?", it writes hc's status blocked on a
# permission, `approve Shell: <what Cursor asks to run>`, to its terminal,
# RUDDR_TTY, as its hooks write theirs, so Ruddr's Allow? card shows it,
# and your answer goes in as Cursor's keys (CursorProgram.dialogAnswer).
# What it asks to run is what Cursor's question shows of it, the lines
# between its frame's rule and its question, as `touch notes.txt in .`:
# with commands running at once, the one it asks about. Once that
# question has gone, as you answered it, it writes `working`, as Cursor
# goes on, and looks for the next; a question about another command that
# took its place between two reads is told as the next, after `working`.
# One about the same command, as the same command run twice at once, reads
# as the one told.
#
#   allow.sh <pid> <folder>
#
# <folder> is the agent's: `commands/` holds a mark for each command
# that hasn't ended, which its hooks keep (`on-event.sh`), `watching/`
# the watcher's process id while it runs, and `asked` the command of the
# question it told while that shows: Cursor's question holds the agent's
# state until it goes, and no hook's event tells hc anything meanwhile;
# `told` counts what they told, so a status of theirs that passed by the
# question as it came, before they saw it, has the question told again.
# It ends once no command is left with no question showing, as it does
# once <pid>, the agent, has gone, and its folder goes with the agent. One started while another
# watches ends at once; the one watching looks again before it ends, so
# no command goes unwatched. Words Cursor changes read as no question:
# the agent reads as working, never as asking with no card.
set -u
pid=$1
folder=$2
every=${RUDDR_ALLOW_EVERY:-0.5}

# Whether a command of the agent's hasn't ended.
pending() {
  [ -n "$(ls -A "$folder/commands" 2>/dev/null)" ]
}

# Takes the watch, unless a watcher that runs holds it.
take() {
  if mkdir "$folder/watching" 2>/dev/null; then
    echo $$ >"$folder/watching/pid"
    return 0
  fi
  holder=$(cat "$folder/watching/pid" 2>/dev/null)
  [ -n "$holder" ] && ! kill -0 "$holder" 2>/dev/null || return 1
  rm -rf "$folder/watching"
  mkdir "$folder/watching" 2>/dev/null || return 1
  echo $$ >"$folder/watching/pid"
}

# What Cursor's question on [screen] asks to run: the lines between its
# frame's last rule and the question, on one line, its `$` left out; none
# with no rule above it.
asked() {
  printf '%s\n' "$1" | awk '
    /^[[:space:]]*Run this command\?[[:space:]]*$/ { print shown; exit }
    /^───/ { ruled = 1; shown = ""; next }
    ruled {
      line = $0
      gsub(/[[:space:]]+/, " ", line)
      sub(/^ /, "", line)
      sub(/ $/, "", line)
      if (line != "") shown = (shown == "") ? line : (shown " " line)
    }' | sed 's/^\$ *//'
}

# Writes hc's status [state] to its terminal.
tell() {
  printf '\033]7501;state=%s:app=cursor\007' "$1" >>"${RUDDR_TTY:-/dev/null}" 2>/dev/null
}

# How many statuses the agent's hooks told (`on-event.sh`).
told() {
  if [ -f "$folder/told" ]; then wc -c <"$folder/told" | tr -d ' '; else echo 0; fi
}

# Tells hc the agent is blocked on the question about [command], which
# its hooks hold to while it shows, from the count of what they told.
block() {
  printf '%s' "$1" >"$folder/asked"
  since=$(told)
  tell "blocked:kind=permission:msg=$(printf 'approve Shell: %s' "$1" | base64 | tr -d '\n')"
}

take || exit 0
trap 'rm -rf "$folder/watching" "$folder/asked"' EXIT
# What the question it told asks to run, while it shows, and how many
# statuses the hooks had told then.
asked=
since=0
while kill -0 "$pid" 2>/dev/null; do
  screen=$("${RUDDR_HC:-hc}" read "${HC_TERMINAL_ID:-}" 2>/dev/null)
  command=
  if printf '%s\n' "$screen" | grep -Eq '^[[:space:]]*Run this command\?[[:space:]]*$'; then
    command=$(asked "$screen")
  fi
  if [ -n "$command" ]; then
    if [ "$command" != "$asked" ]; then
      # A question that took the place of the one told between two reads,
      # as the next command's once you answered: Cursor went on, then
      # asked again.
      [ -n "$asked" ] && tell working
      block "$command"
      asked=$command
    elif [ "$(told)" != "$since" ]; then
      # A hook told hc of the agent as this question came, before it saw
      # it showing: it's told again.
      block "$command"
    fi
  else
    if [ -n "$asked" ]; then
      # Its end: Cursor goes on, and the hooks tell hc again.
      rm -f "$folder/asked"
      tell working
      asked=
    fi
    if ! pending; then
      # Handed back, then looked at again: a command that came meanwhile
      # has its own watcher, which ended at once while this one held it.
      rm -rf "$folder/watching"
      pending && take && continue
      trap - EXIT
      exit 0
    fi
  fi
  sleep "$every"
done
rm -rf "$folder"
trap - EXIT
exit 0
