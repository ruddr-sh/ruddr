#!/usr/bin/env bash
# The analysis and the format check of each part named, app or server, once
# for all their test jobs (S399; S366 §4), as their checks in team.yaml run
# them before their tests.
#
#   tool/ci/analysis.sh app server
set -euo pipefail
cd "$(dirname "$0")/../.."
for part in "$@"; do
  case $part in
    app)
      tool/ci/fetch.sh ruddr_client ruddr_flutter
      (cd ruddr_flutter && flutter analyze &&
        dart format --output=none --set-exit-if-changed lib test)
      ;;
    server)
      tool/ci/fetch.sh ruddr_client ruddr_server
      (cd ruddr_server && dart analyze &&
        dart format --output=none --set-exit-if-changed lib test)
      ;;
    *)
      echo "analysis.sh: no part $part: app or server" >&2
      exit 64
      ;;
  esac
done
