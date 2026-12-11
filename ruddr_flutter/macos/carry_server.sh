#!/bin/sh
# The Mac app carries its server (S308; platform.md, The app sets up its
# own server at its first start): Runner's build phase "Carry the server",
# run by Xcode after the app's resources and before it signs the app.
#
# In a Release or a Profile build, it builds the server's bundle from this
# checkout with ruddr_server/tool/build_bundle.sh, on the Dart of the
# Flutter that builds the app, into the app's Contents/Resources/server,
# signs each program in it as the app is signed, and puts the server's
# LaunchAgent, Runner/sh.ruddr.server.plist, in the app's
# Contents/Library/LaunchAgents, which the app registers at its launch
# (ServerLoginItem). A Debug build carries neither, so it registers
# nothing, and `flutter run` stays quick. Nor does a build that names its
# server, with --dart-define=RUDDR_SERVER=<url>: it talks to that one
# alone, so this machine's would serve no one (platform.md, A machine that
# only reaches a server elsewhere registers nothing). A build that carries
# none takes out what an earlier build into the same app carried.
#
# The SDK Grok's reader runs on is never installed here: the Mac has no
# npm. Copy ruddr_server/grok/node_modules from a Linux checkout first,
# where tool/grok_sdk.sh installed it, with its stamp: it holds no native
# code. A build without it, or with one another lock made, stops and says
# so.
set -eu

contents=$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH
server=$contents/Resources/server
agents=$contents/Library/LaunchAgents

# Whether the build names its server: Flutter gives Xcode each define in
# DART_DEFINES, base64 of its KEY=VALUE, separated by commas.
names_server() {
  for define in $(printf '%s' "${DART_DEFINES:-}" | tr ',' ' '); do
    case $(printf '%s' "$define" | base64 --decode 2>/dev/null || true) in
      RUDDR_SERVER=?*) return 0 ;;
    esac
  done
  return 1
}

# The app carries no server: neither one an earlier build left in it.
carries_none() {
  rm -rf "$server" "$agents/sh.ruddr.server.plist"
  exit 0
}

case ${CONFIGURATION:-} in
  Release | Profile) ;;
  *) carries_none ;;
esac
names_server && carries_none

repo=$(cd "$PROJECT_DIR/../.." && pwd)
built=$TARGET_TEMP_DIR/server

rm -rf "$built" "$built.part"
GROK_SDK=carried DART="$FLUTTER_ROOT/bin/dart" \
  "$repo/ruddr_server/tool/build_bundle.sh" "$built"
rm -rf "$server"
mkdir -p "$(dirname "$server")" "$agents"
mv "$built" "$server"
cp "$PROJECT_DIR/Runner/sh.ruddr.server.plist" "$agents/sh.ruddr.server.plist"

# Each program and library in it signed as the app is, so the Mac runs it
# and Apple notarizes it: Xcode signs the app, which seals these as its
# resources, but no program in them. A Release build signs with the
# Developer ID (S413): with the build's own flags, a secure timestamp
# among them, and the hardened runtime where the app has it. The programs,
# the server and ruddr, take Server.entitlements, without which the
# hardened runtime kills a Dart program at its start.
runtime=
if [ "${ENABLE_HARDENED_RUNTIME:-NO}" = YES ]; then
  runtime='--options runtime'
fi
find "$server" -type f | while IFS= read -r file; do
  # The flags are words, as Xcode gives them, so they're split.
  # shellcheck disable=SC2086
  case $(file -b "$file") in
    Mach-O*executable*)
      codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY:--}" \
        $runtime ${OTHER_CODE_SIGN_FLAGS:-} \
        --entitlements "$PROJECT_DIR/Runner/Server.entitlements" "$file"
      ;;
    Mach-O*)
      codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY:--}" \
        $runtime ${OTHER_CODE_SIGN_FLAGS:-} "$file"
      ;;
  esac
done
