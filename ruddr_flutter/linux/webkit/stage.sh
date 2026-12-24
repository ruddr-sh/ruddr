#!/usr/bin/env bash
# Stages the WebKit the Linux app carries (A485), for the builds of it that
# follow, in ruddr_flutter/webkit/, which git ignores:
#
#   ruddr_flutter/linux/webkit/stage.sh <webkit-dev.tar.xz>
#
#   dev/       build.sh's build, which the app's web view is built against
#   carried/   what goes beside the app (gather.sh)
#
# It takes the place of what an earlier one staged. It runs in Ubuntu 22.04,
# with what gather.sh needs. With nothing staged, a build carries no WebKit,
# and its pages open in the browser.
set -euo pipefail

if [ $# -ne 1 ] || [ ! -f "$1" ]; then
  echo "usage: stage.sh <webkit-dev.tar.xz>" >&2
  exit 2
fi
here=$(cd "$(dirname "$0")" && pwd)
staged=$(cd "$here/../.." && pwd)/webkit
rm -rf "$staged"
mkdir -p "$staged/dev" "$staged/carried"
tar -xJf "$1" -C "$staged/dev" --strip-components=1
"$here/gather.sh" "$staged/dev" "$staged/carried"
