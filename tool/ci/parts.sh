#!/usr/bin/env bash
# Which of team.yaml's parts a change touches (S399; docs/features/lands.md,
# The checks on GitHub), by the land system's own reading of what it
# changes and of a part's paths (ruddr_server/tool/ci_touched.dart):
# `<part>=true` or `<part>=false`, a line each, in tool/ci/parts.txt's
# order, then each job's machines and its matrix's shards (L516),
# `<job>_jobs=<n>` and `<job>_shards=[1,…,<n>]`, as GitHub's step outputs
# take them. It fails, saying why, when the parts or the change can't be
# read.
#
#   tool/ci/parts.sh <from> <to>    the files changed from <from> to <to>
#   tool/ci/parts.sh --all          every part, as a run by hand takes them
#
# The workflow runs it on a pull request's merge commit, from its first
# parent, the base branch's tip: what the pull request changes once merged,
# as a land's patch changes the tip it lands on.
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
"$root/tool/ci/fetch.sh" ruddr_client ruddr_server
cd "$root/ruddr_server"
dart run tool/ci_touched.dart "$@"
