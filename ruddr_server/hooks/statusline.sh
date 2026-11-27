#!/bin/sh
# Claude's status line (SPEC §23): in an agent the server launched, records
# its input's usage windows to its terminal's `ruddr.limits` label, at most
# once a minute, and its model and effort to `ruddr.model` and
# `ruddr.effort`, at once when either changed (S48), while it runs your own
# status line, the one your settings set, with the same input, so the TUI
# looks as before.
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
  stamp="${XDG_RUNTIME_DIR:-/tmp}/ruddr-limits.${HC_SESSION:-}.$HC_TERMINAL_ID"
  last=$(cat "$stamp" 2>/dev/null)
  case "$last" in '' | *[!0-9]*) last=0 ;; esac
  if [ $((now - last)) -ge 60 ]; then
    # The windows alone, as their used share and reset: rate_limits holds
    # other fields too.
    limits=$(printf '%s' "$input" | jq -c --argjson at "$now" '
      def window: {used_percentage, resets_at};
      (.rate_limits // {}) as $r
      | {at: $at}
        + (if $r.five_hour then {five_hour: ($r.five_hour | window)} else {} end)
        + (if $r.seven_day then {seven_day: ($r.seven_day | window)} else {} end)
        + (if ($r.model_scoped | type) == "array" and ($r.model_scoped | length) > 0
           then {model_scoped: [$r.model_scoped[] | {display_name, utilization, resets_at}]}
           else {} end)
      | select(length > 1)' 2>/dev/null)
    if [ -n "$limits" ]; then
      set -- "$@" "ruddr.limits=$limits"
      { printf '%s\n' "$now" > "$stamp"; } 2>/dev/null
    fi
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
if [ $# -gt 0 ]; then
  hc label "$HC_TERMINAL_ID" "$@" >/dev/null 2>&1 &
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
wait
exit "$status"
