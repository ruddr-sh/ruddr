#!/usr/bin/env bash
# The WSL side of the Windows package's look (../package_look.sh), in the
# Ubuntu it gives a GitHub runner's WSL, from this checkout as WSL mounts it:
#
#   look_wsl.sh prepare          as root: systemd at its next start, the user
#                                `you`, whom it starts as, and what the
#                                server's bundle builds with
#   look_wsl.sh stage <folder>   as you: builds the bundle and stages it in
#                                <folder>, a path of Windows', as C:/x; a
#                                second time, of the commit checked out since
set -euo pipefail
checkout=$(cd "$(dirname "$0")/../../.." && pwd)

case ${1:-} in
  prepare)
    printf '[boot]\nsystemd=true\n\n[user]\ndefault=you\n' > /etc/wsl.conf
    id you > /dev/null 2>&1 || useradd --create-home --shell /bin/bash you
    mkdir -p /var/lib/systemd/linger
    touch /var/lib/systemd/linger/you
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    apt-get install -y -qq build-essential clang cmake curl git npm \
      pkg-config unzip xz-utils > /dev/null
    ;;
  stage)
    to=$(wslpath -u "$2")
    # In its own disk, where a build is many times faster than in Windows'.
    reads=(-c "safe.directory=$checkout" -c "safe.directory=$checkout/.git")
    if [ -d "$HOME/ruddr" ]; then
      cd "$HOME/ruddr"
      git "${reads[@]}" fetch --quiet origin HEAD
      git checkout --quiet --detach FETCH_HEAD
    else
      git "${reads[@]}" clone --quiet "file://$checkout" "$HOME/ruddr"
      cd "$HOME/ruddr"
      version=$(sed -n 's/^ *flutter-version: *//p' .github/actions/setup/action.yml | sort -u)
      git clone --quiet --depth 1 --branch "$version" \
        https://github.com/flutter/flutter.git "$HOME/flutter"
      curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs |
        sh -s -- -y --profile minimal > /dev/null
    fi
    export PATH="$HOME/flutter/bin:$HOME/.cargo/bin:$PATH"
    dart --version
    tool/ci/fetch.sh ruddr_client ruddr_server
    ruddr_server/tool/build_iroh.sh
    STAGE_DIR=$HOME/server ruddr_flutter/tool/stage_server.sh
    mkdir -p "$to"
    cp "$HOME"/server/* "$to/"
    ;;
  *)
    echo "usage: look_wsl.sh prepare | stage <folder>" >&2
    exit 2
    ;;
esac
