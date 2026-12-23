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
# Its jobs are RUDDR_TEST_JOBS, 2 unless set, a runner's cores. Cursor's
# SDK, which Grok's reader runs on, comes from npm before them all, so no
# test waits for it: each run fetches its own, as one kept between runs
# would be ours to hand out (S575).
set -euo pipefail
# The part's tests, in its package's folder: their one list, which
# ruddr_server/tool/ci_parts.dart reads too, for what they read by path
# (S466).
package=ruddr_server
tests="test/transcripts test/chats test/agents test/machine"
shard=$1
total=$2
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh ruddr_client ruddr_server
cd "$package"
dart run tool/grok_sdk.dart
# A path a line, none with a space; a tool that refuses ends the job.
# shellcheck disable=SC2086 # each folder a word
paths=$(dart run tool/test_batches.dart --batches 40 $tests)
# shellcheck disable=SC2086 # each path a word
dart test -j "${RUDDR_TEST_JOBS:-2}" -x here \
  --total-shards "$total" --shard-index "$((shard - 1))" --shard-by-suite \
  $paths
