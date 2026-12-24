#!/usr/bin/env bash
# Ruddr's first start on a Windows with no WSL, where Ruddr puts it in by
# itself: a person whom Windows asks says No, then Yes; and Ruddr is closed as
# Ubuntu downloads, and opened again.
# It goes through the Look workflow, with a run of first_look.sh's in `from`
# for its package; first_look.sh says what it draws into <folder>:
#
#   ruddr_flutter/windows/first_look_by_itself.sh <folder>
set -euo pipefail
exec bash "$(dirname "$0")/first_look.sh" "${1:-}" new closed
