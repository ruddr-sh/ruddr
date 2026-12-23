#!/usr/bin/env bash
# Whether WSL, and what runs in it, comes back after a restart that nobody
# signs in to (S647), on a GitHub runner alone, through the Look workflow
# (.github/workflows/look.yml). It draws what it saw into <folder>:
#
#   ruddr_flutter/windows/restart_look.sh <folder>
#
#   report.md   each part: what was tried, what Windows returned, and what
#               ran in WSL then, second by second
#   *.png       the screen while a part showed something
#
# It never runs on a PC of yours: it makes two people, tasks of theirs and
# an Ubuntu, signs them in and out, ends WSL whole several times, and
# changes what Windows asks before it gives a program an administrator's
# rights.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_OS:-}" != Windows ] ||
  [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "restart_look.sh: it runs on GitHub's Windows runner alone" >&2
  exit 64
fi
if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: restart_look.sh <folder>" >&2
  exit 2
fi
mkdir -p "$1"
windows=$(cd "$(dirname "$0")" && pwd)

MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass \
  -File "$(cygpath -w "$windows/restart_look.ps1")" \
  -Out "$(cygpath -w "$(cd "$1" && pwd)")"
