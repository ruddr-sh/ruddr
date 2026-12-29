# What look_mac.sh, look_mac_next.sh and day_mac.sh share, which each reads
# first, given its folder (A408, A409): the folders they work in, what they wait
# for, the Ruddrs that run, a keychain of the look's own, and a build of the
# app. They open windows, so they run on GitHub's Mac alone.
if [ "${GITHUB_ACTIONS:-}" != true ]; then
  echo "${0##*/}: it opens windows, on a GitHub runner alone" >&2
  exit 64
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
root=$(cd "$(dirname "$0")/../.." && pwd)
work=$RUNNER_TEMP/${0##*/}
installed=/Applications/Ruddr.app
server=gui/$(id -u)/sh.ruddr.server
mkdir -p "$work"
exec > >(tee "$out/said") 2>&1
cd "$root"

failed() {
  screencapture -x "$out/failed.png" || true
  echo "${0##*/}: $1" >&2
  exit 1
}
# Waits up to a minute for the command after $1, which says what it's for.
until_true() {
  what=$1
  shift
  for _ in $(seq 60); do
    if "$@"; then return; fi
    sleep 1
  done
  failed "no $what in a minute"
}
shot() {
  # The window's last frames.
  sleep 3
  screencapture -x "$out/$1.png"
}
# The Ruddrs that run, each its pid and its program; and the ones from
# Applications.
running() {
  ps -axo pid=,comm= | grep '/Ruddr.app/Contents/MacOS/Ruddr$' || true
}
in_place() { running | grep " $installed/"; }
none_in_place() { [ -z "$(in_place)" ]; }
registered() { launchctl print "$server" > "$work/server" 2>&1; }
number_of() {
  /usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' \
    "$1/Contents/Info.plist"
}

# The keychain Ruddr keeps its token in for the look, the only one looked in,
# so the runner's own stays as it is; and in it the certificate that every
# build is signed with (L566). macOS lets a program read what another kept when
# it meets that one's designated requirement, else it asks for the keychain's
# password, in a window no script can answer. Signed by one certificate, two
# builds meet each other's, as two releases of our Developer ID do. An ad hoc
# build's requirement is its own hash.
keychain=$work/look.keychain-db
identity='Ruddr look'
(
  password=$(uuidgen)
  security create-keychain -p "$password" "$keychain"
  security set-keychain-settings "$keychain"
  security unlock-keychain -p "$password" "$keychain"
  security list-keychains -d user -s "$keychain"
  security default-keychain -d user -s "$keychain"
  # macOS' own openssl, whose .p12 its keychain reads.
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 2 \
    -subj "/CN=$identity" -keyout "$work/key.pem" -out "$work/look.pem" \
    -addext 'keyUsage=critical,digitalSignature' \
    -addext 'extendedKeyUsage=critical,codeSigning' 2> /dev/null
  /usr/bin/openssl pkcs12 -export -name "$identity" -passout pass:look \
    -inkey "$work/key.pem" -in "$work/look.pem" -out "$work/look.p12"
  security import "$work/look.p12" -k "$keychain" -P look -T /usr/bin/codesign
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s \
    -k "$password" "$keychain" > /dev/null
)
signed() {
  codesign --force --sign "$identity" --keychain "$keychain" \
    --preserve-metadata=entitlements "$1"
}

# Builds the hand that presses for you.
hand_built() { swiftc -o "$work/hand" tool/ci/look_mac.swift; }

# Gets what a build needs, and that hand.
ready_to_build() {
  # What look.yml's setup leaves out: a build's number counts the commits,
  # all of them, and its server and its changes read these packages.
  if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
    git fetch -q --unshallow
  fi
  tool/ci/fetch.sh ruddr_server tool
  ruddr_server/tool/build_iroh.sh
  # Signed ad hoc by Xcode, which takes no certificate it doesn't trust, and
  # by the look's own after it (built); the hardened runtime would load no
  # framework of such an app.
  cat > "$work/ad-hoc.xcconfig" << 'XCCONFIG'
CODE_SIGN_IDENTITY = -
DEVELOPMENT_TEAM =
ENABLE_HARDENED_RUNTIME = NO
OTHER_CODE_SIGN_FLAGS =
XCCONFIG
  hand_built
}

# Builds the app of the commit checked out into the folder $1, signed by the
# look's certificate, with what's given after it as flutter's own; number is
# then that commit's.
built() {
  into=$1
  shift
  # Its last line: dart's first run on a machine says more, before it.
  number=$(dart run tool/changelog.dart number | tail -n 1)
  (cd ruddr_flutter &&
    XCODE_XCCONFIG_FILE="$work/ad-hoc.xcconfig" FLUTTER_XCODE_ARCHS=arm64 \
      flutter build macos --release --build-number="$number" \
      --dart-define=RUDDR_BUILD="$(git rev-parse HEAD)" \
      --dart-define=RUDDR_BUILD_NUMBER="$number" "$@")
  mkdir -p "$into"
  ditto ruddr_flutter/build/macos/Build/Products/Release/Ruddr.app \
    "$into/Ruddr.app"
  signed "$into/Ruddr.app"
}
