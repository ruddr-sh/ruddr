#!/usr/bin/env bash
# Writes test/account/fixtures/cloud_answers.json with
# make_cloud_answers.dart (S550), on the packages of the cloud's workspace,
# which is kept apart from the server:
#
#   test/account/support/make_cloud_answers.sh <cloud>
#
# <cloud> is the workspace's folder, once `dart pub get` has fetched its
# packages there.
set -euo pipefail
cloud=${1:-}
packages=$cloud/.dart_tool/package_config.json
if [ ! -f "$packages" ]; then
  echo "make_cloud_answers.sh: no packages in the cloud's folder," \
    "${cloud:-(none named)}: pass it, once dart pub get ran there" >&2
  exit 64
fi
packages=$(cd "$(dirname "$packages")" && pwd)/package_config.json
cd "$(dirname "$0")/../../.."
dart --packages="$packages" test/account/support/make_cloud_answers.dart
