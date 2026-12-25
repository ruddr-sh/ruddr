#!/usr/bin/env bash
# The server's tests, job <shard> of <total> (S399; S366 §4): of the folders
# the server part's check runs (team.yaml), the batches
# ruddr_server/tool/test_batches.dart writes of their files, each run in
# one isolate as the check runs them (S457), and the files it leaves out,
# dealt whole to this job by dart test, round-robin by sorted path. Tests
# tagged `here`, which need this machine, are left out (dart_test.yaml), and
# so are those tagged `hc`, which the job with hc runs (tool/ci/hc.sh): a
# test's own `skip:` would run one here too, in place of its tag's (S721).
#
#   tool/ci/server.sh 2 4
#   tool/ci/server.sh 1 1 test/chats/a_test.dart
#   tool/ci/server.sh --alone 1 2 test/chats/a_test.dart test/chats/b_test.dart
#
# Given files after its job, as a job's run again gives those whose tests
# failed (S619), it runs the batches that hold them, whole, and those of
# them it leaves out: their company, in their order. With --alone, as a
# member's try gives them (S675), it runs those files and no others, each in
# an isolate of its own, as a member's own dart test does.
#
# Its jobs are RUDDR_TEST_JOBS, 2 unless set, a runner's cores, and its
# batches RUDDR_TEST_BATCHES, 40 unless set, as the check has them (L525).
# With RUDDR_TESTS_REPORT, its json report goes there, and its tests run
# without it, as a test that runs a job of its own would write that job's
# over it (L486). Cursor's SDK, which Grok's reader runs on, comes from npm
# before them all, so no test waits for it: each run fetches its own, as
# one kept between runs would be ours to hand out (S575).
#
# With RUDDR_PROGRAMS_TOKEN, the programs its tests start that take long to
# build come from the job of its run that builds them (S735;
# tool/ci/programs.sh); without it, or once one hasn't come, it's built here,
# as every other. It ends with one line that says where each came from.
set -euo pipefail
# The part's tests, in its package's folder: their one list, which
# ruddr_server/tool/ci_parts.dart reads too, for what they read by path
# (S466).
package=ruddr_server
tests="test/transcripts test/chats test/agents test/machine"
alone=0
if [ "${1:-}" = --alone ]; then
  alone=1
  shift
fi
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
RUDDR_BUILDS_LOG=$(mktemp)
export RUDDR_BUILDS_LOG
say_programs() {
  if [ -s "$RUDDR_BUILDS_LOG" ]; then
    echo "server.sh: the programs its tests started:" \
      "$(paste -sd ';' "$RUDDR_BUILDS_LOG" | sed 's/;/; /g')"
  fi
  rm -f "$RUDDR_BUILDS_LOG"
}
trap say_programs EXIT
if [ -n "${RUDDR_PROGRAMS_TOKEN:-}" ]; then
  RUDDR_HANDED_OVER=$(tool/ci/programs.sh names)
  # One that hasn't come by then is built here.
  RUDDR_PROGRAMS_BY=$(($(date +%s) + 120))
  export RUDDR_HANDED_OVER RUDDR_PROGRAMS_BY
fi
cd "$package"
# A download that fails is made once more, as fetch.sh's are: a 502 of npm's
# says nothing of these tests (L533). One that fails twice ends the job,
# its own words saying why.
dart run tool/grok_sdk.dart || {
  echo "server.sh: Cursor's SDK didn't come, so it's fetched once more" >&2
  dart run tool/grok_sdk.dart
}
# A path a line, none with a space; a tool that refuses ends the job.
given=()
if [ "$#" != 0 ]; then
  given=(-- "$@")
fi
if [ "$alone" = 1 ]; then
  paths="$*"
else
  # shellcheck disable=SC2086 # each folder a word
  paths=$(dart run tool/test_batches.dart \
    --batches "${RUDDR_TEST_BATCHES:-40}" $tests "${given[@]}")
fi
# A switch beside a fault of Dart's own (S754). Once a function ran often, Dart
# compiles it again by the values it saw, and where it asks `x is int?`,
# `double?` or `num?` it then counts a null it hadn't seen as none
# (SpecializeTestCidsForNumericTypes in its runtime/vm/compiler/
# call_specializer.cc, 3.11 to 3.14). A row's copyWith asks just that, so one
# that cleared a chat's subscription kept it, in a batch whose files had copied
# enough rows before. Comparing a value with one class at most, Dart never
# goes that way. The programs `dart build` makes don't have it.
# test/chats/copied_rows_test.dart says when the switch can go.
# shellcheck disable=SC2086 # each path a word
dart --max-polymorphic-checks=1 test -j "${RUDDR_TEST_JOBS:-2}" -x here -x hc \
  --total-shards "$total" --shard-index "$((shard - 1))" --shard-by-suite \
  "${report[@]}" $paths
