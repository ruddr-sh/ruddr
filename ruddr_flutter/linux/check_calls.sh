#!/bin/sh
# A405's check of a Linux desktop's own notifications (platform.md, *Linux's
# own*): what no test sees, as GNOME shows a call, gives the app your click
# on it with the token that brings its window forward on Wayland, and takes
# it down once you answered. A run by hand on GitHub's ubuntu-latest:
#
#   ruddr_flutter/linux/check_calls.sh <folder>
#
# It runs only where CI is set, as it is on that runner, and never on a PC
# somebody sits at. GNOME runs with no screen, on a session bus and in XDG
# folders of its own, which go as it ends.
#
# It builds the app of integration_test/system_calls.dart, the app itself on
# made-up chats, in Debug, and drives it with check_calls.dart. It needs
# flutter on PATH, and installs what else the runner lacks: GNOME, and what
# a Linux app is built with.
#
# <folder>, new or empty, gets install.log, build.log, gnome.log, the app's
# words in app.log, and a picture of the screen after each step. Each step
# prints what it saw, `ok` or `NO` before it; it exits 1 when one was NO.
set -eu

linux=$(cd "$(dirname "$0")" && pwd)
app_root=$(dirname "$linux")

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: check_calls.sh <folder>" >&2
  exit 2
fi
if [ -z "${CI:-}" ]; then
  echo "check_calls.sh: it starts a desktop of its own, so it runs only where CI is set; nothing started." >&2
  exit 1
fi
for tool in flutter dart; do
  if ! command -v "$tool" > /dev/null; then
    echo "check_calls.sh: there's no $tool on PATH; nothing started." >&2
    exit 1
  fi
done
mkdir -p "$1"
if [ -n "$(ls -A "$1")" ]; then
  echo "check_calls.sh: $1 has something in it already; nothing started." >&2
  exit 1
fi
folder=$(cd "$1" && pwd)

echo "== what the runner lacks"
if ! { sudo apt-get update && sudo apt-get install -y --no-install-recommends \
  clang cmake ninja-build pkg-config libgtk-3-dev libsecret-1-dev \
  gnome-shell dbus-daemon; } > "$folder/install.log" 2>&1; then
  tail -40 "$folder/install.log" >&2
  exit 1
fi
gnome-shell --version
echo "== build"
cd "$app_root"
if ! flutter build linux --debug \
  -t integration_test/system_calls.dart > "$folder/build.log" 2>&1; then
  tail -40 "$folder/build.log" >&2
  exit 1
fi
bundle=$(dirname "$(find "$app_root/build/linux" -path '*/debug/bundle/data' -type d | head -1)")

# GNOME gives a click's token to an app it knows by its .desktop file alone
# (notificationDaemon.js's _emitActivationToken), as an installed one has.
home=$(mktemp -d)
trap 'rm -rf "$home"' EXIT
mkdir -m 700 "$home/runtime"
mkdir -p "$home/data/applications" "$home/config" "$home/cache"
id=$(sed -n 's/^set(APPLICATION_ID "\(.*\)")$/\1/p' linux/CMakeLists.txt)
printf '%s\n' '[Desktop Entry]' Type=Application Name=Ruddr "Exec=$bundle/ruddr" \
  "StartupWMClass=$id" > "$home/data/applications/$id.desktop"
status=0
env -u DISPLAY -u WAYLAND_DISPLAY XDG_RUNTIME_DIR="$home/runtime" \
  XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache" \
  XDG_CURRENT_DESKTOP=GNOME XDG_SESSION_TYPE=wayland LIBGL_ALWAYS_SOFTWARE=1 \
  dbus-run-session -- dart run linux/check_calls.dart "$bundle" "$folder" || status=$?
exit "$status"
