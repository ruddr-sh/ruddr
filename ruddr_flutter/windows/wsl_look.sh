#!/usr/bin/env bash
# What Windows shows, says and returns as WSL is installed, and what a new
# Ubuntu asks (S588), on a GitHub runner alone, through the Look workflow
# (.github/workflows/look.yml). It draws what it saw into <folder>:
#
#   ruddr_flutter/windows/wsl_look.sh <folder>
#
#   report.md   each step: its command, who ran it, what it returned, how
#               long it took, what it downloaded, and its words
#   *.png       the screen while a step showed something
#
# It never runs on a PC of yours: it removes WSL and its distributions,
# turns a feature of Windows off, makes two people and changes what Windows
# asks before it gives a program an administrator's rights.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_OS:-}" != Windows ] ||
  [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "wsl_look.sh: it runs on GitHub's Windows runner alone" >&2
  exit 64
fi
if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: wsl_look.sh <folder>" >&2
  exit 2
fi
mkdir -p "$1"
windows=$(cd "$(dirname "$0")" && pwd)

MSYS_NO_PATHCONV=1 powershell.exe -NoProfile -ExecutionPolicy Bypass \
  -File "$(cygpath -w "$windows/wsl_look.ps1")" \
  -Out "$(cygpath -w "$(cd "$1" && pwd)")"
