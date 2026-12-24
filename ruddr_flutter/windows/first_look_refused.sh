#!/usr/bin/env bash
# Ruddr's first start on a Windows with no WSL, where Windows says no: a PC
# whose rules refuse it, and one that waits for a restart, which no runner can
# do.
# It goes through the Look workflow, with a run of first_look.sh's in `from`
# for its package; first_look.sh says what it draws into <folder>:
#
#   ruddr_flutter/windows/first_look_refused.sh <folder>
set -euo pipefail
exec bash "$(dirname "$0")/first_look.sh" "${1:-}" refused restart
