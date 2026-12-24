#!/bin/sh
# Sparkle, which brings a Mac's next versions (A409; NextVersion), as Apple
# notarizes it: Runner's build phase "Sign Sparkle", run by Xcode once it
# put the framework in the app and before it signs the app.
#
# Xcode signs the framework alone, not the two programs in it, Autoupdate
# and Updater.app, which put a version in and open it: they come signed by
# no one. So each is signed as the app is, then the framework, which holds
# them, again. Its XPC services serve an app in a sandbox, which Ruddr isn't
# in, so they're left out, as Sparkle's documentation says to.
set -eu

sparkle=$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH/Sparkle.framework
within=$sparkle/Versions/Current

rm -rf "$sparkle/XPCServices" "$within/XPCServices"

runtime=
if [ "${ENABLE_HARDENED_RUNTIME:-NO}" = YES ]; then
  runtime='--options runtime'
fi
for each in "$within/Autoupdate" "$within/Updater.app" "$sparkle"; do
  # The flags are words, as Xcode gives them, so they're split.
  # shellcheck disable=SC2086
  codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY:--}" \
    $runtime ${OTHER_CODE_SIGN_FLAGS:-} "$each"
done
