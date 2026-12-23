#!/usr/bin/env bash
# A part's tests as its job on GitHub runs them (S619; SPEC §19, *A check
# that fails on tests alone*): tool/ci/<part>.sh, job <shard> of <total>,
# and once more those that failed, in their company, before the job says
# they failed. Those that pass then are flakes: the job is green, and says
# them in its summary and in the folder FLAKES_DIR names
# (ruddr_server/tool/ci_tests.dart).
#
#   tool/ci/tests.sh app 3 8
#
# On a pull request, whose checkout holds its merge commit and that
# commit's first parent, a test file it adds or changes never runs again.
set -euo pipefail
cd "$(dirname "$0")/../.."
# The tool's own packages, with none of the server's build hooks, as it
# needs none and the app's job runs no server.
(
  cd ruddr_server
  dart pub get --offline > /dev/null 2>&1 || dart pub get > /dev/null
)
change=()
if [ "${GITHUB_EVENT_NAME:-}" = pull_request ]; then
  change=(HEAD^1 HEAD)
fi
exec dart --packages=ruddr_server/.dart_tool/package_config.json \
  ruddr_server/tool/ci_tests.dart "$@" "${change[@]}"
