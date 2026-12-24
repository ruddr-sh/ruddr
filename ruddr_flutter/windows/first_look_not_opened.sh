#!/usr/bin/env bash
# Ruddr's first start on a Windows where an Ubuntu went in and nobody has
# opened it: Install WSL opens it on its questions, which are answered.
# It goes through the Look workflow, with a run of first_look.sh's in `from`
# for its package; first_look.sh says what it draws into <folder>:
#
#   ruddr_flutter/windows/first_look_not_opened.sh <folder>
set -euo pipefail
exec bash "$(dirname "$0")/first_look.sh" "${1:-}" not-opened
