#!/bin/sh
# The developer's install (S138): builds Ruddr's bundle from this checkout
# with tool/build_bundle.sh, into build/bundle/, and installs it with its
# install.sh, as a release installs: the systemd user service ruddr-server,
# on 127.0.0.1 at the first free port from 8740 to 8742 (SPEC §16).
#
#   ruddr_server/tool/install_service.sh
#
# The owner runs it, or the coordinator with the owner's OK: an agent never
# does (AGENTS.md). Run it again after an update; tool/remove_service.sh
# undoes it. What the install does, and what it keeps, is tool/install.sh's,
# which puts back what an install cut short set aside before the build.
# The unit names the Dart that built the server as RUDDR_DART, for a review's
# Dart language server (S116), a link such as fvm's default followed at each
# start, unless this shell names one.
#
# DART, SYSTEMCTL and LOGINCTL name other commands to run, for tests.
set -eu

source_dir=$(cd "$(dirname "$0")/.." && pwd)
dart=${DART:-dart}
bundle=$source_dir/build/bundle

# What an install cut short set aside goes back first, so the hooks the
# running agents call are there however the build goes.
"$source_dir/tool/install.sh" --recover || exit 1
rm -rf "$bundle"
mkdir -p "$(dirname "$bundle")"
if ! "$source_dir/tool/build_bundle.sh" "$bundle"; then
  echo "install_service.sh: building the bundle failed; the service is as it was." >&2
  exit 1
fi
if [ -z "${RUDDR_DART:-}" ]; then
  RUDDR_DART=$(command -v "$dart") || {
    rm -rf "$bundle"
    echo "install_service.sh: there's no $dart to name in the unit; the service is as it was." >&2
    exit 1
  }
fi
export RUDDR_DART
status=0
"$bundle/install.sh" "$bundle" || status=$?
rm -rf "$bundle"
exit "$status"
