#!/usr/bin/env bash
# day_look.sh's two releases, in a container of Ubuntu 22.04: the repository in
# /ruddr and Flutter in /flutter, layers of the container's own, and WebKit's
# build in /webkit. /releases gets first/ and second/.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends ca-certificates curl git jq unzip xz-utils > /dev/null
git config --global --add safe.directory '*'
export PATH="/flutter/bin:$PATH"
cd /ruddr
tool/ci/release_linux.sh /releases/first /webkit/webkit-dev.tar.xz
export PATH="$HOME/.cargo/bin:$PATH"
git -c user.name=look -c user.email=look@localhost commit -q --allow-empty \
  -m "The next version"
ruddr_flutter/tool/stage_server.sh
ruddr_flutter/linux/release.sh /releases/second
