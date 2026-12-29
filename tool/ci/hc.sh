#!/usr/bin/env bash
# The server's tests tagged `hc`, job <shard> of <total> (S639), wherever
# they are in ruddr_server/test, dealt whole files by dart test: each starts
# a core of its own on the runner's hc, the version Ruddr is tested with
# (config/hc.txt), and every other run skips them, but for the nightly's of
# those tagged `suite` too, which run the contract suite again and are left
# out here (tool/ci/nightly.sh). A change to the server's part starts its
# one job.
#
#   tool/ci/hc.sh 1 1
#   tool/ci/hc.sh 1 1 test/chats/a_test.dart
#
# Files given after its job, as a job's run again gives those whose tests
# failed (S619), or a member's try those it asks for (S704), are its files in
# place of them all.
#
# It's the server's job with those tests in place of its own (S796;
# tool/ci/server.sh --hc), so what's said there holds here: its jobs, its
# report, the programs handed over to it, and what it says as it ends.
set -euo pipefail
exec "$(dirname "$0")/server.sh" --hc "$@"
