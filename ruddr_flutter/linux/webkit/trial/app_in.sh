#!/usr/bin/env bash
# try.sh's part in the container that WebKit is built in: builds the app of
# integration_test/linux_pages.dart as a release is built, with the WebKit in
# /given, into /app. The repository, in /ruddr, and Flutter, in /flutter, are
# layers of the container's own, so nothing it writes there stays.
set -euo pipefail

git config --global --add safe.directory '*'
curl -fsSL https://sh.rustup.rs | sh -s -- -y --quiet --profile minimal
export PATH="/flutter/bin:$HOME/.cargo/bin:$PATH"
cd /ruddr
tool/ci/fetch.sh ruddr_client ruddr_flutter
ruddr_flutter/linux/webkit/stage.sh /given/webkit-dev.tar.xz
cd ruddr_flutter
flutter --suppress-analytics build linux --release \
  -t integration_test/linux_pages.dart
cp -a build/linux/x64/release/bundle/. /app/
