#!/bin/sh
# The Mac app for a download (S413, A408): its Release build as S308 builds
# it, arm64 alone, named for the commit it's built from, carrying its
# server; signed by the Developer ID of the project's team, each Mach-O
# checked; notarized by Apple and stapled; then put in a disk image, beside
# a link to Applications, which is signed, notarized and stapled as the app
# is. Both are assessed as Gatekeeper assesses a download. Run it on the
# Mac, in this checkout:
#
#   ruddr_flutter/macos/release.sh <folder>
#
# RUDDR_RELEASE=<version> makes it that release's (S651): the app and its
# server take that version, the commit's number and the release's lines, and
# nothing is built when the changelog's newest release is another. With none
# named, it's the checkout's own build, whose app names no version and
# carries no changes.
#
# Run it in your own login session, where codesign and notarytool reach
# your login keychain, open since you logged in: from a terminal of yours,
# or, over SSH, whose keychain is locked, through in_session.sh, which hands
# on none of your environment: a release's command there is
# `env RUDDR_RELEASE=<version> ruddr_flutter/macos/release.sh <folder>`.
# Nothing here types, keeps or unlocks a password, or reads a key.
#
# It needs, once (platform/c8): a Developer ID Application identity of the
# team in your login keychain, codesign allowed to use it; the notary
# profile ruddr-notary, which `xcrun notarytool store-credentials` keeps
# there; and flutter, with its dart, and pod on PATH.
#
# <folder>, new, gets as it goes:
#   step        the step running, then the last that ran;
#   ruddr.build, ruddr.number
#               the commit it's built from and that commit's number, which
#               tool/release.sh holds the Mac's file to, as it can't be
#               opened on Linux;
#   ruddr.version
#               for a release, its version, once the app and its server were
#               both found to be of it, which the file is held to as well;
#   Ruddr.app   the app, as built, then stapled;
#   notary-app.json, notary-image.json
#               Apple's answers, and notary-app-log.json or
#               notary-image-log.json its reasons when it refused one;
#   failed      the step that failed and why, once one did: nothing after
#               it ran, and no Ruddr.dmg is there;
#   Ruddr.dmg   the disk image, what you hand out, and
#   done        its SHA-256, once every step ended well.
# Each step's words go to the output.
set -eu

profile=ruddr-notary
macos=$(cd "$(dirname "$0")" && pwd)
app_root=$(dirname "$macos")
. "$app_root/tool/release_steps.sh"

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: release.sh <folder>" >&2
  exit 2
fi
new_folder "$1"
app=$out/Ruddr.app

step team
# The project's one Team ID, which its Release build signs for.
teams=$(sed -n 's/^[[:space:]]*DEVELOPMENT_TEAM = \([A-Z0-9]*\);$/\1/p' \
  "$macos/Runner.xcodeproj/project.pbxproj" | sort -u)
case $teams in
  '') failed "the project names no Team ID" ;;
  *[!A-Z0-9]*) failed "the project names more than one Team ID" ;;
esac
team=$teams

step name
repo=$(dirname "$app_root")
pinned_flutter "$repo"
build=$(git -C "$repo" rev-parse --verify HEAD) ||
  failed "naming the commit failed"
number=$(cd "$repo" && dart run tool/changelog.dart number --at "$build") ||
  failed "counting the commits of $build failed"
printf '%s\n' "$build" > "$out/ruddr.build"
printf '%s\n' "$number" > "$out/ruddr.number"

# What flutter is told besides: nothing, with no release named.
set --
if [ -n "${RUDDR_RELEASE:-}" ]; then
  version=$RUDDR_RELEASE
  bake_release
  # Flutter hands it to Xcode as one of the build's settings, which a build
  # phase, as carry_server.sh, has in its environment.
  export FLUTTER_XCODE_RUDDR_RELEASE="$version"
  set -- "--build-name=$version" "--build-number=$number" \
    "--dart-define=RUDDR_VERSION=$version" \
    "--dart-define=RUDDR_BUILD_NUMBER=$number" \
    "--dart-define=RUDDR_BUILD=$commit"
else
  # What a release built here before left for the next build to carry.
  rm -f "$app_root/assets/changes.json" ||
    failed "taking an earlier release's changes away failed"
fi

step build
(cd "$app_root" && FLUTTER_XCODE_ARCHS=arm64 \
  flutter build macos --release "$@") ||
  failed "flutter build macos --release failed"
built=$app_root/build/macos/Build/Products/Release/Ruddr.app
[ -d "$built" ] || failed "the build made no $built"
ditto "$built" "$app" || failed "copying the app failed"

step check
if ! unsigned=$("$macos/check_signed.sh" "$app" "$team" 2>&1); then
  failed "${unsigned#check_signed.sh: }"
fi
if [ -n "$version" ]; then
  says=$(changes_version "$app/Contents/Frameworks/App.framework/Resources/flutter_assets/assets/changes.json")
  [ "$says" = "$version" ] || failed "the app is of $says, not $version"
  says=$(changes_version "$app/Contents/Resources/server/config/changes.json")
  [ "$says" = "$version" ] ||
    failed "the server it carries is of $says, not $version"
  printf '%s\n' "$version" > "$out/ruddr.version"
fi

# Sends <file>, the app zipped or the image, to Apple, and waits for its
# answer, which notary-<what>.json keeps.
notarized() {
  answer=$out/notary-$2.json
  submitted=0
  xcrun notarytool submit "$1" --keychain-profile "$profile" \
    --wait --output-format json > "$answer" || submitted=$?
  status=$(plutil -extract status raw -o - "$answer" 2> /dev/null) ||
    failed "notarytool gave no answer (it exited $submitted)"
  [ "$status" = Accepted ] && return
  if id=$(plutil -extract id raw -o - "$answer" 2> /dev/null); then
    xcrun notarytool log "$id" --keychain-profile "$profile" \
      "$out/notary-$2-log.json" || true
  fi
  failed "Apple answered $status; notary-$2-log.json says why"
}

# Staples Apple's ticket to <file>.
stapled() {
  xcrun stapler staple "$1" || failed "stapling the ticket failed"
  xcrun stapler validate "$1" || failed "the stapled ticket doesn't validate"
}

# Assesses <file> as Gatekeeper does, then a copy carrying a download's
# quarantine, as a browser marks one; what follows says how it's opened.
assessed() {
  file=$1
  shift
  downloaded=$out/downloaded/${file##*/}
  mkdir -p "$out/downloaded"
  ditto "$file" "$downloaded" || failed "copying ${file##*/} failed"
  xattr -w com.apple.quarantine \
    "0083;$(printf '%x' "$(date +%s)");Safari;" "$downloaded" ||
    failed "marking the copy as downloaded failed"
  for each in "$file" "$downloaded"; do
    said=$(spctl --assess "$@" --verbose=2 "$each" 2>&1) &&
      judged=0 || judged=$?
    # Its origin, the certificate's name, stays out of the output.
    printf '%s\n' "$said" | grep -v '^origin=' || true
    # Accepted as spctl ends well and says so, never by its words alone.
    case $judged:$said in
      0:*": accepted"*"source=Notarized Developer ID"*) ;;
      *) failed "Gatekeeper doesn't accept ${each#"$out"/} as notarized" ;;
    esac
  done
  rm -rf "$out/downloaded"
}

step notarize
ditto -c -k --sequesterRsrc --keepParent "$app" "$out/notarize.zip" ||
  failed "zipping the app failed"
notarized "$out/notarize.zip" app
rm -f "$out/notarize.zip"

step staple
stapled "$app"

step assess
assessed "$app" --type execute

step image
image=$out/image/Ruddr.dmg
mkdir "$out/image"
"$macos/disk_image/make.sh" "$app" "$image" || failed "making the image failed"
# By the identity that signed the app, whose name stays out of the output.
signer=$(codesign --display --verbose=2 "$app" 2>&1 |
  sed -n 's/^Authority=\(Developer ID Application: .*\)$/\1/p' | head -n 1)
[ -n "$signer" ] || failed "the app names no Developer ID to sign the image by"
codesign --force --sign "$signer" --timestamp "$image" ||
  failed "signing the image failed"

step notarize-image
notarized "$image" image

step staple-image
stapled "$image"

step assess-image
assessed "$image" --type open --context context:primary-signature

step hand-out
hand_out "$image" Ruddr.dmg
rmdir "$out/image" || true
