#!/bin/sh
# Stop hook (S749; loading.md, A disk that takes no writes): sends its
# input, whole, as it came, to the server with the chat's token, through
# `ruddr hook stop`: Claude's last words of the turn it ends are in it, for a
# turn whose record your PC's disk doesn't take. It never holds the turn's
# end: its settings run it beside Claude, it prints nothing, whatever the
# server says, and it ends with 0. Claude's alone, which names no
# RUDDR_AGENT_KIND.
[ "${RUDDR_AGENT:-}" = 1 ] && [ -n "${RUDDR_TOKEN:-}" ] || { cat >/dev/null; exit 0; }
[ "${RUDDR_AGENT_KIND:-claude}" = claude ] || { cat >/dev/null; exit 0; }
. "${0%/*}/cli.sh"
"$(ruddr_cli)" hook stop >/dev/null 2>&1
exit 0
