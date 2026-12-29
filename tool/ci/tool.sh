#!/usr/bin/env bash
# The repository's own tools' tests, tool/test (S842; team.yaml), but those
# tagged night, which take minutes each (tool/dart_test.yaml;
# tool/ci/nightly.sh). Job <shard> of <total>, as dart_tests.sh runs them.
#
#   tool/ci/tool.sh 1 1
#   tool/ci/tool.sh 1 1 test/release_test.dart
set -euo pipefail
# The part's tests, in its package's folder: their one list, which
# ruddr_server/tool/ci_parts.dart reads too, for what they read by path
# (S466).
package=tool
tests="test"
fetch=tool
# shellcheck source=tool/ci/dart_tests.sh
. "$(dirname "$0")/dart_tests.sh"
