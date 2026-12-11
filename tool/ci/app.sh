#!/usr/bin/env bash
# The app's tests, job <shard> of <total> (S399; S366 §4): of the test files
# in the folders the app part's check runs (team.yaml), sorted by path, the
# <shard>th and every <total>th after it. flutter test deals no whole files
# (it has no --shard-by-suite), so each job is given its own.
#
#   tool/ci/app.sh 3 8
#
# Its jobs are RUDDR_TEST_JOBS, 2 unless set, a runner's cores.
set -euo pipefail
shard=$1
total=$2
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh ruddr_client ruddr_flutter
cd ruddr_flutter
# A folder or file of the check's that isn't there fails the job, rather
# than leaving its tests out.
found=$(
  find test/shell test/phone test/widgets test/model test/backend test/runner \
    test/fidelity test/theme -name '*_test.dart'
)
[ -f test/app_test.dart ] || {
  echo "app.sh: no test/app_test.dart" >&2
  exit 1
}
files=$(
  printf '%s\n' "$found" test/app_test.dart | LC_ALL=C sort |
    awk -v shard="$shard" -v total="$total" '(NR - shard) % total == 0'
)
echo "app.sh: job $shard of $total, $(echo "$files" | wc -l) files"
# shellcheck disable=SC2086 # a file a word: no test file's path has a space
flutter test --no-pub -j "${RUDDR_TEST_JOBS:-2}" $files
