#!/usr/bin/env bash
# Ruddr's first start on a Windows with no WSL, for a person whose name has a
# space and an accent, as the folder Windows keeps their files in has (A508):
# by Install WSL alone, on to the agent they pick and its sign-in.
# It goes through the Look workflow, with a run of first_look.sh's in `from`
# for its package; first_look.sh says what it draws into <folder>:
#
#   ruddr_flutter/windows/first_look_named.sh <folder>
set -euo pipefail
exec bash "$(dirname "$0")/first_look.sh" "${1:-}" named
