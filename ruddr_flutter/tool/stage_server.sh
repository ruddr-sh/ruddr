#!/bin/sh
# Stages the server the Linux and Windows apps carry (S282; platform.md, The
# app sets up its own server at its first start), for their builds' install
# step (tool/carry_server.cmake, which linux/CMakeLists.txt and
# windows/CMakeLists.txt include) to copy beside the app's executable, in
# server/:
#
#   ruddr.tar.gz  the server's bundle, as ruddr_server/tool/build_bundle.sh
#                 archives it from this checkout
#   install.sh    the install.sh the archive holds, which the Linux app's
#                 first start runs in place, with the archive; the Windows
#                 app gives WSL the archive alone, whose own runs there
#   NOTICES       the archive's: the copyright and licence of all it holds,
#                 which the app lists with its own (S584)
#   changes.json  the archive's config/changes.json: its build and its
#                 number, which the app compares with its server's; none for
#                 a checkout that isn't a repository of its own
#
#   ruddr_flutter/tool/stage_server.sh          stages it
#   ruddr_flutter/tool/stage_server.sh --none   takes it away
#
# It goes in ruddr_flutter/server/, which git doesn't list, built beside it
# as server.part/ and moved into place whole. A Debug build carries no
# server, nor does one with nothing staged, and an app that carries none
# sets none up. Run it in Linux or WSL, where the server's bundle builds:
# DART names the Dart to build with, and RUDDR_RELEASE the release it's for,
# as build_bundle.sh takes both, and STAGE_DIR another folder to stage in,
# for tests.
set -eu

app=$(cd "$(dirname "$0")/.." && pwd)
repo=$(dirname "$app")
staged=${STAGE_DIR:-$app/server}
work=$staged.part

case $# in
  0) ;;
  1)
    if [ "$1" != --none ]; then
      echo "usage: stage_server.sh [--none]" >&2
      exit 2
    fi
    rm -rf "$staged" "$work"
    exit 0
    ;;
  *)
    echo "usage: stage_server.sh [--none]" >&2
    exit 2
    ;;
esac

# Gives up: drops what was built, leaves what was staged before.
fail() {
  rm -rf "$work"
  printf 'stage_server.sh: %s; nothing was staged.\n' "$1" >&2
  exit 1
}

rm -rf "$work"
mkdir -p "$work" || fail "making $work failed"
"$repo/ruddr_server/tool/build_bundle.sh" "$work/ruddr.tar.gz" ||
  fail "building the server's bundle failed"
for file in install.sh NOTICES; do
  tar -xzf "$work/ruddr.tar.gz" -C "$work" "ruddr/$file" ||
    fail "the archive holds no $file"
  mv "$work/ruddr/$file" "$work/$file" || fail "moving $file failed"
done
if tar -tzf "$work/ruddr.tar.gz" ruddr/config/changes.json > /dev/null 2>&1; then
  tar -xzf "$work/ruddr.tar.gz" -C "$work" ruddr/config/changes.json ||
    fail "taking config/changes.json from the archive failed"
  mv "$work/ruddr/config/changes.json" "$work/changes.json" ||
    fail "moving changes.json failed"
fi
rm -rf "$work/ruddr"
rm -rf "$staged"
mv "$work" "$staged" || fail "moving it to $staged failed"
printf '%s\n' "The apps' builds carry the server staged in $staged"
