#!/usr/bin/env bash
# The project's own check, which every change runs before its parts' (S399;
# team.yaml's projects: ruddr: check): the pending changelog entries are
# valid.
set -euo pipefail
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh tool
dart run tool/changelog.dart check
