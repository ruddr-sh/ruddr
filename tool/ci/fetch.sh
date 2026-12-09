#!/usr/bin/env bash
# Fetches the packages of each package folder named, from the repository's
# root (S399): from the cache first, as the lands' checks do, else online,
# as a runner does once its cache misses. The app's with Flutter, any
# other's with Dart.
#
#   tool/ci/fetch.sh ruddr_client ruddr_server
set -euo pipefail
cd "$(dirname "$0")/../.."
for package in "$@"; do
  case $package in
    ruddr_flutter) pub="flutter pub" ;;
    *) pub="dart pub" ;;
  esac
  (
    cd "$package"
    $pub get --offline > /dev/null 2>&1 || $pub get > /dev/null
  )
done
