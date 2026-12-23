#!/usr/bin/env bash
# The wire part's check (S399; team.yaml): the wire both ways against the
# last release's and the newest install's, which it reads from the history,
# so the checkout holds all of it (fetch-depth: 0).
set -euo pipefail
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh ruddr_client ruddr_flutter tool
dart run tool/wire_check.dart
