#!/usr/bin/env bash
# The Mac's app as a person gets it (A408; platform.md, How people get it),
# in real windows on GitHub's Mac, which look.yml runs it on: this commit's
# build in its disk image, marked as a download; opened from Downloads, it
# offers to install itself and registers no server; Install puts it in
# Applications, where it opens again and registers its server; and, opened
# from Downloads again over an older one that's open, it replaces that one.
#
#   tool/ci/look_mac.sh <folder>
#
# The runner has no Developer ID, so the build is signed ad hoc, and its
# mark is one of a download you've allowed already: what Apple and its
# Gatekeeper say of the real one, macos/release.sh checks as it makes it.
#
# <folder> gets a picture of the screen at each step, in order, and said,
# what each printed. It ends at the first step that doesn't do what it's
# for, naming it.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ]; then
  echo "look_mac.sh: it opens windows, on a GitHub runner alone" >&2
  exit 64
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
root=$(cd "$(dirname "$0")/../.." && pwd)
work=$RUNNER_TEMP/look-mac
download=$HOME/Downloads/Ruddr.app
installed=/Applications/Ruddr.app
server=gui/$(id -u)/sh.ruddr.server
mkdir -p "$work" "$HOME/Downloads"
exec > >(tee "$out/said") 2>&1

failed() {
  screencapture -x "$out/failed.png" || true
  echo "look_mac.sh: $1" >&2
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
  screencapture -x "$out/$1.png"
}
# The Ruddrs that run, each its pid and its program; from Applications, or
# from elsewhere.
running() {
  ps -axo pid=,comm= | grep '/Ruddr.app/Contents/MacOS/Ruddr$' || true
}
in_place() { running | grep " $installed/"; }
elsewhere() { running | grep -v " $installed/"; }
one_in_place() { [ -n "$(in_place)" ] && [ -z "$(elsewhere)" ]; }
one_elsewhere() { [ -n "$(elsewhere)" ]; }
none_in_place() { [ -z "$(in_place)" ]; }
registered() { launchctl print "$server" > "$work/server" 2>&1; }
number_of() {
  /usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' \
    "$1/Contents/Info.plist"
}

echo "== The build"
cd "$root"
# What look.yml's setup leaves out: a build's number counts the commits,
# all of them, and its server and its changes read these packages.
if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  git fetch -q --unshallow
fi
tool/ci/fetch.sh ruddr_server tool
ruddr_server/tool/build_iroh.sh
# Its last line: dart's first run on a machine says more, before it.
number=$(dart run tool/changelog.dart number | tail -n 1)
# Signed ad hoc, whose frameworks the hardened runtime wouldn't load.
cat > "$work/ad-hoc.xcconfig" << 'XCCONFIG'
CODE_SIGN_IDENTITY = -
DEVELOPMENT_TEAM =
ENABLE_HARDENED_RUNTIME = NO
OTHER_CODE_SIGN_FLAGS =
XCCONFIG
(cd ruddr_flutter &&
  XCODE_XCCONFIG_FILE="$work/ad-hoc.xcconfig" FLUTTER_XCODE_ARCHS=arm64 \
    flutter build macos --release --build-number="$number" \
    --dart-define=RUDDR_BUILD="$(git rev-parse HEAD)" \
    --dart-define=RUDDR_BUILD_NUMBER="$number")
swiftc -o "$work/hand" tool/ci/look_mac.swift

echo "== The disk image"
ruddr_flutter/macos/disk_image/make.sh \
  ruddr_flutter/build/macos/Build/Products/Release/Ruddr.app \
  "$work/Ruddr.dmg"
open "$work/Ruddr.dmg"
until_true "disk image" test -d /Volumes/Ruddr/Ruddr.app
shot 1-disk-image
ditto /Volumes/Ruddr/Ruddr.app "$download"
osascript -e 'tell application "Finder" to close every window' || true
hdiutil detach /Volumes/Ruddr -force
# As a browser marks a download, and macOS marks it once you've allowed it.
xattr -w com.apple.quarantine \
  "00c3;$(printf '%x' "$(date +%s)");Safari;" "$download"

echo "== Opened from Downloads"
open "$download"
until_true "Ruddr running" one_elsewhere
elsewhere
shot 2-offers
[ ! -e "$installed" ] || failed "$installed is there before Install"
! registered || failed "a server is registered before Install"

echo "== Install"
"$work/hand" press "$(elsewhere | awk '{ print $1; exit }')" ||
  failed "no gold Install in the window"
until_true "Ruddr running from Applications alone" one_in_place
in_place
until_true "server registered" registered
grep -E 'path|program|state' "$work/server"
shot 3-installed
codesign --verify --deep --strict "$installed"
if xattr -r "$installed" | grep com.apple.quarantine; then
  failed "the one installed carries the download's mark"
fi

echo "== Over an older one that's open"
in_place | awk '{ print $1 }' | xargs kill
until_true "end of the one in Applications" none_in_place
/usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' \
  "$installed/Contents/Info.plist"
codesign --force --sign - --preserve-metadata=entitlements "$installed"
open "$installed"
until_true "the older one running" one_in_place
older=$(in_place | awk '{ print $1; exit }')
open -n "$download"
until_true "Ruddr running from Downloads" one_elsewhere
shot 4-offers-again
"$work/hand" press "$(elsewhere | awk '{ print $1; exit }')" ||
  failed "no gold Install in the window"
replaced() {
  one_in_place && ! kill -0 "$older" 2> /dev/null &&
    [ "$(number_of "$installed")" = "$number" ]
}
until_true "newer one in the older one's place" replaced
in_place
shot 5-replaced
