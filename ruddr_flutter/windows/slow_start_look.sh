#!/usr/bin/env bash
# Whether the app's start at a sign-in gets a slow Ubuntu to its server
# (A481), on a GitHub runner alone, through the Look workflow
# (.github/workflows/look.yml). It draws what it saw into <folder>:
#
#   ruddr_flutter/windows/slow_start_look.sh <folder>
#
#   build.log   what the app's build said
#   report.md   each part: what was tried, and what ran in WSL then, second
#               by second
#   *.png       the screen while a part showed something
#
# It never runs on a PC of yours: it does what restart_look.sh does there,
# but for its tasks, with the app it builds from this checkout.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_OS:-}" != Windows ] ||
  [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "slow_start_look.sh: it runs on GitHub's Windows runner alone" >&2
  exit 64
fi
if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: slow_start_look.sh <folder>" >&2
  exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
windows=$(cd "$(dirname "$0")" && pwd)
app=$(dirname "$windows")

(cd "$app" && flutter build windows --release) > "$out/build.log" 2>&1 || {
  tail -n 60 "$out/build.log" >&2
  exit 1
}

MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass \
  -File "$(cygpath -w "$windows/restart_look.ps1")" \
  -Out "$(cygpath -w "$out")" \
  -App "$(cygpath -w "$app/build/windows/x64/runner/Release")"
