#!/bin/sh
# Installs Cursor's SDK beside the reader that reads Cursor's history
# through it (S186; cursor/reader.mjs), as `dart pub get` gets the
# server's packages: those cursor/package-lock.json locks, with `npm ci
# --prefer-offline --omit=optional --ignore-scripts`, into cursor/
# node_modules, which git ignores. Nothing runs when they're there as that
# lock says already. Calls run one at a time, under a lock, so tests that
# start together install once, and none reads a node_modules being made.
#
#   tool/cursor_sdk.sh
#
# npm is the one on PATH, else nvm's newest Node's: a land's check runs in
# the server's environment, whose PATH may hold no npm, and Cursor's own
# folder holds a Node but no npm. What npm says goes to the error output,
# so a script that prints a path, as tool/test_server.sh does, can call it.
set -eu

package=$(cd "$(dirname "$0")/.." && pwd)
folder="$package/cursor"
want=$(sha256sum "$folder/package-lock.json" | cut -c1-64)
stamp="$folder/node_modules/.ruddr-lock"

installed() {
  [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$want" ]
}

installed && exit 0
exec 9>"$folder/.install.lock"
flock 9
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
  echo "cursor_sdk.sh: no npm on PATH or in nvm's Nodes: install Node with npm, then run it again" >&2
  exit 1
fi

cd "$folder"
# npm runs on the Node beside it.
PATH="$(dirname "$npm"):$PATH" "$npm" ci --prefer-offline --omit=optional \
  --ignore-scripts --no-audit --no-fund >&2
printf '%s\n' "$want" >"$stamp"
