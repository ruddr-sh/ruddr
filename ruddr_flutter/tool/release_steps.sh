# What a release script runs by, the Mac's (macos/release.sh, S413) and the
# iPhone's (ios/release.sh, S577), each sourcing it: a new folder that says
# how far the release got, and what's handed out there only once every step
# ended well.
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
