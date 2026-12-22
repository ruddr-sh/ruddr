#!/bin/sh
# Checks that an iPhone app is signed and named as the App Store takes it
# (S577), before release.sh sends it: Ruddr and its push extension, each by
# its bundle id, its version and its build number, signed by the
# distribution certificate given, in the App Group and without
# get-task-allow, which a debugger needs; Ruddr's push at production; every
# Mach-O in it built for arm64 alone; and the whole as codesign verifies it.
#
#   ruddr_flutter/ios/check_signed.sh <ipa> <certificate> <version> <number>
#
# It stops at the first that fails, naming it by its path in the ipa's
# Payload and saying each thing wrong with it, and exits 1. It reads
# signatures only: it signs nothing, and needs no identity of yours.
set -eu

if [ $# -ne 4 ]; then
  echo "usage: check_signed.sh <ipa> <certificate> <version> <number>" >&2
  exit 2
fi
ipa=$1 certificate=$2 version=$3 number=$4
group=group.sh.ruddr.app

work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
trap 'exit 1' HUP INT TERM

# Says what's wrong, and stops.
fails() {
  printf 'check_signed.sh: %s\n' "$1" >&2
  exit 1
}

# <key>'s value in the plist <file>, or nothing where it has none.
value() {
  /usr/libexec/PlistBuddy -c "Print :$1" "$2" 2> /dev/null || true
}

# What's wrong with <bundle>, which should be <id>, each after a "; ".
wrong() {
  bundle=$1 id=$2
  is=$(value CFBundleIdentifier "$bundle/Info.plist")
  [ "$is" = "$id" ] || printf '; its id is %s, not %s' "${is:-missing}" "$id"
  is=$(value CFBundleShortVersionString "$bundle/Info.plist")
  [ "$is" = "$version" ] ||
    printf '; its version is %s, not %s' "${is:-missing}" "$version"
  is=$(value CFBundleVersion "$bundle/Info.plist")
  [ "$is" = "$number" ] ||
    printf '; its build number is %s, not %s' "${is:-missing}" "$number"

  # Each bundle's own folder, so neither reads the other's signer.
  signed=$work/$id
  mkdir "$signed"
  codesign --display --extract-certificates="$signed/signer" "$bundle" \
    2> /dev/null || true
  cmp -s "$signed/signer0" "$certificate" ||
    printf '; not signed by the distribution certificate'

  codesign --display --entitlements - --xml "$bundle" \
    > "$signed/entitlements" 2> /dev/null || true
  value com.apple.security.application-groups "$signed/entitlements" |
    sed 's/^ *//' | grep -qxF "$group" ||
    printf '; not in the App Group %s' "$group"
  [ "$(value get-task-allow "$signed/entitlements")" != true ] ||
    printf '; get-task-allow'
  if [ "$id" = sh.ruddr.app ]; then
    is=$(value aps-environment "$signed/entitlements")
    [ "$is" = production ] ||
      printf '; its push is at %s, not production' "${is:-no environment}"
  fi
}

ditto -x -k "$ipa" "$work/ipa" || fails "the ipa doesn't open"
payload=$work/ipa/Payload
app=$(find "$payload" -mindepth 1 -maxdepth 1 -name '*.app')
[ -d "$app" ] || fails "the ipa holds no one app"
push=$(find "$app" -mindepth 2 -maxdepth 2 -path '*/PlugIns/*.appex')
[ -d "$push" ] || fails "${app#"$payload"/}: it holds no one extension"

lacks=$(wrong "$app" sh.ruddr.app)
[ -z "$lacks" ] || fails "${app#"$payload"/}: ${lacks#; }"
lacks=$(wrong "$push" sh.ruddr.app.push)
[ -z "$lacks" ] || fails "${push#"$payload"/}: ${lacks#; }"

# Every file, in the order of their paths, so the first named is the same
# at each run.
find "$app" -type f | LC_ALL=C sort > "$work/files"
while IFS= read -r file; do
  case $(file -b "$file") in
    Mach-O*) ;;
    *) continue ;;
  esac
  archs=$(lipo -archs "$file" | sed 's/ *$//')
  [ "$archs" = arm64 ] ||
    fails "${file#"$payload"/}: built for $archs, not arm64 alone"
done < "$work/files"

verified=$(codesign --verify --deep --strict "$app" 2>&1) ||
  fails "$(printf '%s' "$verified" | sed "s|$payload/||g")"
