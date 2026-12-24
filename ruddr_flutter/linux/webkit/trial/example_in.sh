#!/usr/bin/env bash
# try.sh's part in the container that builds: the example of the plugin in
# /plugin, its page and its WebKit ours, built into /app.
set -euo pipefail

export PATH=/flutter/bin:$PATH PUB_CACHE=/tmp/pub
# Ours isn't where compilers look by themselves, nor where the linker looks,
# as it links the app, for the library that the plugin needs.
export PKG_CONFIG_PATH=/usr/lib/ruddr-webkit/lib/pkgconfig
export LIBRARY_PATH=/usr/lib/ruddr-webkit/lib
export LDFLAGS=-Wl,-rpath-link,/usr/lib/ruddr-webkit/lib

cd /plugin
patch -p1 < /trial/plugin.patch
cp /trial/main.dart.txt example/lib/main.dart
printf 'dependency_overrides:\n  flutter_inappwebview_platform_interface: 1.4.0-beta.3\n' \
  > example/pubspec_overrides.yaml

cd example
flutter --suppress-analytics build linux --release -v

# The plugin copies WebKit's library beside the app's own; the whole WebKit
# goes in a folder of its own instead, where the plugin then looks.
tar -C build/linux/x64/release/bundle --exclude='libWPE*' -cf - . | tar -C /app -xf -
patchelf --set-rpath '$ORIGIN:$ORIGIN/webkit' \
  /app/lib/libflutter_inappwebview_linux_plugin.so
