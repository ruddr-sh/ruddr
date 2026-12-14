#!/usr/bin/env bash
# The server's tests, job <shard> of <total> (S399; S366 §4): of the folders
# the server part's check runs (team.yaml), the batches
# ruddr_server/tool/test_batches.dart writes of their files, each run in
# one isolate as the check runs them (S457), and the files it leaves out,
# dealt whole to this job by dart test, round-robin by sorted path. Tests
# tagged `here`, which need this machine, are left out (dart_test.yaml).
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
# A path a line, none with a space; a tool that refuses ends the job.
paths=$(dart run tool/test_batches.dart --batches 40 \
  test/transcripts test/chats test/agents test/machine)
# shellcheck disable=SC2086 # each path a word
dart test -j "${RUDDR_TEST_JOBS:-2}" -x here \
  --total-shards "$total" --shard-index "$((shard - 1))" --shard-by-suite \
  $paths
