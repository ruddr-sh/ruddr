#!/bin/sh
# Ruddr's browser for an agent's own sign-in (S580; SignIns.signInOwn): the
# agent's login runs it as BROWSER, xdg-open or open, with the address of
# its maker's page to open. It opens nothing: it keeps that address in the
# file RUDDR_SIGN_IN_PAGE names, whole or not at all, for the server to
# answer the app with, which opens it in your browser.
#
#   sign-in-page.sh [<flag>…] <address>
#
# The address is its last argument; a flag before it goes unread.
set -eu
[ $# -ge 1 ] && [ -n "${RUDDR_SIGN_IN_PAGE:-}" ] || exit 2
for address; do :; done
printf '%s\n' "$address" > "$RUDDR_SIGN_IN_PAGE.part"
mv -f "$RUDDR_SIGN_IN_PAGE.part" "$RUDDR_SIGN_IN_PAGE"
