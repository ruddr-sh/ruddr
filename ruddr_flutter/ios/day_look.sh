#!/usr/bin/env bash
# A day with Ruddr on an iPhone (day_look.py), from the machine that holds the walk's PC to a Mac that holds the phone.
#
#   day_look.sh build <folder> <version> <number> <commit> [<older> <version> <number> <commit>]
#                                     the app and the hand; and, for the app's update (7.2 to 7.5), the app of an older
#                                     checkout of this repository
#   day_look.sh walk <folder> <part…> the phone, the road and the PC started; the parts walked
#   day_look.sh down <folder>         all of it stopped, and taken off the Mac; the PC's folder stays, for the next walk
#
#   DAY_MAC      ssh's words for the Mac, as `-i key ana@mac`
#   DAY_FOLDER   the walk's own folder on it, in its home (ruddr-day)
#   DAY_PC_SH    pc.sh, which starts and stops the walk's PC
#   DAY_PORT     the PC's first port; it takes that one and the two after it (18840)
#
# `build` leaves some 7 GB on the Mac, and more with an older app, which `down` takes away. <folder> gets the report (day_look.py).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
does=${1:?build, walk or down}
mkdir -p "${2:?a folder}"
out=$(cd "$2" && pwd)
shift 2
export DAY_FOLDER=${DAY_FOLDER:-ruddr-day} DAY_PORT=${DAY_PORT:-18840} DAY_PC=$out/pc DAY_PC_SH=${DAY_PC_SH:-pc.sh}
export DAY_ROAD=$((DAY_PORT + 22)) DAY_AT=$((DAY_PORT + 1)) DAY_HAND_PORT=$((DAY_PORT + 10))
export DAY_NOW=$DAY_FOLDER/builds/now.app DAY_BEFORE=$DAY_FOLDER/builds/before.app
read -ra mac <<< "${DAY_MAC:?ssh\'s words for the Mac}"

there() { ssh -o BatchMode=yes -o ConnectTimeout=15 -o ServerAliveInterval=15 "${mac[@]}" "$@"; }
on_mac() { there "HAND_PORT=$DAY_HAND_PORT bash -l $DAY_FOLDER/day_mac.sh $*"; }
# Starts one of ours by itself, its pid kept, by which alone `down` ends it.
starts() { local name=$1; shift; setsid nohup "$@" > "$out/$name.out" 2>&1 & echo $! > "$out/$name.pid"; }
# A checkout's app and its client, in a folder of the Mac's.
sends() {
  tar cz -C "$1" --exclude=.dart_tool --exclude=build --exclude=ruddr_flutter/test ruddr_client ruddr_flutter \
    | there "mkdir -p $DAY_FOLDER/$2 && tar xz -C $DAY_FOLDER/$2"
}
stops() {
  for name in road way hand; do
    [ ! -s "$out/$name.pid" ] || kill "$(cat "$out/$name.pid")" 2> /dev/null || true
    rm -f "$out/$name.pid"
  done
}

case $does in
  build)
    [ $# = 3 ] || [ $# = 7 ] || { echo "day_look.sh build: a version, a number and a commit, for each app" >&2; exit 64; }
    [ "${6:-}" != "$2" ] || { echo "day_look.sh build: both apps are numbered $2" >&2; exit 64; }
    there "mkdir -p $DAY_FOLDER && cat > $DAY_FOLDER/day_mac.sh" < "$here/day_mac.sh"
    sends "$here/../.." src
    on_mac app now src "$1" "$2" "$3"
    # An older one built before is no part of this.
    there "rm -rf $DAY_FOLDER/builds/before.app"
    if [ $# = 7 ]; then
      sends "$4" src-before
      on_mac app before src-before "$5" "$6" "$7"
    fi
    on_mac hand
    ;;
  walk)
    trap stops EXIT
    there "test -s $DAY_FOLDER/device" || on_mac phone
    DAY_DEVICE=$(there "cat $DAY_FOLDER/device")
    export DAY_DEVICE
    # The phone finds its PC on its own Mac, at DAY_AT, and what it says there crosses the road to the PC here.
    starts road python3 "$here/day_road.py" $((DAY_PORT + 21)) "$DAY_AT" "$DAY_ROAD" "$out/road.log"
    starts way ssh -N -o BatchMode=yes -o ServerAliveInterval=15 -o ExitOnForwardFailure=yes \
      -R "$DAY_AT:127.0.0.1:$((DAY_PORT + 21))" "${mac[@]}"
    starts hand ssh -N -o BatchMode=yes -o ServerAliveInterval=15 -o ExitOnForwardFailure=yes \
      -L "$DAY_HAND_PORT:127.0.0.1:$DAY_HAND_PORT" "${mac[@]}"
    # A PC that's down is started again on what it holds; a new one is filled.
    if ! curl -fsS -m 3 -o /dev/null "http://127.0.0.1:$DAY_PORT/readyz" 2> /dev/null; then
      if [ -s "$DAY_PC/which" ]; then "$DAY_PC_SH" stop "$DAY_PC"; else fills=1; fi
      "$DAY_PC_SH" start "$DAY_PC" "$DAY_PORT" "$(cat "$DAY_PC/which" 2> /dev/null || echo tree)"
    fi
    [ "${1:-all}" != first ] && [ "${1:-all}" != all ] || on_mac on now
    on_mac touch
    DAY_FILLS=${fills:-} python3 "$here/day_look.py" "${@:-all}" "$out"
    ;;
  down)
    stops
    [ ! -d "$DAY_PC" ] || "$DAY_PC_SH" stop "$DAY_PC"
    on_mac away
    ;;
  *) sed -n '2,15p' "$0"; exit 64 ;;
esac
