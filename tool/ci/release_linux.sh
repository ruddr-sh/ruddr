#!/usr/bin/env bash
# Linux's app for a release, and the server it carries, which Windows'
# package carries too (S586): what release.yml's job runs, as root in a
# container of Ubuntu 22.04, the oldest Linux Ruddr runs on, so that both
# are built on its C library.
#
#   tool/ci/release_linux.sh <folder> <webkit-dev.tar.xz>
#
# <folder> gets Ruddr-linux-x64.tar.gz, which carries the WebKit that
# ruddr_flutter/linux/webkit/build.sh built (A485), and ruddr_flutter/server
# the server, as ruddr_flutter/tool/stage_server.sh stages it, both of the
# release that RUDDR_RELEASE names, when it does. It installs what they're
# built with, so it runs in a container alone. flutter and dart are on PATH
# already.
set -euo pipefail

. /etc/os-release
if [ "$ID $VERSION_ID $(id -u)" != 'ubuntu 22.04 0' ]; then
  echo "release_linux.sh: it runs as root in a container of Ubuntu 22.04, and this is $PRETTY_NAME" >&2
  exit 64
fi
out=$(realpath -m "$1")
webkit=$(realpath "$2")
cd "$(dirname "$0")/../.."

echo "== What they're built with"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends ca-certificates clang cmake \
  curl git libgtk-3-dev libsecret-1-dev libsoup-3.0-dev ninja-build \
  patchelf pkg-config xz-utils > /dev/null
xargs apt-get install -y -qq --no-install-recommends \
  < ruddr_flutter/linux/webkit/carried.txt > /dev/null
curl -fsSL https://sh.rustup.rs | sh -s -- -y --quiet --profile minimal
export PATH="$HOME/.cargo/bin:$PATH"
tool/ci/fetch.sh ruddr_client ruddr_server ruddr_flutter tool

echo "== The server"
ruddr_server/tool/build_iroh.sh
ruddr_flutter/tool/stage_server.sh

echo "== The WebKit it carries"
ruddr_flutter/linux/webkit/stage.sh "$webkit"

echo "== The app"
ruddr_flutter/linux/release.sh "$out"
