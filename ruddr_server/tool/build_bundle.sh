#!/bin/sh
# Builds Ruddr's bundle for Linux and WSL from this checkout (S138): what
# tool/install.sh installs, with no Dart or checkout where it's installed.
#
#   ruddr_server/tool/build_bundle.sh <folder>
#   ruddr_server/tool/build_bundle.sh <file>.tar.gz
#
# A bundle holds:
#   bundle/      the server, compiled by `dart build cli`, with iroh's
#                library beside its bundle/bin/main, which Anywhere's
#                endpoint loads (S479)
#   ruddr        the agents' CLI (SPEC §20), compiled
#   config/      production.yaml; models.yaml, the models a chat's card lists;
#                installers, the makers' own installers the server and
#                install.sh run (S580); fonts, the app's letters a page's
#                pictures are drawn in, with their licences (A633); and
#                changes.json, the build, its number and its changes, baked
#                from the checkout's git (S90, S282)
#   migrations/  the database's
#   hooks/       the agents' hooks
#   grok/        Grok's reader (S317), and the lock of the SDK it runs on,
#                never the SDK: its licence lets nobody else hand out
#                copies, so the server fetches it from npm on the machine
#                that has Grok (S575)
#   roles/       the roles Ruddr ships (SPEC §19)
#   team.yaml    the team's workflow (S79), when the checkout has one
#   install.sh, uninstall.sh and restore.sh
#   NOTICES      the copyright and licence of all of this that others wrote
#                (S584), which tool/notices.dart writes from the locks'
#                packages and from what's gathered in the checkout
# An archive holds the same in a folder named ruddr. It's built beside where
# it goes, as <folder>.part, and moved into place whole, so a failed build
# leaves nothing.
#
# RUDDR_RELEASE=<version> makes it that release's: it bakes the releases'
# changes alone, the newest of which is the version the server says it is, and
# makes no bundle when the changelog's newest release is another (S651). With
# none named, it bakes the installs'.
#
# DART names another command to run, for tests.
#
# iroh's library is the one tool/build_iroh.sh built from the source the
# lock pins (anywhere.md, The binding), once for each version, in a folder
# it alone writes: never iroh_quic's `setup`'s download. A bundle never goes
# without it: run that first. RUDDR_IROH_LIBRARY names another file to
# carry, for tests.
set -eu

source_dir=$(cd "$(dirname "$0")/.." && pwd)
client_dir=$(dirname "$source_dir")/ruddr_client
dart=${DART:-dart}
cli=ruddr

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: build_bundle.sh <folder> | <file>.tar.gz" >&2
  exit 2
fi
# Where it goes, from the folder it's run in: the build runs in others.
case $1 in
  /*) out=$1 ;;
  *) out=$(pwd)/$1 ;;
esac
case $out in
  *.tar.gz) work_root=${out%.tar.gz}.part; work=$work_root/ruddr ;;
  *) work_root=$out.part; work=$work_root ;;
esac

# Gives up: drops what was built, leaves the rest.
fail() {
  rm -rf "$work_root" "$out.new"
  printf 'build_bundle.sh: %s; no bundle was made.\n' "$1" >&2
  exit 1
}

if [ -e "$out" ] || [ -L "$out" ]; then
  printf 'build_bundle.sh: %s is there already; nothing changed.\n' "$out" >&2
  exit 1
fi
[ -d "$client_dir" ] ||
  fail "there's no ruddr_client beside ruddr_server to build $cli from"

# iroh's library for this machine, where build_iroh.sh puts the one it
# builds.
case $(uname -s) in
  Darwin) iroh_file=libirohdart_ffi.dylib ;;
  *) iroh_file=libirohdart_ffi.so ;;
esac
iroh_library=${RUDDR_IROH_LIBRARY:-}
if [ -z "$iroh_library" ]; then
  iroh_library=$("$source_dir/tool/build_iroh.sh" --path) ||
    fail "Anywhere's endpoint has no iroh library"
fi
[ -f "$iroh_library" ] ||
  fail "Anywhere's endpoint has no iroh library at $iroh_library: build it with ruddr_server/tool/build_iroh.sh"
# The Dart of the Flutter the repository pins (A379), unless DART names one.
repo_dir=$(dirname "$source_dir")
if [ -z "${DART:-}" ] && [ -f "$repo_dir/.fvmrc" ]; then
  . "$repo_dir/ruddr_flutter/tool/release_steps.sh"
  failed() { fail "$1"; }
  pinned_flutter "$repo_dir"
fi
rm -rf "$work_root" "$out.new"
mkdir -p "$(dirname "$work")" || fail "making $work_root failed"

printf '%s\n' "Building the server into $work"
(cd "$source_dir" && "$dart" build cli --target bin/main.dart \
  --output "$work") || fail "the build failed"
[ -x "$work/bundle/bin/main" ] || fail "the build made no bundle/bin/main"
cp -p "$iroh_library" "$work/bundle/bin/$iroh_file" ||
  fail "copying iroh's library beside the server failed"
mkdir "$work/config" "$work/migrations" "$work/hooks" "$work/grok" \
  "$work/roles" ||
  fail "the build already held config/, migrations/, hooks/, grok/ or roles/"
cp -p "$source_dir/config/production.yaml" "$work/config/" ||
  fail "copying config/production.yaml failed"
cp -p "$source_dir/config/models.yaml" "$work/config/" ||
  fail "copying config/models.yaml failed"
cp -p "$source_dir/config/installers" "$work/config/" ||
  fail "copying config/installers failed"
for family in geist geist_mono jetbrains_mono literata; do
  mkdir -p "$work/config/fonts/$family" &&
    cp -p "$(dirname "$source_dir")/ruddr_flutter/assets/fonts/$family"/* \
      "$work/config/fonts/$family/" ||
    fail "copying the pages' letters, $family, failed"
done
# The server's build and its changes (S90), baked from the checkout's own git
# at the commit it builds, into config/changes.json: the commit; its number,
# as tool/changelog.dart number gives an install's build its own, so a
# later build has a larger one, which an app carrying the server compares
# (S282); and the entries of changelog.d that landed with the server or the
# client, as tool/changelog.dart bake --for server gives them. Nothing is
# fetched. A checkout that isn't a repository of its own bakes none: its
# server answers with no build and no changes.
if build=$(GIT_CEILING_DIRECTORIES=$(dirname "$repo_dir") \
  git -C "$repo_dir" rev-parse --verify --quiet HEAD 2>/dev/null); then
  printf '%s\n' "Baking the server's changes at $build"
  if [ -n "${RUDDR_RELEASE:-}" ]; then
    . "$repo_dir/ruddr_flutter/tool/release_steps.sh"
    failed() { fail "$1"; }
    checkout=$repo_dir version=$RUDDR_RELEASE
    release_changes server "$work/changes.part"
  else
    (cd "$repo_dir" && "$dart" run tool/changelog.dart bake --for server \
      --out "$work/changes.part") || fail "baking the server's changes failed"
  fi
  number=$(cd "$repo_dir" && "$dart" run tool/changelog.dart number \
    --at "$build") || fail "counting the commits of $build failed"
  {
    printf '{"build": "%s", "buildNumber": %s, "changes": ' "$build" \
      "$number" && cat "$work/changes.part" && printf '}\n'
  } > "$work/config/changes.json" || fail "writing config/changes.json failed"
  rm -f "$work/changes.part"
fi
cp -Rp "$source_dir/migrations/." "$work/migrations/" ||
  fail "copying migrations/ failed"
cp -Rp "$source_dir/hooks/." "$work/hooks/" || fail "copying hooks/ failed"
# The reader's own files by name, so nothing else in the checkout's grok/
# goes with them, such as the node_modules an earlier build installed there.
cp -p "$source_dir"/grok/*.mjs "$source_dir/grok/package.json" \
  "$source_dir/grok/package-lock.json" "$work/grok/" ||
  fail "copying grok/ failed"
if [ -d "$source_dir/roles" ]; then
  cp -Rp "$source_dir/roles/." "$work/roles/" || fail "copying roles/ failed"
fi
if [ -e "$source_dir/team.yaml" ]; then
  cp -p "$source_dir/team.yaml" "$work/team.yaml" ||
    fail "copying team.yaml failed"
fi
for script in install.sh uninstall.sh restore.sh; do
  cp -p "$source_dir/tool/$script" "$work/$script" ||
    fail "copying $script failed"
done
printf '%s\n' "Building the agents' CLI, $cli, into $work"
(cd "$client_dir" && "$dart" compile exe "bin/$cli.dart" -o "$work/$cli") ||
  fail "building $cli failed"
[ -x "$work/$cli" ] || fail "the build made no $cli"
(cd "$repo_dir" && "$dart" run tool/notices.dart server \
  --out "$work/NOTICES") || fail "writing NOTICES failed"

case $out in
  *.tar.gz)
    tar -czf "$out.new" -C "$work_root" ruddr || fail "archiving it failed"
    mv "$out.new" "$out" || fail "moving the archive to $out failed"
    rm -rf "$work_root"
    ;;
  *) mv "$work_root" "$out" || fail "moving the bundle to $out failed" ;;
esac
printf '%s\n' "The bundle is $out"
