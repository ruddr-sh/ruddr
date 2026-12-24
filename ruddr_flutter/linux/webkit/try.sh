#!/usr/bin/env bash
# Gathers what an app would carry of the WebKit that build.sh left in <folder>,
# and tries it:
#
#   ruddr_flutter/linux/webkit/try.sh <folder>
#
# By itself, through the Look workflow (.github/workflows/look.yml), it goes on
# from the folder of build.sh's run, or of an earlier one of its own, given
# that run's number as `from`, so that WebKit isn't built again.
#
# It builds the example of flutter_inappwebview_linux, the app's web view,
# against that WebKit, puts the WebKit in the example's own folder, and opens
# it on a page and on a site on six distributions, each in a container with
# none installed, drawing in software on a screen in memory.
#
# On GitHub's runner it opens it on the runner itself first, twice: as the
# system comes, and with an AppArmor profile of the app's own. Ubuntu 24.04's
# AppArmor refuses WebKit's sandbox, which no container shows, so the runner
# to give it is `ubuntu-24.04`; the report says when the one it ran on refuses
# nothing. It never does so elsewhere: it installs packages, and changes what
# AppArmor allows.
#
# <folder> gets webkit-<version>.tar.xz, what the app would carry; report.md, its
# size and a line for each system; and systems/, what each said and a picture of
# what it drew. It exits 1 unless each of the six drew the page, with its
# sandbox, and opened the site.
#
# It works in a new temporary folder, which it names and leaves there. What an
# earlier try left in <folder> goes there first, all but the build's part.
set -euo pipefail

plugin=0.1.0-beta.1
sha256=2e1a3b09bb911fb5a8bb155cb7f1eb1428a19b6e20363b9db48beef428b8cef5

if [ $# -ne 1 ] || ! ls "$1"/webkit-*-dev.tar.xz > /dev/null 2>&1; then
  echo "usage: try.sh <a folder that build.sh left>" >&2
  exit 2
fi
folder=$(cd "$1" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
flutter=$(dirname "$(dirname "$(readlink -f "$(command -v flutter)")")")
version=$(basename "$folder"/webkit-*-dev.tar.xz -dev.tar.xz)
work=$(mktemp -d)
echo "Working in $work"
mkdir "$work/plugin" "$work/app" "$work/carried" "$work/earlier"

# So that nothing an earlier try said, or drew, reads as this one's. The
# build's lines of the report end with its time.
for left in report.md systems "$version.tar.xz"; do
  [ ! -e "$folder/$left" ] || mv "$folder/$left" "$work/earlier/"
done
sed '/^- \*\*Time:/q' "$work/earlier/report.md" > "$folder/report.md"
mkdir "$folder/systems"

tar -xJf "$folder/$version-dev.tar.xz" -C "$work"
curl -fsSL --retry 5 -o "$work/plugin.tar.gz" \
  "https://pub.dev/api/archives/flutter_inappwebview_linux-$plugin.tar.gz"
echo "$sha256  $work/plugin.tar.gz" | sha256sum --check --quiet
tar -xzf "$work/plugin.tar.gz" -C "$work/plugin"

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
{
  echo
  echo "## What an app carries"
  echo
  podman run --rm --cgroups=disabled --network none \
    -v "$work/ruddr-webkit:/usr/lib/ruddr-webkit:ro" -v "$here:/webkit:ro" \
    -v "$work/carried:/carried" ruddr-webkit-build \
    bash /webkit/gather.sh /usr/lib/ruddr-webkit/lib \
    /usr/lib/ruddr-webkit/lib/wpe-webkit-2.0 \
    /usr/lib/x86_64-linux-gnu/gio/modules/libgiognutls.so /carried/webkit
  tar -C "$work/carried" -cJf "$folder/$version.tar.xz" webkit
  echo "- **In the download:** $(stat -c %s "$folder/$version.tar.xz" | awk '{printf "%.1f", $1 / 1e6}') MB, as \`$version.tar.xz\`."
} | tee -a "$folder/report.md"

# Flutter's folder is read through a layer of the container's own, so that
# nothing it writes there stays.
podman run --rm --cgroups=disabled \
  -v "$flutter:/flutter:O" -v "$work/ruddr-webkit:/usr/lib/ruddr-webkit:ro" \
  -v "$work/plugin:/plugin" -v "$here/trial:/trial:ro" -v "$work/app:/app" \
  ruddr-webkit-build bash /trial/example_in.sh \
  > "$folder/systems/example.log" 2>&1 || {
  echo "try.sh: the example didn't build:" >&2
  tail -n 40 "$folder/systems/example.log" >&2
  exit 1
}
mkdir "$work/app/lib/webkit"
tar -xJf "$folder/$version.tar.xz" -C "$work/app/lib/webkit" --strip-components=1

{
  echo
  echo "## Where it ran"
  echo
  echo "| System | Its libraries | The page | The picture | WebKit's sandbox | A site |"
  echo "|---|---|---|---|---|---|"
} | tee -a "$folder/report.md"

# What a run said in a folder, as the report's line. It fails unless all of
# it is well.
line() {
  local system=$1 said=$folder/systems/$2 picture
  # What Xvfb kept is 4 MB a screen, so only the pictures stay.
  mkdir "$work/$2"
  mv "$said"/*.xwd "$work/$2/" || true
  picture=$(python3 "$here/trial/picture.py" "$work/$2/page.xwd" "$said/page.png") || true
  python3 "$here/trial/picture.py" "$work/$2/site.xwd" "$said/site.png" > /dev/null || true
  part() { sed -n "s/^$1: //p" "$said/said.txt" | tr '|' '/'; }
  echo "| $system | $(part libraries) | $(part page) | $picture | $(part sandbox) | $(part site) |" \
    | tee -a "$folder/report.md"
  [ "$(part libraries)" = 'all found' ] && [[ $(part page) == drew* ]] \
    && [[ $picture == holds* ]] && [ "$(part sandbox)" = on ] \
    && [[ $(part site) == opened* ]]
}

# The example on the runner itself, whose AppArmor no container has.
on_the_runner() {
  local app=$work/app/flutter_inappwebview_linux_example
  sudo apt-get update -q
  xargs sudo apt-get install -yq --no-install-recommends < "$here/trial/apt.txt"
  # A sandbox as WebKit makes one, with no WebKit in it.
  bwrap --ro-bind / / --proc /proc --dev /dev --unshare-all true \
    2> "$work/refused"
  bash "$here/trial/run.sh" "$work/app" "$folder/systems/runner"

  sudo tee /etc/apparmor.d/ruddr-webkit-trial << EOF
abi <abi/4.0>,
include <tunables/global>
profile ruddr-webkit-trial $app flags=(unconfined) {
  userns,
}
EOF
  sudo apparmor_parser --replace /etc/apparmor.d/ruddr-webkit-trial
  bash "$here/trial/run.sh" "$work/app" "$folder/systems/runner-profile"

  # The six are to show what their own libraries do, not this rule.
  sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
}
if [ "${GITHUB_ACTIONS:-}" = true ]; then
  on_the_runner > "$folder/systems/runner.log" 2>&1 || true
  line "The runner, $(. /etc/os-release && echo "$PRETTY_NAME"), as it comes" runner || true
  line "The runner, with a profile of the app's own" runner-profile || true
fi

failed=0
on() {
  local name=$1 system=$2
  shift 2
  image -t "ruddr-webkit-$name" "$@" "$here/trial"
  mkdir -p "$folder/systems/$name"
  # Its own sandbox needs leave to make one inside the container's, and the
  # app runs as a user, since a desktop's does.
  podman run --rm --cgroups=disabled \
    --security-opt seccomp=unconfined --security-opt unmask=ALL \
    -v "$work/app:/app:ro" -v "$here/trial:/trial:ro" \
    -v "$folder/systems/$name:/said" "ruddr-webkit-$name" bash -c '
      su me -s /bin/bash -c "bash /trial/run.sh /app /tmp/said"
      cp /tmp/said/* /said/' > "$folder/systems/$name/run.log" 2>&1 || true
  line "$system" "$name" || failed=$((failed + 1))
}
apt=$here/trial/apt.Containerfile
on ubuntu-22.04 'Ubuntu 22.04' -f "$apt" --build-arg SYSTEM=ubuntu:22.04
on ubuntu-24.04 'Ubuntu 24.04' -f "$apt" --build-arg SYSTEM=ubuntu:24.04
on ubuntu-26.04 'Ubuntu 26.04' -f "$apt" --build-arg SYSTEM=ubuntu:26.04
on debian-13 'Debian 13' -f "$apt" --build-arg SYSTEM=debian:13-slim
on fedora-45 'Fedora 45' -f "$here/trial/fedora.Containerfile"
on arch Arch -f "$here/trial/arch.Containerfile"

if [ "${GITHUB_ACTIONS:-}" = true ]; then
  if [ -s "$work/refused" ]; then
    why="**The runner refuses a sandbox as it comes:** $(tail -n 1 "$work/refused")"
  else
    why="**The runner refuses no sandbox as it comes,** so its two lines say nothing of a system that does, as Ubuntu 24.04."
  fi
  printf '\n- %s\n' "$why" | tee -a "$folder/report.md"
fi
if [ "$failed" -ne 0 ]; then
  echo "try.sh: $failed of the 6 systems didn't do all of it." >&2
  exit 1
fi
