#!/usr/bin/env bash
# The app's tests, job <shard> of <total> (S399; S366 §4): of the test files
# in the folders the app part's check runs (team.yaml), sorted by path, the
# <shard>th and every <total>th after it. flutter test deals no whole files
# (it has no --shard-by-suite), so each job is given its own.
#
#   tool/ci/app.sh 3 8
#
# A job runs its files in processes, each a flutter test
# --experimental-faster-testing (A307): a batch of files compiled once, each
# file then run in an engine spawned in the same process, its JIT already
# warm, where flutter test -j compiles, starts and warms an engine for each
# file. A process's engines share its UI thread, so the processes are what
# runs at once, and each runs one file at a time (-j 1, which flutter test
# says it ignores there, and still hands to package:test as its
# concurrency): more at once only stretch each test's time, past the 30 s
# timeout at seven. On 104 of the app's files at 4 CPUs, it took 38% less
# CPU and 20% less time than flutter test -j 4; on 118 at 2 CPUs, 21% less
# CPU than -j 2 and 25% more time, its 2 processes using 1.1 of the CPUs on
# a machine loaded past its cores; the same tests passing in both.
#
# A process holds about 3.5 GB at its peak: the tool and its compiler hold
# 1.8 of it for the whole call, and the tester keeps about 75 MB more for
# each file it has run, so a batch holds 10 files at most, a flutter test of
# its own. A job runs a process for each of the runner's cores, as many as
# its memory holds at 3.5 GB each, or RUDDR_TEST_JOBS when set: 2 on a
# private repository's runner (2 CPUs, 8 GB), 4 on a public one's (4 CPUs,
# 16 GB). The batches are dealt the job's files in turn, and each process
# takes the next batch as it ends one, so a slow batch holds up one process
# only.
set -euo pipefail
# The part's tests, in its package's folder: their one list, which
# ruddr_server/tool/ci_parts.dart reads too, for what they read by path
# (S466).
package=ruddr_flutter
tests="test/shell test/phone test/widgets test/model test/backend test/runner
  test/fidelity test/theme test/support test/app_test.dart"
shard=$1
total=$2
cores=$(nproc)
fits=$(($(awk '/^MemTotal:/ {print $2}' /proc/meminfo) / (3584 * 1024)))
processes=${RUDDR_TEST_JOBS:-$((cores < fits ? cores : fits))}
if [ "$processes" -lt 1 ]; then
  processes=1
fi
most=10
cd "$(dirname "$0")/../.."
root=$PWD
# Flutter 3.44's faster testing makes an import prefix of each test's
# absolute path and keeps its hyphens, which no Dart name takes
# (flutter/flutter#161083), so a checkout under a hyphen fails to compile.
# Goes once the app's Flutter has the fix.
case $root in
  *-*)
    echo "app.sh: $root has a hyphen, which Flutter 3.44's faster" \
      "testing can't compile (flutter/flutter#161083)" >&2
    exit 1
    ;;
esac
tool/ci/fetch.sh ruddr_client ruddr_flutter
cd "$package"
# A folder or file of the check's that isn't there fails the job, rather
# than leaving its tests out.
# shellcheck disable=SC2086 # each folder a word
found=$(find $tests -name '*_test.dart')
work=$(mktemp -d)
copies=()
trap 'rm -rf "$work" "${copies[@]}"' EXIT
# Through a file, whose pipe fails the job as it fails (pipefail), where
# mapfile reading it would take no status from it.
printf '%s\n' "$found" | LC_ALL=C sort |
  awk -v shard="$shard" -v total="$total" '(NR - shard) % total == 0' \
    > "$work/files"
mapfile -t files < "$work/files"
if [ "${#files[@]}" = 0 ]; then
  echo "app.sh: job $shard of $total has no files" >&2
  exit 1
fi
echo "app.sh: job $shard of $total, ${#files[@]} files, in $processes processes"
rounds=$(((${#files[@]} + processes * most - 1) / (processes * most)))
batches=$((processes * rounds))
for i in "${!files[@]}"; do
  printf '%s\n' "${files[i]}" >> "$work/$(printf 'batch_%03d' $((i % batches)))"
done

# Flutter 3.44's faster testing reads the project's package_config.json
# against the project's folder rather than its own (flutter/flutter#190784),
# so each relative root, the app's and each path dependency's, lands two
# folders up: a copy's roots are made absolute, which read the same from
# anywhere. Goes once the app's Flutter has the fix.
absolute_roots() {
  python3 - "$1/.dart_tool/package_config.json" << 'PY'
import json
import pathlib
import sys
from urllib.parse import urljoin

path = pathlib.Path(sys.argv[1]).absolute()
config = json.loads(path.read_text())
for package in config['packages']:
    root = package['rootUri']
    if ':' not in root:
        package['rootUri'] = urljoin(path.as_uri(), root.rstrip('/') + '/')
path.write_text(json.dumps(config, indent=2) + '\n')
PY
}

# Each process takes the batch no other has, by renaming it, until none is
# left, in a copy of the app's folder of its own, beside the original, as
# its tests read the repository's other folders: faster testing writes its
# program to the project's build/isolate_spawning_tester, a folder no two
# processes can share.
run_batches() {
  local process=$1 folder=$2 status=0 batch name part started took
  for batch in "$work"/batch_[0-9][0-9][0-9]; do
    mv "$batch" "$batch.$process" 2> /dev/null || continue
    name=${batch##*/}
    mapfile -t part < "$batch.$process"
    started=$SECONDS
    if (
      cd "$folder" &&
        flutter test --no-pub --experimental-faster-testing -j 1 "${part[@]}"
    ) 2>&1 | sed -u "s/^/[$name] /"; then
      took=$((SECONDS - started))
      echo "app.sh: $name, ${#part[@]} files, passed in $took s"
    else
      took=$((SECONDS - started))
      echo "app.sh: $name, ${#part[@]} files, failed in $took s"
      echo "$name" >> "$work/failed"
      status=1
    fi
  done
  return "$status"
}

pids=()
for ((process = 1; process <= processes; process++)); do
  # A folder of its own, never one that was there.
  folder=$(mktemp -d "$root/ruddr_flutter_XXXXXX")
  copies+=("$folder")
  tar -cf - --exclude=./build . | tar -xf - -C "$folder"
  absolute_roots "$folder"
  run_batches "$process" "$folder" &
  pids+=($!)
done
status=0
for pid in "${pids[@]}"; do
  wait "$pid" || status=1
done
if [ "$status" != 0 ]; then
  echo "app.sh: failed in $(paste -sd ' ' "$work/failed")" >&2
fi
exit "$status"
