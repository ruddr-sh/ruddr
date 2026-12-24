#!/bin/sh
# A405's check of a Mac's own notifications (platform.md, *A Mac's window*):
# what no test sees, as macOS asks whether Ruddr may notify, shows a call's
# banner, and gives the app your click on it. A run by hand on a Mac nobody
# sits at, such as GitHub's macOS runner:
#
#   ruddr_flutter/macos/check_calls.sh <folder>
#
# It shows notifications, moves the pointer and clicks, so it runs only where
# CI is set, as it is on that runner, and never on your own Mac. macOS asks
# an app once: a second run there needs a Mac that never saw this one.
#
# It builds the app of integration_test/system_calls.dart, the app itself on
# made-up chats, in Debug, and drives it with check_calls.swift. It needs
# flutter and pod on PATH and, for the shell it runs in, macOS's leave to
# post clicks and to picture the screen, which GitHub's runners give theirs.
#
# GitHub's image keeps Notification Center off, and macOS asks and shows
# nothing without it (actions/runner-images, configure-system.sh), so it
# turns it on first.
#
# <folder>, new or empty, gets build.log, the app's words in app.log, a
# picture of the screen after each step, what Notification Center showed, and
# macOS's own words on notifications in macos.log. Each step prints what it
# saw, `ok` or `NO` before it; it exits 1 when one was NO.
set -eu

macos=$(cd "$(dirname "$0")" && pwd)
app_root=$(dirname "$macos")

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: check_calls.sh <folder>" >&2
  exit 2
fi
if [ -z "${CI:-}" ]; then
  echo "check_calls.sh: it shows notifications and takes the pointer, so it runs only where CI is set; nothing started." >&2
  exit 1
fi
mkdir -p "$1"
if [ -n "$(ls -A "$1")" ]; then
  echo "check_calls.sh: $1 has something in it already; nothing started." >&2
  exit 1
fi
folder=$(cd "$1" && pwd)

sw_vers
echo "== Notification Center"
center=com.apple.notificationcenterui
launchctl enable "gui/$(id -u)/$center.agent"
# One that runs already is refused here; the driver says whether it runs.
launchctl bootstrap "gui/$(id -u)" "/System/Library/LaunchAgents/$center.plist" || true
echo "== build"
cd "$app_root"
if ! FLUTTER_XCODE_ARCHS=$(uname -m) flutter build macos --debug \
  -t integration_test/system_calls.dart > "$folder/build.log" 2>&1; then
  tail -40 "$folder/build.log" >&2
  exit 1
fi
# Swift takes a program's steps from main.swift alone.
mkdir -p build/check_calls.src
cp "$macos/check_calls.swift" build/check_calls.src/main.swift
swiftc -swift-version 5 -O "$macos/drive.swift" build/check_calls.src/main.swift -o build/check_calls

began=$(date '+%Y-%m-%d %H:%M:%S')
status=0
build/check_calls build/macos/Build/Products/Debug/Ruddr.app "$folder" || status=$?
sudo log show --start "$began" --info --style compact --predicate \
  'subsystem ==[c] "com.apple.usernotifications" OR process == "usernoted"' \
  > "$folder/macos.log" 2>&1 || true
exit "$status"
