#!/bin/sh
# Installs Cursor's SDK beside the reader that reads Grok's conversations
# through it (S317, as S186's installed it beside Cursor's;
# grok/reader.mjs), as `dart pub get` gets the server's packages: those
# grok/package-lock.json locks, with `npm ci --prefer-offline
# --omit=optional --ignore-scripts`, into grok/node_modules, which git
# ignores. Nothing runs when they're there as that lock says already.
# Calls run one at a time, under a lock, so tests that start together
# install once, and none reads a node_modules being made.
#
#   tool/grok_sdk.sh
#   tool/grok_sdk.sh --check
#
# With --check, it installs nothing: it says whether they're there as the
# lock says, and exits 1 when they aren't. The Mac app's build checks so
# (S308), as nothing gets installed on a Mac.
#
# npm is the one on PATH, else nvm's newest Node's: a land's check runs in
# the server's environment, whose PATH may hold no npm, and Grok's own
# runtime holds a Node but no npm. What npm says goes to the error output,
# so a script that prints a path, as tool/test_server.sh does, can call it.
#
# On a Mac, which has no flock (S308), the lock is a link whose target is
# its holder's pid, made whole or not at all, which a call frees when that
# holder is gone; and where there's no sha256sum, as on an older macOS (27
# has one in /sbin), the hash is shasum's. The Mac app's build, which has
# no npm, takes the SDK from Linux: copy grok/node_modules there, with
# the stamp in it, as the SDK holds no native code (--omit=optional drops
# @cursor/sdk-darwin-*).
set -eu

package=$(cd "$(dirname "$0")/.." && pwd)
folder="$package/grok"
stamp="$folder/node_modules/.ruddr-lock"

# The SHA-256 of the file $1.
hash_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1"
  else
    shasum -a 256 "$1"
  fi | cut -c1-64
}
want=$(hash_of "$folder/package-lock.json")

installed() {
  [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$want" ]
}

installed && exit 0
if [ "${1:-}" = --check ]; then
  echo "grok_sdk.sh: Cursor's SDK isn't in grok/node_modules as grok/package-lock.json locks it: run tool/grok_sdk.sh where npm is, as on Linux, and copy grok/node_modules here, its .ruddr-lock with it" >&2
  exit 1
fi
if command -v flock >/dev/null 2>&1; then
  exec 9>"$folder/.install.lock"
  flock 9
else
  lock="$folder/.install.lock.holder"
  until ln -s "$$" "$lock" 2>/dev/null; do
    holder=$(readlink "$lock" 2>/dev/null || true)
    if [ -n "$holder" ] && ! kill -0 "$holder" 2>/dev/null; then
      rm -f "$lock"
    else
      sleep 1
    fi
  done
  trap 'rm -f "$lock"' EXIT
  trap 'exit 1' HUP INT TERM
fi
# Another call may have installed them while this one waited.
installed && exit 0

npm=$(command -v npm || true)
if [ -z "$npm" ]; then
  nvm=${NVM_DIR:-$HOME/.nvm}
  newest=$(ls "$nvm/versions/node" 2>/dev/null | sed 's/^v//' |
    sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)
  [ -n "$newest" ] && npm="$nvm/versions/node/v$newest/bin/npm"
fi
if [ -z "$npm" ] || [ ! -x "$npm" ]; then
  echo "grok_sdk.sh: no npm on PATH or in nvm's Nodes: install Node with npm, then run it again" >&2
  exit 1
fi

cd "$folder"
# npm runs on the Node beside it.
PATH="$(dirname "$npm"):$PATH" "$npm" ci --prefer-offline --omit=optional \
  --ignore-scripts --no-audit --no-fund >&2
printf '%s\n' "$want" >"$stamp"
