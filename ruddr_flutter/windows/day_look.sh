#!/usr/bin/env bash
# A day with Ruddr on a real Windows, after its first start (A531), on a
# GitHub runner alone: the app's package and a stand-in for the agent
# (tool/ci/day_agent.py), which asks nobody anything. Every walk of it goes
# through the Walks workflow (.github/workflows/walks.yml), and one alone
# through Look (look.yml).
#
#   ruddr_flutter/windows/day_look.sh <folder> [<walk>…]
#
# With no walk, it makes two packages for them, of this commit, 1.0.1, and of
# the next one, 1.0.2, on windows-latest, and leaves them in <folder>, signed.
# With walks, it goes on from that <folder>, each in under 30 minutes, but
# `closed` and `rests`:
#
#   messages  a chat, an Allow?, pictures and files from Windows, and what goes
#             out to it: a link, VS Code, Copy, the terminal's paste
#   drops     what's dragged from Explorer and from a page in Edge
#   window    minimized, closed, opened twice, moved, and the notifications
#             that come meanwhile
#   taskbar   its button there, by each way it left and with each call up
#   keys      where what you type goes as its window comes back, by each way
#   kept      where its window opens, at each scale
#   one       opened again however its window stands, five at once, while it
#             hangs, and Reopen
#   closed    with its window closed: its icon, its menu, what calls you, its
#             end, and a new version
#   looks     its demo at 100, 150, 175 and 200 %, light and dark, in a small
#             window
#   screens   two of them, and the second gone
#   server    WSL stopped under it, an update, and what stays once it's
#             uninstalled, and installed again
#   gone      uninstalled with an agent at work and at rest, and put in again
#             (A554)
#   rests     what it takes, open and closed, over 20 minutes: a measure, which
#             no run of the walks takes
#
# What each draws into <folder>:
#
#   report.md   a line for each step (tool/walks.dart says how they read)
#   *.png       the screen at each step, named by its walk and its step, and
#               failed-*.png as one didn't hold
#   shown.txt   what the app's window says at each, as it tells a screen reader
#   agent.log   what reached the stand-in agent, as it came
#   *.txt, *.log  what a step wrote down, named by it
#
# A walk's folder never holds the packages: its pictures and logs alone.
#
# It never runs on a PC of yours: it takes WSL out with every distribution in
# it, stops WSL, makes people and signs one in, and takes the mouse, the keys
# and the clipboard.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_OS:-}" != Windows ] ||
  [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "day_look.sh: it runs on GitHub's Windows runner alone" >&2
  exit 64
fi
if [ $# -lt 1 ] || [ -z "$1" ]; then
  echo "usage: day_look.sh <folder> [<walk>…]" >&2
  exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
shift
walks=$*
windows=$(cd "$(dirname "$0")" && pwd)
temp=$(cygpath -u "$RUNNER_TEMP")

# Makes the package of the commit checked out, with the server in the folder
# $1, as version $2, and signs it as $out/$3.msix and $3.cer.
packs() {
  carry_server "$1"
  "$windows/package.sh" "$work/$2" "$2" >> "$out/package.log" 2>&1
  cp "$work/$2/Ruddr.msix" "$out/Ruddr.msix"
  # Signs it, and no more.
  MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass \
    -File "$(cygpath -w "$windows/first_look.ps1")" -Out "$(cygpath -w "$out")"
  if [ "$3" != Ruddr ]; then
    mv "$out/Ruddr.msix" "$out/$3.msix"
    mv "$out/Ruddr.cer" "$out/$3.cer"
  fi
}

if [ -z "$walks" ]; then
  find "$out" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
  # A build's number is the commits in its history, and the checkout has one
  # alone: each build was numbered as the last, so that Ruddr rightly saw
  # nothing newer in its update.
  if [ "$(git -C "$windows" rev-parse --is-shallow-repository)" = true ]; then
    git -C "$windows" fetch --quiet --unshallow origin
  fi
  work=$temp/ruddr-package
  mkdir -p "$work"
  . "$windows/look_server.sh"
  build_server "$work/older" > "$out/wsl.log" 2>&1
  packs "$work/older" 1.0.1 Older
  git -C "$windows" -c user.name=look -c user.email=look@localhost \
    commit --quiet --allow-empty -m 'The next version'
  build_server_again "$work/newer" >> "$out/wsl.log" 2>&1
  packs "$work/newer" 1.0.2 Ruddr
  exit 0
fi

packages=$temp/ruddr-packages
mkdir -p "$packages"
for each in Ruddr.msix Ruddr.cer Older.msix Older.cer; do
  if [ ! -f "$out/$each" ]; then
    echo "day_look.sh: a walk goes on from what left $each, this script with no walk named" >&2
    exit 2
  fi
  mv "$out/$each" "$packages/"
done
# The rest of what that look drew is its own.
find "$out" -mindepth 1 -maxdepth 1 -exec rm -rf {} +

# Windows' own PowerShell, which reaches its accessibility.
MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass \
  -File "$(cygpath -w "$windows/day_look.ps1")" \
  -Out "$(cygpath -w "$out")" -Packages "$(cygpath -w "$packages")" \
  -Parts "$walks"
