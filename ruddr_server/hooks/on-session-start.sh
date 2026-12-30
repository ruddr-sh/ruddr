#!/bin/sh
# SessionStart hook: tells the server of this session through hc, its input
# as it came on its terminal as `ruddr.s.<session id>`, which the server
# parses, stamps with the time it took it, and labels the terminal from as
# before (S268; SPEC §9.1): a session that starts while the server is away
# waits there for it, its time the server's once it's back. With it goes
# `ruddr.started`, the session started last, as hc keeps the last label it
# took: the session the server makes the terminal's own, where two that
# started while it was away come in one snapshot. Of its input it reads
# the session's id and whether it has a transcript alone, with what POSIX
# sh has (json.sh), as neither jq nor GNU's date is on every machine.
# A session with no transcript is none Ruddr can read or resume, so never
# its terminal's: Codex starts its memory agent's in the agent's own
# process, and its labels would leave the chat following nothing (S225).
# An agent started before the rename to Ruddr carries COMMAND_AGENT instead.
# Claude's and Codex's alone: they name no RUDDR_AGENT_KIND, and an agent
# that names another, as Antigravity does, labels its session its own way
# (S259).
# A run that agent starts in its own shell, as `claude -p` or `codex exec`,
# carries its terminal's names too, but it's no agent of that terminal's: its
# session would take the chat's place, whose next resume would go on in it
# (S778). Claude says how it runs in CLAUDE_CODE_ENTRYPOINT, `cli` in a
# terminal and `sdk-cli` in print mode; Codex in the first line of its
# transcript, its `source`, `cli` or `exec`. One started there in a terminal
# of its own says what the chat's says, as does a session begun in a terminal
# that `codex exec resume` goes on with, and neither is told apart.
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${HC_TERMINAL_ID:-}" ] || { cat >/dev/null; exit 0; }
case "${RUDDR_AGENT_KIND:-claude}" in claude | codex) ;; *) cat >/dev/null; exit 0 ;; esac
# Its input whole, its trailing newlines too, which $(...) alone drops.
j=$(cat; printf .)
j=${j%.}
. "${0%/*}/json.sh"
# Where it can read none, as a new version of its agent's may name it another
# way, it tells the server which is missing, by its name and no more, under a key
# of this start's own, which the server takes away (S848). One there with no
# value isn't missing, as the transcript of Codex's memory agent: a field of the
# input's own, so what lies in objects within it goes first.
missing() {
  printf '%s\n' "$j" | tr '\n' ' ' |
    sed -E -e 's/^[[:space:]]*\{//' -e 's/\}[[:space:]]*$//' \
      -e ':a' -e 's/\{[^{}]*\}//g' -e 'ta' |
    grep -qE "\"$1\"[[:space:]]*:[[:space:]]*null" ||
    "${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" \
      "ruddr.missing.a$(date +%s)p$$=$1" >/dev/null 2>&1
  exit 0
}
sid=$(field "$j" session_id) || missing session_id
case $sid in '' | *[!A-Za-z0-9_-]*) exit 0 ;; esac
path=$(field "$j" transcript_path) || missing transcript_path
[ -n "$path" ] || exit 0
case $path in
  */rollout-*)
    first=$(sed 1q "$path" 2>/dev/null)
    [ "$(field "$first" source)" = exec ] && exit 0
    ;;
  *) case "${CLAUDE_CODE_ENTRYPOINT:-}" in sdk-*) exit 0 ;; esac ;;
esac
"${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" "ruddr.s.$sid=$j" "ruddr.started=$sid" >/dev/null 2>&1
exit 0
