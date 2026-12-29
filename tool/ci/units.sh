#!/usr/bin/env bash
# The land system's tests, test/units, which the units part's check runs
# (team.yaml): job <shard> of <total> (S399; S366 §4), the tests tagged
# `here`, which need this machine, left out (dart_test.yaml); or, with
# --here, as this machine's check runs them, those too.
#
#   tool/ci/units.sh 1 2
#   tool/ci/units.sh --here 1 1
#   tool/ci/units.sh --here 1 1 test/units/land_pool_test.dart
#   tool/ci/units.sh --here --fail-fast 1 1
#
# Given files after its job, as the units part's rerun line gives those
# whose tests failed (S469; SPEC §19, *A check that fails on tests
# alone*), it runs those alone: their company is their file, as each is an
# isolate of its own whatever files its dart test runs. Each test line a file's
# dart test writes is written with its file's path after its counts, as a
# folder's dart test writes them, so a land's check reads which file a
# failing test is of. With RUDDR_TESTS_REPORT, as a land's check gives its
# tests (S487), that file starts with a run that names its files and
# counts them, as dart test's json report does as it starts, and each
# file's dart test writes its json report, which joins that file once the
# file ended, so the check reads which files passed whole when it ends
# them at their first failure; the files under way as it's ended join it as
# far as they came, so a test that hangs shows as started (L525). With
# --fail-fast, as the units part's lines give it (S487), each file's dart
# test stops at its first failure, so the file ends then and its output,
# which names that failure, comes at once.
#
# Its files run in runners side by side, each a dart test -j 1, so of one file
# at a time (S460). dart:io starts a command by
# forking the process that starts it, and a fork's kernel time grows with
# the memory that process holds: from a runner of four files at once,
# about 1 GB, each of the part's 41,115 git starts cost about 120 ms, 70%
# of its CPU; from a runner of one file, about 40
# (docs/probes/s458-units-starts.md).
#
# A dart test takes several files, one after another, once a job has more than
# four for each of its runners (S796): on GitHub a file's own dart test spent
# 10.9 s before its first test, starting and compiling the server, where the
# next file of one going takes some 2. Four a runner, so a slow file still
# holds up its runner alone. One that ends before it came to each of its files,
# killed, or at a failure with --fail-fast, leaves the rest to a dart test of
# their own, next: each file ends by itself, or the job fails.
#
# The deal is the one the app's files have (tool/ci/seconds.py deal; A469,
# L548), by the seconds each file took in the last checks, in the table
# RUDDR_TESTS_SECONDS names, as a job on GitHub restores the one the last
# land kept (.github/workflows/after.yml): the longest first, each file goes
# to the job that has the least so far, and a job's runners take its files
# in that order, each the next as it ends one, so a slow one holds up its
# runner alone. A file the table hasn't counts as its folder's median, and a
# name in it that's no file is passed over. With no table, or none it can
# read, as on a machine of ours, the files go by path in turn: a stale table
# only deals less well. With RUDDR_TESTS_TOOK set, the seconds of each file
# that passed are added there as it ends, a line each, as the table has them,
# which the job keeps (.github/workflows/ci.yml) for the next one. Given a
# report, the line `spent: ` starts says how long its runners ran tests and
# had nothing to run, as server.sh's does (S796).
#
# Its runners are RUDDR_TEST_JOBS, a checker's jobs, else the job's cores:
# 2 on a private repository's runner, 4 on a public one's. It fetches the
# packages once, for all of them. Each file's
# output comes whole once it ends, then whether it passed and how long it
# took; at the end, each runner's files and time, then the files that
# failed, which fail the job: with the exit of the first a signal ended,
# past 128, when one did, else 1.
set -euo pipefail
# The part's tests, in its package's folder: their one list, which
# ruddr_server/tool/ci_parts.dart reads too, for what they read by path
# (S466).
package=ruddr_server
tests="test/units"
here=0
fail_fast=()
while :; do
  case ${1:-} in
    --here) here=1 ;;
    --fail-fast) fail_fast=(--fail-fast) ;;
    *) break ;;
  esac
  shift
done
shard=$1
total=$2
shift 2
# Where its report goes, which its tests run without (L486): the check's
# report is the job's to write, and a test that runs a job of its own, as
# ci_jobs_test runs tool/ci/app.sh, would write that job's over it.
report_to=${RUDDR_TESTS_REPORT:-}
# The table its files are dealt by and where their seconds go, by their
# paths whole, as it goes to the package's folder: this job's too, never
# those of a job its tests run (L548).
seconds=${RUDDR_TESTS_SECONDS:+$(realpath -m -- "$RUDDR_TESTS_SECONDS")}
took_to=${RUDDR_TESTS_TOOK:+$(realpath -m -- "$RUDDR_TESTS_TOOK")}
unset RUDDR_TESTS_REPORT RUDDR_TESTS_SECONDS RUDDR_TESTS_TOOK
if [ -n "$took_to" ]; then
  mkdir -p "$(dirname "$took_to")"
fi
cd "$(dirname "$0")/../.."
root=$PWD
tool/ci/fetch.sh ruddr_client ruddr_server
cd "$package"

work=$(mktemp -d)
# The pid, runner, file and start of each run going; each runner's folder.
declare -A runner_of index_of started_at
copies=()
# The runs still going when it ends early, what they reported so far, and
# its own files. A report joins as whole lines alone, as its last may be cut
# short, and only once it counts its files, by which a land's check reads
# each report. An INT or a TERM that ends it is trapped, and no other is
# taken from then on: timeout sends the script a TERM and then its whole
# process group one, a land's check an INT and then a TERM, and a second one
# would end an untrapped script before it joined them (L541). It then ends by
# the signal, as it would have.
stop() {
  trap '' INT TERM EXIT
  local pid json
  if [ "${#runner_of[@]}" != 0 ]; then
    kill "${!runner_of[@]}" 2> /dev/null || true
    for pid in "${!index_of[@]}"; do
      json=$work/${index_of[$pid]}.json
      if grep -qs '"type":"allSuites"' "$json"; then
        head -n "$(wc -l < "$json")" "$json" >> "$report_to"
      fi
    done
  fi
  rm -rf "$work" "${copies[@]}"
}
trap stop EXIT
for signal in INT TERM; do
  # shellcheck disable=SC2064 # the signal as it is now
  trap "stop; trap - $signal; kill -$signal \$BASHPID" "$signal"
done
# Through files, whose pipes fail the job as they fail (pipefail), where
# mapfile reading them would take no status from them. The deal's lines are
# each a file after its dart test's number, the longest first.
if [ "$#" != 0 ]; then
  printf '%s\n' "$@" > "$work/found"
else
  # shellcheck disable=SC2086 # each folder a word
  find $tests -name '*_test.dart' > "$work/found"
fi
runners=${RUDDR_TEST_JOBS:-$(nproc)}
if [ "$runners" -lt 1 ]; then
  runners=1
fi
# How many files a dart test takes at most: one, till its runners have more
# than four each.
found=$(wc -l < "$work/found")
most=$(((found + total * runners * 4 - 1) / (total * runners * 4)))
python3 "$root/tool/ci/seconds.py" deal "$shard" "$total" "$((runners * 4))" \
  "$most" ${seconds:+"$seconds"} < "$work/found" > "$work/deal"
awk '{ print $2 }' "$work/deal" > "$work/files"
mapfile -t files < "$work/files"
if [ "${#files[@]}" = 0 ]; then
  echo "units.sh: job $shard of $total has no files" >&2
  exit 1
fi
# Each dart test's files, a line each, none's path with a space.
awk '{ of[$1] = of[$1] (of[$1] == "" ? "" : " ") $2; last = $1 }
  END { for (at = 0; at <= last; at++) print of[at] }' \
  "$work/deal" > "$work/runs"
mapfile -t runs < "$work/runs"
if [ "$runners" -gt "${#runs[@]}" ]; then
  runners=${#runs[@]}
fi
echo "units.sh: job $shard of $total, ${#files[@]} files, in $runners runners"
leave=(-x here)
if [ "$here" = 1 ]; then
  leave=()
fi
# Each file's json report, beside its log, when the check reads them,
# after a run that names and counts the job's files, as a run of them all
# would.
reports=0
if [ -n "$report_to" ]; then
  reports=1
  {
    echo '{"type":"start","time":0}'
    echo "{\"count\":${#files[@]},\"type\":\"allSuites\",\"time\":0}"
    for index in "${!files[@]}"; do
      echo "{\"suite\":{\"id\":$index,\"platform\":\"vm\",\"path\":\"${files[index]}\"},\"type\":\"suite\",\"time\":0}"
    done
  } >> "$report_to"
fi

# Each runner runs in a copy of this folder of its own, beside it, as its
# tests read the repository's other folders. Each dart test writes into
# its folder's .dart_tool as it runs: its build hooks' outputs as it
# starts, and as it ends, over the one file that keeps the folder's tests
# compiled (test/incremental_kernel.*), which the next run starts from. In
# S460's first run, all in one folder, the three runs that started just as
# three others ended each grew a compiler of 5 GB, where each of the 56
# before took 0.6, and the check's 16 GB ran out. A copy starts from this
# folder's compiled tests, and the largest of the copies' comes back once
# the runners end, as one run's would. The copies share the servers the
# tests build (.dart_tool/test_server), each built once under its lock.
mkdir -p .dart_tool/test_server
# The programs its tests start, dart test's own and, for those that make
# migrations, serverpod_cli's, each built here by its first run, side by
# side, before the copies are made, which start from them: on a runner, four
# dart tests that each built its own as they started spent some 13 s more
# (L548). One that doesn't build is each run's to build, and to say why.
programs=()
if [ "$runners" -gt 1 ]; then
  dart run test --help > /dev/null 2>&1 &
  programs+=("$!")
fi
if grep -qs "support/harbor.dart'" "${files[@]}"; then
  dart run serverpod_cli --no-analytics version > /dev/null 2>&1 &
  programs+=("$!")
fi
for program in "${programs[@]}"; do
  wait "$program" || true
done
declare -A folder_of
for ((runner = 1; runner <= runners; runner++)); do
  # A folder of its own, never one that was there.
  folder=$(mktemp -d "$root/ruddr_server_XXXXXX")
  copies+=("$folder")
  # Each file at its very time, which tar's own format cuts to the second:
  # dart tells by them what's built. A pubspec.lock cut so is older than the
  # client's pubspec.yaml, which the same second's checkout wrote, and dart
  # then takes each program it holds as built before its packages (L548).
  tar --format=posix -cf - --exclude=./.dart_tool/test_server . |
    tar -xf - -C "$folder"
  ln -s "$PWD/.dart_tool/test_server" "$folder/.dart_tool/test_server"
  folder_of[$runner]=$folder
done

# Runner $1 takes the next dart test's files. Its dart test runs in a shell of its own,
# which waits for it and ends with its exit, a signal's past 128 too, so
# no runner ends by a signal: bash takes a job a signal ended out of its
# table once it says so, as it does after the command it runs in front,
# such as the awk printing another file's output, and wait -n then finds
# no such job (S469). A TERM to the runner, as stop's, goes on to its
# dart test.
next=0
take() {
  local runner=$1 index=$next mine
  next=$((next + 1))
  read -ra mine <<< "${runs[index]}"
  (
    cd "${folder_of[$runner]}"
    trap 'kill "${tests:-}" 2> /dev/null' TERM
    report=()
    # One of several files says in it how each went.
    if [ "$reports" = 1 ] || [ "${#mine[@]}" -gt 1 ]; then
      report=(--file-reporter "json:$work/$index.json")
    fi
    # Told as server.sh tells its own, whose words say why (S754).
    dart --max-polymorphic-checks=1 test -j 1 "${leave[@]}" \
      "${fail_fast[@]}" "${report[@]}" "${mine[@]}" &
    tests=$!
    wait "$tests"
  ) > "$work/$index.log" 2>&1 &
  runner_of[$!]=$runner
  index_of[$!]=$index
  started_at[$!]=$SECONDS
}

began=$SECONDS
taken=()
ended=()
failed=()
# A runner a signal ended, as its exit past 128 tells: the job ends with
# its exit, as a kill's, so a land's check never runs its tests again for
# it (S469; SPEC §19), whatever else failed.
killed=()
killed_with=
# The seconds its runners had a dart test going.
busy=0
for ((runner = 1; runner <= runners; runner++)); do
  taken[runner]=0
  take "$runner"
done
while [ "${#runner_of[@]}" != 0 ]; do
  status=0
  wait -n -p pid "${!runner_of[@]}" || status=$?
  runner=${runner_of[$pid]}
  index=${index_of[$pid]}
  took=$((SECONDS - started_at[$pid]))
  unset "runner_of[$pid]" "index_of[$pid]" "started_at[$pid]"
  read -ra mine <<< "${runs[index]}"
  echo "units.sh: ${runs[index]// /, }, runner $runner:"
  # The test lines of one file with its path after their counts, as a
  # folder's run writes them, and one of several files.
  if [ "${#mine[@]}" = 1 ]; then
    awk -v file="${mine[0]}" '
      match($0, /^([0-9]+:[0-9]+ )?\+[0-9]+( ~[0-9]+)?( -[0-9]+)?: /) {
        print substr($0, 1, RLENGTH) file ": " substr($0, RLENGTH + 1)
        next
      }
      { print }
    ' "$work/$index.log"
  else
    cat "$work/$index.log"
  fi
  if [ "$reports" = 1 ] && [ -f "$work/$index.json" ]; then
    cat "$work/$index.json" >> "$report_to"
  fi
  busy=$((busy + took))
  # How each file went: one alone, as its dart test ended; of several, as
  # their report says, where a kill is one file's, whatever failed before it,
  # and those it never came to have a dash.
  if [ "${#mine[@]}" = 1 ]; then
    went=("$status $took ${mine[0]}")
  else
    python3 "$root/tool/ci/seconds.py" ended "$status" \
      "$work/$index.json" "$root/ruddr_server" "${mine[@]}" > "$work/went"
    mapfile -t went < "$work/went"
  fi
  left=()
  for each in "${went[@]}"; do
    read -r status took file <<< "$each"
    case $status in
      0)
        echo "units.sh: $file passed in $took s"
        if [ -n "$took_to" ]; then
          echo "$took $file" >> "$took_to"
        fi
        ;;
      # dart test's code for a run that left out each of its tests, as the
      # folder's run passed over such a file.
      79) echo "units.sh: $file ran none of its tests, in $took s" ;;
      -)
        echo "units.sh: $file runs again, as its dart test ended before it"
        left+=("$file")
        ;;
      *)
        if [ "$status" -gt 128 ]; then
          echo "units.sh: $file was killed, with exit $status, in $took s"
          killed+=("$file")
          killed_with=${killed_with:-$status}
        else
          echo "units.sh: $file failed in $took s"
        fi
        failed+=("$file")
        ;;
    esac
  done
  # Never all of them: a dart test's end is always one of its files' own.
  if [ "${#left[@]}" != 0 ]; then
    runs=("${runs[@]:0:next}" "${left[*]}" "${runs[@]:next}")
  fi
  taken[runner]=$((taken[runner] + ${#mine[@]} - ${#left[@]}))
  ended[runner]=$((SECONDS - began))
  if [ "$next" -lt "${#runs[@]}" ]; then
    take "$runner"
  fi
done
for ((runner = 1; runner <= runners; runner++)); do
  echo "units.sh: runner $runner, ${taken[runner]} files in ${ended[runner]} s"
done
if [ "$reports" = 1 ]; then
  whole=$((SECONDS - began))
  tests=$(python3 "$root/tool/ci/seconds.py" tested "$work"/*.json)
  nothing=$((whole * runners - busy))
  echo "spent: units $shard of $total, $whole s, $runners at once:" \
    "$tests s of tests, $((busy - tests)) s starting and loading," \
    "$nothing s with nothing to run" \
    "($((whole > 0 ? 100 * nothing / (whole * runners) : 0))%)"
fi
# Of each kernel the copies hold, the largest, moved whole into this folder:
# its path stays a word of its own, whatever the checkout's path holds.
declare -A largest size_of
for folder in "${copies[@]}"; do
  for kernel in "$folder"/.dart_tool/test/incremental_kernel.*; do
    [ -f "$kernel" ] || continue
    name=${kernel##*/}
    size=$(stat -c %s "$kernel")
    if [ -z "${largest[$name]-}" ] || [ "$size" -gt "${size_of[$name]}" ]; then
      largest[$name]=$kernel
      size_of[$name]=$size
    fi
  done
done
mkdir -p .dart_tool/test
for name in "${!largest[@]}"; do
  mv -f "${largest[$name]}" ".dart_tool/test/$name"
done
if [ "${#failed[@]}" != 0 ]; then
  echo "units.sh: failed in ${failed[*]}" >&2
  if [ "${#killed[@]}" != 0 ]; then
    echo "units.sh: killed in ${killed[*]}" >&2
    exit "$killed_with"
  fi
  exit 1
fi
