#!/usr/bin/env bash
# An agent's signs as each system draws them (L631; ruddr_flutter/assets/
# fonts/README.md): ✅ ❌ ⭐ ⏳ in the system's colours, ✔ ⏺ ✳ in the app's own
# font, in prose, in code and in a terminal. look.yml runs it on GitHub's
# Mac, where it draws them on an iPhone too, on Windows and on Linux.
#
#   tool/ci/look_signs.sh <folder>
#
# <folder> gets signs-<system>.png of each, and said, what each printed. It
# runs ruddr_flutter/tool/probes/l631_signs_probe.dart in an app of its own,
# made here with Ruddr's fonts and type alone, so that nothing of Ruddr's
# starts.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ]; then
  echo "look_signs.sh: it opens a window, on a GitHub runner alone" >&2
  exit 64
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
from=$(cd "$(dirname "$0")/../../ruddr_flutter" && pwd)
app=$RUNNER_TEMP/signs
case $(uname -s) in
  Darwin) system=macos platforms=macos,ios ;;
  Linux) system=linux platforms=linux ;;
  *) system=windows platforms=windows ;;
esac

# Its name is the app's, so that the probe finds the type by its own import.
flutter create --empty --project-name ruddr_flutter \
  --platforms="$platforms" "$app"
cd "$app"
flutter pub add 'xterm2:^5.6.0'
mkdir -p assets lib/src/theme
cp -R "$from/assets/fonts" assets/fonts
cp "$from/lib/src/theme/tokens.dart" lib/src/theme/tokens.dart
cp "$from/tool/probes/l631_signs_probe.dart" lib/main.dart
printf '\n' >> pubspec.yaml
sed -n '/^  fonts:/,$p' "$from/pubspec.yaml" >> pubspec.yaml

if [ "$system" = linux ]; then
  sudo apt-get update -qq
  sudo apt-get install -y -qq clang cmake ninja-build pkg-config \
    libgtk-3-dev fonts-noto-color-emoji
fi

# Runs the probe on the device $1, and keeps its picture as signs-$2.png.
drawn() {
  flutter run --device-id "$1" 2>&1 | tee "$out/said-$2"
  tr -d '\r' < "$out/said-$2" | sed -n 's/^.*SIGN://p' | tr -d '\n' |
    openssl base64 -d -A > "$out/signs-$2.png"
  [ -s "$out/signs-$2.png" ] || {
    echo "look_signs.sh: no picture on $2" >&2
    exit 1
  }
}
drawn "$system" "$system"
if [ "$system" = macos ]; then
  phone=$(xcrun simctl list devices available |
    awk -F'[()]' '/^ *iPhone/ && !one { one = $2 } END { print one }')
  xcrun simctl boot "$phone"
  xcrun simctl bootstatus "$phone"
  drawn "$phone" iphone
fi
