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
#   tool/ci/nightly.sh --away --tagged server night
#                       # its job of those tags, the app's and the tool's (S842)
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
# then the files tagged suite, by themselves, one at a time (S639), and
# those tagged live, the agents' live runs, so too (S849); then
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
# which install a real build. One tagged live, an agent's live run on a
# version no night met (S849), runs so too, and one that skipped itself, as
# with that agent signed out, is said as one that couldn't start, and why
# (S807). One of another package's, given as
# ../ruddr_flutter/test/…, runs from that package, its words and its report
# naming it so too (L652): its tests of the tags the night takes there alone
# (below), as the check runs its others. It fails when one does, with the
# first such exit.
#
# With --away, as on another machine, the tests tagged `here`, which need
# this one, are left out (dart_test.yaml), and those tagged service. With
# --shard, it runs its job alone, of that many, of every folder's but
# units, whose jobs are units.sh's own: the same 40 batches and the files
# beside them, dealt whole as server.sh deals its own. With --suite, it
# runs the files tagged suite alone, which no other job of it runs; with
# --tagged, the other packages' of each tag after it, a tag's in one run.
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
# The other packages' tests that the night runs, by the tags their checks
# leave them out for (each one's dart_test.yaml; S842), `<package>_away` on
# GitHub's machines and `<package>_here` on this one: the app's that start a
# server of their own, that build the Android app, that install a real build
# and that read what's here alone; and the tool's that take minutes each.
# Their one list, which ruddr_server/tool/github_night.dart reads too.
ruddr_flutter_away="server android"
ruddr_flutter_here="service here"
tool_away="night"
tool_here=""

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
others=here
if [ "${1:-}" = --away ]; then
  units_here=()
  leave=(-x here)
  installs=()
  others=away
  shift
fi
# The job of the tests it runs, all of them unless given.
deal=()
if [ "${1:-}" = --shard ]; then
  deal=(--total-shards "$3" --shard-index "$(($2 - 1))" --shard-by-suite)
  shift 3
fi
suite_alone=
tagged_alone=
case ${1:-} in
  --suite) suite_alone=yes ;;
  --tagged) tagged_alone=yes ;;
esac
[ -z "$suite_alone$tagged_alone" ] || shift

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

# Runs the test file given, tagged live, by itself. Where its test skipped
# itself, the check's report says that it couldn't start and why, in the
# words it skipped itself with, in place of a file that passed whole (S849).
# Each line it printed of what an agent's new version changed joins the report
# too, whether it passed or failed (S917).
live_test() {
  local report why what ran
  report=$(mktemp) || return 70
  (cd ruddr_server && dart --max-polymorphic-checks=1 test -j 1 -P live \
    --file-reporter "json:$report" "$1") | named "$1"
  ran=$?
  why=$(sed -n 's/.*"messageType":"skip","message":"\(.*\)","type":"print".*/\1/p' "$report")
  if [ -n "$report_to" ]; then
    if [ -n "$why" ]; then
      printf '{"type":"unstarted","path":"%s","why":"%s"}\n' "$1" "$why" >> "$report_to"
    else
      cat -- "$report" >> "$report_to"
    fi
    sed -n 's/.*"messageType":"print","message":"changed: \(.*\)","type":"print".*/\1/p' "$report" |
      while IFS= read -r what; do
        printf '{"type":"changed","path":"%s","what":"%s"}\n' "$1" "$what"
      done >> "$report_to"
  fi
  rm -f -- "$report"
  return "$ran"
}

# Runs the tests of the test files after $2, all of one package beside
# ruddr_server and each given from there, that hold a tag of $2's, $1 files at
# once, in one run from that package, its json report joining the check's once
# it ends. What it says and reports names a file by its whole path, and the
# night's list as it was given.
#
# The app's tagged here hold its colours to the design pages' app.css, which
# stands in the project's own checkout, whose worktree the night's is: they're
# given its path whether it's there or not, as with none they skip.
other_tests() {
  local at_once=$1 tags=$2 package=${3#../} report given
  shift 2
  package=${package%%/*}
  given="s#$PWD/$package/#../$package/#g"
  local runs pages=() files words=(cat)
  if [ "$package" = ruddr_flutter ]; then
    tool/ci/fetch.sh ruddr_flutter || return 70
    runs=(flutter test)
    files=("${@#"../$package/"}")
  else
    tool/ci/fetch.sh ruddr_client ruddr_server ruddr_flutter "$package" ||
      return 70
    runs=(dart --max-polymorphic-checks=1 test)
    files=("${@/#../$PWD}")
  fi
  if [[ " $tags " == *" here "* ]]; then
    pages=$(git rev-parse --path-format=absolute --git-common-dir) || return 70
    pages=("--dart-define=APP_CSS=${pages%/*}/design/shell/app.css")
  fi
  [ $# != 1 ] || words=(named "$1")
  report=$(mktemp) || return 70
  (cd "$package" && "${runs[@]}" -j "$at_once" --tags "${tags// / || }" \
    --run-skipped "${pages[@]}" --file-reporter "json:$report" \
    "${files[@]}") 2>&1 |
    sed -u "$given" | "${words[@]}"
  local ran=$?
  [ -z "$report_to" ] || sed "$given" "$report" >> "$report_to"
  rm -f -- "$report"
  return "$ran"
}

# Runs the other packages' test files of each tag given, a run a tag; it
# fails when one does, with the first such exit, or when a tag has no file.
# Those that build the Android app run one at a time, as Flutter writes to the
# app's folder in each build.
tagged_tests() {
  local tag files at_once ran status=0
  for tag in "$@"; do
    files=$(cd ruddr_server && dart run tool/github_night.dart --tagged "$tag") ||
      return 70
    if [ -z "$files" ]; then
      echo "nightly.sh: no test file is tagged $tag" >&2
      return 70
    fi
    at_once=$jobs
    [ "$tag" != android ] || at_once=1
    # shellcheck disable=SC2086 # each path a word
    other_tests "$at_once" "$tag" $files
    ran=$?
    [ "$ran" = 0 ] || [ "$status" != 0 ] || status=$ran
  done
  return "$status"
}

# Each test file tagged suite, a line each, from ruddr_server.
suite_files() {
  (cd ruddr_server && dart run tool/test_batches.dart --tagged suite test)
}

# Each test file tagged live, a line each, from ruddr_server.
live_files() {
  (cd ruddr_server && dart run tool/test_batches.dart --tagged live test)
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

if [ -z "$tagged_alone" ] && [ $# -gt 0 ]; then
  status=0
  for file in "$@"; do
    case $file in
      ../*)
        tags=${file#../}
        tags=${tags%%/*}_$others
        other_tests 1 "${!tags}" "$file"
        ;;
      test/units/*) RUDDR_TESTS_REPORT=$report_to tool/ci/units.sh "${units_here[@]}" 1 1 "$file" ;;
      *)
        tagged=$(suite_files) || exit 70
        live=$(live_files) || exit 70
        if grep -qxF -- "$file" <<< "$tagged"; then
          suite_tests "$file"
        elif grep -qxF -- "$file" <<< "$live"; then
          live_test "$file"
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
if [ -n "$tagged_alone" ]; then
  tagged_tests "$@"
  exit
fi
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
live=$(live_files) || exit 70
[ -z "$live" ] || paths=$(grep -vxF -- "$live" <<< "$paths")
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
lives=0
if [ "${#leave[@]}" = 0 ]; then
  for file in $live; do
    live_test "$file"
    ran=$?
    [ "$ran" = 0 ] || [ "$lives" != 0 ] || lives=$ran
  done
fi
RUDDR_TESTS_REPORT=$report_to tool/ci/units.sh "${units_here[@]}" 1 1
units=$?
echo "nightly: the server's tests exit $server; the suite's $suite; the live runs' $lives; units exit $units"
[ "$server" = 0 ] || exit "$server"
[ "$suite" = 0 ] || exit "$suite"
[ "$lives" = 0 ] || exit "$lives"
exit "$units"
