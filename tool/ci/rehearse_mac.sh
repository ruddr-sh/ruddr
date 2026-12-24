#!/usr/bin/env bash
# The Mac's app on a night's rehearsal of a release (S586): what
# release.yml's job runs on GitHub's Mac, so that a new Xcode there shows
# the next morning. It's the Release build with its server, as
# ruddr_flutter/macos/release.sh builds it, but signed ad hoc, since GitHub
# holds no key of ours: that script makes what's handed out, on a Mac of
# ours.
#
#   tool/ci/rehearse_mac.sh
#
# It needs flutter, dart, pod and cargo on PATH.
set -euo pipefail
cd "$(dirname "$0")/../.."

echo "== What its server takes"
ruddr_server/tool/build_iroh.sh

echo "== The app and its server"
signing=$(mktemp -d)/ad_hoc.xcconfig
cat > "$signing" << 'SETTINGS'
CODE_SIGN_IDENTITY = -
DEVELOPMENT_TEAM =
ENABLE_HARDENED_RUNTIME = NO
OTHER_CODE_SIGN_FLAGS =
SETTINGS
(cd ruddr_flutter && XCODE_XCCONFIG_FILE=$signing FLUTTER_XCODE_ARCHS=arm64 \
  flutter build macos --release)
if [ ! -d ruddr_flutter/build/macos/Build/Products/Release/Ruddr.app/Contents/Resources/server ]; then
  echo "rehearse_mac.sh: the app carries no server" >&2
  exit 1
fi
