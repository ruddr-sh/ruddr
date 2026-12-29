#!/usr/bin/env bash
# One machine's runs of the hunt for flaky tests (L525;
# .github/workflows/flakes.yml), or of a member's try (S675;
# .github/workflows/try.yml): each run of <part>'s tests given, one after
# another, whatever fails, in the folder's reports.
#
#   tool/ci/flakes.sh server <folder> 1/4 5/5
#   tool/ci/flakes.sh server <folder> alone:test/chats/a_test.dart
#   tool/ci/flakes.sh app <folder> batch:test/shell/a_test.dart,test/model/b_test.dart
#
# <part> is server, units, app or client, or tool for tool/test's, which no
# part runs, or hc for the server's that start its core (S704; hc.sh), which
# a try gives as files, and a run is, as ruddr_server/tool/ci_flakes.dart and
# ci_try.dart deal them:
#
#   3/11          the part's job 3 of 11, as the CI deals its files. Each
#                 total puts other files beside each file, and the server
#                 part has a batch more for each job past the CI's own, so
#                 other files share its isolate too; at the CI's own
#                 (ruddr_server/lib/src/units/ci_jobs.dart) they're the
#                 check's 40;
#   files:<file>,<file>…  those files in one run and no others, as the
#                 part's script runs its own, the server part's each in an
#                 isolate of its own, any of their package's test files, its
#                 own or none's (S686);
#   alone:<file>  that file by itself, from its package's folder;
#   batch:<file>,<file>…  those files in one run, as a land runs its
#                 failing files again: the server part's in the batches of
#                 the check's 40 that hold them, the app's in batches of
#                 theirs, the units' in runners side by side.
#
# The nth run writes its tests' json report to <folder>/<n>.json and, once
# it ended, its exit and its seconds to <folder>/<n>.ended. One still going
# after FLAKES_LIMIT, 20 minutes unless set, twice a job's longest, is
# ended, so a test that hangs costs its run alone, and whatever a run left
# going is ended before the next starts. It exits 0 whatever its runs
# found: their table is the hunt's result.
set -euo pipefail
part=$1
mkdir -p "$2"
folder=$(realpath "$2")
shift 2
limit=${FLAKES_LIMIT:-20m}
jobs=${RUDDR_TEST_JOBS:-2}
# Told as server.sh tells its own, whose words say why (S754).
dart_test=(dart --max-polymorphic-checks=1 test)
cd "$(dirname "$0")/../.."
# Ends what's left of the process group $1, a run's: a KILL 10 seconds after
# the TERM, should it still be there. timeout waits for the run's script
# alone, which its TERM ends at once, while dart test goes on till the
# tests it's running end, or till a second TERM.
end_rest() {
  local signal tries
  for signal in TERM KILL; do
    kill "-$signal" -- "-$1" 2> /dev/null || return 0
    for ((tries = 0; tries < 100; tries++)); do
      kill -0 -- "-$1" 2> /dev/null || return 0
      sleep 0.1
    done
  done
}
run_group=
trap '[ -z "$run_group" ] || end_rest "$run_group"' EXIT
at=0
for run in "$@"; do
  at=$((at + 1))
  report=$folder/$at.json
  job=1/1
  batches=40
  files=()
  case $run in
    alone:* | batch:* | files:*) IFS=, read -r -a files <<< "${run#*:}" ;;
    *)
      job=$run
      own=$(sed -n "s/^ *(name: 'server', .*machines: \([0-9]*\)),$/\1/p" \
        ruddr_server/lib/src/units/ci_jobs.dart)
      batches=$((40 + ${run#*/} - ${own:?ci_jobs.dart names no server job}))
      ;;
  esac
  case $part:$run in
    tool:*)
      command=(env -C tool "${dart_test[@]}" -j "$jobs"
        --file-reporter "json:$report" "${files[@]:-test}")
      ;;
    server:files:*)
      command=(env "RUDDR_TESTS_REPORT=$report"
        tool/ci/server.sh --alone 1 1 "${files[@]}")
      ;;
    client:*)
      command=(env -C ruddr_client "${dart_test[@]}" -j "$jobs"
        --file-reporter "json:$report" "${files[@]:-test}")
      ;;
    server:alone:*)
      command=(env -C ruddr_server "${dart_test[@]}" -j 1 -x here
        --file-reporter "json:$report" "${files[@]}")
      ;;
    server:*)
      command=(env "RUDDR_TESTS_REPORT=$report" "RUDDR_TEST_BATCHES=$batches"
        tool/ci/server.sh "${job%/*}" "${job#*/}" "${files[@]}")
      ;;
    *)
      command=(env "RUDDR_TESTS_REPORT=$report"
        "tool/ci/$part.sh" "${job%/*}" "${job#*/}" "${files[@]}")
      ;;
  esac
  echo "flakes.sh: run $at of $#, $part $run"
  began=$SECONDS
  status=0
  # In a process group of its own, as job control gives a job; without it,
  # a job in the background, and all it starts, ignores an INT.
  set -m
  timeout -k 30 "$limit" "${command[@]}" < /dev/null &
  run_group=$!
  set +m
  wait "$run_group" || status=$?
  took=$((SECONDS - began))
  end_rest "$run_group"
  run_group=
  echo "flakes.sh: run $at ended with exit $status in $took s"
  echo "$status $took" > "$folder/$at.ended"
done
