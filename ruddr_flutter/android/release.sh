#!/bin/sh
# Android's app for Google Play (S638): its Release bundle, signed with the
# upload key, and checked. Run it in this checkout, on Linux or a Mac:
#
#   ruddr_flutter/android/release.sh <keys> <folder> --build-name=<version> \
#     [--build-number=<n>] [--dart-define=<k>=<v>]…
#
# <version> is the newest release of the checkout's changelog, whose lines
# the app carries as its What's new. The build's number is the checkout's
# commit's, as the iPhone's is, unless one is given: each upload takes a
# number above the last one's. The app knows its version, its number and its
# commit. It needs flutter, dart and git on PATH, a JDK's jarsigner and
# keytool, and the Android SDK that ANDROID_HOME names.
#
# <keys> is a folder only you can read, with, each under this name:
#   upload.jks            the upload key, as upload_key.sh makes it, and
#   upload.properties     its passwords and alias;
#   google-services.json  Firebase's settings, for its push.
# None of what they hold is printed, or written to <folder>.
#
# <folder>, new, gets as it goes:
#   step        the step running, then the last that ran;
#   app/        the bundle as built, before it's checked;
#   failed      the step that failed and why, once one did: nothing after it
#               ran, and no Ruddr.aab is there;
#   Ruddr.aab   the bundle, checked, and
#   done        its SHA-256, once every step ended well.
#
# It sends nothing to Google.
set -eu

android=$(cd "$(dirname "$0")" && pwd)
app_root=$(dirname "$android")
. "$app_root/tool/release_steps.sh"

usage() {
  echo "usage: release.sh <keys> <folder> --build-name=<version> [--build-number=<n>] [--dart-define=<k>=<v>]…" >&2
  exit 2
}

[ $# -ge 2 ] && [ -n "$1" ] && [ -n "$2" ] || usage
given=$1 folder=$2
shift 2
# What's left of the arguments is what flutter gets: its --dart-defines.
for argument do
  shift
  store_argument "$argument" || set -- "$@" "$argument"
done
[ -n "$version" ] || usage

take_keys "$given"
needs upload.jks
needs upload.properties
needs google-services.json
nothing_missing
[ -d "${ANDROID_HOME:-}/build-tools" ] ||
  refused "ANDROID_HOME names no Android SDK with build tools"

new_folder "$folder"
trap 'failed "it was stopped"' HUP INT TERM

bake_release

step build
# A bundle an earlier build left is never taken for this one's.
built=$app_root/build/app/outputs/bundle/release/app-release.aab
rm -f "${built:?}"
# No daemon of Gradle's or Kotlin's, which would outlive the run.
(
  cd "$app_root"
  RUDDR_UPLOAD_KEY="$keys/upload.jks" \
    RUDDR_GOOGLE_SERVICES="$keys/google-services.json" \
    GRADLE_OPTS="${GRADLE_OPTS:-} -Dorg.gradle.daemon=false" \
    FLUTTER_SUPPRESS_ANALYTICS=true \
    env ORG_GRADLE_PROJECT_kotlin.compiler.execution.strategy=in-process \
    flutter build appbundle --release --build-name="$version" \
    --build-number="$number" "--dart-define=RUDDR_VERSION=$version" \
    "--dart-define=RUDDR_BUILD_NUMBER=$number" \
    "--dart-define=RUDDR_BUILD=$commit" "$@"
) || failed "flutter build appbundle failed"
[ -f "$built" ] || failed "the build made no $built"
mkdir "$out/app"
bundle=$out/app/Ruddr.aab
cp "$built" "$bundle" || failed "copying the bundle failed"

step check
if ! wrong=$("$android/check_bundle.sh" "$bundle" "$keys/upload.jks" \
  "$version" "$number" 2>&1); then
  failed "${wrong#check_bundle.sh: }"
fi

step hand-out
hand_out "$bundle" Ruddr.aab
rmdir "$out/app"
