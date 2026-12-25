#!/usr/bin/env bash
# A day with Ruddr on Linux (L624), on a GitHub runner alone, through the Look
# workflow (.github/workflows/look.yml): the release as people get it, GNOME on
# a screen in memory, and a stand-in for the agent (day_look_agent.py), which
# asks nobody anything.
#
#   ruddr_flutter/linux/day_look.sh <folder>
#
# Two looks, each going on from another's folder, by its run's number in `from`:
#
#   1. From a look that left webkit-dev.tar.xz (webkit/try.sh's), it builds two
#      releases of this commit, the second one's number the next, on Ubuntu
#      22.04 as release.yml does, and leaves them in <folder>/releases. That
#      run alone keeps them, for the looks after it.
#   2. From that one, it walks the day on the runner's own Ubuntu, 24.04 or
#      26.04 (day_look_walk.sh). day_look_fedora.sh walks it in Fedora.
#
# A walk's <folder> gets a folder for each part of the day:
#
#   report.md    a line for each thing looked at: held, failed or not shown
#   *.png        the screen at each step, numbered in their order
#   shown.txt    the words of the app's window at each, as read off its picture
#   *.log, *.txt what a step wrote down, named by it
#
# It never runs on a PC of yours: it makes people, signs them in, and changes
# what the system lets a program do.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "day_look.sh: it runs on GitHub's own runner alone" >&2
  exit 64
fi
if [ $# -lt 1 ] || [ -z "$1" ]; then
  echo "usage: day_look.sh <folder>" >&2
  exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
on=${2:-runner}
linux=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$linux/../.." && pwd)

if [ ! -d "$out/releases" ]; then
  if [ ! -f "$out/webkit-dev.tar.xz" ]; then
    echo "day_look.sh: name in \`from\` a look that left webkit-dev.tar.xz, or one of this script's that left the releases" >&2
    exit 2
  fi
  webkit=$RUNNER_TEMP/webkit
  mkdir -p "$webkit"
  mv "$out/webkit-dev.tar.xz" "$webkit/"
  find "$out" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
  mkdir "$out/releases"
  # A build's number counts the commits, all of them.
  if [ "$(git -C "$root" rev-parse --is-shallow-repository)" = true ]; then
    git -C "$root" fetch -q --unshallow
  fi
  flutter=$(dirname "$(dirname "$(readlink -f "$(command -v flutter)")")")
  if ! podman run --rm --cgroups=disabled \
    -v "$root:/ruddr:O" -v "$flutter:/flutter:O" -v "$webkit:/webkit:ro" \
    -v "$out/releases:/releases" docker.io/library/ubuntu:22.04 \
    bash /ruddr/ruddr_flutter/linux/day_look_build.sh > "$out/build.log" 2>&1; then
    tail -n 60 "$out/build.log" >&2
    exit 1
  fi
  ls -l "$out/releases"/*
  exit 0
fi

releases=$RUNNER_TEMP/releases
mv "$out/releases" "$releases"
find "$out" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
if [ "$on" = runner ]; then
  sudo bash "$linux/day_look_walk.sh" "$releases" "$out"
else
  # A whole Fedora, its systemd first, as a machine of its own.
  sudo podman build -t ruddr-day-fedora -f - "$linux" > "$out/image.log" 2>&1 << 'FEDORA'
FROM registry.fedoraproject.org/fedora:45
RUN dnf install -y systemd passwd
CMD ["/sbin/init"]
FEDORA
  # What a page's sandbox, and a person's systemd, take inside a container.
  sudo sysctl -qw kernel.apparmor_restrict_unprivileged_userns=0 || true
  sudo podman run -d --name day --systemd=always --privileged \
    -v "$linux:/look:ro" -v "$releases:/releases:ro" -v "$out:/out" ruddr-day-fedora
  sudo podman exec day sh -c \
    'for _ in $(seq 60); do case $(systemctl is-system-running) in running | degraded) exit 0 ;; esac; sleep 1; done'
  status=0
  sudo podman exec -e DAY_PARTS='no-dialog keyring-locked keyring-cancelled keyring-none' day \
    bash /look/day_look_walk.sh /releases /out || status=$?
  sudo podman rm -ft 5 day > /dev/null || true
  sudo chown -R "$(id -u)" "$out"
  exit "$status"
fi
sudo chown -R "$(id -u)" "$out"
