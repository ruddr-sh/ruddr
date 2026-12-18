#!/usr/bin/env bash
# The analysis and the format check of each part named, app or server, and
# what its tests read by path outside its paths (S466;
# ruddr_server/tool/ci_parts.dart), once for all their test jobs (S399;
# S366 §4), as their checks in team.yaml run them before their tests; or,
# for units, what its tests read alone.
#
#   tool/ci/analysis.sh app server
#   tool/ci/analysis.sh units
set -euo pipefail
cd "$(dirname "$0")/../.."
for part in "$@"; do
  case $part in
    app)
      tool/ci/fetch.sh ruddr_client ruddr_server ruddr_flutter
      (cd ruddr_flutter && flutter analyze &&
        dart format --output=none --set-exit-if-changed lib test)
      (cd ruddr_server && dart run tool/ci_parts.dart reads app)
      ;;
    server)
      tool/ci/fetch.sh ruddr_client ruddr_server
      (cd ruddr_server && dart analyze &&
        dart format --output=none --set-exit-if-changed lib test &&
        dart run tool/ci_parts.dart reads server)
      ;;
    units)
      tool/ci/fetch.sh ruddr_client ruddr_server
      (cd ruddr_server && dart run tool/ci_parts.dart reads units)
      ;;
    *)
      echo "analysis.sh: no part $part: app, server or units" >&2
      exit 64
      ;;
  esac
done
