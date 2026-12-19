#!/bin/bash
# Runs S522's probe (s522_stream_records_probe.dart) through the guard in
# the worktree at $1, with the VM's service on so that the probe samples
# the server's isolate (`dart test --debug`), and prints its S522 lines and
# the run's summary (docs/probes/s522-stream-records.md). Its chats,
# records and repository are made up in scratch folders the probe deletes
# as it ends; the test database goes here too, and goes as the run ends
# unless it was there before it.
#
#   S522=1 ruddr_server/tool/probes/s522_run.sh .
#
# S522_REPS, S522_GAP, S522_MIB, S522_LONG_MIB, S522_LINKED, S522_COMMITS,
# S522_ENTRY and S522_CELLS size the run (the probe's header); PROFILE
# names the guard's profile, suite by default.
set -u
tree=$(cd "$1" && pwd) || exit 1
cd "$tree/ruddr_server" || exit 1
made=()
for file in ruddr_test.db ruddr_test.db-wal ruddr_test.db-shm; do
  [ -e "$file" ] || made+=("$file")
done
log=$(mktemp -p "${GUARD_TMP_ROOT:-/tmp}" s522log.XXXXXX)
# The time limit holds the probe alone, inside the guard: the guard's own
# wait for room on the machine isn't the probe's.
MAX_QUIET_SECONDS=3000 GUARD_PROFILE=${PROFILE:-suite} MAX_CPUS=${MAX_CPUS:-2} \
  ../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh "$log" \
  timeout 5400 dart test --debug --reporter expanded tool/probes/s522_stream_records_probe.dart > "$log.out" 2>&1
code=$?
grep -h "^S522 \|GUARD: .* run, \|GUARD:.*kill\|GUARD WARNING\|GUARD SUMMARY\|All tests passed\|Some tests failed\|Skip:\|TimeoutException\|Error\|Exception" "$log" "$log.out" | cut -c1-600
echo "exit $code"
# A failed run's logs stay, for what it printed before it failed.
if [ "$code" -eq 0 ]; then
  rm -f "$log" "$log.out" "$log.mem.tsv"
else
  echo "logs $log $log.out"
fi
# The database files this run made, none that were there before it.
for file in "${made[@]}"; do
  rm -f "$file"
done
exit "$code"
