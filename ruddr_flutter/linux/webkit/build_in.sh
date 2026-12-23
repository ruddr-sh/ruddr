#!/usr/bin/env bash
# build.sh's part in the container: configures and compiles the WebKit in
# /src into /build, and leaves its two archives, with their sizes and the
# time they took, in /folder.
set -euo pipefail

version=$1
prefix=/usr/lib/ruddr-webkit
said() { echo "- $*" | tee -a /folder/report.md; }

# No video, sound, speech, gamepads, spelling, AVIF or JPEG XL: each brings
# libraries of its own to carry. GCC frees its memory sooner than it would
# by itself, as WebKit's largest files take more than 4 GB each otherwise,
# and several of them compile side by side.
started=$(date +%s)
CC=gcc-12 CXX=g++-12 cmake -S /src -B /build -G Ninja \
  -DPORT=WPE -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=$prefix \
  -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_LIBEXECDIR=lib \
  -DCMAKE_C_FLAGS_RELEASE='-O2 -DNDEBUG -g0' \
  -DCMAKE_CXX_FLAGS_RELEASE='-O2 -DNDEBUG -g0 --param=ggc-min-expand=30 --param=ggc-min-heapsize=131072' \
  -DENABLE_BUBBLEWRAP_SANDBOX=ON \
  -DENABLE_WPE_PLATFORM=ON -DENABLE_WPE_PLATFORM_HEADLESS=ON \
  -DENABLE_WPE_PLATFORM_DRM=OFF -DENABLE_WPE_PLATFORM_WAYLAND=OFF \
  -DENABLE_WPE_LEGACY_API=OFF \
  -DENABLE_VIDEO=OFF -DENABLE_WEB_AUDIO=OFF -DENABLE_WEB_CODECS=OFF \
  -DENABLE_MEDIA_STREAM=OFF -DUSE_GSTREAMER=OFF \
  -DENABLE_SPEECH_SYNTHESIS=OFF -DUSE_FLITE=OFF -DENABLE_GAMEPAD=OFF \
  -DENABLE_SPELLCHECK=OFF -DUSE_LIBHYPHEN=OFF -DUSE_ATK=OFF \
  -DUSE_AVIF=OFF -DUSE_JPEGXL=OFF \
  -DENABLE_WEBDRIVER=OFF -DENABLE_MINIBROWSER=OFF \
  -DENABLE_DOCUMENTATION=OFF -DENABLE_INTROSPECTION=OFF \
  -DENABLE_JOURNALD_LOG=OFF -DUSE_LIBBACKTRACE=OFF \
  -DUSE_SYSPROF_CAPTURE=OFF
configured=$(date +%s)

# Every file that can compile does, so one run names each that can't. One
# that the machine's memory stopped has a second go, alone.
if ! timeout "${MINUTES}m" bash -c '
  ninja -C /build -j "$JOBS" -k 0 || ninja -C /build -j 1 -k 0'; then
  echo "build_in.sh: not built, $((($(date +%s) - configured) / 60)) minutes into the $MINUTES it has" >&2
  exit 1
fi
compiled=$(date +%s)
said "**Time:** $(((compiled - configured) / 60)) minutes to compile, $JOBS files at once, after $((configured - started)) s to configure."

DESTDIR=/out cmake --install /build --strip
XZ_OPT=-T0 tar -C /out/usr/lib -cJf "/folder/webkit-$version-dev.tar.xz" \
  ruddr-webkit

bash /webkit/gather.sh /out$prefix/lib /out$prefix/lib/wpe-webkit-2.0 \
  /usr/lib/x86_64-linux-gnu/gio/modules/libgiognutls.so /out/webkit \
  | tee -a /folder/report.md
tar -C /out -cJf "/folder/webkit-$version.tar.xz" webkit
said "**In the download:** $(stat -c %s "/folder/webkit-$version.tar.xz" | awk '{printf "%.1f", $1 / 1e6}') MB, as \`webkit-$version.tar.xz\`."
