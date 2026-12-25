#!/usr/bin/env bash
# A day with Ruddr on Fedora, in a container, through the Look workflow, whose
# script takes a folder alone (L624): what it goes through, and what it leaves,
# are day_look.sh's to say.
set -euo pipefail
exec bash "$(dirname "$0")/day_look.sh" "${1:-}" fedora
