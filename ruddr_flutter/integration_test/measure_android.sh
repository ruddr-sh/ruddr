#!/usr/bin/env bash
# The host's side of A184's measure (measure_sheets.dart) on an Android
# device: launches the measuring app, follows its flutter log, and around
# each step's timed pass, between its lines `A184-HOST begin <n> <step>` and
# `A184-HOST end <n> <step>`, reads Android's frame stats for the app's
# window over the same stretch Flutter's frames in the report are of:
# gfxinfo's framestats, reset at begin, and SurfaceFlinger's per-layer
# timestats, cleared at begin, with its layers' list. The app waits at each
# line, saying it again every 5 s, for the host's word that it read the
# device, a request to the run's server, whose port its line `A184-HOST
# port <port>` tells, through adb's forward of it. It stops at the app's
# `A184-HOST done`, or after 40 minutes, and leaves timestats off and the
# forward gone.
#
#   measure_android.sh <device> <package> <folder>
#
# <device> as `adb devices` names it; <package> the measuring app's own id,
# which ends in `.measure`, never the app's own, which it refuses; <folder>
# where the log and each step's `<n>-gfx.txt`, `<n>-ts.txt` and
# `<n>-layers.txt` go. ADB names adb and CURL curl, `adb` and `curl` unless
# set: both run where adb's server runs, as Windows' own under WSL. A read
# of the device that fails, or reads nothing, stops the run, unanswered,
# and the script exits 1, as it does once the app says its run failed
# (`A184-HOST failed`).
set -u -o pipefail
ADB=${ADB:-adb}
CURL=${CURL:-curl}
DEVICE=${1:?the device, as adb devices names it}
PKG=${2:?the measuring app, by its package}
OUT=${3:?the folder to write}
case "$PKG" in
  *.measure) ;;
  *)
    echo "refused: $PKG isn't a measuring app's, whose id ends in .measure" >&2
    exit 2
    ;;
esac
mkdir -p "$OUT"
LOG=$OUT/log.txt
: > "$LOG"
dev() { "$ADB" -s "$DEVICE" "$@" | tr -d '\r'; }
# Asks the device [args], and stops the run if it fails.
ask_device() {
  dev "$@" > /dev/null || { echo "stopped: $* failed" >&2; exit 1; }
}
# Writes what [args] read from the device to [file], and stops the run if
# the read failed or read nothing.
read_to() {
  local file=$1
  shift
  if ! dev "$@" > "$file" || [ ! -s "$file" ]; then
    echo "stopped: $* read nothing at $file" >&2
    exit 1
  fi
}
since=$(dev shell "date '+%m-%d %H:%M:%S.000'")
"$ADB" -s "$DEVICE" logcat -v time -T "$since" -s flutter > "$LOG" 2>&1 &
logpid=$!
local_port=
finish() {
  dev shell am force-stop --user 0 "$PKG"
  dev shell dumpsys SurfaceFlinger --timestats -disable > /dev/null
  [ -n "$local_port" ] && dev forward --remove "tcp:$local_port" > /dev/null
  kill "$logpid" 2> /dev/null
}
trap finish EXIT
# Tells the app the host read the device for [what], as `3-begin`.
read_for() {
  "$CURL" -s -f -o /dev/null "http://127.0.0.1:$local_port/host?read=$1" ||
    { echo "stopped: the app didn't take the read of $1" >&2; exit 1; }
}
ask_device shell dumpsys SurfaceFlinger --timestats -enable -clear
ask_device shell am start --user 0 \
  -n "$PKG/io.github.marcelomendoncasoares.ruddr.MainActivity"
handled=0
declare -A seen
finished=
failed=
for _ in $(seq 1 9600); do
  mapfile -t asks < <(sed -n 's/.*A184-HOST \(.*\)$/\1/p' "$LOG" | tr -d '\r')
  while [ "$handled" -lt "${#asks[@]}" ]; do
    ask=${asks[$handled]}
    handled=$((handled + 1))
    # The app says each again until the host's word comes: once is enough.
    [ -n "${seen[$ask]:-}" ] && continue
    seen[$ask]=1
    read -r what step _ <<< "$ask"
    case "$what" in
      port)
        local_port=$(dev forward tcp:0 "tcp:$step") && [ -n "$local_port" ] ||
          { echo "stopped: no forward to the app's port $step" >&2; exit 1; }
        ;;
      begin)
        ask_device shell dumpsys gfxinfo "$PKG" reset
        ask_device shell dumpsys SurfaceFlinger --timestats -clear
        read_for "$step-begin"
        ;;
      end)
        f="$OUT/$(printf %02d "$step")"
        read_to "$f-gfx.txt" shell dumpsys gfxinfo "$PKG" framestats
        read_to "$f-ts.txt" shell dumpsys SurfaceFlinger --timestats -dump
        read_for "$step-end"
        read_to "$f-layers.txt" shell dumpsys SurfaceFlinger --list
        ;;
      failed)
        failed=1
        ;;
      done)
        finished=1
        ;;
    esac
    echo "$(date +%T.%3N) $ask"
  done
  [ -n "$finished" ] && break
  sleep 0.25
done
sleep 2
echo "finished: ${finished:-no}, failed: ${failed:-no}"
[ -n "$finished" ] && [ -z "$failed" ]
