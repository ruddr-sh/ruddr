#!/usr/bin/env bash
# Windows' package for a release (S586): what release.yml's job runs on
# GitHub's Windows, in Git's bash, once ruddr_flutter/server holds the
# server that the same run's Linux job built, so both carry the very one.
#
#   tool/ci/release_windows.sh <folder>
#
# <folder>, new, gets Ruddr.msix, which ruddr_flutter/windows/package.sh
# makes, of the release that RUDDR_RELEASE names, else of CHANGELOG.md's
# version. Its identity is Partner Center's, in the RUDDR_STORE_ variables
# that script names, else a test's. A version that starts with 0 takes the
# test's whatever they hold: the Store takes none.
set -euo pipefail

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: release_windows.sh <folder>" >&2
  exit 2
fi
folder=$1
root=$(cd "$(dirname "$0")/../.." && pwd)

# An install's, 1.1.0-14, goes by the release it counts towards: Windows
# takes numbers alone.
version=${RUDDR_RELEASE:-$(sed -n \
  '/^## [0-9]/{s/^## \([0-9.]*\).*/\1/p;q;}' "$root/CHANGELOG.md")}
case $version in
  0.*)
    unset RUDDR_STORE_NAME RUDDR_STORE_PUBLISHER RUDDR_STORE_PUBLISHER_NAME
    ;;
esac
"$root/ruddr_flutter/windows/package.sh" "$folder" "$version"
