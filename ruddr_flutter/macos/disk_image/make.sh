#!/bin/sh
# Makes the Mac's download (A408), a disk image that holds the app beside a
# link to Applications, as design page 104 draws its window, which Finder
# shows as layout.py has it. It opens no window, and signs nothing:
# release.sh does.
#
#   ruddr_flutter/macos/disk_image/make.sh <app> <image>
#
# <image>, a .dmg, is new.
set -eu

if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
  echo "usage: make.sh <app> <image>" >&2
  exit 2
fi
here=$(cd "$(dirname "$0")" && pwd)
holds=$(mktemp -d "$(dirname "$2")/.image.XXXXXX")
trap 'rm -rf "$holds"' EXIT
trap 'exit 1' HUP INT TERM

ditto "$1" "$holds/Ruddr.app"
ln -s /Applications "$holds/Applications"
cp "$here/DS_Store" "$holds/.DS_Store"
mkdir "$holds/.background"
cp "$here/arrow.tiff" "$holds/.background/arrow.tiff"
hdiutil create -volname Ruddr -srcfolder "$holds" -fs HFS+ -format UDZO \
  -imagekey zlib-level=9 "$2"
