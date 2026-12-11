#!/bin/sh
# Checks that a Mac app is signed as Apple notarizes it (S413), before
# release.sh sends it: every Mach-O in it, the app's program, its
# frameworks and the server it carries, signed by the Developer ID of the
# project's team, with a secure timestamp; each program with the hardened
# runtime; none with get-task-allow, which a debugger needs and notarization
# refuses. Then the app as a whole, as codesign verifies it.
#
#   ruddr_flutter/macos/check_signed.sh <app> <team>
#
# It stops at the first Mach-O that fails, in the order of their paths,
# naming it by its path in the app and saying each thing it lacks, and
# exits 1. It reads signatures only: it signs nothing, and needs no
# identity of yours.
set -eu

if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
  echo "usage: check_signed.sh <app> <team>" >&2
  exit 2
fi
app=${1%/}
team=$2

# Names <file>, by its path in the app, with what it lacks, and stops.
fails() {
  printf 'check_signed.sh: %s: %s\n' "${1#"$app"/}" "$2" >&2
  exit 1
}

# What <file> lacks, given codesign's words on it, each after a "; ".
lacks() {
  file=$1 kind=$2 details=$3
  case $details in
    *"
Authority=Developer ID Application: "*"
TeamIdentifier=$team
"*) ;;
    *) printf '; not signed by the Developer ID of team %s' "$team" ;;
  esac
  case $details in
    *"
Timestamp="*) ;;
    *) printf '; no secure timestamp' ;;
  esac
  case $kind in
    *executable*)
      # The flags codesign names, as flags=0x10000(runtime).
      flags=$(printf '%s\n' "$details" |
        sed -n 's/^CodeDirectory .* flags=0x[0-9a-f]*(\([^)]*\)).*/\1/p')
      case ,$flags, in
        *,runtime,*) ;;
        *) printf '; no hardened runtime' ;;
      esac
      ;;
  esac
  if codesign --display --entitlements - --xml "$file" 2>/dev/null |
    tr -d ' \t\r\n' |
    grep -q '<key>com.apple.security.get-task-allow</key><true/>'; then
    printf '; get-task-allow'
  fi
}

# Every file, in the order of their paths, so the first named is the same
# at each run; a program's script is no Mach-O, whatever runs it.
find "$app" -type f | LC_ALL=C sort | while IFS= read -r file; do
  kind=$(file -b "$file")
  case $kind in
    Mach-O*) ;;
    *) continue ;;
  esac
  if ! details=$(codesign --display --verbose=4 "$file" 2>&1); then
    fails "$file" "not signed"
  fi
  # A blank line first, so each word reads from a line's start.
  missing=$(lacks "$file" "$kind" "
$details
")
  if [ -n "$missing" ]; then
    fails "$file" "${missing#; }"
  fi
done

if ! verified=$(codesign --verify --deep --strict "$app" 2>&1); then
  printf 'check_signed.sh: %s\n' "$verified" >&2
  exit 1
fi
