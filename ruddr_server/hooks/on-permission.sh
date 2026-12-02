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
# Its ask is its input as it came, which the server parses for the tool and
# what it does (S268), as neither jq nor GNU's date is on every machine. An
# input over 64 KiB, as a long file's Write, is more than one argument of
# `hc label` takes: its ask is then what the server reads of it alone, its
# tool and the first of its command, its file and its address, as its JSON
# writes it, whole within 2 KiB, else its first 2 KiB, many more than the
# 160 characters the card shows, cut where no character or escape is
# split. Its id is the second it asked, and its own process, so two asks
# in one second never share one, where a `date` without `%N` gave both the
# second alone. What it reads of a JSON it reads with what POSIX sh has
# (json.sh).
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${HC_TERMINAL_ID:-}" ] || { cat >/dev/null; exit 0; }
[ "${RUDDR_AGENT_KIND:-claude}" = claude ] || { cat >/dev/null; exit 0; }
# Its input whole, its trailing newlines too, which $(...) alone drops.
j=$(cat; printf .)
j=${j%.}
. "${0%/*}/json.sh"
if [ "${1:-}" = codex ]; then
  t=$(field "$j" transcript_path) || exit 0
  [ -n "$t" ] && [ -f "$t" ] || exit 0
  context=$(grep -F '"type":"turn_context"' "$t" 2>/dev/null | tail -n 1)
  [ "$(field "$context" approvals_reviewer)" = user ] || exit 0
fi
# The bytes of $1, unquoted where it's read, as macOS's wc pads them.
bytes() { printf '%s' "$1" | wc -c; }
ask=$j
if [ $(bytes "$ask") -gt 65536 ]; then
  tool=$(field "$j" tool_name) || tool=
  ask="{\"tool_name\":\"$tool\",\"tool_input\":{}}"
  for key in command file_path url; do
    what=$(field "$j" "$key") || continue
    # One over 2048 bytes, cut byte by byte: its first 2048; no byte of a
    # character cut short, nor of the bytes beyond ASCII before it; and no
    # escape cut short, a backslash the even ones before it don't escape,
    # with its `u` and the hex digits after it. One within, whole.
    if [ $(bytes "$what") -gt 2048 ]; then
      what=$(printf '%s\n' "$what" | cut -b 1-2048 | LC_ALL=C sed -E \
        -e 's/[^ -~]+$//' \
        -e 's/(^|[^\\])((\\\\)*)\\(u[0-9A-Fa-f]{0,3})?$/\1\2/')
    fi
    ask="{\"tool_name\":\"$tool\",\"tool_input\":{\"$key\":\"$what\"}}"
    break
  done
fi
id="a$(date +%s)p$$"
"${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" "ruddr.ask.$id=$ask" >/dev/null 2>&1 || exit 0
labels() { "${RUDDR_HC:-hc}" get "$HC_TERMINAL_ID" --json 2>/dev/null; }
deadline=$(( $(date +%s) + ${RUDDR_APPROVAL_TIMEOUT:-3500} ))
ans=""
now=""
while [ -z "$ans" ] && [ "$(date +%s)" -lt "$deadline" ]; do
  now=$(labels)
  ans=$(field "$now" "ruddr.reply.$id")
  [ -n "$ans" ] || sleep 0.3
done
if [ -z "$ans" ]; then
  # Giving up: an answer written from here on finds the ack and is reported expired.
  "${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" "ruddr.ack.$id=expired" "ruddr.ask.$id=" >/dev/null 2>&1
  exit 0
fi
# Written with the reply, so the read that found it holds it too: as hc's
# JSON writes it, so it goes into Claude's as it is.
why=$(field "$now" "ruddr.why.$id")
"${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" "ruddr.ack.$id=$ans" "ruddr.ask.$id=" "ruddr.reply.$id=" "ruddr.why.$id=" >/dev/null 2>&1
case "$ans" in
  allow) echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ;;
  *)     printf '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"%s"}}}\n' \
           "${why:-Denied from the chat}" ;;
esac
exit 0
