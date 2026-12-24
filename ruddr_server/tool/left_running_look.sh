#!/usr/bin/env bash
# What a chat left running ends with it on a Mac (S628), on GitHub's Mac
# runner, through the Look workflow (.github/workflows/look.yml), where no
# one looks at its screen: on macOS, hc's core is an app of its own, Herdr
# Core, which macOS may ask about once. It runs left_running_test.dart, and
# beside it left_running_end_test.dart, what a chat's program left ends as
# that program ends by itself (S637), on a scratch core of each hc it's
# tested on: the one config/hc.txt names, and 0.1.18, the last whose end of
# a terminal ended what it left running itself; each fetched by
# tool/hc_fetch.sh and checked against its sum. It writes into <folder>:
#
#   ruddr_server/tool/left_running_look.sh <folder>
#
#   summary.txt                  the system, and each hc's run and its end
#   left-running-<version>.txt   what dart test printed of both files
#
# It runs on a GitHub runner alone (GITHUB_ACTIONS), as it starts hc's
# core: never on a machine of yours.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ]; then
  echo "left_running_look.sh: it runs on a GitHub runner alone, as it starts hc's core" >&2
  exit 64
fi
looks=$(cd "$1" && pwd)
root=$(cd "$(dirname "$0")/../.." && pwd)
"$root/tool/ci/fetch.sh" ruddr_client ruddr_server
cd "$root/ruddr_server"

# 0.1.18's sha256 for this machine, as its manifest gives it
# (releases.herdr.dev/core/0.1.18/manifest.json).
case $(uname -s)-$(uname -m) in
  Darwin-arm64) old=77d8af092e25ae650f4424d6dad27514f6916a11d807fb0752858cd27c21e4fc ;;
  Darwin-x86_64) old=15a12b80e93ec4e074dbdb82fa8a66e529857abfbdfb456f94d5116dc438fedc ;;
  Linux-x86_64) old=5b2f97cb4b2a9d7a6b2cc5942628203ed9fbb7cc0c2b4b09ad8a6f5648e246b7 ;;
  Linux-aarch64) old=cf33393cf950bb763734dc3e16610ab9daf8492391a4ef0de56026cd7f752853 ;;
  *)
    echo "left_running_look.sh: no hc 0.1.18 for $(uname -sm)" >&2
    exit 1
    ;;
esac
temp=${RUNNER_TEMP:-/tmp}
tested=$(tool/hc_fetch.sh "$temp/hc-tested")
older=$(tool/hc_fetch.sh "$temp/hc-0.1.18" 0.1.18 "$old")

uname -srm > "$looks/summary.txt"
if command -v sw_vers > /dev/null; then sw_vers >> "$looks/summary.txt"; fi
ended=0
for hc in "$tested" "$older"; do
  version=$("$hc" --version | cut -d' ' -f2)
  code=0
  HC_BIN=$hc dart test -r expanded test/agents/left_running_test.dart \
    test/agents/left_running_end_test.dart \
    > "$looks/left-running-$version.txt" 2>&1 || code=$?
  echo "hc $version: dart test ended with $code" >> "$looks/summary.txt"
  [ "$code" -eq 0 ] || ended=1
done
cat "$looks/summary.txt"
exit "$ended"
