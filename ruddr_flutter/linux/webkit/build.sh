#!/usr/bin/env bash
# Builds the WPE WebKit that Ruddr's app on Linux carries, which draws its
# pages and sites (platform.md, How people get it). It takes 1.5 hours or more on
# GitHub's runner, so the release keeps what it made for as long as nothing it's
# made from changes (.github/workflows/release.yml), and try.sh runs it when
# it's given none.
#
#   ruddr_flutter/linux/webkit/build.sh <folder>
#
# <folder>, new or empty, gets:
#
#   webkit-dev.tar.xz   the build: its headers and library, which the app is
#                       built against, its programs, and the licences of what
#                       it's compiled from
#   report.md           its version and how long it took
#   build.log           what the build said
#
# It builds in Ubuntu 22.04's container, the oldest Linux Ruddr runs on, so
# that every later one has a C library new enough for it. It needs podman,
# 10 GB of disk, and up to 4 GB of memory for each of JOBS, which are as many
# as the machine's CPUs unless you say. The compiler stops after MINUTES, 285
# unless you say, so that a job of 330 still hands its log over.
#
# It works in a new temporary folder, which it names and leaves there.
set -euo pipefail

version=2.54.5
sha256=f9b8bad19d2873a5a433b2d69877319ad1d910cb10fce7d35e2ae8ac42f6f77c

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: build.sh <folder>" >&2
  exit 2
fi
if [ "$(uname -sm)" != 'Linux x86_64' ]; then
  echo "build.sh: it builds for x64, on Linux on x64; nothing started." >&2
  exit 1
fi
for tool in podman curl patch; do
  if ! command -v "$tool" > /dev/null; then
    echo "build.sh: it needs $tool on PATH; nothing started." >&2
    exit 1
  fi
done
mkdir -p "$1"
if [ -n "$(ls -A "$1")" ]; then
  echo "build.sh: $1 has something in it already; nothing started." >&2
  exit 1
fi
folder=$(cd "$1" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
echo "Working in $work"

curl -fsSL --retry 5 -o "$work/webkit.tar.xz" \
  "https://wpewebkit.org/releases/wpewebkit-$version.tar.xz"
echo "$sha256  $work/webkit.tar.xz" | sha256sum --check --quiet
tar -xJf "$work/webkit.tar.xz" -C "$work"
for change in "$here"/*.patch; do
  patch -d "$work/wpewebkit-$version" -p1 < "$change"
done

podman build -t ruddr-webkit-build -f "$here/Containerfile" "$here" \
  > "$folder/build.log" 2>&1

{
  echo "# WPE WebKit $version, built on Ubuntu 22.04"
  echo
  echo "- **Built on** $(nproc) CPUs of $(sed -n 's/^model name.*: //p' /proc/cpuinfo | head -n 1), with $(awk '/^MemTotal/ {printf "%.0f", $2 / 1e6}' /proc/meminfo) GB of memory."
} > "$folder/report.md"

# In the caller's own cgroup, so that what holds the caller holds the
# compiler too; and with no network, so that nothing comes in but WebKit's
# source and Ubuntu's packages.
echo "Building; $folder/build.log says how far it is."
mkdir "$work/build" "$work/out"
if ! podman run --rm --cgroups=disabled --network none \
  -e JOBS="${JOBS:-$(nproc)}" -e MINUTES="${MINUTES:-285}" \
  -v "$work/wpewebkit-$version:/src:ro" -v "$work/build:/build" \
  -v "$work/out:/out" -v "$folder:/folder" -v "$here:/webkit:ro" \
  ruddr-webkit-build bash /webkit/build_in.sh "$version" \
  >> "$folder/build.log" 2>&1; then
  echo "build.sh: the build failed; what its log says:" >&2
  grep -E '^FAILED|error:' "$folder/build.log" | head -n 40 >&2 || true
  tail -n 5 "$folder/build.log" >&2
  exit 1
fi
