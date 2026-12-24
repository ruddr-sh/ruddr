#!/usr/bin/env bash
# That the `chromium` on PATH shows a page, headless, or it ends with its
# own words (L543; L547): what the tests that start Chromium lean on, so a
# Chromium that can't fails one check, rather than each such test waiting
# 30 s for it. It runs wherever they run, a land's machine or a GitHub
# runner (tool/ci/app.sh, tool/ci/runner.sh page), and writes only its
# profile, under the home folder, where snap's Chromium may write, which
# goes once it ended.
#
#   tool/ci/page.sh
set -euo pipefail
profile=$(mktemp -d "$HOME/ruddr-chromium-XXXXXX")
trap 'rm -rf "$profile"' EXIT
page=$(chromium --headless=new --disable-gpu --no-first-run \
  --user-data-dir="$profile" \
  --dump-dom 'data:text/html,<p id="shown">')
case $page in
  *'id="shown"'*) echo "chromium shows a page" ;;
  *)
    echo "page.sh: chromium showed no page" >&2
    exit 1
    ;;
esac
