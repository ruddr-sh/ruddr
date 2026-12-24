#!/bin/sh
# Gives the hc Ruddr is tested with (S602), the version config/hc.txt
# names, for this machine, in <folder>, and prints the path of its hc: for
# GitHub's runners (tool/ci/runner.sh) and for a test's scratch folder
# here, as
#
#   HC_BIN=$(tool/hc_fetch.sh /dev/shm/ruddr-hc) dart test -P hc
#
#   hc_fetch.sh <folder>
#   hc_fetch.sh <folder> <version> <sha256>
#
# With <version> and <sha256>, it gives that one instead, its archive for
# this machine checked against <sha256>: an older one, as a test of hc's
# update starts from. The archive comes from hc's releases
# (releases.herdr.dev) and is checked against its sum before it's
# unpacked: one that doesn't match, or a download cut midway, is
# deleted, and nothing is given. A folder whose hc already is that
# version is left as it is, with nothing fetched. It writes in <folder>
# alone, never where your own hc is.
set -eu

fail() {
  printf 'hc_fetch.sh: %s\n' "$1" >&2
  exit 1
}

case $# in
  1 | 3) ;;
  *)
    printf '%s\n' "usage: hc_fetch.sh <folder> [<version> <sha256>]" >&2
    exit 2
    ;;
esac
folder=$1
here=$(cd "$(dirname "$0")/.." && pwd)
file="$here/config/hc.txt"

case $(uname -s) in
  Linux) os=linux ;;
  Darwin) os=macos ;;
  *) fail "no hc release for $(uname -s): it gives hc on Linux and macOS" ;;
esac
case $(uname -m) in
  x86_64 | amd64) arch=x86_64 ;;
  aarch64 | arm64) arch=aarch64 ;;
  *) fail "no hc release for $(uname -m)" ;;
esac
target="$os-$arch"

if [ $# -eq 3 ]; then
  version=$2
  sum=$3
  from="the sum given"
else
  [ -f "$file" ] || fail "no $file"
  version=$(awk '$1 == "version" { print $2 }' "$file")
  sum=$(awk -v target="$target" '$1 == target { print $2 }' "$file")
  [ -n "$version" ] || fail "$file names no version"
  [ -n "$sum" ] || fail "$file names no sum for $target"
  from="config/hc.txt's sha256"
fi

hc="$folder/hc"
if [ -x "$hc" ] && [ "$("$hc" --version 2> /dev/null)" = "hc $version" ]; then
  printf '%s\n' "$hc"
  exit 0
fi

mkdir -p "$folder"
archive="$folder/herdr-core-$target.tar.gz"
if ! curl -fsSL -o "$archive" \
  "https://releases.herdr.dev/core/$version/herdr-core-$target.tar.gz"; then
  rm -f "$archive"
  fail "downloading hc $version for $target failed: nothing given"
fi
got=$( (sha256sum "$archive" 2> /dev/null || shasum -a 256 "$archive") |
  cut -d' ' -f1)
if [ "$got" != "$sum" ]; then
  rm -f "$archive"
  fail "the download of hc $version for $target doesn't match $from: nothing given"
fi
tar -xzf "$archive" -C "$folder"
rm -f "$archive"
ln -sf herdr-core "$hc"
[ "$("$hc" --version 2> /dev/null)" = "hc $version" ] ||
  fail "$hc doesn't say it's hc $version"
printf '%s\n' "$hc"
