#!/usr/bin/env bash
# What Windows' own wsl.exe does before WSL's package is in, on the runner as
# it is, with no Ruddr (A508): its version, what of WSL is on, and what each
# way to put WSL in returns and says.
# It goes through the Look workflow, with a run of first_look.sh's in `from`
# for its package; first_look.sh says what it draws into <folder>, where
# own-wsl-*.txt is what each call wrote:
#
#   ruddr_flutter/windows/first_look_own_wsl.sh <folder>
set -euo pipefail
exec bash "$(dirname "$0")/first_look.sh" "${1:-}" own-wsl
