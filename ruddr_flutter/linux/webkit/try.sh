#!/usr/bin/env bash
# Opens Ruddr itself on Linux, with the WebKit it carries, and looks at what its
# pages and sites do there:
#
#   ruddr_flutter/linux/webkit/try.sh <folder>
#
# <folder> holds webkit-dev.tar.xz, as build.sh leaves it. With none there,
# build.sh builds it first, which takes 1.5 hours or more. By itself, through the
# Look workflow (.github/workflows/look.yml), it goes on from the folder of an
# earlier run, given that run's number as `from`.
#
# It builds the app of integration_test/linux_pages.dart, which shows the
# fixtures' chats and pages and says how each thing went, and opens it on six
# distributions, each in a container with no WebKit installed, drawing in
# software on a screen in memory.
#
# On GitHub's runner it opens it on the runner itself first, twice: as the
# system comes, running allow-pages.sh once the app asks for it, with the app
# open; and again, the sandbox allowed from its start. Ubuntu 24.04's AppArmor
# refuses WebKit's sandbox, which no container shows, so the runner to give it
# is `ubuntu-24.04`. It never does so elsewhere: it installs packages, and
# changes what AppArmor allows.
#
# <folder> gets report.md, a line for each system; and systems/, what each said
# and pictures of what it drew. It exits 1 unless each of them did all of it.
#
# It works in a new temporary folder, which it names and leaves there. What an
# earlier try left in <folder> goes there first.
set -euo pipefail

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: try.sh <folder>" >&2
  exit 2
fi
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
flutter=$(dirname "$(dirname "$(readlink -f "$(command -v flutter)")")")
[ -e "$1/webkit-dev.tar.xz" ] || "$here/build.sh" "$1"
folder=$(cd "$1" && pwd)
work=$(mktemp -d)
echo "Working in $work"
mkdir "$work/app" "$work/earlier"

# So that nothing an earlier try said, or drew, reads as this one's. The
# build's lines of the report end with its time.
for left in report.md systems; do
  [ ! -e "$folder/$left" ] || mv "$folder/$left" "$work/earlier/"
done
sed '/^- \*\*Time:/q' "$work/earlier/report.md" > "$folder/report.md"
mkdir "$folder/systems"

# An image is kept once built. One that the network stops gets two more goes,
# since the build before it took hours.
image() {
  local go
  for go in 1 2 3; do
    podman build "$@" >> "$folder/systems/images.log" 2>&1 && return
    echo "try.sh: podman build $* failed, go $go of 3" >&2
  done
  return 1
}

# In the system that WebKit was built on, whose libraries go with it.
image -t ruddr-webkit-build -f "$here/Containerfile" "$here"
podman run --rm --cgroups=disabled \
  -v "$root:/ruddr:O" -v "$flutter:/flutter:O" -v "$folder:/given:ro" \
  -v "$work/app:/app" ruddr-webkit-build \
  bash /ruddr/ruddr_flutter/linux/webkit/trial/app_in.sh \
  > "$folder/systems/app.log" 2>&1 || {
  echo "try.sh: the app didn't build:" >&2
  tail -n 40 "$folder/systems/app.log" >&2
  exit 1
}

{
  echo
  echo "## Where it ran"
  echo
  echo "Its WebKit is $(basename "$work"/app/webkit-*), and takes $(tar -C "$work/app" -czh webkit | wc -c | awk '{printf "%.1f", $1 / 1e6}') MB of the download."
  echo
  echo "| System | Its libraries | The sandbox | The page | Its picture | The rest |"
  echo "|---|---|---|---|---|---|"
} | tee -a "$folder/report.md"

# What a run said in a folder, as the report's line. It counts as failed unless
# all of it is well.
failed=0
line() {
  local system=$1 said=$folder/systems/$2 picture screen lost
  # What Xvfb kept is 4 MB a screen, so only the pictures stay.
  mkdir "$work/$2"
  mv "$said"/*.xwd "$work/$2/" || true
  for screen in "$work/$2"/*.xwd; do
    python3 "$here/trial/picture.py" "$screen" \
      "$said/$(basename "$screen" .xwd).png" > "$screen.said" || true
  done
  picture=$(cat "$work/$2/site.xwd.said" || echo 'no picture')
  part() { sed -n "s/^$1: //p" "$said/said.txt" | tr '|' '/' | paste -sd ',' | sed 's/, */, /g'; }
  lost=$(sed -n 's/^\(.*\): NO.*/\1/p' "$said/said.txt" | paste -sd ',' | sed 's/,/, /g')
  echo "| $system | $(part libraries) | $(part 'the sandbox'), $(part sandbox) | $(part 'the page') | $picture | ${lost:+lacks }${lost:-all came} |" \
    | tee -a "$folder/report.md"
  [ "$(part libraries)" = 'all found' ] && [ "$(part sandbox)" = on ] \
    && [[ $picture == holds* ]] && [ -n "$(part 'its memory')" ] \
    && [ -z "$lost" ] || failed=$((failed + 1))
}

# On the runner itself, whose AppArmor no container has.
on_the_runner() {
  sudo apt-get update -q
  xargs sudo apt-get install -yq --no-install-recommends < "$here/trial/apt.txt"
  ALLOW="sudo sh $work/app/allow-pages.sh" \
    bash "$here/trial/run.sh" "$work/app" "$folder/systems/runner"
  bash "$here/trial/run.sh" "$work/app" "$folder/systems/runner-allowed"

  # The six are to show what their own libraries do, not this rule.
  sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
}
if [ "${GITHUB_ACTIONS:-}" = true ]; then
  on_the_runner > "$folder/systems/runner.log" 2>&1 || true
  system=$(. /etc/os-release && echo "$PRETTY_NAME")
  line "The runner, $system, as it comes" runner
  line 'The runner, allowed before it starts' runner-allowed
fi

on() {
  local name=$1 system=$2
  shift 2
  image -t "ruddr-webkit-$name" "$@" "$here/trial"
  mkdir -p "$folder/systems/$name"
  chmod 777 "$folder/systems/$name"
  # Its own sandbox needs leave to make one inside the container's, and the
  # app runs as a user, since a desktop's does.
  podman run --rm --cgroups=disabled \
    --security-opt seccomp=unconfined --security-opt unmask=ALL \
    -v "$work/app:/app:ro" -v "$here/trial:/trial:ro" \
    -v "$folder/systems/$name:/said" "ruddr-webkit-$name" \
    su me -s /bin/bash -c 'HOME=/home/me bash /trial/run.sh /app /said' \
    > "$folder/systems/$name/run.log" 2>&1 || true
  line "$system" "$name"
}
apt=$here/trial/apt.Containerfile
on ubuntu-22.04 'Ubuntu 22.04' -f "$apt" --build-arg SYSTEM=ubuntu:22.04
on ubuntu-24.04 'Ubuntu 24.04' -f "$apt" --build-arg SYSTEM=ubuntu:24.04
on ubuntu-26.04 'Ubuntu 26.04' -f "$apt" --build-arg SYSTEM=ubuntu:26.04
on debian-13 'Debian 13' -f "$apt" --build-arg SYSTEM=debian:13-slim
on fedora-45 'Fedora 45' -f "$here/trial/fedora.Containerfile"
on arch Arch -f "$here/trial/arch.Containerfile"

if [ "$failed" -ne 0 ]; then
  echo "try.sh: $failed of them didn't do all of it." >&2
  exit 1
fi
