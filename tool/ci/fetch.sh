#!/usr/bin/env bash
# Fetches the packages of each package folder named, from the repository's
# root (S399): from the cache first, as the lands' checks do, else online,
# as a runner does once its cache misses. The app's with Flutter, any
# other's with Dart, whose build hooks then run as a `dart run` would run
# them, and once more when they fail: what a hook downloads comes broken
# at times, as sqlite3's library came with another hash (L523), and its
# next run fetches it again. Their downloads stay in the package's
# .dart_tool, which the jobs keep by its lock (.github/actions/setup).
#
#   tool/ci/fetch.sh ruddr_client ruddr_server
set -euo pipefail
cd "$(dirname "$0")/../.."
# The package's build hooks, run by a program that does nothing.
hooks() {
  mkdir -p .dart_tool
  echo 'void main() {}' > .dart_tool/ci_hooks.dart
  dart run .dart_tool/ci_hooks.dart > /dev/null
}
for package in "$@"; do
  case $package in
    ruddr_flutter) pub="flutter pub" ;;
    *) pub="dart pub" ;;
  esac
  (
    cd "$package"
    $pub get --offline > /dev/null 2>&1 || $pub get > /dev/null
    if [ "$package" != ruddr_flutter ]; then
      hooks || {
        echo "fetch.sh: $package's build hooks failed, so they run once more" >&2
        hooks
      }
    fi
  )
done
