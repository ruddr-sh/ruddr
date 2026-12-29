#!/usr/bin/env bash
# The nightly's tests (S473; lands-speed/p5 C): every server test, the
# files no land's part runs among them, with RUDDR_TEST_JOBS its jobs. Since
# S635 they run on GitHub's machines, a job of them each
# (.github/workflows/night.yml), and those that need this machine here, as
# github_night.sh gives them; team.yaml's `nightly:` line can still name
# this script, to run them all here, at the project's tip, in a worktree of
# their own, under its guard.
#
#   tool/ci/nightly.sh --files                # the files it runs
#   tool/ci/nightly.sh                        # all of them
#   tool/ci/nightly.sh test/chats/a_test.dart # each file given, by itself
#   tool/ci/nightly.sh --away --shard 3 8     # GitHub's job 3 of 8
#   tool/ci/nightly.sh --away --suite         # its job of those tagged suite
#   tool/ci/nightly.sh --away test/chats/a_test.dart
#
# With --files, it prints the files it runs, a path a line from
# ruddr_server, as the nightly's files line lists them before they start:
# each test file of ruddr_server/test that runs on this machine, sorted,
# as tool/test_batches.dart --here gives them, so a file whose @TestOn
# names another platform, as a Mac's on Linux, runs no test here and isn't
# listed (L449). Only the json reports of their runs say whether the night
# is clean (the ruling on S473's round 3): each file the list holds must
# pass whole in one.
#
# With no file, every folder of ruddr_server/test but units, in
# test_batches' 40 batches, with the files at its top, in one dart test;
# then the files tagged suite, by themselves, one at a time (S639); then
# test/units as its part runs it (units.sh --here 1 1). Each runs to its
# end whatever fails, and it fails when one does, with the first's exit.
# Tests tagged hc or service stay skipped (dart_test.yaml), hc's running on
# GitHub (tool/ci/hc.sh) and service's by their file (below), but in the
# files tagged suite: each of those runs the contract suite again, so no
# land waits for them, and they start cores of their own on HC_BIN, which
# tool/ci/runner.sh gives a runner. Without one they don't run, and no
# other run is given them, as they would skip, and so read as passed whole.
#
# Given files, as the nightly's rerun line gives each one whose tests
# failed, from ruddr_server as their output names them, each runs by
# itself: a units one as its part runs it, one tagged suite as above, any
# other in a dart test of its own, those tagged service among its tests,
# which install a real build. The app's of those, given as
# ../ruddr_flutter/test/…, runs in a flutter test, whose words and report
# name it so too (L652). It fails when one does, with the first such exit.
#
# With --away, as on another machine, the tests tagged `here`, which need
# this one, are left out (dart_test.yaml), and those tagged service. With
# --shard, it runs its job alone, of that many, of every folder's but
# units, whose jobs are units.sh's own: the same 40 batches and the files
# beside them, dealt whole as server.sh deals its own. With --suite, it
# runs the files tagged suite alone, which no other job of it runs.
#
# With RUDDR_TESTS_REPORT, as the nightly's check gives its runs (S487),
# each dart test's json report joins that file once it ended, and units.sh
# writes its files' there itself. Its tests run without it (L486): the
# check's report is the nightly's to write, and a test that runs a job of
# its own, as ci_jobs_test runs tool/ci/app.sh, would write that job's over
# it.
set -uo pipefail
report_to=${RUDDR_TESTS_REPORT:-}
unset RUDDR_TESTS_REPORT
cd "$(dirname "$0")/../.." || exit 70
jobs=${RUDDR_TEST_JOBS:-5}

# Each test file of ruddr_server/test that runs on this machine, a line
# each, from ruddr_server, its packages fetched first, as the files line
# runs before the tests do.
files() {
  (cd ruddr_client && dart pub get --offline > /dev/null) || return 70
  (cd ruddr_server && dart pub get --offline > /dev/null &&
    dart run tool/test_batches.dart --here test)
}

# Whether the tests tagged here run: their words for units.sh, and dart
# test's for leaving them out.
units_here=(--here)
leave=()
# A real build's install runs on this machine alone, by its file.
installs=(-P service)
if [ "${1:-}" = --away ]; then
  units_here=()
  leave=(-x here)
  installs=()
  shift
fi
# The job of the tests it runs, all of them unless given.
deal=()
if [ "${1:-}" = --shard ]; then
  deal=(--total-shards "$3" --shard-index "$(($2 - 1))" --shard-by-suite)
  shift 3
fi
suite_alone=
if [ "${1:-}" = --suite ]; then
  suite_alone=yes
  shift
fi

# Runs dart test from ruddr_server with the words given, its json report
# joining the check's once it ends, when the check gives one. Dart compares a
# value with one class at most, as server.sh's does, so a batch's rows clear a
# number as they should (S754).
tests() {
  set -- "${leave[@]}" "$@"
  if [ -z "$report_to" ]; then
    (cd ruddr_server && dart --max-polymorphic-checks=1 test "$@")
    return
  fi
  local report
  report=$(mktemp) || return 70
  (cd ruddr_server && dart --max-polymorphic-checks=1 test \
    --file-reporter "json:$report" "$@")
  local ran=$?
  cat -- "$report" >> "$report_to"
  rm -f -- "$report"
  return "$ran"
}

# Passes on what the run of the one test file given says, its test lines with
# that file after their counts, as a folder's run writes them: a run of one
# names none, and the check would say it never ran, not that it failed.
named() {
  awk -v file="$1" '
    match($0, /^([0-9]+:[0-9]+ )?\+[0-9]+( ~[0-9]+)?( -[0-9]+)?: /) {
      said = substr($0, RLENGTH + 1)
      if (index(said, file ": ") != 1) said = file ": " said
      $0 = substr($0, 1, RLENGTH) said
    }
    { print; fflush() }
  '
}

# Runs the app's test file given, from ruddr_server, whose tests install a
# real build, its json report joining the check's once it ends. Flutter names
# the file by its whole path, and the night's list as it was given.
app_tests() {
  tool/ci/fetch.sh ruddr_flutter || return 70
  local report given="s#$PWD/ruddr_flutter/#../ruddr_flutter/#g"
  report=$(mktemp) || return 70
  (cd ruddr_flutter && flutter test --tags service --run-skipped \
    --file-reporter "json:$report" "${1#../ruddr_flutter/}") 2>&1 |
    sed -u "$given" | named "$1"
  local ran=$?
  [ -z "$report_to" ] || sed "$given" "$report" >> "$report_to"
  rm -f -- "$report"
  return "$ran"
}

# Each test file tagged suite, a line each, from ruddr_server.
suite_files() {
  (cd ruddr_server && dart run tool/test_batches.dart --tagged suite test)
}

# Runs each test file given, tagged suite, by itself, on HC_BIN; it fails
# when one does, with the first such exit.
suite_tests() {
  local file ran status=0
  if [ -z "${HC_BIN:-}" ]; then
    echo "nightly.sh: no HC_BIN for the files tagged suite, so none runs: $*" >&2
    return 70
  fi
  for file in "$@"; do
    tests -j 1 -P hc "$file"
    ran=$?
    [ "$ran" = 0 ] || [ "$status" != 0 ] || status=$ran
  done
  return "$status"
}

if [ "${1:-}" = --files ]; then
  files
  exit
fi

if [ $# -gt 0 ]; then
  status=0
  for file in "$@"; do
    case $file in
      ../ruddr_flutter/*) app_tests "$file" ;;
      test/units/*) RUDDR_TESTS_REPORT=$report_to tool/ci/units.sh "${units_here[@]}" 1 1 "$file" ;;
      *)
        tagged=$(suite_files) || exit 70
        if grep -qxF -- "$file" <<< "$tagged"; then
          suite_tests "$file"
        else
          tests -j 1 "${installs[@]}" "$file" | named "$file"
        fi
        ;;
    esac
    ran=$?
    [ "$ran" = 0 ] || [ "$status" != 0 ] || status=$ran
  done
  exit "$status"
fi

(cd ruddr_client && dart pub get --offline > /dev/null) || exit 70
(cd ruddr_server && dart pub get --offline > /dev/null) || exit 70
tagged=$(suite_files) || exit 70
if [ -n "$suite_alone" ]; then
  # shellcheck disable=SC2086 # each path a word
  suite_tests $tagged
  exit
fi
folders=()
for folder in ruddr_server/test/*/; do
  folder=${folder#ruddr_server/}
  folder=${folder%/}
  [ "$folder" = test/units ] && continue
  [ -n "$(find "ruddr_server/$folder" -name '*_test.dart' -print -quit)" ] &&
    folders+=("$folder")
done
paths=$(cd ruddr_server &&
  dart run tool/test_batches.dart --batches 40 "${folders[@]}") || exit 70
[ -z "$tagged" ] || paths=$(grep -vxF -- "$tagged" <<< "$paths")
tops=()
for top in ruddr_server/test/*_test.dart; do
  [ -e "$top" ] && tops+=("${top#ruddr_server/}")
done
# shellcheck disable=SC2086 # each path a word
tests -j "$jobs" "${deal[@]}" $paths "${tops[@]}"
server=$?
if [ "${#deal[@]}" != 0 ]; then
  exit "$server"
fi
suite=0
if [ -n "$tagged" ]; then
  # shellcheck disable=SC2086 # each path a word
  suite_tests $tagged
  suite=$?
fi
RUDDR_TESTS_REPORT=$report_to tool/ci/units.sh "${units_here[@]}" 1 1
units=$?
echo "nightly: the server's tests exit $server; the suite's $suite; units exit $units"
[ "$server" = 0 ] || exit "$server"
[ "$suite" = 0 ] || exit "$suite"
exit "$units"
