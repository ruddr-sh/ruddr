#!/usr/bin/env bash
# The client's tests, job <shard> of <total> (S399; team.yaml), as
# dart_tests.sh runs them.
#
#   tool/ci/client.sh 1 1
#   tool/ci/client.sh 1 1 test/cli/a_test.dart
set -euo pipefail
# The part's tests, in its package's folder: their one list, which
# ruddr_server/tool/ci_parts.dart reads too, for what they read by path
# (S466).
package=ruddr_client
tests="test"
fetch=ruddr_client
# shellcheck source=tool/ci/dart_tests.sh
. "$(dirname "$0")/dart_tests.sh"
