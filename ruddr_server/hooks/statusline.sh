#!/bin/sh
# Claude's status line (SPEC §23): in an agent the server launched, records
# its input's usage windows to its terminal's `ruddr.limits` label, at most
# once a minute, each time they changed, dated when it first drew them
# (S222): a line drawn again with the same windows, as an idle chat's is,
# labels nothing, so its label keeps when its windows last changed; a
# change inside the minute goes once it passed, with its own time, a change
# back to the windows labelled too; a line with none changes nothing; and
# one hc refused goes again at the next line. Its model and effort go to
# `ruddr.model` and `ruddr.effort`, at once when either changed (S48), while
# it runs your own status line, the one your settings set, with the same
# input, so the TUI looks as before.
# Its input byte for byte: a command substitution drops trailing newlines,
# so one more character holds them, and goes.
input=$(cat; printf .)
input=${input%.}

# What its terminal is labelled with, each `key=value` an argument: in
# Claude's alone, which names no RUDDR_AGENT_KIND (S187).
set --
if [ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] && [ -n "${HC_TERMINAL_ID:-}" ] &&
  [ "${RUDDR_AGENT_KIND:-claude}" = claude ]; then
  now=$(date +%s)
  # Its stamp: when hc last took its windows' label, those windows and the
  # time the label dates them, then the windows it drew last and when it
  # first drew them. One from before S222 holds the time alone.
  stamp="${XDG_RUNTIME_DIR:-/tmp}/ruddr-limits.${HC_SESSION:-}.$HC_TERMINAL_ID"
  last='' labelled='' dated='' seen='' drawn=''
  if [ -f "$stamp" ]; then
    { IFS= read -r last; IFS= read -r labelled; IFS= read -r dated; IFS= read -r seen; IFS= read -r drawn; } < "$stamp" 2>/dev/null
    case "$last" in '' | *[!0-9]*) last=0 ;; esac
    if [ "$last" -gt 0 ] && [ -z "$labelled" ] && [ -z "$drawn" ]; then
      # Labelled before S222, with no windows kept: those of the label it
      # left on its terminal, and the time that dates them.
      kept=$("${RUDDR_HC:-hc}" get "$HC_TERMINAL_ID" --json 2>/dev/null |
        jq -c '.labels["ruddr.limits"] // empty | fromjson | [(.at | tostring), (del(.at) | tojson)]' 2>/dev/null)
      labelled=$(printf '%s' "$kept" | jq -r '.[1] // empty' 2>/dev/null)
      dated=$(printf '%s' "$kept" | jq -r '.[0] // empty' 2>/dev/null)
    fi
    case "$dated" in '' | *[!0-9]*) dated='' ;; esac
    case "$seen" in '' | *[!0-9]*) seen='' drawn='' ;; esac
    if [ -z "$drawn" ]; then
      seen=$dated drawn=$labelled
    fi
  fi
  # The windows alone, as their used share and reset: rate_limits holds
  # other fields too.
  windows=$(printf '%s' "$input" | jq -c '
    def window: {used_percentage, resets_at};
    (.rate_limits // {}) as $r
    | {}
      + (if $r.five_hour then {five_hour: ($r.five_hour | window)} else {} end)
      + (if $r.seven_day then {seven_day: ($r.seven_day | window)} else {} end)
      + (if ($r.model_scoped | type) == "array" and ($r.model_scoped | length) > 0
         then {model_scoped: [$r.model_scoped[] | {display_name, utilization, resets_at}]}
         else {} end)
    | select(length > 0)' 2>/dev/null)
  # The windows its label carries, kept as labelled once hc took it. A line
  # with none changes nothing.
  limits=''
  if [ -n "$windows" ]; then
    # Drawn first now, unless the line before drew the same.
    if [ "$windows" != "$drawn" ]; then
      seen=$now drawn=$windows
    fi
    # What it drew last, dated when it first did, goes on its terminal
    # unless its label says so already: at once the first time, else once
    # a minute has passed since hc took its last.
    if [ "$drawn" != "$labelled" ] || [ "$seen" != "$dated" ]; then
      if [ -z "$labelled" ] || [ $((now - last)) -ge 60 ]; then
        set -- "$@" "ruddr.limits={\"at\":$seen,${drawn#\{}"
        limits=$drawn
      fi
    fi
    { printf '%s\n%s\n%s\n%s\n%s\n' "${last:-0}" "$labelled" "$dated" "$seen" "$drawn" > "$stamp"; } 2>/dev/null
  fi
  # Its model and effort, which the server reads at each handover: labelled
  # at once when either differs from what it last labelled. A model that
  # takes no effort names none, and its empty label goes.
  model=$(printf '%s' "$input" | jq -r '.model.id // empty' 2>/dev/null)
  effort=$(printf '%s' "$input" | jq -r '.effort.level // empty' 2>/dev/null)
  chosen="${XDG_RUNTIME_DIR:-/tmp}/ruddr-choices.${HC_SESSION:-}.$HC_TERMINAL_ID"
  if [ -n "$model" ] && [ "$model $effort" != "$(cat "$chosen" 2>/dev/null)" ]; then
    set -- "$@" "ruddr.model=$model" "ruddr.effort=$effort"
    { printf '%s\n' "$model $effort" > "$chosen"; } 2>/dev/null
  fi
fi
labelling=''
if [ $# -gt 0 ]; then
  "${RUDDR_HC:-hc}" label "$HC_TERMINAL_ID" "$@" >/dev/null 2>&1 &
  labelling=$!
fi

# Your own: the project's local settings', the project's, then yours, as
# Claude picks it.
project=$(printf '%s' "$input" | jq -r '.workspace.project_dir // .cwd // empty' 2>/dev/null)
own=''
for settings in \
  ${project:+"$project/.claude/settings.local.json"} \
  ${project:+"$project/.claude/settings.json"} \
  "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"; do
  [ -f "$settings" ] || continue
  own=$(jq -r '.statusLine.command // empty' "$settings" 2>/dev/null)
  [ -n "$own" ] && break
done
status=0
if [ -n "$own" ]; then
  printf '%s' "$input" | /bin/sh -c "$own"
  status=$?
fi
# Its windows count as labelled once hc took them: a refused label goes
# again at its next line, with the time they were first drawn.
if [ -n "$labelling" ] && wait "$labelling" && [ -n "${limits:-}" ]; then
  { printf '%s\n%s\n%s\n%s\n%s\n' "$now" "$limits" "$seen" "$seen" "$limits" > "$stamp"; } 2>/dev/null
fi
wait
exit "$status"
