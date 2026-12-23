#!/bin/sh
# Checks that a bundle is signed and named as Google Play takes it (S638),
# before release.sh hands it out: Ruddr by its id, its version and its build
# number; signed by the upload key and nobody else, whole; not open to a
# debugger; with its push's settings; and naming no server, since a phone
# from a store goes to the PC it paired with.
#
#   ruddr_flutter/android/check_bundle.sh <aab> <key> <version> <number>
#
# <key> is the upload key, its passwords and alias in the .properties beside
# it (upload_key.sh). It says each thing wrong with the bundle, and exits 1.
# It reads the bundle only, and prints nothing of the key's, nor the address
# of a server it finds. It needs a JDK's jarsigner and keytool, and the
# Android SDK that ANDROID_HOME names.
set -eu

if [ $# -ne 4 ]; then
  echo "usage: check_bundle.sh <aab> <key> <version> <number>" >&2
  exit 2
fi
aab=$1 key=$2 version=$3 number=$4
properties=${key%.jks}.properties
# keytool and jarsigner answer in English, whatever the machine speaks.
export LC_ALL=C

work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
trap 'exit 1' HUP INT TERM

# Says what's wrong, and stops.
fails() {
  printf 'check_bundle.sh: %s\n' "$1" >&2
  exit 1
}

# The newest build tools' aapt2, which reads a bundle's manifest and
# resources once they stand where an APK has them.
tools=$(ls "${ANDROID_HOME:?names no Android SDK}/build-tools" | sort -V |
  tail -n 1)
aapt2() {
  "$ANDROID_HOME/build-tools/$tools/aapt2" "$@"
}

unzip -q "$aab" base/manifest/AndroidManifest.xml base/resources.pb \
  -d "$work" 2> /dev/null || fails "it's no bundle of an app"
mv "$work/base/manifest/AndroidManifest.xml" "$work/base/"
(cd "$work/base" && zip -q "$work/base.apk" AndroidManifest.xml resources.pb) ||
  fails "its manifest can't be read"
aapt2 dump badging "$work/base.apk" > "$work/badging" 2> /dev/null ||
  fails "its manifest can't be read"

# <name>'s value in the manifest's own line.
manifest() {
  sed -n "s/^package:.* $1='\([^']*\)'.*/\1/p" "$work/badging"
}

lacks=
wrong() {
  lacks="$lacks; $1"
}

is=$(manifest name)
[ "$is" = sh.ruddr.app ] || wrong "its id is ${is:-missing}, not sh.ruddr.app"
is=$(manifest versionName)
[ "$is" = "$version" ] || wrong "its version is ${is:-missing}, not $version"
is=$(manifest versionCode)
[ "$is" = "$number" ] ||
  wrong "its build number is ${is:-missing}, not $number"
! grep -q '^application-debuggable' "$work/badging" ||
  wrong "it's open to a debugger"

jarsigner -verify "$aab" > "$work/verified" 2>&1 || true
grep -q '^jar verified\.$' "$work/verified" ||
  wrong "its signature doesn't verify"
password=$(sed -n 's/^storePassword=//p' "$properties")
alias=$(sed -n 's/^keyAlias=//p' "$properties")
ours=$(UPLOAD_KEY_PASSWORD=$password keytool -list -keystore "$key" \
  -alias "$alias" -storepass:env UPLOAD_KEY_PASSWORD 2> /dev/null |
  sed -n 's/^Certificate fingerprint (SHA-256): //p')
password=
[ -n "$ours" ] || fails "the upload key doesn't open"
theirs=$(keytool -printcert -jarfile "$aab" 2> /dev/null |
  sed -n 's/^.*SHA256: //p')
[ "$theirs" = "$ours" ] || wrong "not signed by the upload key"

aapt2 dump resources "$work/base.apk" 2> /dev/null > "$work/resources" || true
grep -q ' string/google_app_id$' "$work/resources" ||
  wrong "it has no push's settings"

# The app's own code, for each kind of phone: a server's address in it has
# one of its ports, or a name of Tailscale's.
unzip -q "$aab" 'base/lib/*/libapp.so' -d "$work" 2> /dev/null ||
  wrong "it holds none of the app's code"
if grep -r -a -q -E \
  'https?://[^/[:space:]]+:874[0-2]|[A-Za-z0-9-]+\.ts\.net' \
  "$work/base/lib" 2> /dev/null; then
  wrong "it names a server"
fi

[ -z "$lacks" ] || fails "${lacks#; }"
