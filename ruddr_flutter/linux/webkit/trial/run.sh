#!/usr/bin/env bash
# try.sh's part on each system: opens the example on the page beside this
# script, then on a site, on a screen in memory of its own.
#
#   run.sh <the example's folder> <folder>
#
# <folder> gets said.txt, a line for each thing looked at; what the app said,
# in page.log and site.log; and the screen as each stood, in page.xwd and
# site.xwd, for picture.py.
set -uo pipefail

app=$1 folder=$2
page=$(cd "$(dirname "$0")" && pwd)/page.html
webkit=$app/lib/webkit
mkdir -p "$folder"
say() { echo "$1: $2" | tee -a "$folder/said.txt"; }

# A library that isn't there, or a version of one that the system's lacks.
missing=$(find "$app" -type f \( -name '*.so*' -o -name 'WPE*Process' \
  -o -name '*_example' \) -exec ldd {} \; 2>&1 \
  | sed -nE "s/.*version \`([^']+)' not found.*/\1/p; s/^[[:space:]]*([^ ]+) => not found.*/\1/p" \
  | sort -Vu | paste -sd ' ')
[ -z "$missing" ] && say libraries 'all found' || say libraries "lacks $missing"

screen=$(mktemp -d)
XDG_RUNTIME_DIR=$(mktemp -d)
export XDG_RUNTIME_DIR GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1
unset WAYLAND_DISPLAY
# Where each part of WebKit is, since it was built for another folder.
export WEBKIT_EXEC_PATH=$webkit WEBKIT_INJECTED_BUNDLE_PATH=$webkit
export GIO_EXTRA_MODULES=$webkit/gio

mkfifo "$screen/number"
Xvfb -displayfd 3 -screen 0 1280x800x24 -fbdir "$screen" \
  3> "$screen/number" 2> "$folder/xvfb.log" &
xvfb=$!
read -r number < "$screen/number"
export DISPLAY=:$number

# Opens the app on an address, until it says what came of it, ends, or 30 s
# pass, and pictures the screen. `came` is what came of it.
open() {
  local name=$1 address=$2 opened
  dbus-run-session -- "$app/flutter_inappwebview_linux_example" "$address" \
    > "$folder/$name.log" 2>&1 &
  opened=$!
  for _ in $(seq 300); do
    grep -q '^TRIAL ' "$folder/$name.log" && break
    kill -0 "$opened" 2> /dev/null || break
    sleep 0.1
  done
  # The page's last frame comes after its load.
  sleep 2
  cp "$screen/Xvfb_screen0" "$folder/$name.xwd"
  came=$(sed -n 's/^TRIAL //p' "$folder/$name.log" | head -n 1)
  sandbox=$(sandboxed)
  if kill -0 "$opened" 2> /dev/null; then
    pkill -P "$opened"
    wait "$opened"
  else
    wait "$opened"
    came="the app ended, exit $?: $(grep -E 'ERROR|bwrap|not found' "$folder/$name.log" | tail -n 1)"
  fi
}

# Whether the page's process runs in a user namespace of its own, under
# seccomp, as WebKit's sandbox has it.
sandboxed() {
  local process
  for process in /proc/[0-9]*; do
    [ "$(readlink "$process/exe" 2> /dev/null)" = "$webkit/WPEWebProcess" ] || continue
    if [ "$(readlink "$process/ns/user")" != "$(readlink /proc/self/ns/user)" ] \
      && grep -q '^Seccomp:[[:space:]]*2' "$process/status"; then
      echo on
    else
      echo off
    fi
    return
  done
  echo "no page's process"
}

open page "file://$page"
if [[ $came == loaded*'script ran 2-4-6'* ]]; then
  say page "drew, ${came##* · }"
else
  say page "didn't draw: ${came:-nothing within 30 s}"
fi
say sandbox "$sandbox"

open site https://example.com/
if [[ $came == loaded*'Example Domain'* ]]; then
  say site "opened, ${came##* · }"
else
  say site "didn't open: ${came:-nothing within 30 s}"
fi

kill "$xvfb"
