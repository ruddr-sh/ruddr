#!/bin/sh
# Builds iroh's library for this machine, which Anywhere's endpoint loads
# (S479; anywhere.md, The binding), from the source ruddr_server's lock
# pins, with `dart run iroh_quic:build`, which needs cargo. Once for each
# version: one built already stays as it is.
#
#   ruddr_server/tool/build_iroh.sh          builds it, and prints its path
#   ruddr_server/tool/build_iroh.sh --path   prints where it goes, and
#                                            builds nothing
#
# It goes into a folder of Ruddr's own in your caches,
# ruddr/iroh/<version>/<target>/, which this script alone writes. iroh_quic
# keeps what its `build` made and what its `setup` downloaded in one place,
# under one name, so a library there doesn't say which it is. build_bundle.sh
# and the tests take it from here, so a bundle never carries a download.
#
# DART names another command to run, for tests.
set -eu

source_dir=$(cd "$(dirname "$0")/.." && pwd)
dart=${DART:-dart}

fail() {
  printf 'build_iroh.sh: %s.\n' "$1" >&2
  exit 1
}

case $#:${1:-} in
  0: | 1:--path) ;;
  *)
    echo "usage: build_iroh.sh [--path]" >&2
    exit 2
    ;;
esac

version=$(awk '
  /^  iroh_quic:$/ { found = 1; next }
  found && /^  [^ ]/ { exit }
  found && /^    version: / { gsub(/"/, "", $2); print $2; exit }
' "$source_dir/pubspec.lock")
[ -n "$version" ] || fail "ruddr_server's lock pins no iroh_quic"
machine=$(uname -s)-$(uname -m)
case $machine in
  Linux-x86_64) target=x86_64-unknown-linux-gnu ;;
  Linux-aarch64) target=aarch64-unknown-linux-gnu ;;
  Darwin-arm64) target=aarch64-apple-darwin ;;
  Darwin-x86_64) target=x86_64-apple-darwin ;;
  *) fail "iroh_quic builds no library for $machine" ;;
esac
case $machine in
  Darwin-*) caches=$HOME/Library/Caches file=libirohdart_ffi.dylib ;;
  *) caches=${XDG_CACHE_HOME:-$HOME/.cache} file=libirohdart_ffi.so ;;
esac
folder=$caches/ruddr/iroh/$version/$target
library=$folder/$file

if [ $# -eq 0 ] && [ ! -f "$library" ]; then
  # iroh_quic:build leaves it in the cache this names, a scratch one of its
  # own, from which it moves into place whole.
  mkdir -p "$folder"
  part=$(mktemp -d "$folder/part.XXXXXX")
  trap 'rm -rf "$part"' EXIT
  trap 'exit 1' HUP INT TERM
  (cd "$source_dir" &&
    IROHDART_CACHE_DIR=$part "$dart" run iroh_quic:build) >&2 ||
    fail "the build failed"
  built=$part/iroh_quic/v$version/$target/$file
  [ -f "$built" ] || fail "the build left no library at $built"
  mv "$built" "$library"
fi
printf '%s\n' "$library"
