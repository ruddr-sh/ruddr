#!/usr/bin/env bash
# A part's tests as its job on GitHub runs them (S619; SPEC §19, *A check
# that fails on tests alone*): tool/ci/<part>.sh, job <shard> of <total>,
# and once more those that failed, in their company, before the job says
# they failed. Those that pass then are flakes: the job is green, and says
# them in its summary and in the folder FLAKES_DIR names
# (ruddr_server/tool/ci_tests.dart).
#
#   tool/ci/tests.sh app 3 8
#   tool/ci/tests.sh --change
#
# On a pull request, a test file it adds or changes never runs again. What
# it changes is what --change prints, `<from> <to>`, two commits of its
# checkout, which holds its merge commit, HEAD, that commit's parents, and
# theirs (fetch-depth: 3):
# - for one of Ruddr's own lands, from a branch unit/<name> or commit/<id>
#   of the repository itself, its head's last commit alone: it's made over
#   the pull requests ahead of it (S670; docs/features/lands.md), whose
#   changes come before its own, and each of those has checks of its own;
# - for any other, its whole change, from the merge commit's first parent,
#   the tip of the branch it merges into. A fork's branch may take any name,
#   so its repository says whose it is, never its name alone.
set -euo pipefail
cd "$(dirname "$0")/../.."
change=()
if [ "${GITHUB_EVENT_NAME:-}" = pull_request ]; then
  change=(HEAD^1 HEAD)
  if [ -f "${GITHUB_EVENT_PATH:-}" ] && jq -e '.pull_request
      | .head.repo.id != null and .head.repo.id == .base.repo.id
        and (.head.ref | test("^(unit|commit)/"))' \
    "$GITHUB_EVENT_PATH" > /dev/null &&
    git rev-parse --verify -q 'HEAD^2^' > /dev/null; then
    change=(HEAD^2^ HEAD^2)
  fi
fi
if [ "${1:-}" = --change ]; then
  echo "${change[*]}"
  exit 0
fi
# The tool's own packages, with none of the server's build hooks, as it
# needs none and the app's job runs no server.
(
  cd ruddr_server
  dart pub get --offline > /dev/null 2>&1 || dart pub get > /dev/null
)
exec dart --packages=ruddr_server/.dart_tool/package_config.json \
  ruddr_server/tool/ci_tests.dart "$@" "${change[@]}"
