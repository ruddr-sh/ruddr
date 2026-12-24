#!/usr/bin/env bash
# The night on GitHub's machines (S635), as team.yaml's `nightly:` line
# runs it at the project's tip, in a worktree of its own, under its guard:
# every server test and a release's rehearsal there, and here the test
# files that need this machine, on nightly.sh. What failed it says as
# nightly.sh does (ruddr_server/tool/github_night.dart).
#
#   tool/ci/github_night.sh --files                # what it checks
#   tool/ci/github_night.sh                        # the night
#   tool/ci/github_night.sh test/chats/a_test.dart # each file that failed,
#                                                  # as its rerun line gives it
#
# It takes `gh`, logged in to an account that may start the repository's
# workflows.
set -euo pipefail
cd "$(dirname "$0")/../../ruddr_server"
(cd ../ruddr_client && dart pub get --offline > /dev/null)
dart pub get --offline > /dev/null
exec dart run tool/github_night.dart "$@"
