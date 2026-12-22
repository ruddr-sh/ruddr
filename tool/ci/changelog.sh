#!/usr/bin/env bash
# The project's own check, which every change runs before its parts' (S399;
# team.yaml's projects: ruddr: check): the pending changelog entries are
# valid, and the open paths name none of the private words (S441, A300;
# go-to-market/p1 A), kept in a file outside what goes public, its path from
# the repository's root or whole:
#
#   tool/ci/changelog.sh --words <file>
#
# With no file named, as on GitHub, it checks no words and says so
# (tool/open_check.dart).
set -euo pipefail
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh tool
dart run tool/changelog.dart check
dart run tool/open_check.dart "$@"
