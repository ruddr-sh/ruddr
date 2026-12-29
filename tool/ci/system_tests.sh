#!/usr/bin/env bash
# Runs the test files that run on this system alone, macos or windows, as
# their @TestOn says, on a machine of it (S842): what no land's check and no
# night's tests run, as those are on Linux. Each night's rehearsal of a
# release runs them, on its Mac and its Windows
# (.github/workflows/release.yml), which ruddr_server/tool/ci_taken.dart
# reads: a test file of a system named in no such line fails its part's check.
#
#   tool/ci/system_tests.sh macos
#   tool/ci/system_tests.sh windows
#
# It takes flutter and dart on PATH, and the packages of what it runs. It
# fails when a file fails or runs no test, and when no file is of the system.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
# The tool's own packages, with none of the server's build hooks.
(
  cd ruddr_server
  dart pub get --offline > /dev/null 2>&1 || dart pub get > /dev/null
)
files=$(cd ruddr_server && dart --packages=.dart_tool/package_config.json \
  tool/ci_taken.dart "$1")
if [ -z "$files" ]; then
  echo "system_tests.sh: no test file runs on $1 alone" >&2
  exit 64
fi
status=0
# One at a time, as a Mac's bash, 3.2, has no mapfile.
while read -r file; do
  cd "$root/${file%%/*}"
  case $file in
    ruddr_flutter/*) flutter test "${file#*/}" < /dev/null || status=1 ;;
    *) dart test "${file#*/}" < /dev/null || status=1 ;;
  esac
done <<< "$files"
exit "$status"
