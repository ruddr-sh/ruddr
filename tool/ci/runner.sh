#!/usr/bin/env bash
# Gives a GitHub runner what a part's tests take from the machine that runs
# them and the runner's image lacks (S399; docs/probes/s366-clean-runner.md
# §1 and §2), each need named once:
#
#   hc        hc's core, 0.1.18 as SPEC.md has it, from its releases, its
#             archive checked against the sum its manifest gave, on PATH
#             and as HC_BIN, for the tests that start a scratch core of
#             their own;
#   grok      Grok's own Node, which Grok's reader runs on, as the runner's
#             Node (24, at least the 22.13 the SDK needs), where Grok keeps
#             its runtimes, and Cursor's SDK beside the reader
#             (ruddr_server/tool/grok_sdk.sh);
#   shells    zsh and fish, so no login shell's test skips;
#   user      systemd's user manager, with its bus, which a land's runner
#             and the guard start their scopes in;
#   chromium  a `chromium` on PATH, by that name, as the app's page tests
#             start it.
#
#   tool/ci/runner.sh hc grok shells
#
# It runs on a GitHub runner alone (GITHUB_ACTIONS), as it writes into the
# home and the system: never on a machine of yours.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ]; then
  echo "runner.sh: it sets up a GitHub runner, and this isn't one" >&2
  exit 64
fi
root=$(cd "$(dirname "$0")/../.." && pwd)

give_hc() {
  version=0.1.18
  sum=5b2f97cb4b2a9d7a6b2cc5942628203ed9fbb7cc0c2b4b09ad8a6f5648e246b7
  folder="$RUNNER_TEMP/hc"
  mkdir -p "$folder"
  curl -fsSL -o "$folder/hc.tar.gz" \
    "https://releases.herdr.dev/core/$version/herdr-core-linux-x86_64.tar.gz"
  echo "$sum  $folder/hc.tar.gz" | sha256sum -c -
  tar -xzf "$folder/hc.tar.gz" -C "$folder"
  rm "$folder/hc.tar.gz"
  ln -sf herdr-core "$folder/hc"
  "$folder/hc" --version
  echo "$folder" >> "$GITHUB_PATH"
  echo "HC_BIN=$folder/hc" >> "$GITHUB_ENV"
}

give_grok() {
  node=$(command -v node)
  mkdir -p "$HOME/.grok/runtime/runner/node/bin"
  ln -sf "$node" "$HOME/.grok/runtime/runner/node/bin/node"
  "$HOME/.grok/runtime/runner/node/bin/node" --version
  "$root/ruddr_server/tool/grok_sdk.sh"
}

give_shells() {
  sudo apt-get update -qq
  sudo apt-get install -y -qq zsh fish > /dev/null
  zsh --version
  fish --version
}

give_user() {
  uid=$(id -u)
  sudo loginctl enable-linger "$(id -un)"
  # The manager's bus comes once it started.
  tries=0
  until [ -S "/run/user/$uid/bus" ]; do
    tries=$((tries + 1))
    if [ "$tries" -gt 60 ]; then
      echo "runner.sh: no user manager's bus at /run/user/$uid/bus" >&2
      exit 1
    fi
    sleep 1
  done
  echo "XDG_RUNTIME_DIR=/run/user/$uid" >> "$GITHUB_ENV"
  echo "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$uid/bus" >> "$GITHUB_ENV"
  # A scope starts in it, as the guard's and a land's runner's do.
  XDG_RUNTIME_DIR="/run/user/$uid" \
    DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
    systemd-run --user --scope true
}

give_chromium() {
  if command -v chromium > /dev/null; then
    command -v chromium
    return
  fi
  folder="$RUNNER_TEMP/chromium"
  mkdir -p "$folder"
  ln -sf "${CHROME_BIN:-$(command -v google-chrome)}" "$folder/chromium"
  echo "$folder" >> "$GITHUB_PATH"
}

for need in "$@"; do
  case $need in
    hc | grok | shells | user | chromium) "give_$need" ;;
    *)
      echo "runner.sh: no need $need: hc, grok, shells, user or chromium" >&2
      exit 64
      ;;
  esac
done
