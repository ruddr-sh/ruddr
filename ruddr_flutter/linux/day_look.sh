#!/usr/bin/env bash
# A day with Ruddr on Linux (L624), on a GitHub runner alone: the release as
# people get it, GNOME on a screen in memory, and a stand-in for the agent
# (tool/ci/day_agent.py), which asks nobody anything. Every walk of it goes, on
# every system, through the Walks workflow (.github/workflows/walks.yml), and
# one alone through Look (look.yml).
#
#   ruddr_flutter/linux/day_look.sh <folder> [[fedora] <walk>…]
#
# With no walk, it goes on from a <folder> that holds webkit-dev.tar.xz, as
# webkit/build.sh leaves it, and builds two releases of this commit, the second
# one's number the next, on Ubuntu 22.04 as release.yml does. It leaves them in
# <folder>/releases, for the walks. With walks, it goes on from that <folder>,
# on the runner's own Ubuntu, 24.04 or 26.04, or, after `fedora`, in Fedora:
#
#   first     from the command to the first chat: with no agent there, for a
#             person whose name has a space and an accent, where the system
#             refuses the portals, and with nothing to open a file dialog
#   messages  a chat, an Allow?, pictures and files, accents and Korean, the
#             wheel, Copy, links and pages, and a terminal's paste
#   drops     what's dragged from Files and from a page in a browser
#   window    minimized, closed, opened twice, moved, on X11, and the
#             notifications that come meanwhile
#   one       one Ruddr a person, on Wayland and on X11, then Reopen
#   closed    with its window closed: its icon, its menu, what calls you, and a
#             new version; where the bar shows no icons, that it ends
#   looks     its look at each size and scale, light and dark
#   reader    with a screen reader listening
#   keyring   its keyring shut, its question cancelled, and no keyring at all
#   server    its server stopped, killed and updated, you signed out, and what
#             stays once Ruddr is taken out
#   gone      moved, taken out with an agent at work and at rest, and put in
#             again (A554)
#
# A walk's <folder> gets report.md, a line for each step (tool/walks.dart says
# how they read), and a folder for each part of it, with
#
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
  echo "usage: day_look.sh <folder> [[fedora] <walk>…]" >&2
  exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
shift
on=runner
if [ "${1:-}" = fedora ]; then
  on=fedora
  shift
fi
root=$(cd "$(dirname "$0")/../.." && pwd)

if [ $# -eq 0 ]; then
  if [ ! -f "$out/webkit-dev.tar.xz" ]; then
    echo "day_look.sh: with no walk named, it goes on from what left webkit-dev.tar.xz" >&2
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

if [ ! -d "$out/releases" ]; then
  echo "day_look.sh: a walk goes on from what left the releases, this script with no walk named" >&2
  exit 2
fi
releases=$RUNNER_TEMP/releases
mv "$out/releases" "$releases"
find "$out" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
status=0
if [ "$on" = runner ]; then
  sudo bash "$root/ruddr_flutter/linux/day_look_walk.sh" "$releases" "$out" "$@" || status=$?
else
  # A whole Fedora, its systemd first, as a machine of its own.
  sudo podman build -t ruddr-day-fedora -f - "$root/ruddr_flutter/linux" > "$out/image.log" 2>&1 << 'FEDORA'
FROM registry.fedoraproject.org/fedora:45
RUN dnf install -y systemd passwd
CMD ["/sbin/init"]
FEDORA
  # What a page's sandbox, and a person's systemd, take inside a container.
  sudo sysctl -qw kernel.apparmor_restrict_unprivileged_userns=0 || true
  sudo podman run -d --name day --systemd=always --privileged \
    -v "$root:/ruddr:ro" -v "$releases:/releases:ro" -v "$out:/out" ruddr-day-fedora
  sudo podman exec day sh -c \
    'for _ in $(seq 60); do case $(systemctl is-system-running) in running | degraded) exit 0 ;; esac; sleep 1; done'
  sudo podman exec day \
    bash /ruddr/ruddr_flutter/linux/day_look_walk.sh /releases /out "$@" || status=$?
  sudo podman rm -ft 5 day > /dev/null || true
fi
sudo chown -R "$(id -u)" "$out"
exit "$status"
