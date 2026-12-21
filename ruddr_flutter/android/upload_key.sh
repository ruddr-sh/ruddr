#!/usr/bin/env bash
# Makes Ruddr's upload key for Google Play, once (A377): the key that signs
# the bundles that go up, which Play takes under Play App Signing, signing
# the copies it hands out with its own. The key is <key>, else what
# RUDDR_UPLOAD_KEY names, else ~/.config/ruddr/upload.jks, as the Android
# build reads it; its passwords and alias go in the .properties beside it
# under its name, upload.properties, the password drawn at random. Both are
# mode 600, and neither is ever committed.
#
#   android/upload_key.sh [<key>]
#
# The password is never printed, logged or put on a command line: keytool
# reads it from its environment. A key already there, or its properties, is
# kept and never replaced, as Play takes only what that key signs until
# Google resets it: the script exits 1, saying so. It refuses with exit 2,
# making nothing:
# - a <key> that isn't a .jks;
# - a <key> not named whole, from /, as the Android build reads
#   RUDDR_UPLOAD_KEY from android/app, never from where this ran;
# - a <key> in a git checkout that doesn't ignore it and its properties,
#   whose password a commit would publish.
set -euo pipefail
KEY=${1:-${RUDDR_UPLOAD_KEY:-$HOME/.config/ruddr/upload.jks}}
case "$KEY" in
  *.jks) ;;
  *)
    echo "refused: $KEY isn't a .jks keystore" >&2
    exit 2
    ;;
esac
case "$KEY" in
  /*) ;;
  *)
    echo "refused: $KEY isn't a whole path: name the keystore from /, as the Android build reads it" >&2
    exit 2
    ;;
esac
PROPERTIES=${KEY%.jks}.properties
# The checkout, if any, of the nearest folder of the key's that's there.
folder=$(dirname "$KEY")
while [ ! -d "$folder" ]; do folder=$(dirname "$folder"); done
if [ "$(git -C "$folder" rev-parse --is-inside-work-tree 2> /dev/null)" = true ]; then
  for file in "$KEY" "$PROPERTIES"; do
    if ! git -C "$folder" check-ignore -q --no-index -- "$file"; then
      echo "refused: $file is in a git checkout that doesn't ignore it: make the key outside it" >&2
      exit 2
    fi
  done
fi
if [ -e "$KEY" ] || [ -e "$PROPERTIES" ]; then
  echo "kept: $KEY or $PROPERTIES is there already, and Play takes only what that key signs" >&2
  exit 1
fi
umask 077
mkdir -p "$(dirname "$KEY")"
UPLOAD_KEY_PASSWORD=$(head -c 24 /dev/urandom | base64)
export UPLOAD_KEY_PASSWORD
# A PKCS12 keystore holds one password for the store and its key.
printf 'storePassword=%s\nkeyPassword=%s\nkeyAlias=upload\n' \
  "$UPLOAD_KEY_PASSWORD" "$UPLOAD_KEY_PASSWORD" > "$PROPERTIES"
if ! made=$(keytool -genkeypair -keystore "$KEY" -storetype PKCS12 \
  -alias upload -keyalg RSA -keysize 4096 -validity 10000 -dname CN=Ruddr \
  -storepass:env UPLOAD_KEY_PASSWORD -keypass:env UPLOAD_KEY_PASSWORD \
  -noprompt 2>&1); then
  rm -f "$KEY" "$PROPERTIES"
  echo "failed: keytool made no key: $made" >&2
  exit 1
fi
chmod 600 "$KEY" "$PROPERTIES"
echo "made: $KEY, its passwords in $PROPERTIES"
