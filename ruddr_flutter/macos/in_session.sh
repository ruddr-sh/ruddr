#!/bin/sh
# Runs a command in your own login session on this Mac (S413), from
# anywhere, SSH included, and returns at once: as a launchd job of your
# session's domain, gui/<uid>, where your login opened your login keychain.
# An SSH session has its own security session, in which that keychain
# reads as locked, so codesign and notarytool reach your identity and
# your notary profile only from yours. Nothing here types, keeps or
# unlocks a password.
#
#   ruddr_flutter/macos/in_session.sh <folder> <command> [<argument>…]
#
# <folder>, new, gets the job's plist; log, the command's output; and
# exit, its exit code, once it ended, when the job takes itself out of
# your session. One job runs at a time: while one runs, this refuses; an
# earlier one left behind is taken out first. Its plist is in <folder>,
# none in a LaunchAgents folder, so it's no login item: it's gone at your
# logout, if not before.
#
# It runs as an app of yours does, without the limits on CPU and I/O that
# launchd puts on a job that names no kind. The command gets PATH, the
# locale, and CocoaPods' and pub's folders as this shell has them, and
# nothing else of its environment, so no secret it holds is written into
# the plist. launchd gives it HOME and TMPDIR.
set -eu

label=sh.ruddr.in-session

if [ $# -lt 2 ] || [ -z "$1" ]; then
  echo "usage: in_session.sh <folder> <command> [<argument>…]" >&2
  exit 2
fi
case $1 in
  /*) folder=$1 ;;
  *) folder=$(pwd)/$1 ;;
esac
shift
if [ -e "$folder" ] || [ -L "$folder" ]; then
  printf 'in_session.sh: %s is there already; nothing started.\n' "$folder" >&2
  exit 1
fi

domain=gui/$(id -u)
if job=$(launchctl print "$domain/$label" 2> /dev/null); then
  case $job in
    *"state = running"*)
      printf 'in_session.sh: a job runs in your session already (%s); nothing started.\n' \
        "$label" >&2
      exit 1
      ;;
  esac
  launchctl bootout "$domain/$label" 2> /dev/null || true
fi

# <string> for the plist, its &, < and > written as XML writes them.
xml() {
  printf '<string>'
  printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
  printf '</string>\n'
}

mkdir -p "$folder"
# The job: the command, its output to log; then its exit code to exit,
# whole; then the job takes itself out of the session.
runner='folder=$1 label=$2
shift 2
"$@" > "$folder/log" 2>&1 && code=0 || code=$?
printf "%s\n" "$code" > "$folder/exit.part"
mv "$folder/exit.part" "$folder/exit"
exec launchctl bootout "gui/$(id -u)/$label"'
{
  cat << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
PLIST
  xml "$label"
  printf '\t<key>ProgramArguments</key>\n\t<array>\n'
  for argument in /bin/sh -c "$runner" in_session.sh "$folder" "$label" "$@"; do
    xml "$argument"
  done
  printf '\t</array>\n\t<key>EnvironmentVariables</key>\n\t<dict>\n'
  for name in PATH LANG LC_ALL GEM_HOME GEM_PATH CP_HOME_DIR PUB_CACHE; do
    eval "value=\${$name:-}"
    if [ -n "$value" ]; then
      printf '\t\t<key>%s</key>\n\t\t' "$name"
      xml "$value"
    fi
  done
  printf '\t</dict>\n\t<key>WorkingDirectory</key>\n\t'
  xml "$(pwd)"
  cat << 'PLIST'
	<key>RunAtLoad</key>
	<true/>
	<key>ProcessType</key>
	<string>Interactive</string>
</dict>
</plist>
PLIST
} > "$folder/job.plist"
plutil -lint -s "$folder/job.plist"

launchctl bootstrap "$domain" "$folder/job.plist"
printf 'It runs in your session: %s/log has its output, and %s/exit its exit code once it ends.\n' \
  "$folder" "$folder"
