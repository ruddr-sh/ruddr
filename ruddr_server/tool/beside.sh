#!/usr/bin/env bash
# Runs a check with steps started beside it, each waited for before it
# ends, whether the check passes or fails (S498; S471's map,
# docs/probes/s471-server-time.md, item 3), as the server part's check
# writes its tests' batches while it analyzes:
#
#   tool/beside.sh \
#     --beside batches 'dart run tool/test_batches.dart --batches 40 test/chats > .dart_tool/test_batches.txt' \
#     -- 'dart analyze && dart format --output=none --set-exit-if-changed lib test'
#
# Each step, after --beside, is its name and its command; the check, after
# --, is a command too; each a bash script run from here. The check's
# output goes out as it comes; each step's waits in a file of its own,
# its input none.
#
# Nothing here stops a step: each runs in this script's process group, as
# the check does, which a land's stop ends whole (landing.dart), and a
# check that fails waits for its steps as one that passes does.
#
# - Once the check ended, each step is waited for, in turn. One that
#   failed gives its output, then a line that names it and its exit; with
#   the check passed, one that passed says so, with its time.
# - It exits with the check's exit when it failed, else with the first
#   failed step's.
#
# It's written for the bash of macOS too, 3.2, as a checker there runs it.
set -u

usage() {
  echo 'usage: tool/beside.sh (--beside <name> <command>)... -- <command>' >&2
  exit 64
}

names=()
commands=()
check=
checked=0
while [ "$#" -gt 0 ]; do
  case $1 in
    --beside)
      [ "$#" -ge 3 ] || usage
      names[${#names[@]}]=$2
      commands[${#commands[@]}]=$3
      shift 3
      ;;
    --)
      [ "$#" -eq 2 ] || usage
      check=$2
      checked=1
      shift 2
      ;;
    *) usage ;;
  esac
done
[ "$checked" = 1 ] && [ "${#names[@]}" -gt 0 ] || usage

scratch=$(mktemp -d "${TMPDIR:-/tmp}/beside.XXXXXX") || exit 70
trap 'rm -rf -- "$scratch"' EXIT

# Each step, timed by the bash that runs it.
pids=()
for i in "${!names[@]}"; do
  /bin/bash -c '
    start=$SECONDS
    /bin/bash -c "$1"
    status=$?
    echo $((SECONDS - start)) > "$2"
    exit "$status"
  ' beside "${commands[$i]}" "$scratch/$i.time" \
    > "$scratch/$i.out" 2>&1 < /dev/null &
  pids[$i]=$!
done

/bin/bash -c "$check"
status=$?

ends=()
for i in "${!names[@]}"; do
  wait "${pids[$i]}"
  ends[$i]=$?
done

# Says step $1's output and that it failed, last.
failed() {
  cat "$scratch/$1.out"
  echo "${names[$1]}, started beside the check, failed with exit ${ends[$1]}"
}

if [ "$status" != 0 ]; then
  for i in "${!names[@]}"; do
    [ "${ends[$i]}" = 0 ] || failed "$i"
  done
  exit "$status"
fi

first=0
for i in "${!names[@]}"; do
  if [ "${ends[$i]}" = 0 ]; then
    echo "${names[$i]}, started beside the check, passed in" \
      "$(cat "$scratch/$i.time") s"
  fi
done
for i in "${!names[@]}"; do
  if [ "${ends[$i]}" != 0 ]; then
    failed "$i"
    [ "$first" != 0 ] || first=${ends[$i]}
  fi
done
exit "$first"
