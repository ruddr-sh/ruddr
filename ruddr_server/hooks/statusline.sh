#!/bin/sh
# Claude's status line (SPEC §23): `ruddr hook statusline` (S268) sends its
# input, as it came, to the server, which reads its usage windows, its model
# and its effort, stamps them with its own time, and labels its terminal
# only when they changed, as S222 and S48 say (StatusLines), while it runs
# your own status line, the one your settings set, with the same input, so
# the TUI looks as before, and with the server away too. Neither jq nor
# GNU's date is on every machine: the CLI is, found as cli.sh finds it.
. "${0%/*}/cli.sh"
exec "$(ruddr_cli)" hook statusline
