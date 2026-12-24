#!/usr/bin/env bash
# Linux's app as a person gets it (S585; platform.md, How people get it),
# in a real window on GitHub's runner, which look.yml runs it on, under its
# virtual screen: two builds of this commit, the second one's number the
# next, each packed by ruddr_flutter/linux/release.sh and signed by a key
# made here, never Ruddr's; then the command, the app it opens, its entry,
# its next version coming in by itself, and Reopen.
#
#   tool/ci/look_linux.sh <folder>
#
# <folder> gets a picture of the screen at each step, in order, and said,
# what each printed. It ends at the first step that doesn't do what it's
# for, naming it.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ]; then
  echo "look_linux.sh: it opens windows, on a GitHub runner alone" >&2
  exit 64
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
root=$(cd "$(dirname "$0")/../.." && pwd)
work=$RUNNER_TEMP/look
app=$HOME/.local/share/ruddr-app
mkdir -p "$work/releases"
exec > >(tee "$out/said") 2>&1

failed() {
  import -window root "$out/failed.png" || true
  echo "look_linux.sh: $1" >&2
  exit 1
}
# Waits up to a minute for the command after $1, which says what it's for.
until_true() {
  what=$1
  shift
  for _ in $(seq 60); do
    if "$@"; then return; fi
    sleep 1
  done
  failed "no $what in a minute"
}
shot() {
  # The window's last frames.
  sleep 3
  import -window root "$out/$1.png"
}
window() { xdotool search --onlyvisible --class sh.ruddr.app > "$work/window"; }
installed() { [ "$(cat "$app/ruddr.build")" = "$1" ]; }
# The programs that run from the app's folder, by their pids.
running() {
  for exe in /proc/[0-9]*/exe; do
    case $(readlink "$exe" || true) in
      "$app"/*) echo "${exe//[!0-9]/}" ;;
    esac
  done
}
ended() { [ -z "$(running)" ]; }

echo "== What a build and a desktop take"
sudo apt-get update -qq
sudo apt-get install -y -qq clang cmake ninja-build pkg-config libgtk-3-dev \
  libsecret-1-dev openbox xdotool imagemagick libgtk-3-bin dbus-x11 \
  > /dev/null
"$root/tool/ci/runner.sh" grok user
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
export LIBGL_ALWAYS_SOFTWARE=1
openbox &

echo "== Two builds"
cd "$root"
# What look.yml's setup leaves out: a build's number counts the commits,
# all of them, and its server and its changes read these packages.
if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  git fetch -q --unshallow
fi
tool/ci/fetch.sh ruddr_server tool
ruddr_server/tool/build_iroh.sh
ruddr_flutter/tool/stage_server.sh
openssl ecparam -name prime256v1 -genkey -noout -out "$work/key.pem"
openssl pkey -in "$work/key.pem" -pubout -out "$work/key.pub"
# Both stay on this machine, whose C library they're built on, and carry no
# WebKit, whose build takes hours: linux/webkit/try.sh looks at its pages.
RUDDR_LIBC=$(getconf GNU_LIBC_VERSION | cut -d ' ' -f 2)
export RUDDR_LIBC RUDDR_WEBKIT=none
ruddr_flutter/linux/release.sh "$work/first"
first=$(git rev-parse HEAD)
git -c user.name=look -c user.email=look@localhost commit -q --allow-empty \
  -m "The next version"
ruddr_flutter/linux/release.sh "$work/second"
second=$(git rev-parse HEAD)

# Puts out the build $2 of the folder $1 as the newest release.
put_out() {
  archive=Ruddr-linux-x64.tar.gz
  openssl dgst -sha256 -sign "$work/key.pem" -out "$work/$1/$archive.sig" \
    "$work/$1/$archive"
  printf '{"version": "look", "build": "%s", "buildNumber": %s, "changes": []}\n' \
    "$2" "$(tar -xzOf "$work/$1/$archive" ruddr/ruddr.number)" \
    > "$work/$1/latest.json"
  cp "$work/$1"/* "$work/releases/"
}
python3 -m http.server 8743 --bind 127.0.0.1 --directory "$work/releases" \
  > /dev/null 2>&1 &
export RUDDR_RELEASES=http://127.0.0.1:8743
export RUDDR_RELEASE_KEY=$work/key.pub

echo "== The command"
put_out first "$first"
sh < ruddr_flutter/linux/install.sh
installed "$first" || failed "the first build isn't in $app"
until_true "window of the app the command opened" window
shot 1-first-start

echo "== Its entry, with the next version out"
# shellcheck disable=SC2046 # a pid a word
kill $(running)
until_true "end of the first window" ended
put_out second "$second"
gtk-launch sh.ruddr.app
until_true "window of the app its entry opened" window
until_true "next version in its place" installed "$second"
shot 2-reopen-is-gold

echo "== Reopen"
# The button's amber, #F7A400 (docs/features/brand.md), in the head of the
# window, wherever that stands on the screen.
id=$(head -n 1 "$work/window")
import -window "$id" "$out/2-window.png"
convert "$out/2-window.png" -crop x60+0+0 -depth 8 rgb:"$work/head"
read -r x y < <(python3 - "$work/head" "$(identify -format %w "$out/2-window.png")" << 'PY'
import sys

data, width = open(sys.argv[1], 'rb').read(), int(sys.argv[2])
near = [
    (i // 3 % width, i // 3 // width)
    for i in range(0, len(data), 3)
    if all(abs(a - b) < 24 for a, b in zip(data[i:i + 3], (0xF7, 0xA4, 0x00)))
]
if near:
    print(sum(x for x, _ in near) // len(near), sum(y for _, y in near) // len(near))
PY
) || failed "no gold Reopen in the window's head"
before=$(running)
xdotool mousemove --window "$id" "$x" "$y" click 1
# Another Ruddr runs, and nothing of the one before does, so the window
# found next is the new one's.
reopened() {
  now=$(running)
  # shellcheck disable=SC2086 # a pid a word
  [ -n "$now" ] && [ -z "$(printf '%s\n' $before $now | sort | uniq -d)" ]
}
until_true "new Ruddr in the place of the one Reopen ended" reopened
until_true "window of the app that Reopen opened" window
shot 3-reopened

echo "== Out"
sh -s -- --remove < ruddr_flutter/linux/install.sh
[ ! -e "$app" ] || failed "$app is still there"
