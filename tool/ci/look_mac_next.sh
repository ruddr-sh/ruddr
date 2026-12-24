#!/usr/bin/env bash
# How a Mac's Ruddr gets its next version (A409; platform.md, How people get
# it), in real windows on GitHub's Mac, which look.yml runs it on. Version 1
# is this commit's build, and version 2 the next commit's, in its disk
# image; their feed is on the runner, signed by a key made here.
#
#   tool/ci/look_mac_next.sh <folder>
#
# A feed signed by another key, then a disk image changed since it was
# signed, change nothing. The right ones have Reopen turn gold with nothing
# asked; a click on it opens 2 at the chat 1 was in, with 2's server; and
# quitting 1 instead puts 2 in, for the next open.
#
# <folder> gets a picture of the screen at each step, in order; said, what
# each printed; asked, what the feed's server was asked for; and
# handed_view.json, the view as version 1 handed it over. It ends at the
# first step that doesn't do what it's for, naming it.
set -euo pipefail

. "$(dirname "$0")/look_mac_steps.sh"
data="$HOME/Library/Application Support/Ruddr"
handed=$HOME/.local/state/ruddr/handed_view.json
feed=$work/feed
mkdir -p "$feed"
# macOS' own is LibreSSL, which signs with no Ed25519 key.
OPENSSL=$(brew --prefix openssl@3)/bin/openssl
export OPENSSL

stop() { kill "${serves:-}" "${watches:-}" 2> /dev/null || true; }
trap stop EXIT

pid() { in_place | awk '{ print $1; exit }'; }
one_runs() { [ -n "$(pid)" ]; }
is_number() { [ "$(number_of "$installed" 2> /dev/null)" = "$1" ]; }
# The build of the server that runs, which fills its folder as it starts.
server_is() {
  [ "$(plutil -extract build raw -o - "$data/config/changes.json" \
    2> /dev/null)" = "$1" ]
}
gold() { "$work/hand" find "$(pid)" bar > /dev/null; }
times_asked() { grep -c "GET /$1 .* 200" "$out/asked" || true; }
asked_again() { [ "$(times_asked "$1")" -gt "$2" ]; }
closed() {
  in_place | awk '{ print $1 }' | xargs kill
  until_true "end of the one in Applications" none_in_place
}
# Opens the one in Applications at the chat 2.
opened() {
  open "$installed" --args --chat=2
  until_true "Ruddr running" one_runs
}
# Opens version 1 on what the feed's folder holds, waits until it has asked
# for the file $1, and holds that nothing came of it.
changes_nothing() {
  before=$(times_asked "$1")
  opened
  until_true "ask for $1" asked_again "$1" "$before"
  for _ in $(seq 15); do
    ! gold || failed "Reopen is gold"
    sleep 1
  done
  shot "$2"
  closed
  sleep 5
  is_number "$first" || failed "version 1 was replaced"
}

echo "== Version 1, and version 2 from the next commit"
ready_to_build
first_build=$(git rev-parse HEAD)
built "$work/1" --build-name=1.0.0 --dart-define=RUDDR_VERSION=1.0.0
first=$number
git -c user.name=look -c user.email=look@localhost commit -q --allow-empty \
  -m 'Version 2'
second_build=$(git rev-parse HEAD)
built "$work/2" --build-name=1.1.0 --dart-define=RUDDR_VERSION=1.1.0
second=$number
echo "1 is $first, of $first_build; 2 is $second, of $second_build"

echo "== Their feed"
python3 -u -m http.server --bind 127.0.0.1 --directory "$feed" 0 \
  > "$work/serves" 2> "$out/asked" &
serves=$!
until_true "server of the feed" grep -q 'port [0-9]' "$work/serves"
address=http://127.0.0.1:$(sed -n 's/.* port \([0-9]*\) .*/\1/p' "$work/serves")
for key in right wrong; do
  "$OPENSSL" genpkey -algorithm ed25519 -out "$work/$key.pem"
done
public=$("$OPENSSL" pkey -in "$work/right.pem" -pubout -outform DER |
  tail -c 32 | base64)
for each in "$work/1/Ruddr.app" "$work/2/Ruddr.app"; do
  /usr/libexec/PlistBuddy -c "Set :SUFeedURL $address/appcast.xml" \
    -c "Set :SUPublicEDKey $public" "$each/Contents/Info.plist"
  codesign --force --sign - --preserve-metadata=entitlements "$each"
done
ruddr_flutter/macos/disk_image/make.sh "$work/2/Ruddr.app" "$work/Ruddr.dmg"
cat > "$work/latest.json" << JSON
{"version": "1.1.0", "build": "$second_build", "buildNumber": $second, "changes": [{"file": "1.1.0", "type": "feat", "text": "Adds a window for each chat.", "version": "1.1.0", "release": "line"}]}
JSON
# Puts out the disk image, with a feed signed by the key $1.
puts_out() {
  cp "$work/Ruddr.dmg" "$feed/Ruddr.dmg"
  tool/appcast.sh --image "$feed/Ruddr.dmg" --url "$address/Ruddr.dmg" \
    --version 1.1.0 --number "$second" --macos 13.0 \
    --latest "$work/latest.json" --key "$work/$1.pem" "$feed/appcast.xml"
}

echo "== Version 1 in Applications, with two chats"
ditto "$work/1/Ruddr.app" "$installed"
open "$installed"
until_true "server registered" registered
until_true "version 1's server" server_is "$first_build"
until_true "database" test -s "$data/ruddr.db"
sleep 5
closed
for chat in "1, 'Atlas'" "2, 'Harbor'"; do
  sqlite3 "$data/ruddr.db" "INSERT INTO chat (id, name, agentKind, cwd, createdAt) VALUES ($chat, 'claude', '$HOME', $(date +%s)000)"
done
launchctl kickstart -k "$server"

echo "== A feed signed by another key"
puts_out wrong
changes_nothing appcast.xml 1-another-key

echo "== A disk image changed since it was signed"
puts_out right
printf 'x' | dd of="$feed/Ruddr.dmg" bs=1 seek=4096 conv=notrunc 2> /dev/null
changes_nothing Ruddr.dmg 2-changed-image

echo "== The right ones"
puts_out right
opened
until_true "gold Reopen" gold
is_number "$first" || failed "version 2 went in before a click"
shot 3-gold
"$work/hand" rest "$(pid)" bar
shot 4-what-it-brings
# Version 2 reads the view once, so it's copied as it's there.
while :; do
  cp "$handed" "$out/handed_view.json" 2> /dev/null || true
  sleep 0.05
done &
watches=$!
older=$(pid)
"$work/hand" press "$older" bar
opened_again() { one_runs && [ "$(pid)" != "$older" ] && is_number "$second"; }
until_true "version 2 opened by the click" opened_again
in_place
until_true "version 2's server" server_is "$second_build"
shot 5-version-2
kill "$watches"
cat "$out/handed_view.json"
grep -q -- '"--chat=2"' "$out/handed_view.json" ||
  failed "the view handed over isn't the chat 2"
[ ! -e "$handed" ] || failed "version 2 left the view for a later start"
codesign --verify --deep --strict "$installed"
closed

echo "== Quitting instead"
rm -rf "$installed"
ditto "$work/1/Ruddr.app" "$installed"
opened
until_true "gold Reopen" gold
"$work/hand" quit "$(pid)"
until_true "version 2 put in" is_number "$second"
sleep 5
none_in_place || failed "Ruddr opened by itself after you quit it"
open "$installed"
until_true "Ruddr running" one_runs
shot 6-after-quitting
