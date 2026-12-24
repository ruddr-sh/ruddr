#!/usr/bin/env bash
# Builds the WPE WebKit that Ruddr's app on Linux would carry in its own
# folder, and tries it on six distributions, each in a container with no
# WebKit of its own. The app doesn't use it yet. By hand, or through the
# Look workflow (.github/workflows/look.yml), on ubuntu-24.04, given 330
# minutes:
#
#   ruddr_flutter/linux/webkit/build.sh <folder>
#
# <folder>, new or empty, gets:
#
#   webkit-<version>-dev.tar.xz   the build: its headers and library, which
#                                 the app is built against, and its programs
#   webkit-<version>.tar.xz       what the app carries (try.sh): WebKit, its
#                                 helper programs, and the libraries that a
#                                 desktop with GTK 3 may lack, without the
#                                 page its inspector opens
#   report.md                     its size, its time, and where it ran
#   build.log                     what the build said
#   systems/                      what each system said, and a picture of the
#                                 page it drew (try.sh)
#
# It builds in Ubuntu 22.04's container, the oldest of the six, so that each
# of the others has a C library new enough for it. It needs podman, flutter
# on PATH, 10 GB of disk, and up to 4 GB of memory for each of JOBS, which are
# as many as the machine's CPUs unless you say. The compiler stops after
# MINUTES, 285 unless you say, so that a run of 330 still hands its log over.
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
for tool in podman flutter curl patch python3; do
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

bash "$here/try.sh" "$folder"
