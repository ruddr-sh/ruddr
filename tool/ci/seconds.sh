#!/usr/bin/env bash
# The table a part's jobs deal their test files by (A469; tool/ci/seconds.py
# table): each file's median seconds in the last checks that kept them, the
# newest three of the last twenty that passed, each job's as its artifact
# took-<part>-<shard> holds it (.github/workflows/ci.yml), written at
# <table>. It runs after a land (.github/workflows/after.yml), with gh
# reading the checks' runs as GH_TOKEN lets it.
#
#   tool/ci/seconds.sh app "$RUNNER_TEMP/seconds/app.txt"
#
# A table is only how well the jobs deal, never whether they pass, so
# whatever it can't read, runs or artifacts, it says and goes on: with no
# run that kept any, it writes no table, and passes.
set -euo pipefail
part=$1
table=$2
cd "$(dirname "$0")/../.."
root=$PWD
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if ! runs=$(gh run list --workflow ci.yml --status success --limit 20 \
  --json databaseId --jq '.[].databaseId'); then
  echo "seconds.sh: no checks' runs listed, so no table of $part's"
  exit 0
fi
kept=0
for run in $runs; do
  [ "$kept" -lt 3 ] || break
  gh run download "$run" --pattern "took-$part-*" --dir "$work/$run" \
    > /dev/null 2>&1 || continue
  compgen -G "$work/$run/*/*" > /dev/null || continue
  kept=$((kept + 1))
done
if [ "$kept" = 0 ]; then
  echo "seconds.sh: no check kept $part's seconds, so no table of $part's"
  exit 0
fi
mkdir -p "$(dirname "$table")"
python3 "$root/tool/ci/seconds.py" table "$table" "$work"/*/*/*
echo "seconds.sh: $part's table, $(wc -l < "$table") files, from $kept runs"
