#!/usr/bin/env bash
# Whether a release can be built from the commit release.yml was started on
# (S586): it's `main`'s, it's that release's, and every check passed on it.
# tool/release.sh asks it too, of files built on a PC of ours (S951).
#
# It's the release's while the version asked for is on top of its changelog.
# Once an install's stands over it, tool/release.sh takes nothing built
# there, so the run ends here, before it builds for hours.
#
# A pull request's run checks the parts it touches, on a commit of its own,
# so what counts is a run of ci.yml started by hand on this one, which takes
# every part. When GitHub's machines run nothing, a PC of ours runs every part
# of that same commit, and tells GitHub so by the commit's status every-check:
# a success counts as that run does, and any other ends the release's run,
# whatever ran on GitHub. When GitHub can't say what it was told, the run ends
# there too, since that may be a failure. With neither, it says how to start
# one, and the release's run ends there. A night's rehearsal builds main as it
# stands, whatever its checks said.
#
# It reads what GitHub gives each run, GITHUB_REF and GITHUB_SHA; REHEARSAL,
# true for a rehearsal; and RUDDR_RELEASE, the version asked for, empty for
# none; and it asks `gh`, which needs GH_TOKEN and GH_REPO.
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
. "$root/ruddr_flutter/tool/release_steps.sh"

if [ "$REHEARSAL" = true ]; then
  echo "A night's rehearsal, on $GITHUB_SHA"
  exit
fi
if [ "$GITHUB_REF" != refs/heads/main ]; then
  echo "release_commit.sh: a release is built from main, not from $GITHUB_REF" >&2
  exit 1
fi
if [ -n "${RUDDR_RELEASE:-}" ]; then
  top=$(top_version "$root/CHANGELOG.md")
  if [ "$top" != "$RUDDR_RELEASE" ]; then
    cat >&2 <<WORDS
release_commit.sh: $GITHUB_SHA is $top, not $RUDDR_RELEASE, so no draft could be made of what it builds. A release is built from the commit that cuts it, before another version lands on main.
WORDS
    exit 1
  fi
fi
# GitHub gives the newest of each status.
here=$(gh api "repos/$GH_REPO/commits/$GITHUB_SHA/status" --jq '.statuses[]
  | select(.context == "every-check") | "\(.state): \(.description // "")"') || {
  echo "release_commit.sh: GitHub didn't say what it was told of the checks on $GITHUB_SHA, so nothing says they passed. Start this again once it does." >&2
  exit 1
}
case $here in
  success:*)
    echo "Every check passed on $GITHUB_SHA, on a PC of ours:${here#*:}"
    exit
    ;;
  ?*)
    echo "release_commit.sh: every check hasn't passed on $GITHUB_SHA, as the PC that runs them says: $here" >&2
    exit 1
    ;;
esac
# With its machines off, GitHub may list no run at all.
passed=$(gh run list --workflow ci.yml --commit "$GITHUB_SHA" \
  --event workflow_dispatch --status success --limit 1 \
  --json databaseId --jq '.[].databaseId') || passed=
if [ -z "$passed" ]; then
  cat >&2 <<WORDS
release_commit.sh: no run of every check has passed on $GITHUB_SHA. Start one, and this one again once it passes:
  gh workflow run ci.yml --ref main
WORDS
  exit 1
fi
echo "Every check passed on $GITHUB_SHA, in run $passed"
