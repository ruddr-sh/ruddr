#!/usr/bin/env bash
# Which of team.yaml's parts a change touches (S399; docs/features/lands.md,
# The checks on GitHub), by the land system's own reading of what it
# changes and of a part's paths (ruddr_server/tool/ci_touched.dart):
# `<part>=true` or `<part>=false`, a line each, in tool/ci/parts.txt's
# order, then each job's machines and its matrix's shards (L516),
# `<job>_jobs=<n>` and `<job>_shards=[1,…,<n>]`, as GitHub's step outputs
# take them. It fails, saying why, when the parts or the change can't be
# read.
#
#   tool/ci/parts.sh <from> <to>    the files changed from <from> to <to>
#   tool/ci/parts.sh --pull         what the pull request checked out changes
#   tool/ci/parts.sh --all          every part, as a run by hand takes them
#
# The workflow runs it with --pull on a pull request's merge commit: what it
# changes is what tool/ci/tests.sh --change says. It touches no part when
# its head was made again as it passed (S670; docs/features/lands.md). The
# merge of one it was made over is another commit than the one under it, so
# GitHub may refuse to squash it there, though nothing of it changed; and
# `checks` is required of each new head. So its last head's `checks` stand
# for it once the two are the same, their own trees and the trees under them,
# and it's the same as its merge commit, but for the changelog's entries,
# which a version takes away, and which the project job, always run, checks.
# Any other file counts, in a part or not, as a part's checks may read it:
# the wire's reads CHANGELOG.md. A head whose own tree alone is the same may
# change more than the last one's own commit did. Whatever of it can't be
# read runs every part it touches.
#
# A line of units, from a branch line/<id> of the repository itself, takes
# every part (S806; docs/features/lands.md): the units that land with it have
# had no run of their own there.
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)

# Whether the head before this push, which the event names, passed `checks`
# as this one stands, by GitHub Actions' own check.
passed() {
  local before
  [ "$1" = 'HEAD^2^ HEAD^2' ] || return 1
  before=$(jq -re 'select(.action == "synchronize") | .before' \
    "$GITHUB_EVENT_PATH") || return 1
  git -C "$root" fetch -q --depth=2 origin "$before" || return 1
  alike "$before" 'HEAD^2' && alike "$before^" 'HEAD^2^' &&
    alike 'HEAD^2' HEAD || return 1
  gh api "repos/$GITHUB_REPOSITORY/commits/$before/check-runs?check_name=checks" |
    jq -e '[.check_runs[]
        | select(.app.slug == "github-actions" and .conclusion == "success")]
      | length > 0' > /dev/null
}

# Whether two commits hold the same, but for the changelog's entries.
alike() {
  git -C "$root" diff --quiet --no-ext-diff "$1" "$2" -- \
    ':(top,exclude)changelog.d/'
}

# Whether the pull request is a line of units. A fork's branch may take any
# name, so its repository says whose it is, never its name alone.
line() {
  [ -f "${GITHUB_EVENT_PATH:-}" ] && jq -e '.pull_request
      | .head.repo.id != null and .head.repo.id == .base.repo.id
        and (.head.ref | startswith("line/"))' \
    "$GITHUB_EVENT_PATH" > /dev/null
}

"$root/tool/ci/fetch.sh" ruddr_client ruddr_server
if [ "${1:-}" = --pull ] && line; then
  set -- --all
elif [ "${1:-}" = --pull ]; then
  change=$("$root/tool/ci/tests.sh" --change)
  if passed "$change" >&2; then
    echo 'parts.sh: its last head passed as this one stands: no part runs' >&2
    change='HEAD HEAD'
  fi
  # shellcheck disable=SC2086 # two commits
  set -- $change
fi
cd "$root/ruddr_server"
dart run tool/ci_touched.dart "$@"
