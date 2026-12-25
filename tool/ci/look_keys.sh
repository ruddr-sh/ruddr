#!/usr/bin/env bash
# What each system tells Ruddr of the keyboard's layout (L637), by which it
# names its shortcuts: the American, Brazilian, German and French layouts,
# read as the app reads them. look.yml runs it on GitHub's Mac, on Windows
# and on Linux, where it turns to another layout too, by a key.
#
#   tool/ci/look_keys.sh <folder>
#
# <folder> gets said, what each printed. It runs
# ruddr_flutter/tool/probes/l637_keys_probe.dart in an app of its own, made
# here with the reader and the shortcuts alone, so that nothing of Ruddr's
# starts.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ]; then
  echo "look_keys.sh: it opens a window, on a GitHub runner alone" >&2
  exit 64
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
from=$(cd "$(dirname "$0")/../../ruddr_flutter" && pwd)
app=$RUNNER_TEMP/keys
case $(uname -s) in
  Darwin) system=macos ;;
  Linux) system=linux ;;
  *) system=windows ;;
esac

# Its name is the app's, so that the probe finds the reader by its own import.
flutter create --empty --project-name ruddr_flutter --platforms="$system" "$app"
cd "$app"
flutter pub add 'ffi:2.2.0' 'flutter_hooks:^0.21.3+1' 'hooks_riverpod:^3.5.0'
mkdir -p lib/src/shell lib/src/widgets
cp "$from/lib/src/shell/key_layout_reader.dart" lib/src/shell/
cp "$from/lib/src/widgets/key_layout.dart" \
  "$from/lib/src/widgets/sign_key.dart" lib/src/widgets/
cp "$from/tool/probes/l637_keys_probe.dart" lib/main.dart

if [ "$system" != linux ]; then
  flutter run --device-id "$system" 2>&1 | tee "$out/said"
  grep -q 'KEYS French' "$out/said"
  exit
fi

sudo apt-get update -qq
sudo apt-get install -y -qq clang cmake ninja-build pkg-config libgtk-3-dev \
  openbox x11-xkb-utils libxtst6 > /dev/null
openbox &
flutter build linux --debug --dart-define=LAYOUT=setup
bundle=$(dirname "$(find build/linux -path '*bundle/ruddr_flutter' -type f)")
# Presses the keys given, by X's numbers, in the layout in use, or turns to
# another, as group:1 to the second.
cat > "$RUNNER_TEMP/press.py" <<'PY'
import ctypes, sys, time
x11 = ctypes.CDLL("libX11.so.6")
test = ctypes.CDLL("libXtst.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
display = ctypes.c_void_p(x11.XOpenDisplay(None))
for step in sys.argv[1:]:
    if step.startswith("group:"):
        x11.XkbLockGroup(display, 0x100, int(step[6:]))
    else:
        for down in (1, 0):
            test.XTestFakeKeyEvent(display, int(step), down, 0)
    x11.XFlush(display)
    time.sleep(1)
PY
# Runs it with the layouts $1 set up, and presses the keys after it.
read_with() {
  layouts=$1
  shift
  setxkbmap -layout "$layouts" -option ''
  echo "KEYS == setxkbmap $layouts" | tee -a "$out/said"
  "$bundle/ruddr_flutter" >> "$out/said" 2>&1 &
  probe=$!
  sleep 5
  if [ $# -gt 0 ]; then python3 "$RUNNER_TEMP/press.py" "$@"; fi
  wait "$probe" || true
}
read_with us
read_with br
read_with de
read_with fr
# Y's place, then German, then Y's again, which types z there alone.
read_with us,de 29 group:1 29
cat "$out/said"
grep -q 'turned' "$out/said"
