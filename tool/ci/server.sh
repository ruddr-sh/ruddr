#!/usr/bin/env bash
# The server's tests, job <shard> of <total> (S399; S366 §4): of the folders
# the server part's check runs (team.yaml), the batches
# ruddr_server/tool/test_batches.dart writes of their files, each run in
# one isolate as the check runs them (S457), and the files it leaves out,
# those this job's share holds. Tests
# tagged `here`, which need this machine, are left out (dart_test.yaml), and
# so are those tagged `hc`, which the job with hc runs (tool/ci/hc.sh): a
# test's own `skip:` would run one here too, in place of its tag's (S721).
#
#   tool/ci/server.sh 2 4
#   tool/ci/server.sh 1 1 test/chats/a_test.dart
#   tool/ci/server.sh --alone 1 2 test/chats/a_test.dart test/chats/b_test.dart
#   tool/ci/server.sh --hc 1 1
#
# Given files after its job, as a job's run again gives those whose tests
# failed (S619), it runs the batches that hold them, whole, and those of
# them it leaves out: their company, in their order. With --alone, as a
# member's try gives them (S675), it runs those files and no others, each in
# an isolate of its own, as a member's own dart test does. With --hc, as
# tool/ci/hc.sh runs it, its tests are those tagged `hc` in place of all these,
# by files, in the files given or wherever they are.
#
# A job's share is by what each batch's files took in the last checks (S796;
# tool/ci/seconds.py share), so the jobs end together and a job starts with its
# longest, by the table RUDDR_TESTS_SECONDS names, as a job on GitHub restores
# the one the last land kept (.github/workflows/after.yml). A batch holds the
# same files whatever the table says, so a job's run again has their company.
# With no table, or none it can read, the shares are by path, in turn: a stale
# table only shares less well. With RUDDR_TESTS_TOOK set, the seconds of the
# files of a job that passed go there, a line each, which the job keeps
# (.github/workflows/ci.yml) for the next one. The line `spent: ` starts says
# how long it ran and how long its slots had nothing to run, which its summary
# on GitHub keeps (ruddr_server/tool/ci_tests.dart): how many machines ciJobs
# gives it is read off that (ruddr_server/lib/src/units/ci_jobs.dart).
#
# Its jobs are RUDDR_TEST_JOBS, else the machine's cores, 4 at most: a public
# repository's runner's. Its batches are RUDDR_TEST_BATCHES, 40 unless set, as
# the check has them (L525).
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
part=server
which=(-x here -x hc)
case ${1:-} in
  --alone)
    alone=1
    shift
    ;;
  --hc)
    part=hc
    # Not -P hc: test_core 0.6.21 drops -t and -x once a preset is chosen, so it
    # would run these files' other tests too. And with --run-skipped, one that
    # would skip for want of an hc fails.
    which=(--run-skipped -t hc -x suite)
    shift
    ;;
esac
shard=$1
total=$2
shift 2
# Its report, its table and where its files' seconds go, by their paths whole,
# as it goes to the package's folder: this job's, never those of a job its
# tests run (L548). With no report asked, it keeps its own, for its seconds.
report=${RUDDR_TESTS_REPORT:-}
seconds=${RUDDR_TESTS_SECONDS:+$(realpath -m -- "$RUDDR_TESTS_SECONDS")}
took_to=${RUDDR_TESTS_TOOK:+$(realpath -m -- "$RUDDR_TESTS_TOOK")}
unset RUDDR_TESTS_REPORT RUDDR_TESTS_SECONDS RUDDR_TESTS_TOOK
cores=$(nproc)
jobs=${RUDDR_TEST_JOBS:-$((cores < 4 ? cores : 4))}
cd "$(dirname "$0")/../.."
root=$PWD
work=$(mktemp -d)
report=${report:-$work/report.json}
export RUDDR_BUILDS_LOG=$work/builds
say_programs() {
  if [ -s "$RUDDR_BUILDS_LOG" ]; then
    echo "$part.sh: the programs its tests started:" \
      "$(paste -sd ';' "$RUDDR_BUILDS_LOG" | sed 's/;/; /g')"
  fi
  rm -rf "$work"
}
trap say_programs EXIT
tool/ci/fetch.sh ruddr_client ruddr_server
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
  echo "$part.sh: Cursor's SDK didn't come, so it's fetched once more" >&2
  dart run tool/grok_sdk.dart
}
# A path a line, none with a space; a tool that refuses ends the job.
given=()
if [ "$#" != 0 ]; then
  given=(-- "$@")
fi
# Each with the files it holds, through a file, whose pipe fails the job as
# the share does.
if [ "$alone" = 1 ] || { [ "$part" = hc ] && [ "$#" != 0 ]; }; then
  printf '%s\n' "$@" > "$work/held"
elif [ "$part" = hc ]; then
  dart run tool/test_batches.dart --tagged hc test > "$work/held"
else
  # shellcheck disable=SC2086 # each folder a word
  dart run tool/test_batches.dart --held \
    --batches "${RUDDR_TEST_BATCHES:-40}" $tests "${given[@]}" > "$work/held"
fi
python3 "$root/tool/ci/seconds.py" share "$shard" "$total" \
  ${seconds:+"$seconds"} < "$work/held" > "$work/share"
mapfile -t paths < "$work/share"
if [ "${#paths[@]}" = 0 ]; then
  # dart test's own exit for a run of no test, which with no path would run
  # the package's.
  echo "$part.sh: job $shard of $total has nothing to run"
  exit 79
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
ended=0
dart --max-polymorphic-checks=1 test -j "$jobs" "${which[@]}" \
  --file-reporter "json:$report" "${paths[@]}" || ended=$?
if spent=$(python3 "$root/tool/ci/seconds.py" spent "$report" "$jobs"); then
  echo "spent: $part $shard of $total, $spent"
fi
if [ "$ended" = 0 ] && [ -n "$took_to" ]; then
  mkdir -p "$(dirname "$took_to")"
  python3 "$root/tool/ci/seconds.py" took "$report" "$PWD" >> "$took_to" || true
fi
exit "$ended"
