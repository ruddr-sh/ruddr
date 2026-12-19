#!/bin/bash
# Runs S521's probe (s521_view_move_probe.dart) through the guard in the
# worktree at $1 and prints its S521 lines and the run's summary
# (the probe's header). Its transcripts are made up in a scratch
# folder the probe deletes as it ends; the test database goes here too.
#
#   S521=1 ruddr_server/tool/probes/s521_run.sh .
#
# S521_CHATS, S521_MIB and S521_REPS size the run (the probe's header);
# PROFILE names the guard's profile, suite by default.
set -u
tree=$(cd "$1" && pwd) || exit 1
cd "$tree/ruddr_server" || exit 1
log=$(mktemp -p "${GUARD_TMP_ROOT:-/tmp}" s521log.XXXXXX)
MAX_QUIET_SECONDS=3000 GUARD_PROFILE=${PROFILE:-suite} MAX_CPUS=${MAX_CPUS:-2} \
  timeout 5400 ../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh "$log" \
  dart test --reporter expanded tool/probes/s521_view_move_probe.dart > "$log.out" 2>&1
code=$?
grep -h "^S521 \|GUARD:.*kill\|GUARD SUMMARY\|All tests passed\|Some tests failed\|Skip:\|TimeoutException\|Error\|Exception" "$log" "$log.out" | cut -c1-400
echo "exit $code"
rm -f "$log" "$log.out" "$log.mem.tsv" ruddr_test.db ruddr_test.db-wal ruddr_test.db-shm
exit "$code"
