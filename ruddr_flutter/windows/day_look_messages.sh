#!/usr/bin/env bash
# The part `messages` of a day with Ruddr on Windows, through the Look workflow,
# whose script takes a folder alone (A531): what it goes through, and what it
# draws, are day_look.sh's to say.
set -euo pipefail
exec bash "$(dirname "$0")/day_look.sh" "${1:-}" messages
