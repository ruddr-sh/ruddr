#!/usr/bin/env bash
# The app's tests, job <shard> of <total> (S399; S366 §4): its share of the
# test files in the folders the app part's check runs (team.yaml), dealt by
# the seconds each took in the check's recent runs (A469), so its jobs, and
# a job's processes, end together. flutter test deals no whole files (it has
# no --shard-by-suite), so each job is given its own.
#
#   tool/ci/app.sh 3 8
#   tool/ci/app.sh 1 1 test/shell/a_test.dart test/model/b_test.dart
#
# Files given after the shard are its files in place of the folders' (S538),
# each from the app's folder, or under it by its absolute path, as a land's
# rerun gives them: its failing files, then those no run passed whole.
#
# A job compiles its files once, as one program, and runs them in
# processes that share it (A581; tool/ci/app_program.py): each takes a batch
# of files and runs it in one tester, each file in an engine spawned in the
# same process, its JIT already warm, where flutter test -j compiles, starts
# and warms an engine for each file. A process's engines share its UI
# thread, so the processes are what runs at once, and each runs one file at
# a time: more at once only stretch each test's time, past the 30 s timeout
# at seven. Until A581 each batch was a flutter test
# --experimental-faster-testing (A307), which compiled the app again, in a
# copy of its folder.
#
# A tester kept about 110 MB more for each file it had run, from the 740 MB it
# starts at, until a file's engine ended with the file (A720). So a batch
# holds 24 files at most, a tester of its own: about 3.4 GB then. A job runs a
# process for each of the runner's cores, as many as its memory holds at 3.5
# GB each, or RUDDR_TEST_JOBS when set: 2 on a private repository's runner (2
# CPUs, 8 GB), 4 on a public one's (4 CPUs, 16 GB); never more than its files
# (S538). Each process takes the next batch as it ends one, so a slow batch
# holds up one process only.
#
# A failure's stack stops at the first await it crosses in a job's own run,
# as keeping what started each callback takes 5 to 10% of the tests' CPU
# (A581). A run of files it's given keeps it, as a land's rerun of those that
# failed, so a failure's second run says its whole way.
#
# The deal (tool/ci/seconds.py deal) reads each file's seconds from the
# table RUDDR_TESTS_SECONDS names, as an app job on GitHub restores the one
# the last land kept (.github/workflows/after.yml): the costliest first,
# each file goes to the job that costs least so far, then likewise to the
# job's batches, which run the costliest first. A file the table hasn't costs its
# folder's median. With no table, or one it can't read, each file costs the
# same, and the deal is the one by path, in turn, the jobs had before: a
# stale table only deals less well. With RUDDR_TESTS_TOOK set, each batch's
# files' seconds are added there as it ends, a line each, as the table has
# them, which the job keeps (.github/workflows/ci.yml) for the next table;
# seconds it can't add fail no batch.
#
# It fetches the app's packages alone, with Flutter, which resolves the
# client by its path, as no test of the app's reads the client's own
# (L543); none when the job's setup fetched them, as RUDDR_FETCHED says
# (.github/actions/setup), so a fetch that fails is the setup's, which a
# land runs again. A job one of whose files starts Chromium, or imports
# from the app's folder a file that does, checks it shows a page
# (tool/ci/page.sh) as its files compile (L547), on a land's
# machine as on a GitHub runner, its words kept apart from theirs and said
# once it ended, and ends only once the check has. That check starts the
# job's first Chromium, which on a machine still compiling took past a
# test's 30 s: on GitHub's runner, beside four test processes, the
# machine's first start took 13.3 s, and each of the 39 after it 2.5 to
# 7.2 s, a dropped page cache, no display, no session bus and no GPU
# changing none of it (L547's look, 40 starts): what's slow is the first
# read of Chromium's files from the machine's disk, once. So no batch that
# holds a file that starts Chromium starts before the check ended; the
# others go on meanwhile. A check that fails ends each
# batch going, as a stop does, starts no other, and fails the job with its
# words last; a job with none skips the check's 12 s.
#
# With RUDDR_CAPTURES_DIR set, the captures its tests draw go there, as
# flutter test's --dart-define=CAPTURES_DIR sends them (S675).
#
# A land runs it as the app part's tests (S538; SPEC §19), and reads its
# output and its report as it reads flutter test's:
#
# - Each line a batch says comes after its name, `[batch_007] `.
# - With RUDDR_TESTS_REPORT set, it writes there the json report of its
#   files as one run of flutter test's: a start that counts them all, then
#   each batch's events as the batch ends, their ids past those of the
#   batches before it, so a land reads which files passed whole even of a
#   job it stopped.
# - An INT or a TERM to its process group, as a land's stop sends once its
#   output names a failing test, reaches each batch's tester, which ends
#   then; no batch starts after it, and a batch it ended is said
#   stopped, never passed. The job then fails, with 130, as one stopped as it
#   compiles does.
#
# A batch whose files each run on another system alone (@TestOn), as a
# Mac's, runs no test here, which its run ends with 79, as dart test does:
# it fails nothing, as such a file fails nothing among others (L563).
# A job none of whose batches ran a test ends with 79 itself, so its caller
# reads that none ran.
set -euo pipefail
# The part's tests, in its package's folder: their one list, which
# ruddr_server/tool/ci_parts.dart reads too, for what they read by path
# (S466).
package=ruddr_flutter
tests="test/shell test/phone test/widgets test/model test/backend test/runner
  test/fidelity test/theme test/support test/app_test.dart
  test/licences_test.dart"
shard=$1
total=$2
shift 2
given=("$@")
# Where the report goes, its path whole before the job moves to its folder.
report=
if [ -n "${RUDDR_TESTS_REPORT:-}" ]; then
  report=$(realpath -m -- "$RUDDR_TESTS_REPORT")
fi
captures=()
if [ -n "${RUDDR_CAPTURES_DIR:-}" ]; then
  captures=("CAPTURES_DIR=$(realpath -m -- "$RUDDR_CAPTURES_DIR")")
fi
# The table the job's files are dealt by, and where each file's seconds go
# as its batch ends, by their paths whole too (A469).
seconds=
if [ -n "${RUDDR_TESTS_SECONDS:-}" ]; then
  seconds=$(realpath -m -- "$RUDDR_TESTS_SECONDS")
fi
took=
if [ -n "${RUDDR_TESTS_TOOK:-}" ]; then
  took=$(realpath -m -- "$RUDDR_TESTS_TOOK")
  mkdir -p "$(dirname "$took")"
fi
cores=$(nproc)
fits=$(($(awk '/^MemTotal:/ {print $2}' /proc/meminfo) / (3584 * 1024)))
processes=${RUDDR_TEST_JOBS:-$((cores < fits ? cores : fits))}
if [ "$processes" -lt 1 ]; then
  processes=1
fi
most=24
cd "$(dirname "$0")/../.."
root=$PWD
case " ${RUDDR_FETCHED:-} " in
  *" $package "*) ;;
  *) tool/ci/fetch.sh "$package" ;;
esac
cd "$package"
if [ "${#given[@]}" = 0 ]; then
  # A folder or file of the check's that isn't there fails the job, rather
  # than leaving its tests out.
  # shellcheck disable=SC2086 # each folder a word
  found=$(find $tests -name '*_test.dart')
else
  # Each file given, from the app's folder, one under it by its absolute
  # path taken as from it; one that's no test file there fails the job.
  found=$(
    for file in "${given[@]}"; do
      file=${file#"$root/$package/"}
      while [ "${file#./}" != "$file" ]; do file=${file#./}; done
      if [ "${file#/}" != "$file" ] || [ "${file%_test.dart}" = "$file" ] ||
        [ ! -f "$file" ]; then
        echo "app.sh: $file is no test file of $package" >&2
        exit 1
      fi
      printf '%s\n' "$file"
    done
  )
fi
work=$(mktemp -d)
stopped=0
# What its batches write goes once they've ended, as after a stop.
trap 'wait; rm -rf "$work"' EXIT
trap 'stopped=1' INT TERM
# The job's files, each after its batch's number, the costliest batch
# first (A469; tool/ci/seconds.py deal), through a file, whose pipe fails
# the job as it fails (pipefail), where mapfile reading it would take no
# status from it.
printf '%s\n' "$found" |
  python3 "$root/tool/ci/seconds.py" deal "$shard" "$total" "$processes" \
    "$most" ${seconds:+"$seconds"} > "$work/deal"
awk '{ print $2 }' "$work/deal" > "$work/files"
mapfile -t files < "$work/files"
if [ "${#files[@]}" = 0 ]; then
  echo "app.sh: job $shard of $total has no files" >&2
  exit 1
fi
# No more processes than files, as a land's run again of one file.
if [ "$processes" -gt "${#files[@]}" ]; then
  processes=${#files[@]}
fi
echo "app.sh: job $shard of $total, ${#files[@]} files, in $processes processes"

# Each of files $@ that starts Chromium, a line each: whose text, or that
# of a file it imports, exports or parts from the app's folder, by its
# relative path or as package:ruddr_flutter, runs `chromium` as
# test/support/chromium.dart does, by that name, or by it unless another is
# given (`program ?? 'chromium'`). Exits 3 when none does.
starts_chromium() {
  python3 - "$@" << 'PY'
import pathlib
import re
import sys

own = 'package:ruddr_flutter/'
lib = pathlib.Path('lib').absolute()
directive = re.compile(r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''', re.M)
runs = re.compile(
    r'''Process\.(?:start|run|runSync)\(\s*(?:\w+\s*\?\?\s*)?['"]chromium['"]'''
)
starts = {}


def starting(path):
    """Whether the file at [path], or one it reaches, runs chromium."""
    path = path.resolve()
    if path in starts:
        return starts[path]
    starts[path] = False
    if not path.is_file():
        return False
    text = path.read_text(encoding='utf-8')
    found = bool(runs.search(text))
    for uri in directive.findall(text):
        if found:
            break
        if uri.startswith(own):
            found = starting(lib / uri[len(own):])
        elif ':' not in uri:
            found = starting(path.parent / uri)
    starts[path] = found
    return found


chromium = [file for file in sys.argv[1:] if starting(pathlib.Path(file).absolute())]
print(''.join(file + '\n' for file in chromium), end='')
sys.exit(0 if chromium else 3)
PY
}

# Checks Chromium shows a page, its words in $work/page, and says it ended
# in $work/page.ended, after which a batch that starts Chromium may start.
# When it can't, it says so first in $work/page.failed, after which no
# batch starts, and ends each batch going, by the pid it gave, with an INT,
# as a land's stop would.
check_page() {
  if "$root/tool/ci/page.sh" > "$work/page" 2>&1; then
    : > "$work/page.ended"
    return 0
  fi
  : > "$work/page.failed"
  : > "$work/page.ended"
  local going
  for going in "$work"/batch_[0-9][0-9][0-9].pid; do
    [ -e "$going" ] || continue
    kill -INT "$(cat "$going")" 2> /dev/null || true
  done
  return 1
}

page=
starts=0
starts_chromium "${files[@]}" > "$work/chromium" || starts=$?
case $starts in
  0)
    echo "app.sh: $(head -n 1 "$work/chromium") starts Chromium, so the job" \
      "checks it shows a page, and its files that start it wait for that"
    check_page &
    page=$!
    ;;
  3) ;;
  *) exit "$starts" ;;
esac
if [ -n "$report" ]; then
  printf '{"protocolVersion":"0.1.1","runnerVersion":null,"pid":%s,"type":"start","time":0}\n{"count":%s,"time":0,"type":"allSuites"}\n' \
    "$$" "${#files[@]}" > "$report"
fi
while read -r number file; do
  printf '%s\n' "$file" >> "$work/$(printf 'batch_%03d' "$number")"
done < "$work/deal"
# The batches holding a file that starts Chromium, which wait for the page
# check, a name a line (L547).
if [ -n "$page" ]; then
  grep -lxFf "$work/chromium" "$work"/batch_[0-9][0-9][0-9] |
    sed 's#.*/##' > "$work/after_page"
fi

# Passes batch $1's output on as it comes, each line after the batch's
# name, its INT ignored, so what the batch says as a stop ends it still
# comes.
relay() {
  (
    trap '' INT
    exec sed -u "s/^/[$1] /"
  )
}

# Adds batch $1's json report to the job's, one batch at a time: its events
# but its start, its count and its end, each id moved past those of the
# batches before it, by its number; a line its run's end cut short is left
# out.
merge() {
  [ -s "$work/$1.json" ] || return 0
  flock "$work/report.lock" python3 - "$work/$1.json" "$report" \
    "$((10#${1#batch_} * 1000000))" << 'PY'
import json
import sys

source, target, base = sys.argv[1:4]
base = int(base)
kept = []
with open(source, encoding='utf-8') as lines:
    for line in lines:
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if event.get('type') in ('start', 'allSuites', 'done'):
            continue
        for key in ('suite', 'test', 'group'):
            held = event.get(key)
            if isinstance(held, dict):
                for field in ('id', 'suiteID', 'parentID'):
                    if isinstance(held.get(field), int):
                        held[field] += base
                if isinstance(held.get('groupIDs'), list):
                    held['groupIDs'] = [each + base for each in held['groupIDs']]
        if isinstance(event.get('testID'), int):
            event['testID'] += base
        kept.append(json.dumps(event, ensure_ascii=False, separators=(',', ':')))
with open(target, 'a', encoding='utf-8') as out:
    out.write(''.join(each + '\n' for each in kept))
PY
}

# The next batch process $1 takes, by renaming it, its path on stdout: the
# first one left, but none that holds a file that starts Chromium while the
# page check goes on, as that check is what starts the job's first
# Chromium, which a test's limit can't wait for on a machine still
# compiling (L547). Exits 1 when none is left, and 2 when only those wait.
take_batch() {
  local batch waiting=0
  for batch in "$work"/batch_[0-9][0-9][0-9]; do
    [ -e "$batch" ] || continue
    if [ ! -e "$work/page.ended" ] &&
      grep -qxF "${batch##*/}" "$work/after_page" 2> /dev/null; then
      waiting=1
      continue
    fi
    if mv "$batch" "$batch.$1" 2> /dev/null; then
      printf '%s\n' "$batch"
      return 0
    fi
  done
  return $((waiting ? 2 : 1))
}

# Each process takes the batch no other has, by renaming it, until none is
# left or a stop came. A stop's INT or TERM ends the batch going, as its
# tester takes it too, and starts no other.
run_batches() {
  local process=$1 status=0 stop=0 batch name part started ended
  local reporter taken ran
  trap 'stop=1' INT TERM
  while [ "$stop" = 0 ] && [ ! -e "$work/page.failed" ]; do
    taken=0
    batch=$(take_batch "$process") || taken=$?
    if [ "$taken" = 1 ]; then
      break
    elif [ "$taken" = 2 ]; then
      # Only batches that start Chromium are left, and the check goes on.
      sleep 0.2
      continue
    fi
    name=${batch##*/}
    mapfile -t part < "$batch.$process"
    reporter=()
    if [ -n "$report" ] || [ -n "$took" ]; then
      reporter=(--report "$work/$name.json")
    fi
    started=$SECONDS
    # Its run's pid, given before it starts, for a failed page check to end
    # it by; none starts once the check failed, nor once a stop came as the
    # batch was taken, which its run wouldn't have got.
    ran=0
    (
      echo "$BASHPID" > "$work/$name.pid" &&
        [ "$stop" = 0 ] && [ ! -e "$work/page.failed" ] &&
        exec python3 "$root/tool/ci/app_program.py" run "$work/program" \
          "${chains[@]}" "${reporter[@]}" "${part[@]}"
    ) 2>&1 | relay "$name" || ran=$?
    case $ran in
      0) ended=passed ;;
      79) ended=none ;;
      *) ended=failed ;;
    esac
    rm -f "$work/$name.pid"
    if [ "$stop" != 0 ] || [ -e "$work/page.failed" ]; then
      ended=stopped
    fi
    if [ -n "$report" ]; then
      merge "$name"
    fi
    if [ -n "$took" ] && [ -s "$work/$name.json" ]; then
      python3 "$root/tool/ci/seconds.py" took "$work/$name.json" "$PWD" |
        flock "$took" tee -a "$took" > /dev/null ||
        echo "app.sh: $name's seconds weren't kept" >&2
    fi
    if [ "$ended" = none ]; then
      echo "app.sh: $name, ${#part[@]} files, ran none of their tests," \
        "in $((SECONDS - started)) s"
      continue
    fi
    echo "app.sh: $name, ${#part[@]} files, $ended in $((SECONDS - started)) s"
    echo "$name" >> "$work/$ended"
    if [ "$ended" != passed ]; then
      status=1
    fi
  done
  return "$status"
}

# Waits for process $1 to end, however many stops come meanwhile, as each
# ends a wait; returns its exit.
ended() {
  local status
  while :; do
    status=0
    wait "$1" || status=$?
    kill -0 "$1" 2> /dev/null || return "$status"
  done
}

# Its files as one program, which every process runs (A581): a stop ends the
# compiler too, and no batch starts after it.
chains=()
if [ "${#given[@]}" != 0 ]; then
  chains=(--chains)
fi
compiled=0
started=$SECONDS
python3 "$root/tool/ci/app_program.py" compile "$work/program" \
  "$work/files" "${captures[@]}" || compiled=$?
if [ "$stopped" = 0 ]; then
  if [ "$compiled" != 0 ]; then
    echo "app.sh: its files don't compile" >&2
    exit 1
  fi
  echo "app.sh: its files compiled in $((SECONDS - started)) s"
fi

pids=()
for ((process = 1; process <= processes; process++)); do
  [ "$stopped" = 0 ] && [ ! -e "$work/page.failed" ] || break
  run_batches "$process" &
  pids+=($!)
done
status=0
for pid in "${pids[@]}"; do
  ended "$pid" || status=1
done
shown=0
if [ -n "$page" ]; then
  ended "$page" || shown=$?
fi
if [ "$stopped" != 0 ]; then
  which=
  if [ -s "$work/stopped" ]; then
    which=$(paste -sd ' ' "$work/stopped")
  fi
  echo "app.sh: stopped${which:+ in $which}" >&2
  exit 130
fi
if [ -n "$page" ]; then
  if [ "$shown" != 0 ]; then
    echo "app.sh: Chromium shows no page, so the job ended its batches" >&2
    cat "$work/page" >&2
    exit 1
  fi
  tail -n 1 "$work/page"
fi
if [ "$status" != 0 ]; then
  echo "app.sh: failed in $(paste -sd ' ' "$work/failed")" >&2
elif [ ! -e "$work/passed" ]; then
  echo "app.sh: none of its files has a test this system runs" >&2
  status=79
fi
exit "$status"
