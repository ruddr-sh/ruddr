#!/bin/sh
# Prints the path of a package's program the tests run as a process,
# compiled from the current sources with `dart build cli`, building it
# first when those sources have no build yet: the server, by
# ruddr_server/tool/test_server.sh, and the agents' CLI, by ruddr_client's
# test/support/cli_harness.dart (S486). Every test that runs it runs this
# one executable, reused until lib/, bin/, the target, the dependencies
# (the lib/ of those taken from a path among them) or the Dart that
# compiles change, however many test files run at once: builds go one at a
# time, under a lock, a build there already is given out at once, and each
# test still gives its process its own port, folder and database.
#
#   tool/test_build.sh <package> [target]
#
# It installs Cursor's SDK first, with the package's tool/grok_sdk.sh,
# where the package reads Grok's conversations through it and the SDK
# isn't there yet.
#
# package is the package's folder. target is the entry point, relative to
# it: bin/main.dart unless given. DART_BIN names the dart to build with;
# the default is the one on PATH. The builds live in the package's
# .dart_tool/test_server/. A build stays while a test may still start it:
# it goes once no test started it for an hour.
set -eu

package=$(cd "$1" && pwd)
target=${2:-bin/main.dart}
dart=${DART_BIN:-dart}
cache="$package/.dart_tool/test_server"
mkdir -p "$cache"

cd "$package"
[ -f "$target" ] || { echo "test_build.sh: no $target" >&2; exit 64; }
# Cursor's SDK beside Grok's reader, as the tests read Grok's conversations
# through it (S317): once, until its lock changes; in a package that has
# that reader.
if [ -f "$package/grok/package-lock.json" ]; then
  "$package/tool/grok_sdk.sh"
fi
name=$(printf '%s' "$target" | tr '/.' '__')

# The folders of the packages the lock takes from a path, as ruddr_client
# (S93): their sources compile into the server too.
path_packages() {
  awk '
    /^  [^ ]/ { path = "" }
    /^      path: / { sub(/^      path: /, ""); gsub(/"/, ""); path = $0 }
    /^    source: path$/ && path != "" { print path }
  ' pubspec.lock
}

# The key of the sources as they are now, the path packages' among them,
# and of the Dart that compiles them: another Dart can be put in place at
# the same path.
key() {
  {
    printf '%s\n' "$target"
    "$dart" --version 2>&1
    find lib bin -type f | LC_ALL=C sort | xargs sha256sum
    sha256sum "$target" pubspec.yaml pubspec.lock
    path_packages | while read -r dependency; do
      find "$dependency/lib" -type f | LC_ALL=C sort | xargs sha256sum
      sha256sum "$dependency/pubspec.yaml"
    done
  } | sha256sum | cut -c1-16
}

# The build for the sources and the Dart as they are now, and its
# executable, which dart build names after the target's file.
look() {
  start=$(key)
  build="$cache/$name-$start"
  executable="$build/bundle/bin/$(basename "$target" .dart)"
}

# Gives the build out, its mark renewed: every start of the build renews
# it too, as the tests' server_process.dart and cli_harness.dart and the
# app's started_server.dart do, at <build>/used, beside the bundle that holds the
# executable. Then the builds no test started for an hour go, under the
# prune lock alone, so none goes while a request looks: a test file's run
# is minutes.
give() {
  touch "$build/used"
  flock 8
  find "$cache" -mindepth 2 -maxdepth 2 -name used -mmin +60 |
    while read -r used; do
      rm -rf "$(dirname "$used")"
    done
  printf '%s\n' "$executable"
  exit 0
}

# A build there already for the sources as they are now is given out at
# once, never behind another target's build (S447: a fixture's build held
# the server's starts 100 s). Builds are moved into place whole, and go
# only under the prune lock, which a request holds shared while it looks.
exec 8>"$cache/prune.lock"
flock -s 8
look
if [ -x "$executable" ]; then give; fi
flock -u 8

exec 9>"$cache/lock"
flock 9

# Read again once the lock is held: a request queued behind a build gets
# the sources and the Dart as they are when its turn comes.
attempt=0
while :; do
  flock -s 8
  look
  if [ -x "$executable" ]; then give; fi
  flock -u 8
  rm -rf "$build.partial"
  if ! "$dart" build cli --target "$target" --output "$build.partial" >&2; then
    rm -rf "$build.partial"
    echo "test_build.sh: building $target failed" >&2
    exit 1
  fi
  # Sources or a Dart that changed while it compiled may be in it in part:
  # it is nobody's build. Build what they are now instead.
  if [ "$(key)" != "$start" ]; then
    rm -rf "$build.partial"
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 3 ]; then
      echo "test_build.sh: the sources kept changing while $target built" >&2
      exit 1
    fi
    continue
  fi
  mv "$build.partial" "$build"
  give
done
