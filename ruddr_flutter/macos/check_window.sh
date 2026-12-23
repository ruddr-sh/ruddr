#!/bin/sh
# A404's check of the window in a real one (platform.md, *A Mac's window*):
# what no test sees, as macOS's own clicks, drags, double clicks, lights,
# full screen, Dock and ⌘Q meet the app. A run by hand on a Mac nobody
# sits at, such as GitHub's macOS runner:
#
#   ruddr_flutter/macos/check_window.sh <folder>
#
# It moves the pointer, clicks and shows the app, so it runs only where CI
# is set, as it is on that runner, and never on your own Mac.
#
# It builds the app of integration_test/mac_window.dart, the app itself on
# made-up chats and a page, in Debug, and drives it with check_window.swift.
# It needs flutter and pod on PATH and, for the shell it runs in, macOS's
# leave to post clicks and to picture the screen, which GitHub's runners
# give theirs.
#
# <folder>, new or empty, gets build.log, the app's words in app.log, and a picture
# of the screen after each step. Each step prints what it saw, `ok` or `NO`
# before it; it exits 1 when one was NO. The screen has its largest size
# meanwhile. Then try_head.swift says how the lights stand after full screen
# by each way a window can keep its toolbar through it, which fails nothing.
set -eu

macos=$(cd "$(dirname "$0")" && pwd)
app_root=$(dirname "$macos")

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: check_window.sh <folder>" >&2
  exit 2
fi
if [ -z "${CI:-}" ]; then
  echo "check_window.sh: it takes the pointer and the screen, so it runs only where CI is set; nothing started." >&2
  exit 1
fi
mkdir -p "$1"
if [ -n "$(ls -A "$1")" ]; then
  echo "check_window.sh: $1 has something in it already; nothing started." >&2
  exit 1
fi
folder=$(cd "$1" && pwd)

sw_vers
echo "== build"
cd "$app_root"
if ! FLUTTER_XCODE_ARCHS=$(uname -m) flutter build macos --debug \
  -t integration_test/mac_window.dart > "$folder/build.log" 2>&1; then
  tail -40 "$folder/build.log" >&2
  exit 1
fi
for each in check_window try_head; do
  swiftc -swift-version 5 -O "$macos/$each.swift" -o "build/$each"
done

failed=0
build/check_window build/macos/Build/Products/Debug/Ruddr.app "$folder" || failed=1
echo "== the ways through full screen"
build/try_head "$folder" || echo "try_head ended with $?"
exit $failed
