#!/usr/bin/env bash
# The server's tests, job <shard> of <total> (S399; S366 §4): of the folders
# the server part's check runs (team.yaml), the whole files dart test deals
# to this job, round-robin by sorted path. Tests tagged `here`, which need
# this machine, are left out (dart_test.yaml).
#
#   tool/ci/server.sh 2 4
#
# Its jobs are RUDDR_TEST_JOBS, 2 unless set, a runner's cores.
set -euo pipefail
shard=$1
total=$2
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh ruddr_client ruddr_server
cd ruddr_server
tool/grok_sdk.sh
dart test -j "${RUDDR_TEST_JOBS:-2}" -x here \
  --total-shards "$total" --shard-index "$((shard - 1))" --shard-by-suite \
  test/transcripts test/chats test/agents test/machine
