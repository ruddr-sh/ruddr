#!/usr/bin/env bash
# The generated part's check (S399; team.yaml): Serverpod's generator, from
# the server's own packages, gives the generated files as they are, and finds
# no migration to make after the newest (S769).
set -euo pipefail
cd "$(dirname "$0")/../.."
tool/ci/fetch.sh ruddr_client ruddr_server tool
dart run tool/generated_check.dart
