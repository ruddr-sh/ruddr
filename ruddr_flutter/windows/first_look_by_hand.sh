#!/usr/bin/env bash
# Ruddr's first start on a Windows with no WSL, where someone puts it in by
# hand: `wsl --install` is run beside Ruddr, and its Ubuntu's questions
# answered.
# It goes through the Look workflow, with a run of first_look.sh's in `from`
# for its package; first_look.sh says what it draws into <folder>:
#
#   ruddr_flutter/windows/first_look_by_hand.sh <folder>
set -euo pipefail
exec bash "$(dirname "$0")/first_look.sh" "${1:-}" by-hand
