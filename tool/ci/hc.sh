#!/usr/bin/env bash
# The server's tests tagged `hc`, job <shard> of <total> (S639), wherever
# they are in ruddr_server/test, dealt whole files by dart test: each starts
# a core of its own on the runner's hc, the version Ruddr is tested with
# (config/hc.txt), and every other run skips them, but for the nightly's of
# those tagged `suite` too, which run the contract suite again and are left
# out here (tool/ci/nightly.sh). A change to the server's part starts its
# one job.
#
#   tool/ci/hc.sh 1 1
#   tool/ci/hc.sh 1 1 test/chats/a_test.dart
#
# Files given after its job, as a job's run again gives those whose tests
# failed (S619), or a member's try those it asks for (S704), are its files in
# place of them all.
#
# Its jobs are RUDDR_TEST_JOBS, a runner's cores unless set, as its tests
# mostly wait: for a core, a terminal or a server. With RUDDR_TESTS_REPORT,
# its json report goes there, and its tests run without it.
set -euo pipefail
shard=$1
total=$2
shift 2
report=()
if [ -n "${RUDDR_TESTS_REPORT:-}" ]; then
  report=(--file-reporter "json:$RUDDR_TESTS_REPORT")
fi
unset RUDDR_TESTS_REPORT
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh ruddr_client ruddr_server
cd ruddr_server
# Cursor's SDK, fetched once more when its download fails, as for the
# server's other tests (tool/ci/server.sh; L533).
dart run tool/grok_sdk.dart || {
  echo "hc.sh: Cursor's SDK didn't come, so it's fetched once more" >&2
  dart run tool/grok_sdk.dart
}
files=("$@")
if [ "$#" = 0 ]; then
  # A path a line, none with a space; a tool that refuses ends the job.
  tagged=$(dart run tool/test_batches.dart --tagged hc test)
  # shellcheck disable=SC2206 # each path a word
  files=($tagged)
fi
# Not -P hc: test_core 0.6.21 drops -t and -x once a preset is chosen, so it
# would run these files' other tests too. And with --run-skipped, one that
# would skip for want of an hc fails.
# Told as server.sh tells its own, whose words say why (S754).
dart --max-polymorphic-checks=1 test -j "${RUDDR_TEST_JOBS:-$(nproc)}" \
  --run-skipped -t hc -x suite \
  --total-shards "$total" --shard-index "$((shard - 1))" --shard-by-suite \
  "${report[@]}" "${files[@]}"
