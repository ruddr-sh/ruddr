#!/usr/bin/env bash
# The client part's check (S399; team.yaml): what its tests read by path
# outside the part's paths (S466; ruddr_server/tool/ci_parts.dart), the
# client's analysis and tests, then the app's analysis against it, as a
# new value of the wire's breaks the app's switches.
#
# Its jobs are RUDDR_TEST_JOBS, 2 unless set, a runner's cores.
set -euo pipefail
# The part's tests, in its package's folder: their one list, which
# ruddr_server/tool/ci_parts.dart reads too, for what they read by path
# (S466).
package=ruddr_client
tests="test"
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh ruddr_client ruddr_server ruddr_flutter
(cd ruddr_server && dart run tool/ci_parts.dart reads client)
# shellcheck disable=SC2086 # each folder a word
(cd "$package" && dart analyze && dart test -j "${RUDDR_TEST_JOBS:-2}" $tests)
(cd ruddr_flutter && flutter analyze)
