#!/usr/bin/env bash
# Makes the Windows app's package of Windows' own, as the Microsoft Store
# installs it (A406; platform.md, *How people get it*): the Release build,
# carrying its server, with package/AppxManifest.xml, its images and the
# Visual C++ runtime beside it. Run it on Windows, in Git's bash, in this
# checkout, with its history, which numbers the build:
#
#   ruddr_flutter/windows/package.sh <folder> <version>
#
# <version> is what people read, as 1.0.0: Windows adds a fourth part, 0,
# which the Store keeps for itself. <folder>, new, gets layout/, the
# package's files, then Ruddr.msix, once it's whole. Nothing signs it: the
# Store does, as it takes it, and package_look.ps1 with a certificate of its
# own.
#
# RUDDR_RELEASE, the same version, makes it that release's, whose lines the
# app carries as its What's new, and makes nothing when the changelog's
# newest release is another (S651). With none named, the app carries every
# install's changes.
#
# It needs:
#   - the server staged in ruddr_flutter/server/, which only Linux or WSL
#     builds (tool/stage_server.sh);
#   - flutter and dart on PATH, with Visual Studio's "Desktop development
#     with C++", and a Windows SDK, for makepri and makeappx.
#
# The identity is Partner Center's, given whole or not at all:
#   RUDDR_STORE_NAME            Package/Identity/Name
#   RUDDR_STORE_PUBLISHER       Package/Identity/Publisher, a CN=
#   RUDDR_STORE_PUBLISHER_NAME  Package/Properties/PublisherDisplayName
# Without them it's a test's, which the Store takes for nobody's.
#
# RUDDR_PACKAGE_TARGET names another Dart entry to build, for a look;
# WINDOWS_SDK_BIN the folder of makepri and makeappx, and VC_RUNTIME_DIR the
# one of the Visual C++ runtime's DLLs, each found when it isn't named.
set -euo pipefail

windows=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
app=$(dirname "$windows")
repo=$(dirname "$app")
. "$app/tool/release_steps.sh"

if [ $# -ne 2 ] || [ -z "$1" ]; then
  echo "usage: package.sh <folder> <version>" >&2
  exit 2
fi
case $1 in
  /* | [A-Za-z]:*) out=$1 ;;
  *) out=$(pwd)/$1 ;;
esac
version=$2

fail() {
  printf 'package.sh: %s; no package was made.\n' "$1" >&2
  exit 1
}
# What release_steps.sh ends by.
failed() { fail "$1"; }

# A path as Windows' own programs read it.
native() {
  if command -v cygpath > /dev/null; then cygpath -w "$1"; else printf '%s' "$1"; fi
}

# Runs one of Windows' own programs, whose options start with a slash, which
# Git's bash would take for paths.
run_native() {
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' "$@"
}

# $1 as an XML attribute or text holds it.
xml() {
  local text=$1
  text=${text//&/"&amp;"}
  text=${text//</"&lt;"}
  text=${text//>/"&gt;"}
  text=${text//\"/"&quot;"}
  printf '%s' "$text"
}

part='(0|[1-9][0-9]{0,4})'
[[ $version =~ ^$part\.$part\.$part$ ]] ||
  fail "\"$version\" isn't a version of three numbers, as 1.0.0"
[ "${RUDDR_RELEASE:-$version}" = "$version" ] ||
  fail "$version isn't the release it's for, $RUDDR_RELEASE"

given=0
for each in "${RUDDR_STORE_NAME:-}" "${RUDDR_STORE_PUBLISHER:-}" \
  "${RUDDR_STORE_PUBLISHER_NAME:-}"; do
  if [ -n "$each" ]; then given=$((given + 1)); fi
done
case $given in
  0)
    name=Ruddr.Test
    publisher='CN=Ruddr Test'
    publisher_name='Ruddr Test'
    ;;
  3)
    name=$RUDDR_STORE_NAME
    publisher=$RUDDR_STORE_PUBLISHER
    publisher_name=$RUDDR_STORE_PUBLISHER_NAME
    case $version in
      0.*) fail "the Store takes no version that starts with 0, as $version" ;;
    esac
    ;;
  *) fail "Partner Center's identity is given in part: its name, its publisher and the publisher's name go together" ;;
esac

if [ -e "$out" ] || [ -L "$out" ]; then
  fail "$out is there already"
fi
staged=$app/server/ruddr.tar.gz
[ -f "$staged" ] ||
  fail "no server is staged in ruddr_flutter/server/ (tool/stage_server.sh, in Linux or WSL)"

sdk=${WINDOWS_SDK_BIN:-}
if [ -z "$sdk" ]; then
  for each in "/c/Program Files (x86)/Windows Kits/10/bin/"10.*/x64; do
    if [ -f "$each/makeappx.exe" ]; then sdk=$each; fi
  done
fi
[ -n "$sdk" ] || fail "no Windows SDK holds makeappx"
runtime=${VC_RUNTIME_DIR:-}
if [ -z "$runtime" ]; then
  vswhere='/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe'
  [ -f "$vswhere" ] || fail "no Visual Studio is installed"
  found=$(run_native "$vswhere" -latest -products '*' \
    -find 'VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT\vcruntime140.dll' |
    tr -d '\r' | sort -V | tail -n 1)
  [ -n "$found" ] || fail "Visual Studio holds no Visual C++ runtime"
  runtime=$(dirname "$(cygpath -u "$found")")
fi

pinned_flutter "$repo"
commit=$(git -C "$repo" rev-parse HEAD) || fail "this checkout has no commit"
number=$(cd "$repo" && dart run tool/changelog.dart number --at "$commit" |
  tr -d '\r') || fail "numbering the build failed"
if [ -n "${RUDDR_RELEASE:-}" ]; then
  checkout=$repo
  release_changes app ruddr_flutter/assets/changes.json
else
  (cd "$repo" && dart run tool/changelog.dart bake --for app \
    --out ruddr_flutter/assets/changes.json) || fail "baking its changes failed"
fi

target=()
if [ -n "${RUDDR_PACKAGE_TARGET:-}" ]; then
  target=(--target "$RUDDR_PACKAGE_TARGET")
fi
(cd "$app" && RUDDR_PACKAGE=1 flutter build windows --release "${target[@]}" \
  "--build-name=$version" "--build-number=$number" \
  "--dart-define=RUDDR_BUILD=$commit" "--dart-define=RUDDR_VERSION=$version" \
  "--dart-define=RUDDR_BUILD_NUMBER=$number") ||
  fail "flutter build windows failed"
built=$app/build/windows/x64/runner/Release
[ -f "$built/ruddr.exe" ] || fail "the build made no ruddr.exe"

layout=$out/layout
mkdir -p "$layout/images"
cp -R "$built/." "$layout/"
cmp -s "$staged" "$layout/server/ruddr.tar.gz" ||
  fail "the build doesn't carry the server staged"
# The runtime the app's code needs, which a PC may lack: Windows looks for
# it beside the executable.
cp "$runtime"/*.dll "$layout/"

cp "$windows"/package/images/*.png "$layout/images/"
# The taskbar and Start draw the mark as it is, on dark and on light, only
# from files that say so: any other they draw small, on a plate.
for each in "$layout"/images/Square44x44Logo.targetsize-*.png; do
  cp "$each" "${each%.png}_altform-unplated.png"
  cp "$each" "${each%.png}_altform-lightunplated.png"
done

manifest=$(cat "$windows/package/AppxManifest.xml")
manifest=${manifest//@NAME@/"$(xml "$name")"}
manifest=${manifest//@PUBLISHER@/"$(xml "$publisher")"}
manifest=${manifest//@PUBLISHER_NAME@/"$(xml "$publisher_name")"}
manifest=${manifest//@VERSION@/"$version"}
printf '%s\n' "$manifest" > "$layout/AppxManifest.xml"
# What it was built from, as Linux's archive says it, which tool/release.sh
# holds every platform's to (S586).
printf '%s\n' "$commit" > "$layout/ruddr.build"
printf '%s\n' "$number" > "$layout/ruddr.number"

makepri=$sdk/makepri.exe
makeappx=$sdk/makeappx.exe
run_native "$makepri" new /pr "$(native "$layout")" \
  /cf "$(native "$windows/package/priconfig.xml")" \
  /mn "$(native "$layout/AppxManifest.xml")" \
  /of "$(native "$layout/resources.pri")" /o ||
  fail "makepri failed"
run_native "$makeappx" pack /d "$(native "$layout")" \
  /p "$(native "$out/part.msix")" /o || fail "makeappx failed"
mv "$out/part.msix" "$out/Ruddr.msix"
printf 'The package is %s/Ruddr.msix, %s %s of %s\n' \
  "$out" "$name" "$version.0" "$publisher"
