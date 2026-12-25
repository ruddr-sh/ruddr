#!/usr/bin/env bash
# Ruddr's first start on a Windows with no WSL (A466; startup.md, *The first
# minutes*), on a GitHub runner alone, through the Look workflow
# (.github/workflows/look.yml): from the package just installed, by Install
# WSL alone, to the stop that asks which agent you use.
#
#   ruddr_flutter/windows/first_look.sh <folder> [<part>…]
#
# It takes its parts by name, a run for each few of them, short enough to end
# before 30 minutes: GitHub has lost the machine of longer ones, and keeps
# nothing of a machine it loses. This one, with no part, makes the package.
# Then these go through the parts with it, side by side, this one's run in
# `from`:
#
#   first_look_by_itself.sh   new, closed: Ruddr puts WSL in by itself
#   first_look_by_hand.sh     by-hand: `wsl --install` is run beside it
#   first_look_not_opened.sh  not-opened: an Ubuntu nobody has opened
#   first_look_refused.sh     refused, restart: what Windows says no to
#   first_look_named.sh       named: a person whose name has a space and an
#                             accent, on to the agent they pick
#   first_look_own_wsl.sh     own-wsl: what Windows' own wsl.exe does there,
#                             with no Ruddr
#
# first_look_restart.sh goes through it too, on Linux: a Windows 10 that it
# makes there, which restarts (A511).
#
# What each draws into <folder>:
#
#   report.md   a line for each thing checked: held, failed, or not shown,
#               as where a line it rests on wasn't held
#   *.png       the screen at each stop, named by its part and its stop
#   shown.txt   what the app's window says at each of them, as it tells a
#               screen reader
#   Ruddr.msix  the package it went through, and Ruddr.cer, what it's signed
#               with
#   marks.txt   what there is of WSL, change by change, as it goes in by hand
#   who.txt     each call of Windows' own small wsl.exe while there's no WSL,
#               what it came from, and which were ended (who_starts.ps1)
#   machine.txt the machine each minute: its memory, its processor, and
#               whether GitHub still answers it (look_watch.ps1, which ends a
#               look that takes too long, so that its folder is kept)
#   *.log       what the builds said
#
# Each part begins with no WSL, no distribution and no Ruddr: a new PC, of a
# person whom Windows asks, and who says No, then Yes; Ruddr closed as Ubuntu
# downloads, and opened again; `wsl --install` run by hand beside it; an
# Ubuntu nobody has opened; a PC whose rules refuse it; and one that waits for
# a restart, which no runner of Windows can do.
#
# windows-latest is GitHub's newest Windows. windows-2022 is the oldest it has,
# with Windows 10's desktop and its old WSL on: each part goes there too (A508).
#
# On windows-11-arm, whose processor Ruddr's server isn't made for, it goes as
# far as Ruddr saying so (A495), by this script, with that package in `from`
# too, since nothing builds there.
#
# It never runs on a PC of yours: it takes WSL out with every distribution in
# it, makes two people and signs one in, turns a part of Windows off, and
# changes what Windows asks before it gives a program an administrator's
# rights.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_OS:-}" != Windows ] ||
  [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "first_look.sh: it runs on GitHub's Windows runner alone" >&2
  exit 64
fi
if [ $# -lt 1 ] || [ -z "$1" ]; then
  echo "usage: first_look.sh <folder> [<part>…]" >&2
  exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
shift
parts=$*
if [ "${RUNNER_ARCH:-}" = ARM64 ]; then
  parts=arm
fi
windows=$(cd "$(dirname "$0")" && pwd)

if [ -n "$parts" ]; then
  if [ ! -f "$out/Ruddr.msix" ] || [ ! -f "$out/Ruddr.cer" ]; then
    echo "first_look.sh: name in \`from\` a run of first_look.sh's on windows-latest, which makes the package" >&2
    exit 2
  fi
  # The rest of what the earlier look drew is its own.
  find "$out" -mindepth 1 -maxdepth 1 ! -name 'Ruddr.*' -exec rm -rf {} +
else
  work=$(cygpath -u "$RUNNER_TEMP")/ruddr-package
  mkdir -p "$work"
  . "$windows/look_server.sh"
  build_server "$work/server" > "$out/wsl.log" 2>&1
  carry_server "$work/server"
  "$windows/package.sh" "$work/first" 1.0.0 > "$out/package.log" 2>&1
  # Signed anew, never taken for signed by what an earlier look left.
  rm -f "$out/Ruddr.cer"
  cp "$work/first/Ruddr.msix" "$out/"
fi

# Windows' own PowerShell, which reaches its accessibility.
MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass \
  -File "$(cygpath -w "$windows/first_look.ps1")" \
  -Out "$(cygpath -w "$out")" -Parts "${parts:-package}"
