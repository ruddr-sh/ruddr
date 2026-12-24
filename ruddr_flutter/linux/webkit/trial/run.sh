#!/usr/bin/env bash
# try.sh's part on each system: opens the app of
# integration_test/linux_pages.dart, on a screen in memory of its own, and does
# what it asks for.
#
#   run.sh <the app's folder> <folder>
#
# <folder> gets said.txt, a line for each thing looked at; the app's own words,
# in app.log; and the screen as each stood, in <name>.xwd, for picture.py. The
# app keeps its pages' cookies in HOME. Where the app says the sandbox is
# refused, ALLOW, when given, is run for it with the app open.
set -uo pipefail

app=$(cd "$1" && pwd) folder=$2
mkdir -p "$folder"
say() { echo "$1: $2" | tee -a "$folder/said.txt"; }

# A library that isn't there, or a version of one that the system's lacks: the
# app's by its lib/, but for the one that draws with WebKit, which is loaded
# after it, and WebKit's by its own folder.
missing=$({
  find "$app/ruddr" "$app/lib" -type f ! -name libruddr_web_view.so \
    -exec env LD_LIBRARY_PATH="$app/lib" ldd {} +
  find "$app/webkit/" -type f \( -name '*.so*' -o -name 'WPE*Process' \) -exec ldd {} \;
} 2>&1 \
  | sed -nE "s/.*version \`([^']+)' not found.*/\1/p; s/^[[:space:]]*([^ ]+) => not found.*/\1/p" \
  | sort -Vu | paste -sd ' ')
[ -z "$missing" ] && say libraries 'all found' || say libraries "lacks $missing"

screen=$(mktemp -d)
XDG_RUNTIME_DIR=$(mktemp -d)
export XDG_RUNTIME_DIR GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1
unset WAYLAND_DISPLAY
mkfifo "$screen/number" "$screen/done"
Xvfb -displayfd 3 -screen 0 1440x900x24 -fbdir "$screen" \
  3> "$screen/number" 2> "$folder/xvfb.log" &
xvfb=$!
read -r number < "$screen/number"
export DISPLAY=:$number

# What a site that no one vouches for shows.
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=127.0.0.1 \
  -keyout "$screen/key.pem" -out "$screen/certificate.pem" 2> /dev/null
export CERTIFICATE=$screen

# Whether a page's process runs in a user namespace of its own, under
# seccomp, as WebKit's sandbox has it.
sandboxed() {
  local process
  for process in /proc/[0-9]*; do
    [[ $(readlink "$process/exe" 2> /dev/null) == "$app"/webkit*/WPEWebProcess ]] || continue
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

# Does each thing the app asks for as it says it, and keeps what it saw.
does() {
  local line what
  while read -r line; do
    echo "$line" >> "$folder/app.log"
    case $line in
      'A485 do '*)
        read -r _ _ what words <<< "$line"
        case $what in
          look)
            cp "$screen/Xvfb_screen0" "$folder/$words.xwd"
            [ "$words" != page ] || say sandbox "$(sandboxed)" >&2
            ;;
          click)
            # shellcheck disable=SC2086 # across and down
            xdotool mousemove $words click 1
            ;;
          type) xdotool type --delay 50 "$words" ;;
          press) xdotool key "$words" ;;
          allow)
            if [ -z "${ALLOW:-}" ]; then
              echo no
              continue
            fi
            say allowed "$($ALLOW 2>&1 | tail -n 1)" >&2
            # To another window and back, as from a terminal.
            xdotool windowfocus "$(xdotool search --maxdepth 0 '')"
            sleep 1
            xdotool search --onlyvisible --class sh.ruddr.app \
              windowfocus --sync
            ;;
        esac
        echo done
        ;;
      'A485 '*) say "$(sed 's/^A485 //; s/: .*//' <<< "$line")" "${line#*: }" >&2 ;;
    esac
  done
}

# It ends by itself, in five minutes at the most.
exec 4<> "$screen/done"
timeout 300 dbus-run-session -- "$app/ruddr" <&4 2>&1 | does > "$screen/done"
ended=${PIPESTATUS[0]}
[ "$ended" -eq 0 ] || say 'the app' "NO, it ended with $ended: $(grep -E 'ERROR|bwrap|not found|rror:' "$folder/app.log" | tail -n 1)"
kill "$xvfb"
