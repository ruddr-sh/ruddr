# The body of a part's script whose tests one dart test runs, client.sh's and
# tool.sh's, which source it with their `package` and `tests`, and in `fetch`
# the packages those take: job <shard> of <total> (S399; team.yaml), dealt
# whole files by dart test, round-robin by sorted path. Its one job runs them
# all; what the part checks before them is analysis.sh's.
#
#   tool/ci/client.sh 1 1
#   tool/ci/client.sh 1 1 test/cli/a_test.dart
#
# Files given after its job, as a job's run again gives those whose tests
# failed (S619), are its files in place of them all.
#
# Its jobs are RUDDR_TEST_JOBS, 2 unless set, a runner's cores. With
# RUDDR_TESTS_REPORT, its json report goes there, and its tests run without
# it.
shard=$1
total=$2
shift 2
report=()
if [ -n "${RUDDR_TESTS_REPORT:-}" ]; then
  report=(--file-reporter "json:$RUDDR_TESTS_REPORT")
fi
unset RUDDR_TESTS_REPORT
cd "$(dirname "$0")/../.."
# shellcheck disable=SC2086 # each package a word
tool/ci/fetch.sh $fetch
cd "$package"
files=("$@")
if [ "$#" = 0 ]; then
  # shellcheck disable=SC2206 # each folder a word
  files=($tests)
fi
# Told as server.sh tells its own, whose words say why (S754).
dart --max-polymorphic-checks=1 test -j "${RUDDR_TEST_JOBS:-2}" \
  --total-shards "$total" --shard-index "$((shard - 1))" --shard-by-suite \
  "${report[@]}" "${files[@]}"
