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
# alone*), it runs those alone, each in a runner of its own, as it runs
# each of its files: their company is their file. Each test line a file's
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
# Its files run in runners side by side, each a dart test -j 1 of one file
# at a time, a new one for each file (S460). dart:io starts a command by
# forking the process that starts it, and a fork's kernel time grows with
# the memory that process holds: from a runner of four files at once,
# about 1 GB, each of the part's 41,115 git starts cost about 120 ms, 70%
# of its CPU; from a runner of one file, about 40
# (docs/probes/s458-units-starts.md).
#
# The files, the longest first by the seconds below, are dealt to the jobs
# in turn, and a job's runners take its files in that order, each the next
# as it ends one: the long ones start first and apart, and a slow one
# holds up its runner alone. A file with no seconds below yet counts as the
# longest, so a new long one never starts last; a name below that's no
# file is passed over.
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
unset RUDDR_TESTS_REPORT
cd "$(dirname "$0")/../.."
root=$PWD
tool/ci/fetch.sh ruddr_client ruddr_server
cd "$package"

# Each file's seconds in the units part's run of S458, four files at once
# in one runner, and ci_units_test.dart's in S460's: their order is what
# counts.
seconds() {
  cat << 'SECONDS'
1181 land_pool_test.dart
1096 land_alone_test.dart
755 land_pull_test.dart
747 unit_land_restart_test.dart
536 unit_team_review_test.dart
363 land_queue_test.dart
338 unit_finding_kinds_test.dart
328 land_remote_test.dart
318 land_stops_applying_test.dart
290 land_three_way_test.dart
274 unit_wake_test.dart
268 unit_land_test.dart
236 land_mac_test.dart
234 unit_hold_until_land_test.dart
220 unit_review_move_test.dart
203 land_over_test.dart
198 unit_land_blame_test.dart
192 land_state_test.dart
178 land_merge_driver_test.dart
167 unit_ruling_test.dart
165 unit_changes_test.dart
154 unit_land_remove_test.dart
153 land_over_split_test.dart
135 unit_team_branch_test.dart
124 unit_leaves_test.dart
122 unit_fresh_test.dart
120 unit_idle_wake_test.dart
112 unit_work_counts_test.dart
109 unit_stall_test.dart
108 unit_wakes_test.dart
101 unit_handing_test.dart
95 unit_wake_migration_test.dart
91 unit_land_rename_test.dart
88 unit_give_back_test.dart
87 unit_paused_member_test.dart
86 unit_state_waits_test.dart
83 page_audit_test.dart
82 unit_machine_test.dart
82 unit_restart_test.dart
68 unit_hold_test.dart
67 codex_member_rest_test.dart
66 unit_compaction_test.dart
65 unit_report_test.dart
64 unit_items_test.dart
50 unit_item_history_test.dart
50 unit_state_watch_test.dart
48 unit_queue_test.dart
42 unit_done_words_test.dart
38 pinned_tests_test.dart
33 role_lanes_test.dart
32 unit_model_test.dart
31 retired_blocks_test.dart
26 unit_rest_test.dart
25 review_worktrees_git_test.dart
23 agent_peek_test.dart
23 unit_show_test.dart
21 guard_cpu_wait_test.dart
20 team_settings_test.dart
16 unit_question_tags_test.dart
10 failed_log_test.dart
9 ci_parts_test.dart
8 guard_stopped_test.dart
7 land_weight_test.dart
6 ci_units_test.dart
4 ci_jobs_test.dart
4 land_environment_test.dart
4 review_worktrees_work_test.dart
3 finding_kinds_test.dart
3 land_gates_test.dart
3 unit_report_holds_test.dart
SECONDS
}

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
# mapfile reading them would take no status from them. Each line of the
# deal: whether the file has no seconds yet, its seconds, its path.
if [ "$#" != 0 ]; then
  printf '%s\n' "$@" > "$work/found"
else
  # shellcheck disable=SC2086 # each folder a word
  find $tests -name '*_test.dart' > "$work/found"
fi
seconds > "$work/seconds"
awk '
  NR == FNR { seconds["test/units/" $2] = $1; next }
  $0 in seconds { print 0, seconds[$0], $0; next }
  { print 1, 0, $0 }
' "$work/seconds" "$work/found" |
  LC_ALL=C sort -k1,1nr -k2,2nr -k3,3 |
  awk -v shard="$shard" -v total="$total" '(NR - shard) % total == 0' \
    > "$work/job"
awk '{ print $3 }' "$work/job" > "$work/files"
awk '$1 == 1 { print $3 }' "$work/job" > "$work/unseen"
mapfile -t files < "$work/files"
mapfile -t unseen < "$work/unseen"
if [ "${#files[@]}" = 0 ]; then
  echo "units.sh: job $shard of $total has no files" >&2
  exit 1
fi
runners=${RUDDR_TEST_JOBS:-$(nproc)}
if [ "$runners" -gt "${#files[@]}" ]; then
  runners=${#files[@]}
fi
if [ "$runners" -lt 1 ]; then
  runners=1
fi
echo "units.sh: job $shard of $total, ${#files[@]} files, in $runners runners"
if [ "${#unseen[@]}" != 0 ]; then
  echo "units.sh: no seconds yet for ${unseen[*]}, so they start first"
fi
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
declare -A folder_of
for ((runner = 1; runner <= runners; runner++)); do
  # A folder of its own, never one that was there.
  folder=$(mktemp -d "$root/ruddr_server_XXXXXX")
  copies+=("$folder")
  tar -cf - --exclude=./.dart_tool/test_server . | tar -xf - -C "$folder"
  ln -s "$PWD/.dart_tool/test_server" "$folder/.dart_tool/test_server"
  folder_of[$runner]=$folder
done

# Runner $1 takes the next file. Its dart test runs in a shell of its own,
# which waits for it and ends with its exit, a signal's past 128 too, so
# no runner ends by a signal: bash takes a job a signal ended out of its
# table once it says so, as it does after the command it runs in front,
# such as the awk printing another file's output, and wait -n then finds
# no such job (S469). A TERM to the runner, as stop's, goes on to its
# dart test.
next=0
take() {
  local runner=$1 index=$next
  next=$((next + 1))
  (
    cd "${folder_of[$runner]}"
    trap 'kill "${tests:-}" 2> /dev/null' TERM
    report=()
    if [ "$reports" = 1 ]; then
      report=(--file-reporter "json:$work/$index.json")
    fi
    dart test -j 1 "${leave[@]}" "${fail_fast[@]}" "${report[@]}" \
      "${files[index]}" &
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
  file=${files[index]}
  echo "units.sh: $file, runner $runner:"
  # Its test lines with its path after their counts, as a folder's run
  # writes them.
  awk -v file="$file" '
    match($0, /^([0-9]+:[0-9]+ )?\+[0-9]+( ~[0-9]+)?( -[0-9]+)?: /) {
      print substr($0, 1, RLENGTH) file ": " substr($0, RLENGTH + 1)
      next
    }
    { print }
  ' "$work/$index.log"
  if [ "$reports" = 1 ] && [ -f "$work/$index.json" ]; then
    cat "$work/$index.json" >> "$report_to"
  fi
  case $status in
    0) echo "units.sh: $file passed in $took s" ;;
    # dart test's code for a run that left out each of its tests, as the
    # folder's run passed over such a file.
    79) echo "units.sh: $file ran none of its tests, in $took s" ;;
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
  taken[runner]=$((taken[runner] + 1))
  ended[runner]=$((SECONDS - began))
  if [ "$next" -lt "${#files[@]}" ]; then
    take "$runner"
  fi
done
for ((runner = 1; runner <= runners; runner++)); do
  echo "units.sh: runner $runner, ${taken[runner]} files in ${ended[runner]} s"
done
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
