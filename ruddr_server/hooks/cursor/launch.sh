#!/bin/sh
# Cursor's launch (S187; other-agents.md, What each agent offers): what a
# Cursor agent's terminal runs, its arguments Cursor's own, as the server's
# recipe gives them (CursorProgram.launchArgv).
#
# - Its hooks run with no terminal of their own, so its terminal goes to
#   them in RUDDR_TTY, where they report its status to hc
#   (`hooks/cursor/on-event.sh`), and Cursor's process, this one once it
#   execs, in RUDDR_CURSOR_PID, which a command's watcher follows
#   (`allow.sh`).
# - Its conversation is the one it resumes, else a new one, by an id made
#   here, which Cursor takes as a new chat's when it resumes it (probed
#   2026-11-27), so its id is known before it starts, logged in or not;
#   Cursor makes one (`create-chat`) where no id can be made.
# - Its history is the store Cursor writes, which its reader, beside the
#   server (`cursor/reader.mjs`), follows into the chat's transcript, a
#   file of lines, while the agent runs, on Cursor's own Node: the file,
#   under `ruddr/cursor/` in your state folder, only grows, and a resume
#   follows into it again. The terminal's labels name it as a Claude
#   session's hook names its transcript (hooks/on-session-start.sh), so
#   the server reads it as any agent's, across its own restarts too. The
#   file has one writer at a time. Before Cursor starts, the launch: a
#   resume's catches the transcript up, its last follower having ended
#   with its terminal, then writes the model its launch names, so a pick
#   its relaunch takes reads as what it runs on before any turn, whenever
#   a handover reads it. From then on, its follower: what the hooks tell
#   goes to a file beside it, RUDDR_CURSOR_HOOK_LINES, whose lines the
#   follower puts in where their times fall among the store's, so a
#   turn's end follows its reply.
# - A logged-out Cursor waits on its Log in screen and tells no one, so
#   its status is read first, its `Not logged in` line alone: logged in,
#   it names your email, which nothing keeps. Logged out, its turn ends on
#   the login in its transcript, and hc's status is `error`, as Claude's
#   refused login tells both, so the server opens "Log Cursor in" as for
#   the others (AutoResume); once its login's file changes, its login
#   done, hc's status is `working` while Cursor starts, and Cursor starts.
# - It's ready once its first title comes (`ready.sh`), whose watcher
#   follows hc's events before Cursor starts, so no title goes by unseen.
# - What it writes of its own, its lines and its label's time, each to the
#   millisecond, is Node's, the one Cursor's CLI carries (`node.sh`), as
#   neither jq nor GNU's `date` is on every machine (S276). Its hooks run
#   it by its full path, which it names them in RUDDR_CURSOR_NODE, as they
#   never look on PATH.
#
# RUDDR_CURSOR_CLI names another CLI, for tests; else `cursor-agent`, as
# your PATH finds it. RUDDR_LOGIN_EVERY is how often a logged-out launch
# looks at its login's file, in seconds.
set -u
here=$(cd "$(dirname "$0")" && pwd)
cli=${RUDDR_CURSOR_CLI:-cursor-agent}

. "$here/node.sh"
cursor_node_beside "$cli"

RUDDR_TTY=$(tty 2>/dev/null) || RUDDR_TTY=
RUDDR_CURSOR_PID=$$
RUDDR_CURSOR_NODE=$node
export RUDDR_TTY RUDDR_CURSOR_PID RUDDR_CURSOR_NODE

# Writes hc's status [state] to its terminal, as its hooks do theirs.
status() {
  [ -n "$RUDDR_TTY" ] &&
    printf '\033]7501;state=%s:app=cursor\007' "$1" >>"$RUDDR_TTY" 2>/dev/null
}

# The conversation it resumes, else a new one, and the model it runs on.
id=
model=
prev=
for arg in "$@"; do
  [ "$prev" = --resume ] && id=$arg
  [ "$prev" = --model ] && model=$arg
  prev=$arg
done
source=resume
if [ -z "$id" ]; then
  source=startup
  id=$(cat /proc/sys/kernel/random/uuid 2>/dev/null) ||
    id=$("$cli" create-chat 2>/dev/null | tail -n 1)
  case $id in
    *[!0-9a-f-]* | '') exec "$cli" "$@" ;;
  esac
  set -- "$@" --resume "$id"
fi

lines=${XDG_STATE_HOME:-$HOME/.local/state}/ruddr/cursor/$id.jsonl
# The lines of its hooks (`on-event.sh`), which its follower alone puts
# into the transcript, each where its time falls among the store's.
hooked=${lines%.jsonl}.hooks.jsonl
mkdir -p "$(dirname "$lines")" && : >> "$lines" && : >> "$hooked"
RUDDR_CURSOR_HOOK_LINES=$hooked
export RUDDR_CURSOR_HOOK_LINES

if [ -n "${HC_TERMINAL_ID:-}" ]; then
  "${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" \
    "ruddr.session=$id" "ruddr.transcript=$lines" "ruddr.source=$source" \
    "ruddr.s.$id=$(cursor_hook session "$lines" "$source" </dev/null 2>/dev/null)" \
    >/dev/null 2>&1
fi

# Its reader, on Cursor's own Node, beside the CLI it runs (`node.sh`),
# on the chats Cursor keeps: under XDG_CONFIG_HOME's `cursor/` when that's
# set, else `~/.cursor/` (probed 2026-11-27).
chats=${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/cursor/chats}
chats=${chats:-$HOME/.cursor/chats}
reader=$here/../../cursor/reader.mjs

# A resume's transcript caught up first, as no follower writes it now:
# the one before it ended with its agent's terminal, maybe before it gave
# the last turn and its stop.
if [ "$source" = resume ] && [ -x "$node" ]; then
  "$node" --no-warnings "$reader" "$id" --chats "$chats" \
    --into "$lines" --hook-lines "$hooked" </dev/null >/dev/null 2>&1
fi

# What it runs on from here, as its launch names it, a pick its relaunch
# takes, in the transcript before Cursor starts, so a handover reads it
# whenever it comes, until a turn's stop names its own.
if [ -n "$model" ]; then
  cursor_hook launched "$lines" "$model" </dev/null >/dev/null 2>&1
fi

# Logged out: its turn ends on the login, and it starts once the login is
# done.
auth=${XDG_CONFIG_HOME:-$HOME/.config}/cursor/auth.json
if "$cli" status 2>/dev/null | grep -qx 'Not logged in'; then
  before=$(cksum "$auth" 2>/dev/null)
  cursor_hook login "$lines" </dev/null >/dev/null 2>&1
  status error
  while [ "$(cksum "$auth" 2>/dev/null)" = "$before" ]; do
    sleep "${RUDDR_LOGIN_EVERY:-2}"
  done
  status working
fi

# Its follower, from here the transcript's one writer: it ends once the
# agent, this process once it execs, has gone.
if [ -x "$node" ]; then
  "$node" --no-warnings "$reader" "$id" --chats "$chats" \
    --follow --into "$lines" --hook-lines "$hooked" --while $$ \
    </dev/null >/dev/null 2>&1 &
fi

# Its readiness, which its first title tells.
if [ -n "${HC_TERMINAL_ID:-}" ] && [ -n "$RUDDR_TTY" ]; then
  signal=${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/ruddr-cursor-ready.$$
  rm -f "$signal"
  if mkfifo "$signal" 2>/dev/null; then
    "$here/ready.sh" $$ "$signal" </dev/null >/dev/null 2>&1 &
    read -r _ <"$signal"
    rm -f "$signal"
  fi
fi

exec "$cli" "$@"
