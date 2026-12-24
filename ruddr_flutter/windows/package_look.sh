#!/usr/bin/env bash
# What the Windows package does on a real Windows (A406; platform.md, *How
# people get it*), on a GitHub runner alone, through the Look workflow
# (.github/workflows/look.yml): it installs, sets its server up in WSL,
# shows a call and opens it by a click, starts WSL as at your sign-in, has
# the firewall let your phone in, takes an update and is removed. It draws
# what it saw into <folder>:
#
#   ruddr_flutter/windows/package_look.sh <folder>
#
#   report.md     a line for each thing checked: held, failed, or not shown,
#                 as where a line it rests on wasn't held
#   firewall.txt  every rule Windows' firewall holds for the package, once
#                 it's installed, listens, is updated and removed, and as
#                 its network turns Public (A410, A444)
#   shown.txt     what the windows say, as their accessibility reads it out
#   *.png         the screen at each step
#   *.log         what the builds and WSL said
#
# It gives the runner's WSL an Ubuntu with systemd, and builds the server
# there (package/look_wsl.sh). Where that WSL doesn't run, or the server
# doesn't build there, the packages carry a stand-in no one can set up, and
# what needs WSL is reported as not shown.
#
# It makes three packages with the test's identity: 1.0.0, the app; 1.0.1,
# the app on made-up chats that makes one call
# (integration_test/package_call.dart); and 1.0.2, the app again, as an
# update. package_look.ps1 signs them with a certificate it makes and
# throws away, then goes through them. It never runs on a PC of yours: it
# installs, writes the registry and stops WSL.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_OS:-}" != Windows ]; then
  echo "package_look.sh: it runs on GitHub's Windows runner alone" >&2
  exit 64
fi
if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: package_look.sh <folder>" >&2
  exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
windows=$(cd "$(dirname "$0")" && pwd)
app=$(dirname "$windows")
work=$(cygpath -u "$RUNNER_TEMP")/ruddr-package
mkdir -p "$work/standin/ruddr"
export WSL_UTF8=1

distro=Ubuntu-24.04
# A command in the runner's WSL, as $1, from this folder.
in_wsl() {
  local user=$1
  shift
  MSYS_NO_PATHCONV=1 wsl.exe -d "$distro" -u "$user" \
    --cd "$(cygpath -w "$windows")" --exec "$@"
}

# The WSL and the server's build there go on beside the first package's.
(
  # WSL opens a window of its own, its welcome, over the app's as its first
  # distribution goes in, unless this mark of its says you've seen it.
  MSYS_NO_PATHCONV=1 reg.exe add \
    'HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss' \
    /v OOBEComplete /t REG_DWORD /d 1 /f
  MSYS_NO_PATHCONV=1 wsl.exe --install "$distro" --no-launch --web-download
  in_wsl root bash package/look_wsl.sh prepare
  # The next start has its systemd.
  wsl.exe --terminate "$distro"
  in_wsl you bash package/look_wsl.sh stage "$(cygpath -m "$work")/server"
) > "$out/wsl.log" 2>&1 &
staging=$!

printf '#!/bin/sh\necho "install.sh: a stand-in, which sets up nothing." >&2\nexit 1\n' \
  > "$work/standin/ruddr/install.sh"
stage_standin() {
  rm -rf "$app/server"
  mkdir -p "$app/server"
  tar -czf "$app/server/ruddr.tar.gz" -C "$work/standin" ruddr
  cp "$work/standin/ruddr/install.sh" "$app/server/"
}

stage_standin
RUDDR_PACKAGE_TARGET=integration_test/package_call.dart \
  "$windows/package.sh" "$work/call" 1.0.1 > "$out/package-call.log" 2>&1

if wait "$staging" && [ -f "$work/server/ruddr.tar.gz" ]; then
  rm -rf "$app/server"
  cp -R "$work/server" "$app/server"
else
  distro=
fi
"$windows/package.sh" "$work/first" 1.0.0 > "$out/package-first.log" 2>&1
"$windows/package.sh" "$work/next" 1.0.2 > "$out/package-next.log" 2>&1

# Windows' own PowerShell, which reaches its notifications.
MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass \
  -File "$(cygpath -w "$windows/package_look.ps1")" \
  -First "$(cygpath -w "$work/first/Ruddr.msix")" \
  -Call "$(cygpath -w "$work/call/Ruddr.msix")" \
  -Next "$(cygpath -w "$work/next/Ruddr.msix")" \
  -Out "$(cygpath -w "$out")" \
  -Distro "$distro"
