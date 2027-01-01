# What a release script runs by, the Mac's (macos/release.sh, S413), the
# iPhone's (ios/release.sh, S577), Android's (android/release.sh, S638) and
# the one that puts them all out (tool/release.sh, S651), each sourcing it: a
# new folder that says how far the release got, and what's handed out there
# only once every step ended well. A store's two, the iPhone's and Android's,
# take their keys and their arguments by the pieces after it.
#
# The last pieces have it build with the Flutter the repository pins, give a
# build its release's changes, and say which version one is of: for those
# above, and for the scripts that end their own way,
# linux/release.sh, windows/package.sh and ruddr_server/tool/build_bundle.sh,
# each with a failed of its own.
#
# <folder> gets:
#   step    the step running, then the last that ran;
#   failed  the step that failed and why, once one did: nothing after it
#           ran, and what's handed out isn't there; and
#   done    the SHA-256 of what's handed out, once every step ended well.

# Makes <folder>, the release's, and names it by its whole path in out. One
# that's there already ends the script, with nothing changed.
new_folder() {
  case $1 in
    /*) out=$1 ;;
    *) out=$(pwd)/$1 ;;
  esac
  if [ -e "$out" ] || [ -L "$out" ]; then
    printf 'release.sh: %s is there already; nothing changed.\n' "$out" >&2
    exit 1
  fi
  mkdir -p "$out"
}

current=
# Starts a step: its name in <folder>/step and in the output.
step() {
  current=$1
  printf '%s\n' "$current" > "$out/step"
  printf '== %s\n' "$current"
}

# Ends the release at the step running, saying why.
failed() {
  printf '%s: %s\n' "$current" "$1" > "$out/failed"
  printf 'release.sh: %s: %s\n' "$current" "$1" >&2
  exit 1
}

# Hands out <file> as <folder>/<name>, there only with its SHA-256 in done:
# hashed before it's named, and done written last.
hand_out() {
  kind=${2##*.}
  digest=$(shasum -a 256 "$1") || failed "hashing the $kind failed"
  digest=${digest%% *}
  [ -n "$digest" ] || failed "hashing the $kind failed"
  printf '%s  %s\n' "$digest" "$2" > "$out/done.part" ||
    failed "writing done failed"
  mv "$1" "$out/$2" || failed "naming the $kind failed"
  if ! mv "$out/done.part" "$out/done"; then
    rm -f "${out:?}/${2:?}"
    failed "writing done failed"
  fi
  printf 'The app is %s/%s\n' "$out" "$2"
}

# A store's release: the iPhone's and Android's.

# Says what's wrong with what was asked, before anything is made.
refused() {
  printf 'release.sh: %s; nothing changed.\n' "$1" >&2
  exit 1
}

version='' number=''
# Reads <argument>, one that every store's release takes. The version and
# the build number go into version and number. A --dart-define is flutter's,
# to keep, which returning 1 says; but none names a server: a phone from a
# store goes to the PC it paired with. Any other ends the script, by its own
# usage.
store_argument() {
  case $1 in
    --build-name=?*) version=${1#*=} ;;
    --build-number=?*) number=${1#*=} ;;
    --dart-define=RUDDR_SERVER=*) refused "a store's build names no server" ;;
    --dart-define=?*) return 1 ;;
    *) usage ;;
  esac
}

# Takes <folder> as the run's keys, by its whole path in keys: one only you
# can read.
take_keys() {
  [ -d "$1" ] || refused "$1 is no folder"
  keys=$(cd "$1" && pwd)
  case $(ls -ld "$keys") in
    d???------*) ;;
    *) refused "others can read $keys: chmod 700 it" ;;
  esac
}

missing=
# Notes <file> as missing when keys hasn't it.
needs() {
  [ -f "$keys/$1" ] || missing="$missing, $1"
}

# Refuses the run when anything it needs was missing.
nothing_missing() {
  [ -z "$missing" ] || refused "$keys lacks ${missing#, }"
}

# The step that has the app carry What's new as people outside get it: the
# releases alone, from this checkout's changelog, whose newest is the one
# asked for (changelog.d/README.md, Baking a release). It names the checkout's
# commit in commit, and gives number that commit's own where none was given.
bake_release() {
  step changes
  checkout=$(dirname "$app_root")
  commit=$(git -C "$checkout" rev-parse HEAD) ||
    failed "this checkout has no commit"
  pinned_flutter "$checkout"
  release_changes app ruddr_flutter/assets/changes.json
  # Its last line: dart's first run on a machine says more, before it.
  [ -n "$number" ] ||
    number=$(cd "$checkout" && dart run tool/changelog.dart number \
      --at "$commit" | tail -n 1)
  case $number in
    '' | *[!0-9]*) failed "\"$number\" is no build number" ;;
  esac
}

# Has what follows build with the Flutter that <checkout>'s .fvmrc pins, and
# its Dart (A379): fvm's copy of it, first on PATH, or where fvm has none, as
# on GitHub's machines, PATH's own, where it isn't another version, its own
# folder first too: another Dart may stand before its own there. A checkout
# that pins none builds with PATH's.
pinned_flutter() {
  [ -f "$1/.fvmrc" ] || return 0
  pinned=$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' "$1/.fvmrc" |
    head -n 1)
  [ -n "$pinned" ] || failed "$1/.fvmrc names no Flutter"
  kept=${FVM_CACHE_PATH:-${HOME:-}/fvm}/versions/$pinned/bin
  if [ -x "$kept/flutter" ]; then
    PATH=$kept:$PATH
    export PATH
    return 0
  fi
  said=$(flutter --version --machine 2> /dev/null | tr -d '\r') || true
  found=$(printf '%s\n' "$said" |
    sed -n 's/.*"frameworkVersion": *"\([^"]*\)".*/\1/p')
  [ "$found" = "$pinned" ] ||
    failed "it builds with Flutter $pinned alone, which fvm hasn't, and PATH's is ${found:-none}: run fvm install $pinned"
  # Windows' as JSON writes it, C:\\src\\flutter, and as its shell's PATH
  # takes it, /c/src/flutter.
  own=$(printf '%s\n' "$said" |
    sed -n 's/.*"flutterRoot": *"\([^"]*\)".*/\1/p' | sed 's/\\\\/\//g')
  if [ -n "$own" ] && command -v cygpath > /dev/null 2>&1; then
    own=$(cygpath -u "$own")
  fi
  [ -x "$own/bin/flutter" ] ||
    failed "PATH's Flutter $pinned doesn't say where it stands: run fvm install $pinned"
  PATH=$own/bin:$PATH
  export PATH
}

# Writes to <file>, from checkout, the changes that a release's <app or
# server> carries: the releases alone. Fails when the newest isn't version.
release_changes() {
  (cd "$checkout" && "${dart:-dart}" run tool/changelog.dart bake --for "$1" \
    --release --out "$2") || failed "baking What's new failed"
  baked=$(cd "$checkout" && changes_version "$2")
  [ "$baked" = "$version" ] ||
    failed "the changelog's newest release is $baked, not $version"
}

# Prints the version on top of <changelog>, a release's or an install's: the
# one its commit is. A release goes out from the commit where that's its own,
# before an install's stands over it (tool/ci/release_commit.sh,
# tool/release.sh).
top_version() {
  sed -n '/^## [0-9][0-9.]*\(-[0-9]*\)\{0,1\}$/{s/^## //p;q;}' "$1"
}

# Prints the version a build is of, by <file>, the changes it carries, the
# newest first: a release's build has its own there, and an install's the
# last install's. With no such file, or no version in it, it prints none.
changes_version() {
  carries=$(sed -n \
    '/^ *"version": "/{s/^ *"version": "\([^"]*\)".*/\1/p;q;}' "$1" \
    2> /dev/null) || true
  printf '%s\n' "${carries:-none}"
}
