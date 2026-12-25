#!/usr/bin/env bash
# A day with Ruddr on a real Windows, after its first start (A531), on a
# GitHub runner alone, through the Look workflow (.github/workflows/look.yml):
# the app's package and a stand-in for the agent (day_look_agent.py), which
# asks nobody anything.
#
#   ruddr_flutter/windows/day_look.sh <folder> [<part>…]
#
# This one, with no part, makes the package, 1.0.1. With a run of
# first_look.sh's in `from`, that one's package, 1.0.0, is kept beside it as
# the older one the update starts from. Then these go through the parts with
# it, side by side, this one's run in `from`, each in under 30 minutes:
#
#   day_look_messages.sh  messages: a chat, an Allow?, pictures and files from
#                         Windows, and what goes out to it: a link, VS Code,
#                         Copy, the terminal's paste
#   day_look_window.sh    window: minimized, closed, opened twice, moved, and
#                         the notifications that come meanwhile
#   day_look_kept.sh      kept: where its window opens, at each scale
#   day_look_one.sh       one: opened again however its window stands, five at
#                         once, while it hangs, and Reopen
#   day_look_closed.sh    closed: with its window closed, its icon, its menu,
#                         what calls you, its end, and a new version
#   day_look_rests.sh     rests: what it takes, open and closed
#   day_look_server.sh    server: WSL stopped under it, an update, and what
#                         stays once it's uninstalled, and installed again
#   day_look_looks.sh     looks: its demo at 100, 150 and 200 %, light and
#                         dark, in a small window
#   day_look_screens.sh   screens: two of them, and the second gone
#
# What each draws into <folder>:
#
#   report.md   a line for each thing checked: held, failed, or not shown
#   *.png       the screen at each step, named by its part and its step
#   shown.txt   what the app's window says at each, as it tells a screen reader
#   agent.log   what reached the stand-in agent, as it came
#   *.txt, *.log  what a step wrote down, named by it
#
# A part's folder never holds the package: its pictures and logs alone.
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
  echo "usage: day_look.sh <folder> [<part>…]" >&2
  exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
shift
parts=$*
windows=$(cd "$(dirname "$0")" && pwd)
temp=$(cygpath -u "$RUNNER_TEMP")

if [ -z "$parts" ]; then
  if [ -f "$out/Ruddr.msix" ] && [ -f "$out/Ruddr.cer" ]; then
    mv "$out/Ruddr.msix" "$out/Older.msix"
    mv "$out/Ruddr.cer" "$out/Older.cer"
  fi
  find "$out" -mindepth 1 -maxdepth 1 ! -name 'Older.*' -exec rm -rf {} +
  # A build's number is the commits in its history, and the checkout has one
  # alone: each look's build was numbered as the last, so that Ruddr rightly
  # saw nothing newer in its update.
  git -C "$windows" fetch --quiet --unshallow origin
  work=$temp/ruddr-package
  mkdir -p "$work"
  . "$windows/look_server.sh"
  build_server "$work/server" > "$out/wsl.log" 2>&1
  carry_server "$work/server"
  "$windows/package.sh" "$work/day" 1.0.1 > "$out/package.log" 2>&1
  cp "$work/day/Ruddr.msix" "$out/"
  # Signs it, and no more.
  MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass \
    -File "$(cygpath -w "$windows/first_look.ps1")" -Out "$(cygpath -w "$out")"
  exit 0
fi

packages=$temp/ruddr-packages
mkdir -p "$packages"
if [ ! -f "$out/Ruddr.msix" ] || [ ! -f "$out/Ruddr.cer" ]; then
  echo "day_look.sh: name in \`from\` a run of day_look.sh's on windows-latest, which makes the package" >&2
  exit 2
fi
mv "$out"/Ruddr.* "$packages/"
if [ -f "$out/Older.msix" ]; then mv "$out"/Older.* "$packages/"; fi
# The rest of what that look drew is its own.
find "$out" -mindepth 1 -maxdepth 1 -exec rm -rf {} +

# Windows' own PowerShell, which reaches its accessibility.
MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass \
  -File "$(cygpath -w "$windows/day_look.ps1")" \
  -Out "$(cygpath -w "$out")" -Packages "$(cygpath -w "$packages")" \
  -Parts "$parts"
