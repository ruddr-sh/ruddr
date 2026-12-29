#!/usr/bin/env bash
# The programs of ours that the server's tests start and that take long to
# build, a minute and a half each on a GitHub runner, built once for a land
# and handed to the machines of its tests, where each built its own (S735;
# docs/features/lands.md, The checks on GitHub): of a land's run
# (.github/workflows/ci.yml), the job `programs` builds them, and
# tool/test_build.sh takes one when a test first asks for it. The server is
# the one of them now, in one program with its tests' fixtures of a whole
# server (S821; ruddr_server/test/fixtures/servers.dart); the others take
# seconds.
#
#   tool/ci/programs.sh build <folder>
#   tool/ci/programs.sh names
#   tool/ci/programs.sh take <name> <folder>
#
# `build` builds them side by side, each into <folder>/<name>/ as one
# archive, which keeps a program's right to run where an artifact's own
# doesn't, and prints `program_<n>=<name>`, a line each, as GitHub's step
# outputs take them: none for a pull request that runs none of the server's
# tests, or for one that failed. <name> is the whole of a build's own, which
# ends in the key of its sources, its lock and its Dart (test_build.sh
# --name).
#
# `names` prints those names for the sources here, on one line, as the
# machine that runs the tests expects them.
#
# `take` puts the build <name> into <folder>, a new one, from the artifact
# of that name in this very run, and no other. While the job that builds it
# may still leave it, it looks again every 5 s, till RUDDR_PROGRAMS_BY, a
# time in seconds since 1970, once at least. When none comes it exits 1,
# having printed why. It asks GitHub with RUDDR_PROGRAMS_TOKEN, which the
# tests' own `gh` doesn't read, and waits a minute at most for each answer,
# as the tests that ask for the build wait behind it.
set -euo pipefail
cd "$(dirname "$0")/../.."
package=ruddr_server
targets=(bin/main.dart)
# The artifact the job leaves last, whatever it built.
over=programs-over

build() {
  local folder=$1 parts at pids=()
  if [ "${GITHUB_EVENT_NAME:-}" = pull_request ]; then
    parts=$(tool/ci/parts.sh --pull)
  else
    parts=$(tool/ci/parts.sh --all)
  fi
  if ! grep -qx 'server=true' <<< "$parts"; then
    echo "programs.sh: it runs none of the server's tests, so none is built" >&2
    return
  fi
  for at in "${!targets[@]}"; do
    one "$folder" "$((at + 1))" "${targets[$at]}" &
    pids+=($!)
  done
  # One that failed leaves the other: the tests' machines build it, and say
  # what's wrong with it.
  for at in "${!pids[@]}"; do
    wait "${pids[$at]}" ||
      echo "programs.sh: ${targets[$at]} failed" >&2
  done
}

# Builds <target>, the <n>th, and packs it.
one() {
  local folder=$1 n=$2 target=$3 began=$SECONDS executable built name
  executable=$(RUDDR_BUILDS_APART=1 tool/test_build.sh "$package" "$target")
  # Beside <build>/bundle/bin/<executable>, the build it comes from, which is
  # another where it's in one program with others.
  name=$(tool/test_build.sh --name "$package" "$target")
  built=$(dirname "$(dirname "$(dirname "$(dirname "$executable")")")")/$name
  mkdir -p "$folder/$name"
  tar -C "$built" -czf "$folder/$name/build.tar.gz" .
  echo "programs.sh: $target built and packed in $((SECONDS - began)) s" >&2
  echo "program_$n=$name"
}

names() {
  local target names=()
  for target in "${targets[@]}"; do
    names+=("$(tool/test_build.sh --name "$package" "$target")")
  done
  echo "${names[*]}"
}

take() {
  local name=$1 folder=$2 run="repos/$GITHUB_REPOSITORY/actions"
  local there id refused=0
  export GH_TOKEN=${RUDDR_PROGRAMS_TOKEN:-}
  while :; do
    # Both in one answer: with two, the job's last could come between them.
    if there=$(timeout 60 gh api "$run/runs/$GITHUB_RUN_ID/artifacts?per_page=100" \
      --jq '.artifacts[] | "\(.name) \(.id)"'); then
      refused=0
      id=$(awk -v name="$name" '$1 == name { print $2; exit }' <<< "$there")
      if [ -n "$id" ]; then
        if unpacked "$run/artifacts/$id/zip" "$folder"; then return; fi
        echo "what was handed over didn't come whole"
        return 1
      fi
      if grep -q "^$over " <<< "$there"; then
        echo 'the job that builds it ended without it'
        return 1
      fi
    else
      refused=$((refused + 1))
      if [ "$refused" = 2 ]; then
        echo 'GitHub twice gave no list of what was handed over'
        return 1
      fi
    fi
    if [ "$(date +%s)" -ge "${RUDDR_PROGRAMS_BY:-0}" ]; then
      echo 'none was handed over in time'
      return 1
    fi
    sleep 5
  done
}

# The archive in the artifact at <address>, unpacked into <folder>.
unpacked() {
  local got
  got=$(mktemp -d)
  mkdir -p "$2"
  timeout 60 gh api "$1" > "$got/artifact.zip" &&
    unzip -q "$got/artifact.zip" -d "$got" &&
    tar -C "$2" -xzf "$got/build.tar.gz" || {
    rm -rf "$got"
    return 1
  }
  rm -rf "$got"
}

case ${1:-} in
  build | names | take) "$@" ;;
  *)
    echo 'usage: programs.sh build <folder> | names | take <name> <folder>' >&2
    exit 64
    ;;
esac
