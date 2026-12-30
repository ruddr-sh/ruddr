#!/bin/sh
# The LaunchAgent that runs Ruddr's server on macOS (S277; platform.md,
# What every machine needs: "a LaunchAgent on macOS, and a log file where
# there's no journal"), as the install puts it in
# ~/Library/LaunchAgents/<label>.plist: printed.
#
#   launch_agent.sh <data folder> [<label>]
#
# It runs the server installed in <data folder>, bundle/bin/main, as the
# systemd unit does on Linux: from your login (RunAtLoad); again after it
# fails, as systemd's Restart=on-failure (KeepAlive, SuccessfulExit false);
# in the data folder; with no limit on its CPU and I/O, as an app has
# (ProcessType Interactive), where launchd lightly limits a job that names
# none: the app waits on it and on its children, agents' tools, language
# servers and checks. Its output and errors go to its log,
# ~/Library/Logs/Ruddr/server.log, whose folder the install makes, as
# launchd makes none; RUDDR_LOG names the log to the server too, which
# rolls it (lib/src/machine/server_log.dart). Its label is sh.ruddr.server
# unless another is given, as a test's scratch one.
#
# launchd gives a job your account's home and no other folder of this
# shell's, so the plist names HOME as this shell has it, for the server to
# find the folders the install found; XDG_STATE_HOME when this shell sets
# one, where hc keeps its socket when no runtime folder is set, which the
# server hands hc's start as this shell's hc has it, and your login
# profile may name another for both (hooks/start-core.sh --where); and
# RUDDR_DART, the Dart a review's language server runs (S116), when this
# shell names one.
set -eu

if [ $# -lt 1 ] || [ $# -gt 2 ] || [ -z "$1" ]; then
  printf '%s\n' "usage: launch_agent.sh <data folder> [<label>]" >&2
  exit 2
fi
folder=$1
label=${2:-sh.ruddr.server}
log=$HOME/Library/Logs/Ruddr/server.log

# $1 as a plist's text: & < and > as XML writes them. A control character,
# which XML can't hold, refuses the plist.
text() {
  case $1 in
    *[[:cntrl:]]*)
      printf '%s\n' "launch_agent.sh: $2 holds a control character, which a plist can't hold; nothing printed." >&2
      exit 1
      ;;
  esac
  printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
}

# The variable $1 with the value $2, as the plist's environment holds it.
variable() {
  value=$(text "$2" "$1") || exit 1
  printf '\t\t<key>%s</key>\n\t\t<string>%s</string>\n' "$1" "$value"
}

# Each is read first, so a refusal prints nothing of the plist.
folder_text=$(text "$folder" 'the data folder')
label_text=$(text "$label" 'the label')
log_text=$(text "$log" 'the log')
environment=$(variable HOME "$HOME")
environment="$environment
$(variable RUDDR_LOG "$log")"
case ${XDG_STATE_HOME:-} in
  /*) environment="$environment
$(variable XDG_STATE_HOME "$XDG_STATE_HOME")" ;;
esac
if [ -n "${RUDDR_DART:-}" ]; then
  environment="$environment
$(variable RUDDR_DART "$RUDDR_DART")"
fi

cat <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<!-- Written by Ruddr's install.sh. -->
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$label_text</string>
	<key>ProgramArguments</key>
	<array>
		<string>$folder_text/bundle/bin/main</string>
		<string>--mode</string>
		<string>production</string>
		<string>--apply-migrations</string>
	</array>
	<key>WorkingDirectory</key>
	<string>$folder_text</string>
	<key>EnvironmentVariables</key>
	<dict>
$environment
	</dict>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<dict>
		<key>SuccessfulExit</key>
		<false/>
	</dict>
	<key>ExitTimeOut</key>
	<integer>10</integer>
	<key>ProcessType</key>
	<string>Interactive</string>
	<key>StandardOutPath</key>
	<string>$log_text</string>
	<key>StandardErrorPath</key>
	<string>$log_text</string>
</dict>
</plist>
PLIST
