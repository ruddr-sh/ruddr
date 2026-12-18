#!/bin/bash
# Runs L451's probe (l451_cold_open_probe.dart) through the guard in the
# worktree at $1 and prints its L451 lines and the run's summary
# (docs/probes/l451-cold-open.md). Its transcripts are made up in a scratch
# folder the probe deletes as it ends; the test database goes here too.
#
#   L451=1 ruddr_server/tool/probes/l451_run.sh .
#
# L451_CHATS, L451_MIB, L451_CALLS and L451_REPS size the run (the probe's
# header); PROFILE names the guard's profile, suite by default.
set -u
tree=$(cd "$1" && pwd) || exit 1
cd "$tree/ruddr_server" || exit 1
log=$(mktemp -p "${GUARD_TMP_ROOT:-/tmp}" l451log.XXXXXX)
MAX_QUIET_SECONDS=3000 GUARD_PROFILE=${PROFILE:-suite} MAX_CPUS=${MAX_CPUS:-2} \
  timeout 5400 ../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh "$log" \
  dart test --reporter expanded tool/probes/l451_cold_open_probe.dart > "$log.out" 2>&1
code=$?
grep -h "^L451 \|GUARD:.*kill\|GUARD SUMMARY\|All tests passed\|Some tests failed\|Skip:\|TimeoutException\|Error\|Exception" "$log" "$log.out" | cut -c1-400
echo "exit $code"
rm -f "$log" "$log.out" "$log.mem.tsv" ruddr_test.db ruddr_test.db-wal ruddr_test.db-shm
exit "$code"
