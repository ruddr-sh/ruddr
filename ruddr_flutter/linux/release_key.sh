#!/bin/sh
# Makes the key that signs Ruddr's downloads for Linux, once (S585): what
# install.sh checks each download against, with openssl, before anything's
# unpacked. The key is <key>, else ~/.config/ruddr/release.pem, mode 600: an
# ECDSA key on P-256, which every openssl checks as it reads the file,
# however large.
#
#   ruddr_flutter/linux/release_key.sh [<key>]
#
# It prints the key's public half alone, which install.sh holds in
# `release_key`, never the key. One that's there already is kept, never
# replaced, and its public half printed again: a Ruddr someone has takes
# only what that key signs. It refuses, making nothing, a <key> in a git
# checkout that doesn't ignore it, where a commit would publish it.
#
# A download is signed with it so, into the file beside it that install.sh
# fetches with it:
#
#   openssl dgst -sha256 -sign <key> -out <file>.sig <file>
set -eu
key=${1:-$HOME/.config/ruddr/release.pem}
folder=$(dirname "$key")
umask 077
mkdir -p "$folder"
if [ "$(git -C "$folder" rev-parse --is-inside-work-tree 2> /dev/null)" = true ] &&
  ! git -C "$folder" check-ignore -q --no-index -- "$(basename "$key")"; then
  printf '%s\n' "release_key.sh: $key is in a git checkout that doesn't ignore it: make the key outside it" >&2
  exit 2
fi
if [ -e "$key" ]; then
  printf '%s\n' "release_key.sh: kept $key, which is there already; its public half:" >&2
else
  openssl ecparam -name prime256v1 -genkey -noout -out "$key.new"
  mv "$key.new" "$key"
  printf '%s\n' "release_key.sh: made $key; its public half:" >&2
fi
openssl pkey -in "$key" -pubout
