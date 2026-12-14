#!/usr/bin/env bash
# The project's own check, which every change runs before its parts' (S399;
# team.yaml's projects: ruddr: check): the pending changelog entries are
# valid, and the open paths name none of open_check.words (S441, A300;
# go-to-market/p1 A).
set -euo pipefail
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh tool
dart run tool/changelog.dart check
dart run tool/open_check.dart
