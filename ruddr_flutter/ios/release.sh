#!/bin/sh
# The iPhone app for the App Store (S577): its Release build, signed by hand
# with the company's distribution certificate and the two App Store
# profiles, checked, and, when asked, sent to App Store Connect. Run it on a
# Mac, in this checkout, from any shell, SSH's included:
#
#   ruddr_flutter/ios/release.sh <keys> <folder> --build-name=<version> \
#     [--build-number=<n>] [--dart-define=<k>=<v>]… [--upload]
#
# <version> is the newest release of the checkout's changelog, whose lines
# the app carries as its What's new. The build's number is the checkout's
# commit's, as Android's is, unless one is given: each upload takes a number
# above the last one's. The app knows its version, its number and its commit.
# It needs flutter, dart, git and pod on PATH.
#
# <keys> is a folder only you can read, with, each under this name:
#   apple-distribution.cer              the distribution certificate, and
#   apple-distribution.key              its private key, as PEM;
#   ruddr-app-store.mobileprovision     sh.ruddr.app's App Store profile;
#   ruddr-push-app-store.mobileprovision
#                                       sh.ruddr.app.push's, its extension;
#   GoogleService-Info.plist            Firebase's settings, for its push;
#   and, for --upload, App Store Connect's API key:
#   AuthKey_<id>.p8                     as Apple named it, and
#   app-store-connect.properties        its id and its issuer's, a line each:
#                                       keyId=<id> and issuerId=<issuer>.
# None of what they hold is printed, or written to <folder>.
#
# The build runs in a home folder made for it, where Xcode finds a keychain
# made for it too, its password drawn at random and never printed, and the
# two profiles. That keychain holds the certificate, its key and Apple's own
# that issued it (AppleWWDRCAG3.cer, Apple's G3, public, until 2030), and
# it's the only one of a user's that signing searches. So your login keychain
# is never read, your list of keychains and your profiles are never touched,
# and no Apple account is signed in. That folder goes once the app is built,
# and however the run ends, Ctrl+C included.
#
# <folder>, new, gets as it goes:
#   step        the step running, then the last that ran;
#   app/        the app as exported, before it's checked and sent;
#   apple.json  with --upload, Apple's answer, and apple.log its tool's words;
#   failed      the step that failed and why, once one did: nothing after it
#               ran, and no Ruddr.ipa is there;
#   Ruddr.ipa   the app, checked, and sent if asked, and
#   done        its SHA-256, once every step ended well.
#
# --upload sends the build and waits for Apple to process it. It adds no
# tester, opens no TestFlight group, and submits nothing for review.
set -eu

ios=$(cd "$(dirname "$0")" && pwd)
app_root=$(dirname "$ios")
. "$app_root/tool/release_steps.sh"

usage() {
  echo "usage: release.sh <keys> <folder> --build-name=<version> [--build-number=<n>] [--dart-define=<k>=<v>]… [--upload]" >&2
  exit 2
}

[ $# -ge 2 ] && [ -n "$1" ] && [ -n "$2" ] || usage
given=$1 folder=$2
shift 2
upload=
# What's left of the arguments is what flutter gets: its --dart-defines.
for argument do
  shift
  case $argument in
    --upload) upload=yes ;;
    *) store_argument "$argument" || set -- "$@" "$argument" ;;
  esac
done
[ -n "$version" ] || usage

# <key>'s value in app-store-connect.properties.
connect() {
  sed -n "s/^$1=//p" "$keys/app-store-connect.properties" | tr -d ' \r'
}

take_keys "$given"
needs apple-distribution.cer
needs apple-distribution.key
needs ruddr-app-store.mobileprovision
needs ruddr-push-app-store.mobileprovision
needs GoogleService-Info.plist
key_id='' issuer=
if [ -n "$upload" ]; then
  needs app-store-connect.properties
  if [ -f "$keys/app-store-connect.properties" ]; then
    key_id=$(connect keyId)
    issuer=$(connect issuerId)
    [ -n "$key_id" ] && [ -n "$issuer" ] ||
      refused "app-store-connect.properties names no keyId or no issuerId"
    needs "AuthKey_$key_id.p8"
  fi
fi
nothing_missing

new_folder "$folder"

scratch=

# Runs a command in the run's own home, the only place where the run's
# keychain is searched and Xcode reads its profiles.
apart() {
  HOME=$home CFFIXED_USER_HOME=$home "$@"
}

# Takes away the run's scratch folder, with its home and its keychain, which
# security closes first. Fails when any of it is still there.
take_away() {
  [ -n "$scratch" ] || return 0
  if [ -e "$scratch/release.keychain-db" ]; then
    apart security delete-keychain "$scratch/release.keychain-db" || true
  fi
  rm -rf "${scratch:?}" && scratch=
}

clean_up() {
  code=$?
  trap '' HUP INT TERM
  trap - EXIT
  if ! take_away; then
    printf 'release.sh: the run'\''s keychain may still be there: delete %s\n' \
      "$scratch" >&2
    exit 1
  fi
  exit "$code"
}
trap clean_up EXIT
trap 'failed "it was stopped"' HUP INT TERM

bake_release
set -- "--dart-define=RUDDR_VERSION=$version" \
  "--dart-define=RUDDR_BUILD_NUMBER=$number" \
  "--dart-define=RUDDR_BUILD=$commit" "$@"

step keys
scratch=$(mktemp -d) || failed "making a scratch folder failed"
home=$scratch/home
profiles="$home/Library/Developer/Xcode/UserData/Provisioning Profiles"
# Swift's packages come from your own copies of them, as Dart's and
# CocoaPods' do: Xcode would fetch some 700 MB again into each run's home.
packages=Library/Caches/org.swift.swiftpm
{
  mkdir -p "$home/Library/Preferences" "$home/Library/Caches" "$profiles" \
    "$HOME/$packages" && ln -s "$HOME/$packages" "$home/$packages"
} || failed "making the run's own home failed"

# The run's keychain, open until it goes, with the certificate and its key,
# which codesign alone may use without asking. Its password reaches
# security through its input, so no list of processes shows it.
keychain=$scratch/release.keychain-db
password=$(openssl rand -hex 32) || failed "drawing a password failed"
printf 'create-keychain -p %s "%s"\n' "$password" "$keychain" |
  apart security -i > /dev/null || failed "making the run's keychain failed"
apart security set-keychain-settings "$keychain" ||
  failed "keeping the run's keychain open failed"
# bsafe is security's name for the format openssl writes a key in.
apart security import "$keys/apple-distribution.key" -k "$keychain" -t priv \
  -f bsafe -T /usr/bin/codesign > /dev/null ||
  failed "apple-distribution.key can't be imported"
apart security import "$keys/apple-distribution.cer" -k "$keychain" -t cert \
  > /dev/null || failed "apple-distribution.cer can't be imported"
apart security import "$ios/AppleWWDRCAG3.cer" -k "$keychain" -t cert \
  > /dev/null || failed "AppleWWDRCAG3.cer can't be imported"
printf 'set-key-partition-list -S apple-tool:,apple: -s -k %s "%s"\n' \
  "$password" "$keychain" | apart security -i > /dev/null ||
  failed "letting codesign use the key failed"
password=
identity=$(shasum -a 1 "$keys/apple-distribution.cer" | cut -c1-40 |
  tr a-f A-F)
apart security find-identity -p codesigning "$keychain" |
  grep -q "$identity" ||
  failed "apple-distribution.key isn't apple-distribution.cer's"
apart security list-keychains -d user -s "$keychain" ||
  failed "having the run's home search its keychain failed"

# Puts <name>'s profile where the run's Xcode reads it, with its UUID in uuid
# and its team in team.
profile() {
  openssl smime -verify -noverify -inform der -in "$keys/$1" \
    -out "$scratch/profile.plist" 2> /dev/null ||
    failed "$1 is no provisioning profile"
  uuid=$(plutil -extract UUID raw -o - "$scratch/profile.plist") ||
    failed "$1 names no UUID"
  team=$(plutil -extract TeamIdentifier.0 raw -o - "$scratch/profile.plist") ||
    failed "$1 names no team"
  cp "$keys/$1" "$profiles/$uuid.mobileprovision" ||
    failed "putting $1 where Xcode reads it failed"
}
profile ruddr-push-app-store.mobileprovision
push_profile=$uuid
profile ruddr-app-store.mobileprovision
app_profile=$uuid

step build
cat > "$scratch/export.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>app-store-connect</string>
	<key>destination</key>
	<string>export</string>
	<key>manageAppVersionAndBuildNumber</key>
	<false/>
	<key>signingStyle</key>
	<string>manual</string>
	<key>signingCertificate</key>
	<string>$identity</string>
	<key>teamID</key>
	<string>$team</string>
	<key>provisioningProfiles</key>
	<dict>
		<key>sh.ruddr.app</key>
		<string>$app_profile</string>
		<key>sh.ruddr.app.push</key>
		<string>$push_profile</string>
	</dict>
</dict>
</plist>
PLIST
# An ipa an earlier build left is never taken for this one's.
exported=$app_root/build/ios/ipa
rm -rf "${app_root:?}/build/ios/ipa"
# flutter hands Xcode each FLUTTER_XCODE_ variable as a build setting; the
# two profiles are the targets' own (Flutter/Release.xcconfig,
# RuddrPush/RuddrPush.xcconfig). Flutter's settings and the packages Dart and
# CocoaPods keep, as Swift's above, are still yours, read where they are; but
# not whether you opted out of Flutter's analytics, so this build sends none.
(
  cd "$app_root"
  XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}" \
    PUB_CACHE="${PUB_CACHE:-$HOME/.pub-cache}" \
    CP_HOME_DIR="${CP_HOME_DIR:-$HOME/.cocoapods}" \
    CP_CACHE_DIR="${CP_CACHE_DIR:-$HOME/Library/Caches/CocoaPods}" \
    RUDDR_GOOGLE_SERVICE_INFO="$keys/GoogleService-Info.plist" \
    FLUTTER_XCODE_CODE_SIGN_STYLE=Manual \
    FLUTTER_XCODE_CODE_SIGN_IDENTITY="$identity" \
    FLUTTER_XCODE_DEVELOPMENT_TEAM="$team" \
    FLUTTER_XCODE_RUDDR_APP_PROFILE="$app_profile" \
    FLUTTER_XCODE_RUDDR_PUSH_PROFILE="$push_profile" \
    FLUTTER_SUPPRESS_ANALYTICS=true \
    apart flutter build ipa --release --build-name="$version" \
    --build-number="$number" --export-options-plist="$scratch/export.plist" \
    "$@"
) || failed "flutter build ipa failed"
built=$(find "$exported" -name '*.ipa' 2> /dev/null) || true
[ -f "$built" ] || failed "the build made no one ipa in $exported"
mkdir "$out/app"
ipa=$out/app/Ruddr.ipa
cp "$built" "$ipa" || failed "copying the ipa failed"
# Signed, it needs the key no more: nothing is checked, sent or handed out
# while the run's keychain is still there.
take_away || failed "the run's keychain may still be there: delete $scratch"

step check
if ! wrong=$("$ios/check_signed.sh" "$ipa" "$keys/apple-distribution.cer" \
  "$version" "$number" 2>&1); then
  failed "${wrong#check_signed.sh: }"
fi

if [ -n "$upload" ]; then
  step upload
  sent=0
  xcrun altool --upload-package "$ipa" --api-key "$key_id" \
    --api-issuer "$issuer" --p8-file-path "$keys/AuthKey_$key_id.p8" \
    --wait --output-format json > "$out/apple.json" 2> "$out/apple.log" ||
    sent=$?
  cat "$out/apple.json"
  [ "$sent" -eq 0 ] ||
    failed "Apple's tool exited $sent; apple.json and apple.log say why"
fi

step hand-out
hand_out "$ipa" Ruddr.ipa
rmdir "$out/app"
