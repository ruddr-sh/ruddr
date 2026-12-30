#!/bin/sh
# Puts a release of Ruddr out (S586; platform.md, How people get it), in two
# calls: the first makes its draft on GitHub, which nobody outside sees, and
# the second, once the owner approves that draft, makes it public. Run it in
# a checkout of main, on Linux, signed in to `gh`.
#
#   tool/release.sh --run <id> --mac <folder> --key <key> --mac-key <key>
#     <folder>
#   tool/release.sh --built <folder> --mac <folder> --key <key>
#     --mac-key <key> <folder>
#   tool/release.sh --publish <version>
#
# The first takes what's built already, and builds nothing:
#   <id>      the run of .github/workflows/release.yml that built Linux's app
#             and Windows' package, never a night's rehearsal;
#   --built   in its place, when GitHub's machines build nothing, the folder
#             that tool/ci/release_here.sh made on a PC of ours (S951), with
#             Windows' package beside, each with its SHA-256 in done;
#   --mac     what ruddr_flutter/macos/release.sh made on the Mac: Ruddr.dmg,
#             with its SHA-256 in done, the commit and the number it was
#             built from in ruddr.build and ruddr.number, and the release it's
#             of in ruddr.version;
#   --key     the key that signs Linux's app, which
#             ruddr_flutter/linux/release_key.sh made;
#   --mac-key the key that signs the Mac's next versions, as Sparkle checks
#             them (tool/appcast.sh).
# Each key is read by openssl alone, and neither it nor its path is printed.
# It refuses them, making no draft, when one is missing; when they're of two
# commits or of two numbers, or Linux's app and Windows' package carry two
# servers; when that commit isn't a release's, as `tool/changelog.dart cut`
# cuts it; when one of them, or the server they carry, isn't of that release,
# by the changes it holds; when Windows' package isn't Partner Center's; and
# when a key isn't the one install.sh, or the Mac's app, checks with.
# release.yml's run starts only on a commit of main that every check passed
# on. For files built on a PC, this asks GitHub for both, and refuses a
# commit without them (tool/ci/release_commit.sh).
#
# The draft, v<version>, is of that commit, with the release's lines as its
# text, and these files, whose names never change, so that
# https://github.com/ruddr-sh/ruddr/releases/latest/download/<name> is always
# the newest's:
#   Ruddr.dmg
#   Ruddr-linux-x64.tar.gz, and its .sig
#   install.sh     the one Linux's app holds
#   appcast.xml    the feed that tells a Mac's Ruddr of its next version,
#                  which tool/appcast.sh writes
#   latest.json    the version, its commit, its number and its lines, which an
#                  installed Ruddr reads to know of its next version
#   SHA256SUMS     each other file's sum
# They stay in <folder>/files too, and Windows' package is
# <folder>/Ruddr.msix, for the Microsoft Store alone, where people get it.
# <folder>, new, says how far it got, as ruddr_flutter/tool/release_steps.sh
# has it.
#
# --no-windows, in the first call, makes the draft with nothing for Windows,
# and says so: its package is then built later, from that same commit. Without
# it, one that's missing is refused as any other file is.
#
# --trial, in the first call, takes files of no release too, and a test's
# package, to try all of this: its draft, trial-<number>, is one --publish
# never takes.
#
# --publish makes the draft of <version> public as it is, and the newest. It
# refuses one whose files aren't those SHA256SUMS has the sums of.
set -eu
unset CDPATH

root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/ruddr_flutter/tool/release_steps.sh"

# Where a release goes out from, whatever checkout this runs in.
export GH_REPO=ruddr-sh/ruddr
archive=Ruddr-linux-x64.tar.gz

usage() {
  echo "usage: release.sh (--run <id> | --built <folder>) --mac <folder> --key <key> --mac-key <key> [--no-windows] [--trial] <folder>" >&2
  echo "       release.sh --publish <version>" >&2
  exit 2
}

# Prints whether GitHub's release of the tag $1 is a draft, true or false;
# nothing when there's none.
is_draft() {
  gh release list --limit 1000 --json tagName,isDraft \
    --jq '.[] | "\(.tagName) \(.isDraft)"' > "$work/releases" || return 1
  awk -v tag="$1" '$1 == tag { print $2; exit }' "$work/releases"
}

# Makes the draft of $1 public, once its files are those it was made with.
publish() {
  refuse() {
    printf 'release.sh: %s; nothing changed.\n' "$1" >&2
    exit 1
  }
  tag=v$1
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  trap 'exit 1' HUP INT TERM
  draft=$(is_draft "$tag") || refuse "GitHub didn't list its releases"
  case $draft in
    true) ;;
    false) refuse "$1 is public already" ;;
    *) refuse "there's no draft of $1" ;;
  esac
  gh release download "$tag" --pattern SHA256SUMS --output "$work/made" ||
    refuse "the draft of $1 has no SHA256SUMS"
  gh release view "$tag" --json assets \
    --jq '.assets[] | "\(.digest) \(.name)"' > "$work/assets" ||
    refuse "GitHub didn't list the files of $1"
  sed -n '/ SHA256SUMS$/!s/^sha256:\([0-9a-f]*\) /\1  /p' "$work/assets" \
    > "$work/there"
  # A line of one list alone is a file that's missing, added or changed.
  others=$(sort "$work/made" "$work/there" | uniq -u |
    sed 's/^[0-9a-f]*  //' | sort -u | tr '\n' ' ')
  [ -z "$others" ] ||
    refuse "the draft's files aren't those it was made with: ${others% }"
  gh release edit "$tag" --draft=false --latest ||
    refuse "GitHub didn't make $1 public"
  printf '%s\n' "Ruddr $1 is public."
}

# Takes the file $1, by its place in the folder built here, which has its sum
# in done; or returns 1 when it isn't there.
take_built() {
  [ -f "$built/$1" ] &&
    grep "^[0-9a-f]*  $1\$" "$built/done" > "$work/sum" 2> /dev/null &&
    mkdir "$work/${1%/*}" && cp "$built/$1" "$work/$1" || return 1
  (cd "$work" && sha256sum -c sum) > /dev/null 2>&1 ||
    failed "${1##*/} isn't the one that was built: done has another sum"
}

run='' built='' mac='' key='' mac_key='' no_windows='' trial='' folder=''
while [ $# -gt 0 ]; do
  case $1 in
    --publish)
      [ $# -eq 2 ] && [ -n "$2" ] &&
        [ -z "$run$built$mac$key$mac_key$no_windows$trial$folder" ] || usage
      publish "$2"
      exit
      ;;
    --run | --built | --mac | --key | --mac-key)
      [ $# -ge 2 ] && [ -n "$2" ] || usage
      case $1 in
        --run) run=$2 ;;
        --built) built=$2 ;;
        --mac) mac=$2 ;;
        --key) key=$2 ;;
        --mac-key) mac_key=$2 ;;
      esac
      shift 2
      ;;
    --no-windows)
      no_windows=true
      shift
      ;;
    --trial)
      trial=true
      shift
      ;;
    -* | '') usage ;;
    *)
      [ -z "$folder" ] || usage
      folder=$1
      shift
      ;;
  esac
done
[ -n "$run$built" ] && { [ -z "$run" ] || [ -z "$built" ]; } &&
  [ -n "$mac" ] && [ -n "$key" ] && [ -n "$mac_key" ] && [ -n "$folder" ] ||
  usage

new_folder "$folder"
work=$out/work
files=$out/files
mkdir "$work" "$files"

if [ -n "$run" ]; then
  step run
  ended=$(gh run view "$run" --json displayTitle,conclusion \
    --jq '"\(.displayTitle) \(.conclusion)"') || failed "GitHub shows no run $run"
  # As release.yml names its runs. A rehearsal ends well whatever it built.
  [ "${ended%% *}" = Release ] ||
    failed "the run $run isn't a release's: start one with gh workflow run release.yml --ref main -f version=<version>"
  conclusion=${ended#* }
  [ "$conclusion" = success ] ||
    failed "the run $run didn't end well: ${conclusion:-it still runs}"
  gh run download "$run" --name linux --dir "$work/linux" ||
    failed "the run $run has no Linux app to give"
  [ -n "$no_windows" ] ||
    gh run download "$run" --name windows --dir "$work/windows" ||
    failed "the run $run has no Windows package to give"
else
  step built
  take_built "linux/$archive" || failed "$built has no Linux app to give"
  [ -n "$no_windows" ] || take_built windows/Ruddr.msix ||
    failed "$built has no Windows package to give: add it, or leave it out with --no-windows"
fi

step files
missing=
package=$work/windows/Ruddr.msix
[ -z "$no_windows" ] || package=
for file in "$work/linux/$archive" ${package:+"$package"} "$mac/Ruddr.dmg" \
  "$mac/done" "$mac/ruddr.build" "$mac/ruddr.number"; do
  [ -f "$file" ] || missing="$missing ${file##*/}"
done
[ -z "$missing" ] || failed "missing:$missing"
(cd "$mac" && sha256sum -c done) > /dev/null 2>&1 ||
  failed "Ruddr.dmg isn't the one macos/release.sh handed out: its done has another sum"
# The changes an app holds, where Flutter puts them on Linux and on Windows.
changes=data/flutter_assets/assets/changes.json
tar -xzf "$work/linux/$archive" -C "$work" ruddr/ruddr.build \
  ruddr/ruddr.number ruddr/install.sh "ruddr/$changes" \
  ruddr/server/changes.json ruddr/server/ruddr.tar.gz || failed "$archive isn't Linux's app, whole"
[ -z "$package" ] ||
  unzip -q "$package" ruddr.build ruddr.number AppxManifest.xml "$changes" \
    server/ruddr.tar.gz -d "$work/msix" ||
  failed "Ruddr.msix isn't Windows' package, whole"

# What each was built from: its commit, its number and its name.
server=$work/ruddr/server/changes.json
{
  printf '%s %s %s\n' "$(cat "$work/ruddr/ruddr.build")" \
    "$(cat "$work/ruddr/ruddr.number")" "$archive"
  # As ruddr_server/tool/build_bundle.sh starts it.
  sed -n '1s/^{"build": "\([0-9a-f]*\)", "buildNumber": \([0-9]*\), .*/\1 \2 the server it carries/p' \
    "$server"
  [ -z "$package" ] ||
    printf '%s %s %s\n' "$(cat "$work/msix/ruddr.build")" \
      "$(cat "$work/msix/ruddr.number")" Ruddr.msix
  printf '%s %s %s\n' "$(cat "$mac/ruddr.build")" "$(cat "$mac/ruddr.number")" \
    Ruddr.dmg
} > "$work/built"
grep -q ' the server it carries$' "$work/built" ||
  failed "the server Linux's app carries doesn't say which build it is"
# A line each, and no more: a build says this of itself once.
records=4
[ -n "$package" ] || records=3
[ "$(wc -l < "$work/built")" -eq "$records" ] ||
  failed "one of them says which build it is more than once:
$(cat "$work/built")"
if [ "$(cut -d ' ' -f 1,2 "$work/built" | sort -u | wc -l)" -ne 1 ]; then
  failed "they aren't of one build:
$(cat "$work/built")"
fi
[ -z "$package" ] ||
  cmp -s "$work/ruddr/server/ruddr.tar.gz" "$work/msix/server/ruddr.tar.gz" ||
  failed "Windows' package carries another server than Linux's app"
read -r commit number _ < "$work/built"

if [ -n "$built" ]; then
  step commit
  # As main stands from there: ahead of it, or that very commit.
  main=$(gh api "repos/$GH_REPO/compare/$commit...main?per_page=1" \
    --jq .status) || failed "GitHub has no commit $commit"
  case $main in
    ahead | identical) ;;
    *) failed "$commit isn't on main" ;;
  esac
  said=$(REHEARSAL=false RUDDR_RELEASE='' GITHUB_REF=refs/heads/main \
    GITHUB_SHA=$commit "$root/tool/ci/release_commit.sh" 2>&1) ||
    failed "$(printf '%s\n' "$said" | sed 's/^release_commit\.sh: //')"
  printf '%s\n' "$said"
fi

step version
git -C "$root" show "$commit:CHANGELOG.md" > "$work/CHANGELOG.md" ||
  failed "this checkout has no commit $commit: fetch main first"
version=$(top_version "$work/CHANGELOG.md")
if [ -n "$trial" ]; then
  tag=trial-$number title="Trial $number, of $version"
  echo "A trial of a release. It's never public." > "$work/notes.md"
else
  tag=v$version title="Ruddr $version"
  (cd "$root" && dart run tool/changelog.dart notes --version "$version" \
    --for github) > "$work/notes.md" ||
    failed "$commit is $version, which is no release: cut one first, or try it with --trial"
  {
    printf '%s %s\n' "$(changes_version "$work/ruddr/$changes")" "$archive"
    printf '%s the server it carries\n' "$(changes_version "$server")"
    [ -z "$package" ] ||
      printf '%s Ruddr.msix\n' "$(changes_version "$work/msix/$changes")"
    printf '%s Ruddr.dmg\n' \
      "$(cat "$mac/ruddr.version" 2> /dev/null || echo none)"
  } > "$work/versions"
  # What gives a build its version, and its name at the Store.
  if [ -n "$run" ]; then
    for_it="-f version=$version on GitHub and RUDDR_RELEASE=$version on the Mac"
    its_build='the repository the variables'
  else
    for_it="RUDDR_RELEASE=$version here and on the Mac"
    its_build='its build'
  fi
  if [ "$(cut -d ' ' -f 1 "$work/versions" | sort -u)" != "$version" ]; then
    failed "they aren't all of $version: build them for it, with $for_it:
$(cat "$work/versions")"
  fi
  # As ruddr_flutter/windows/package.sh names one with no identity given.
  if [ -n "$package" ] &&
    grep -q 'Name="Ruddr.Test"' "$work/msix/AppxManifest.xml"; then
    failed "Ruddr.msix has a test's identity, which the Store takes for nobody's: give $its_build RUDDR_STORE_NAME, RUDDR_STORE_PUBLISHER and RUDDR_STORE_PUBLISHER_NAME, and build again"
  fi
fi
draft=$(is_draft "$tag") || failed "GitHub didn't list its releases"
case $draft in
  '') ;;
  true) failed "$tag has a draft already: delete it first, with gh release delete $tag --repo $GH_REPO" ;;
  *) failed "$tag is public already" ;;
esac

step sign
cp "$work/linux/$archive" "$work/ruddr/install.sh" "$mac/Ruddr.dmg" \
  "$files/" || failed "copying the files failed"
openssl dgst -sha256 -sign "$key" -out "$files/$archive.sig" \
  "$files/$archive" 2> /dev/null || failed "the key signed nothing"
# As a machine that installs it checks it.
sed -n '/^-----BEGIN PUBLIC KEY-----$/,/^-----END PUBLIC KEY-----$/p' \
  "$files/install.sh" > "$work/key.pub"
openssl dgst -sha256 -verify "$work/key.pub" \
  -signature "$files/$archive.sig" "$files/$archive" > /dev/null 2>&1 ||
  failed "that key isn't the one install.sh checks with, so nobody could install it"

{ printf '{"version": "%s", ' "$version" && sed '1s/^{//' "$server"; } \
  > "$files/latest.json" || failed "writing latest.json failed"
# What the Mac's app holds of that commit: the key it checks its next versions
# with, and the oldest macOS it runs on.
git -C "$root" show "$commit:ruddr_flutter/macos/Runner/Info.plist" |
  sed -n '/<key>SUPublicEDKey<\/key>/{n;s/.*<string>\(.*\)<\/string>.*/\1/p;}' \
    > "$work/checks"
openssl pkey -in "$mac_key" -pubout -outform DER 2> /dev/null | tail -c 32 |
  openssl base64 -A > "$work/signs"
[ -s "$work/checks" ] && [ "$(cat "$work/checks")" = "$(cat "$work/signs")" ] ||
  failed "that key for the Mac isn't the one its app checks with, so nobody would get its next version"
macos=$(git -C "$root" show \
  "$commit:ruddr_flutter/macos/Runner.xcodeproj/project.pbxproj" |
  sed -n 's/^[[:space:]]*MACOSX_DEPLOYMENT_TARGET = \([0-9.]*\);$/\1/p' | sort -u)
"$root/tool/appcast.sh" --image "$files/Ruddr.dmg" \
  --url "https://github.com/$GH_REPO/releases/download/$tag/Ruddr.dmg" \
  --version "$version" --number "$number" --macos "$macos" \
  --latest "$files/latest.json" --key "$mac_key" "$files/appcast.xml" ||
  failed "writing appcast.xml failed"

step draft
(cd "$files" && sha256sum -- *) > "$work/SHA256SUMS" &&
  mv "$work/SHA256SUMS" "$files/" || failed "writing SHA256SUMS failed"
(cd "$files" && gh release create "$tag" --draft --target "$commit" \
  --title "$title" --notes-file "$work/notes.md" -- *) ||
  failed "GitHub didn't take the draft whole: delete what it kept of $tag, with gh release delete $tag --repo $GH_REPO"
[ -z "$package" ] || mv "$package" "$out/Ruddr.msix" ||
  failed "keeping Ruddr.msix failed"
rm -rf "$work"
if [ -n "$package" ]; then
  printf '%s\n' "Windows' package, for the Store, is $out/Ruddr.msix"
else
  printf '%s\n' "It has nothing for Windows, as --no-windows asked: build its package from $commit"
fi
if [ -n "$trial" ]; then
  printf '%s\n' "$tag is a draft, which never goes public."
else
  printf '%s\n' "Ruddr $version is a draft. Once the owner approves it: tool/release.sh --publish $version"
fi
