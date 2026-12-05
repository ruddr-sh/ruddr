#!/bin/bash
# Runs S341's probe (s341_chat_loading_probe.dart) through the guard in the
# worktree at $1, the chats named by S341_CHATS, S341_MEMBERS and
# S341_FOCUS, and prints only its S341 lines and the run's summary. The
# guard's log and the test database, which hold what the server read of
# the transcripts, are deleted as it ends (AGENTS.md, Sensitive content).
#
#   S341_CHATS='claude:/path/a.jsonl' ruddr_server/tool/probes/s341_run.sh .
#
# A tree other than this one's gets a copy of the probe, without the lines
# that keep the rows' reads in a tree from before S301 (cbb43fe6), whose
# test worlds take everything else it passes. PROFILE names the guard's
# profile, small by default; suite for many chats.
set -u
probe=$(dirname "$(readlink -f "$0")")/s341_chat_loading_probe.dart
tree=$(cd "$1" && pwd) || exit 1
cd "$tree/ruddr_server" || exit 1
copy=$PWD/tool/probes/s341_chat_loading_probe.dart
if [ "$(readlink -f "$probe")" != "$(readlink -f "$copy")" ]; then
  mkdir -p tool/probes && cp "$probe" "$copy" || exit 1
  # A tree from before S301 keeps no rows' reads: the probe's lines that
  # keep them go.
  if [ ! -f lib/src/chats/row_reads.dart ]; then
    sed -i '/\/\/ S341: kept reads {$/,/\/\/ S341: kept reads }$/d; /\/\/ S341: kept reads$/d' "$copy"
    echo "S341 this tree keeps no rows' reads"
  fi
fi
log=$(mktemp -p "${GUARD_TMP_ROOT:-/tmp}" s341log.XXXXXX)
MAX_QUIET_SECONDS=3000 GUARD_PROFILE=${PROFILE:-small} MAX_CPUS=${MAX_CPUS:-2} \
  timeout 5400 ../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh "$log" \
  dart test --reporter expanded tool/probes/s341_chat_loading_probe.dart > "$log.out" 2>&1
code=$?
grep -h "^S341 \|GUARD:.*kill\|GUARD SUMMARY\|All tests passed\|Some tests failed\|TimeoutException" "$log" "$log.out" | cut -c1-400
echo "exit $code"
rm -f "$log" "$log.out" "$log.mem.tsv" ruddr_test.db ruddr_test.db-wal ruddr_test.db-shm
exit "$code"
