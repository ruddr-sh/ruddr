#!/bin/sh
# Linux's app for a download (S585): its Release build, named for the commit
# it's built from, carrying the server staged beside it, then packed with
# its install.sh and its icon as Ruddr-linux-x64.tar.gz, which install.sh
# puts among your apps. Run it in this checkout, on a 64-bit PC:
#
#   ruddr_flutter/linux/release.sh <folder>
#
# It carries the WebKit staged beside it too, which draws its pages
# (linux/webkit/stage.sh); RUDDR_WEBKIT=none makes one with none, whose pages
# open in the browser, for a build that stays on the machine it's made on.
#
# RUDDR_RELEASE=<version> makes it that release's, whose lines the app
# carries as its What's new, and makes nothing when the changelog's newest
# release is another (S651). With none named, it's the changelog's newest
# version, with every install's changes.
#
# Build it on the oldest Linux it runs on, Ubuntu 22.04, as a program runs
# on its own C library or a later one: a build that asks for a later one
# than 22.04's, 2.35, is refused. A container of it does. RUDDR_LIBC names
# another, for a build that stays on the machine it's made on.
#
# It needs flutter and dart on PATH, with what Flutter builds a Linux app
# with (clang, cmake, ninja, pkg-config and GTK 3's headers), libsecret's
# headers for the pairing's token, and cargo for iroh; and the server it
# carries, staged first with ruddr_flutter/tool/stage_server.sh. A release's
# own are both built by tool/ci/release_linux.sh (S586).
#
# The archive holds a folder, ruddr: the app as Flutter builds it, with
# install.sh; ruddr.png, the Mac's icon, whose margin is that of GNOME's and
# KDE's too; ruddr.number, the build's number, as Flutter's Linux build
# writes pubspec.yaml's in its version.json; and ruddr.build, the commit.
# <folder>, made when it isn't there, gets the archive whole or not at all,
# and nothing's signed here: tool/release.sh signs it, with the key that
# release_key.sh made.
set -eu
unset CDPATH

linux=$(cd "$(dirname "$0")" && pwd)
app_root=$(dirname "$linux")
repo=$(dirname "$app_root")
name=Ruddr-linux-x64.tar.gz
. "$app_root/tool/release_steps.sh"
# The C library of Ubuntu 22.04.
newest=${RUDDR_LIBC:-2.35}

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: release.sh <folder>" >&2
  exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)

# Ends the release, saying why, with nothing left of it.
work=
failed() {
  printf 'release.sh: %s; no archive was made.\n' "$1" >&2
  exit 1
}
trap 'if [ -n "$work" ]; then rm -rf "$work"; fi' EXIT
trap 'exit 1' HUP INT TERM

[ ! -e "$out/$name" ] || failed "$out/$name is there already"
[ -f "$app_root/server/ruddr.tar.gz" ] ||
  failed "no server is staged in $app_root/server: run ruddr_flutter/tool/stage_server.sh first"

if [ "${RUDDR_WEBKIT:-}" = none ]; then
  rm -rf "$app_root/webkit"
elif ! ls -d "$app_root/webkit/carried"/webkit-* > /dev/null 2>&1; then
  failed "no WebKit is staged in $app_root/webkit: run ruddr_flutter/linux/webkit/stage.sh first"
fi

pinned_flutter "$repo"
build=$(git -C "$repo" rev-parse --verify HEAD) || failed "naming the commit failed"
number=$(cd "$repo" && dart run tool/changelog.dart number --at "$build") ||
  failed "counting the commits of $build failed"
version=${RUDDR_RELEASE:-$(sed -n \
  's/^## \([0-9][0-9.]*\(-[0-9]*\)\{0,1\}\)$/\1/p' \
  "$repo/CHANGELOG.md" | head -n 1)}
[ -n "$version" ] || failed "CHANGELOG.md names no version"

printf '%s\n' "Building Ruddr $version ($number), $build"
if [ -n "${RUDDR_RELEASE:-}" ]; then
  checkout=$repo
  release_changes app ruddr_flutter/assets/changes.json
else
  (cd "$repo" && dart run tool/changelog.dart bake --for app \
    --out ruddr_flutter/assets/changes.json) ||
    failed "baking its changes failed"
fi
(cd "$app_root" && flutter build linux --release \
  --build-name="$version" --build-number="$number" \
  --dart-define=RUDDR_BUILD="$build" \
  --dart-define=RUDDR_VERSION="$version" \
  --dart-define=RUDDR_BUILD_NUMBER="$number") ||
  failed "flutter build linux --release failed"

built=$app_root/build/linux/x64/release/bundle
work=$(mktemp -d "$out/.ruddr.XXXXXX")
cp -Rp "$built" "$work/ruddr" || failed "copying the build failed"

# The latest C library anything of the app's own asks for.
asked=$(find "$work/ruddr" -path "$work/ruddr/server" -prune -o -type f \
  \( -perm -u+x -o -name '*.so*' \) -exec objdump -T {} + 2> /dev/null |
  sed -n 's/.*(\{0,1\}GLIBC_\([0-9][0-9.]*\)).*/\1/p' | sort -Vu | tail -n 1)
[ -n "$asked" ] || failed "the build doesn't say which C library it asks for"
[ "$(printf '%s\n%s\n' "$asked" "$newest" | sort -V | tail -n 1)" = "$newest" ] ||
  failed "the build asks for the C library $asked, later than $newest, Ubuntu 22.04's: build it there"

cp "$linux/install.sh" "$work/ruddr/install.sh" &&
  cp "$app_root/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_512.png" \
    "$work/ruddr/ruddr.png" &&
  printf '%s\n' "$number" > "$work/ruddr/ruddr.number" &&
  printf '%s\n' "$build" > "$work/ruddr/ruddr.build" ||
  failed "adding install.sh, the icon, ruddr.number and ruddr.build failed"
tar -czf "$work/$name" --owner=0 --group=0 --numeric-owner -C "$work" ruddr ||
  failed "packing it failed"
mv "$work/$name" "$out/$name" || failed "moving the archive to $out failed"
printf '%s\n' "The app is $out/$name"
