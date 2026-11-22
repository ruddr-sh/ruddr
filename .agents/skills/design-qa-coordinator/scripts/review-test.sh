#!/usr/bin/env bash
# A reviewer's test run: `dart test` or `flutter test` alone, through guarded-test.sh, with the unit's scratch homes,
# so the run reads and writes none of the owner's ~/.claude, ~/.codex or config. Codex runs it with no escalation:
# ~/.codex/rules/team.rules allows this script by its absolute path (the owner, 2026-11-11), so it never runs
# anything else.
# Usage, from the package's folder: review-test.sh <unit> <log> dart|flutter test [args...]
#   The guard's log goes to .ruddr/scratch/<unit>-<log>.log at the top of its worktree, which git's exclude keeps out of its status; the scratch home is /tmp/<unit>-review-home.
# Env: GUARD_PROFILE (default small), MAX_MEMORY and MAX_CPUS, as guarded-test.sh takes them.
set -euo pipefail
unit=${1:-} log=${2:-} tool=${3:-} verb=${4:-}
if [[ ! $unit =~ ^[a-z0-9][a-z0-9-]*$ || ! $log =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
  echo 'review-test: the unit and the log are lowercase letters, digits and -, as s74 focused' >&2
  exit 64
fi
if [[ $tool != dart && $tool != flutter ]] || [[ $verb != test ]]; then
  echo 'review-test: it runs dart test or flutter test alone' >&2
  exit 64
fi
shift 4
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
home=/tmp/$unit-review-home
scratch="$(git rev-parse --show-toplevel 2>/dev/null || pwd)/.ruddr/scratch"
mkdir -p "$home/.claude" "$home/.codex" "$home/.config" "$home/.local/share" "$home/.local/state" "$home/.cache" "$scratch"
exec env HOME="$home" CLAUDE_CONFIG_DIR="$home/.claude" CODEX_HOME="$home/.codex" \
  XDG_CONFIG_HOME="$home/.config" XDG_DATA_HOME="$home/.local/share" XDG_STATE_HOME="$home/.local/state" \
  XDG_CACHE_HOME="$home/.cache" PUB_CACHE="${PUB_CACHE:-$HOME/.pub-cache}" GUARD_PROFILE="${GUARD_PROFILE:-small}" \
  "$here/guarded-test.sh" "$scratch/$unit-$log.log" "$tool" test "$@"
