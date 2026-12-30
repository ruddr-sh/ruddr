#!/usr/bin/env bash
# Linux's app for a release, and the server it carries, built on a PC of ours
# (S951), for when GitHub's machines build nothing: what release.yml's job
# makes, by the script that job runs, release_linux.sh, in its container and
# with its Flutter.
#
#   RUDDR_RELEASE=1.1.0 tool/ci/release_here.sh <webkit-commit> <before>
#       <folder>
#   tool/ci/release_here.sh --walk <before> <folder>
#
# It builds the commit this checkout stands on, in a clone of its own, so that
# nothing that isn't committed comes along, with a Flutter and packages that
# it downloads for itself.
#
# <webkit-commit> is a folder named for the commit whose
# ruddr_flutter/linux/webkit/build.sh built what's in it, as
# webkit-4b1e778a83: webkit-dev.tar.xz, and its sum in
# webkit-dev.tar.xz.sha256. One made from other sources than this commit's is
# refused; two that differ in a script's comments alone are the same.
#
# <before> is a folder with the release that's out, its Linux app at least, as
# `gh release download` brings it, or `none` where none is: what was built is
# walked on fresh Linux systems, updates from that one among them, by
# day_linux.py (S954), before it's handed out. A walk that doesn't hold ends
# this at the step walk, with no done: walk/page.md in <folder> says what
# failed and where to read it. --walk takes the walks again, over what
# <folder> has built, as once a walk was at fault. The files' sums are taken
# as they're built, in done.part: another file in the place of one of them, or
# an app that isn't the one the walks put in, is never handed out.
#
# <folder>, new, says how far it got, as ruddr_flutter/tool/release_steps.sh
# has it, and gets:
#   linux/Ruddr-linux-x64.tar.gz
#   server/     the server it carries, for ruddr_flutter/server/ where
#               Windows' package is made: both carry the very one
#   built       what they were built from, and with, and which systems the
#               app was walked on
#   walk/       each walk, word for word, and their page
#   build.log   what the build said
#   done.part   the sum of each file of linux/ and server/, as built
#   done        the same, once they're handed out, last
# Windows' package, made on a Windows PC by release_windows.sh, goes in
# windows/Ruddr.msix, its sum added to done. Then tool/release.sh --built
# <folder> takes both. It's what asks whether every check passed on the
# commit: this asks GitHub nothing.
#
# It needs podman, git, curl, jq, xz, openssl, python3 and dart, and 4 GB of
# memory with 4 JOBS, how many files cmake and cargo compile at once: as many
# as the PC's CPUs unless you say. On its disk, the clone with its build takes
# 1.8 GB and Flutter 1.3 GB, besides the packages, and the walks' systems 5 GB
# until they're over.
set -euo pipefail

if [ $# -ne 3 ] || [ -z "$1" ] || [ -z "$2" ] || [ -z "$3" ]; then
  echo "usage: release_here.sh <webkit-commit> <before>|none <folder>" >&2
  echo "       release_here.sh --walk <before>|none <folder>" >&2
  exit 2
fi
root=$(cd "$(dirname "$0")/../.." && pwd)
. "$root/ruddr_flutter/tool/release_steps.sh"

# Whether each file is the one that was built, by its sum of then.
as_built() { (cd "$out" && sha256sum -c --status done.part); }

# Walks what was built, over the release $before, and hands it out: the systems
# in built, and each file's sum in done, last.
walk_and_hand_out() {
  [ -n "$again" ] || step walk
  held=0
  "$root/tool/ci/day_linux.py" --again "$out" "$before" "$out/walk" || held=$?
  # Refused, as while another call of it goes on, which may be this folder's own
  # walk: nothing here has changed.
  if [ "$held" -eq 75 ]; then
    later="the app wasn't walked, for the reason above: once it's gone, release_here.sh --walk walks it"
    [ -n "$again" ] || failed "$later"
    echo "release_here.sh: $later" >&2
    exit 1
  fi
  [ -z "$again" ] || step walk
  # An earlier walk's.
  rm -f "$out/failed"
  # Their systems' images, made again for the next release's.
  "$root/tool/ci/day_linux.py" clean > /dev/null ||
    echo "release_here.sh: the walks left on this PC what's named above; tool/ci/day_linux.py clean takes it out" >&2
  [ "$held" -eq 0 ] ||
    failed "a walk on a fresh system didn't hold: $out/walk/page.md says which"
  walked=$(cat "$out/walk/walked") && [ -n "$walked" ] &&
    sum=$(cat "$out/walk/archive.sha256") && [ -n "$sum" ] ||
    failed "the walks say nothing of what they walked: $out/walk has no record"
  grep -qxF "$sum  linux/Ruddr-linux-x64.tar.gz" "$out/done.part" && as_built ||
    failed "what was walked isn't what $out holds now, by the sums in done.part: build it again"
  sed -i '/^walked /d' "$out/built" &&
    printf 'walked     %s\n' "$walked" >> "$out/built" ||
    failed "writing built failed"
  mv "$out/done.part" "$out/done" || failed "writing done failed"
  echo "Linux's app is $out/linux/Ruddr-linux-x64.tar.gz, and its server $out/server"
}

before=$2
again=
if [ "$1" = --walk ]; then
  again=true
  out=$(cd "$3" 2> /dev/null && pwd) && [ -f "$out/done.part" ] || {
    echo "release_here.sh: $3 has nothing built that waits for its walks; nothing changed" >&2
    exit 1
  }
  walk_and_hand_out
  exit
fi

new_folder "$3"
work=$out/work
source=$work/source
mkdir -p "$work/webkit" "$work/app"

step commit
commit=$(git -C "$root" rev-parse --verify HEAD) ||
  failed "this checkout has no commit"
git init -q "$source" && git -C "$source" fetch -q --no-tags "$root" "$commit" &&
  git -C "$source" checkout -q --detach "$commit" ||
  failed "cloning $commit failed"
version=$(top_version "$source/CHANGELOG.md")
if [ "${RUDDR_RELEASE:-$version}" != "$version" ]; then
  failed "$commit is $version, not $RUDDR_RELEASE"
fi

# What WebKit is made from at the commit $1: what GitHub keeps one by
# (.github/actions/webkit), but for the scripts' comments.
webkit_sources() {
  git -C "$source" ls-tree --name-only "$1" ruddr_flutter/linux/webkit/ |
    grep -E '/(Containerfile|build\.sh|build_in\.sh|[^/]*\.patch)$' |
    while read -r file; do
      echo "== $file"
      case $file in
        *.patch) git -C "$source" show "$1:$file" ;;
        *) git -C "$source" show "$1:$file" | sed '/^[[:space:]]*#/d' ;;
      esac
    done
}

step webkit
webkit=webkit-dev.tar.xz
cp "$1/$webkit" "$1/$webkit.sha256" "$work/webkit/" 2> /dev/null ||
  failed "$1 has no $webkit with its sum"
# Of the copy that's built with, whatever file the sum's own line names.
webkit_sum=$(cut -d ' ' -f 1 "$work/webkit/$webkit.sha256")
[ "$(sha256sum < "$work/webkit/$webkit")" = "$webkit_sum  -" ] ||
  failed "$webkit isn't the one its sum is of"
from=$(basename "$1")
from=${from#webkit-}
webkit_sources "$from" > "$work/webkit_from" 2> /dev/null ||
  failed "$1 isn't named for a commit of this checkout that WebKit is built from, as webkit-<commit>"
webkit_sources "$commit" > "$work/webkit_now" ||
  failed "$commit has nothing WebKit is built from"
cmp -s "$work/webkit_from" "$work/webkit_now" ||
  failed "the WebKit of $from is made from other sources than $commit's: build it again, with ruddr_flutter/linux/webkit/build.sh"

step flutter
# The container and the Flutter that GitHub's job has, by the files that say
# so. Two that differ, or none, are no answer.
image=$(sed -n 's/^ *container: //p' "$source/.github/workflows/release.yml" | sort -u)
[[ $image =~ ^ubuntu:22\.04@sha256:[0-9a-f]{64}$ ]] ||
  failed "release.yml names no one container"
flutter=$(sed -n 's/^ *flutter-version: //p' "$source/.github/actions/setup/action.yml" | sort -u)
[[ $flutter =~ ^[0-9.]+$ ]] || failed "the checks' setup names no one Flutter"
flutters=https://storage.googleapis.com/flutter_infra_release/releases
curl -fsSL --retry 5 -o "$work/flutters.json" "$flutters/releases_linux.json" ||
  failed "Flutter's list of its versions didn't come"
read -r archive sum < <(jq -r --arg version "$flutter" '
  .releases[] | select(.version == $version and .channel == "stable")
  | "\(.archive) \(.sha256)"' "$work/flutters.json") ||
  failed "Flutter's list has no $flutter"
curl -fsSL --retry 5 -o "$work/flutter.tar.xz" "$flutters/$archive" ||
  failed "Flutter $flutter didn't come"
echo "$sum  $work/flutter.tar.xz" | sha256sum -c --status ||
  failed "the Flutter $flutter that came isn't the one its list has the sum of"
tar -xJf "$work/flutter.tar.xz" -C "$work" || failed "unpacking Flutter failed"

step build
jobs=${JOBS:-$(nproc)}
# In the caller's own cgroup, so that what holds the caller holds the build
# too. The container starts with less than the runner that release.yml's job
# gives it, whose first steps this does; its root is you, outside it.
podman run --rm --cgroups=disabled \
  -v "$source:/ruddr" -v "$work/flutter:/flutter" \
  -v "$work/webkit:/webkit:ro" -v "$work/app:/app" \
  -e RUDDR_RELEASE="${RUDDR_RELEASE:-}" \
  -e CMAKE_BUILD_PARALLEL_LEVEL="$jobs" -e CARGO_BUILD_JOBS="$jobs" \
  "docker.io/library/$image" bash -euo pipefail -c '
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    apt-get install -y -qq --no-install-recommends ca-certificates curl git \
      unzip xz-utils > /dev/null
    git config --global --add safe.directory "*"
    export PATH="/flutter/bin:$PATH"
    cd /ruddr
    tool/ci/release_linux.sh /app /webkit/webkit-dev.tar.xz
    "$HOME/.cargo/bin/rustc" --version > /app/rust
  ' > "$out/build.log" 2>&1 ||
  failed "the build ended badly: $out/build.log says how"

step keep
mkdir "$out/linux" &&
  mv "$work/app/Ruddr-linux-x64.tar.gz" "$out/linux/" &&
  mv "$source/ruddr_flutter/server" "$out/server" ||
  failed "the build left no app, or no server"
(cd "$out" && sha256sum linux/* server/*) > "$out/sums" ||
  failed "taking the files' sums failed"
cat > "$out/built" << BUILT
commit     $commit
release    ${RUDDR_RELEASE:-none}
container  $image
flutter    $flutter $sum
webkit     $from $webkit_sum
rust       $(cat "$work/app/rust")
BUILT
# From here on, it waits for its walks alone.
mv "$out/sums" "$out/done.part" || failed "writing done.part failed"
rm -rf "${work:?}"
walk_and_hand_out
