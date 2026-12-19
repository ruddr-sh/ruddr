#!/bin/bash
# Runs S520's probe (s520_after_start_probe.dart) through the guard in the
# worktree at $1, once with 200 chats and once with 4, and prints its S520
# lines and each run's summary. Its transcripts are made up in a scratch
# folder the probe deletes as it ends; the test database goes here too.
#
#   S520=1 ruddr_server/tool/probes/s520_run.sh .
#
# S520_MIB, S520_CALLS and S520_REPS size each run (the probe's header);
# PROFILE names the guard's profile, small by default, on MAX_CPUS, 2 by
# default, as L451 measured.
set -u
tree=$(cd "$1" && pwd) || exit 1
cd "$tree/ruddr_server" || exit 1
log=$(mktemp -p "${GUARD_TMP_ROOT:-/tmp}" s520log.XXXXXX)
MAX_QUIET_SECONDS=3000 GUARD_PROFILE=${PROFILE:-small} MAX_CPUS=${MAX_CPUS:-2} \
  timeout 7200 ../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh "$log" \
  bash -c 'S520_CHATS=200 dart test --reporter expanded tool/probes/s520_after_start_probe.dart &&
    S520_CHATS=4 dart test --reporter expanded tool/probes/s520_after_start_probe.dart' \
  > "$log.out" 2>&1
code=$?
grep -h "^S520 \|GUARD:.*kill\|GUARD SUMMARY\|All tests passed\|Some tests failed\|Skip:\|TimeoutException\|Error\|Exception" "$log" "$log.out" | cut -c1-400
echo "exit $code"
rm -f "$log" "$log.out" "$log.mem.tsv" ruddr_test.db ruddr_test.db-wal ruddr_test.db-shm
exit "$code"
