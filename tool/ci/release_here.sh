#!/usr/bin/env bash
# Linux's app for a release, and the server it carries, built on a PC of ours
# (S951), for when GitHub's machines build nothing: what release.yml's job
# makes, by the script that job runs, release_linux.sh, in its container and
# with its Flutter.
#
#   RUDDR_RELEASE=1.1.0 tool/ci/release_here.sh <webkit-commit> <folder>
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
# <folder>, new, says how far it got, as ruddr_flutter/tool/release_steps.sh
# has it, and gets:
#   linux/Ruddr-linux-x64.tar.gz
#   server/     the server it carries, for ruddr_flutter/server/ where
#               Windows' package is made: both carry the very one
#   built       what they were built from, and with
#   build.log   what the build said
#   done        the sum of each file of linux/ and server/, written last
# Windows' package, made on a Windows PC by release_windows.sh, goes in
# windows/Ruddr.msix, its sum added to done. Then tool/release.sh --built
# <folder> takes both. It's what asks whether every check passed on the
# commit: this asks GitHub nothing.
#
# It needs podman, git, curl, jq and xz, and 4 GB of memory with 4 JOBS, how many
# files cmake and cargo compile at once: as many as the PC's CPUs unless you
# say. On its disk, the clone with its build takes 1.8 GB and Flutter 1.3 GB,
# besides the packages.
set -euo pipefail

if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
  echo "usage: release_here.sh <webkit-commit> <folder>" >&2
  exit 2
fi
root=$(cd "$(dirname "$0")/../.." && pwd)
. "$root/ruddr_flutter/tool/release_steps.sh"

new_folder "$2"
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
cat > "$out/built" << BUILT
commit     $commit
release    ${RUDDR_RELEASE:-none}
container  $image
flutter    $flutter $sum
webkit     $from $webkit_sum
rust       $(cat "$work/app/rust")
BUILT
(cd "$out" && sha256sum linux/* server/*) > "$out/done.part" &&
  mv "$out/done.part" "$out/done" || failed "writing done failed"
rm -rf "${work:?}"
echo "Linux's app is $out/linux/Ruddr-linux-x64.tar.gz, and its server $out/server"
