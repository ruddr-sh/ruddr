#!/usr/bin/env bash
# The client part's check (S399; team.yaml): the client's analysis and
# tests, then the app's analysis against it, as a new value of the wire's
# breaks the app's switches.
#
# Its jobs are RUDDR_TEST_JOBS, 2 unless set, a runner's cores.
set -euo pipefail
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh ruddr_client ruddr_flutter
(cd ruddr_client && dart analyze && dart test -j "${RUDDR_TEST_JOBS:-2}")
(cd ruddr_flutter && flutter analyze)
