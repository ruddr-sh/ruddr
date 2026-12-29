#!/usr/bin/env bash
# A day with Ruddr on a real Mac (A532), on GitHub's alone: this commit's
# release build, signed by the look's own certificate (look_mac_steps.sh), and a
# stand-in for the agent (day_agent.py), which asks nobody anything. Every walk
# of it goes through the Walks workflow (.github/workflows/walks.yml), and one
# alone through Look (look.yml).
#
#   tool/ci/day_mac.sh <folder> [<walk>]
#
# With no walk, it builds the app for them, of this commit and of the next one,
# and leaves both in <folder>. They're the release's but for one thing: the
# installer of Claude Code's that their server runs is the stand-in's. With a
# walk, it goes on from that <folder>, each on a Mac that never saw Ruddr:
#
#   first       opened from Downloads, Install Ruddr, an agent put in and signed
#               in, the first chat
#   own         the same for someone who can't change this Mac's Applications,
#               with an agent there, signed in
#   messages    a chat, an Allow?, pictures and files, an accent, the keys, and
#               what goes out: Copy, a link, VS Code, a page, a terminal's paste
#   drops       a picture and a file dragged from Finder
#   window      the lights, full screen, and its look at 1 and 2 pixels a point,
#               light and dark, large and small; then what calls you with it
#               minimized, macOS's own question first
#   closed      what calls you with the window closed, and the Dock
#   fullscreen  into full screen and out of it, by its keys and by its light
#   server      its server and hc's core stopped under it, a newer version over
#               it, then the Trash, and what stays
#
# What each writes into <folder>:
#
#   report.md   a line for each step (tool/walks.dart says how they read)
#   *.png       the screen at each step, in order
#   shown.txt   what the window tells a screen reader at each
#   agent.log, server.log, and *.txt named by what they hold
#
# It goes on past what doesn't hold, and ends with 1 when something didn't.
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_OS:-}" != macOS ] ||
  [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "day_mac.sh: it runs on GitHub's Mac alone" >&2
  exit 64
fi
usage() {
  echo "usage: day_mac.sh <folder> [first|own|messages|drops|window|closed|fullscreen|server]" >&2
  exit 64
}
if [ $# -lt 1 ] || [ $# -gt 2 ] || [ -z "$1" ]; then usage; fi
here=$(cd "$(dirname "$0")" && pwd)
part=${2:-}
apps=$RUNNER_TEMP/day-apps
case $part in
  '') ;;
  first | own | messages | drops | window | closed | fullscreen | server)
    mkdir -p "$apps"
    for each in Ruddr.zip Newer.zip; do
      if [ ! -f "$1/$each" ]; then
        echo "day_mac.sh: a walk goes on from what left $each, this script with no walk named" >&2
        exit 2
      fi
      mv "$1/$each" "$apps/"
    done
    # The rest of what that one left is its own.
    find "$1" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
    ;;
  *) usage ;;
esac
. "$here/look_mac_steps.sh"

data="$HOME/Library/Application Support/Ruddr"
download=$HOME/Downloads/Ruddr.app
day=$work/day
state=$HOME/.day-look
pictures="$HOME/Pictures/Harbor café"
mkdir -p "$HOME/Downloads" "$state" "$pictures"
drawn=0
picture=
missed=0

# What it says.

# A line of the report: how a step stands, its words, then its picture and why,
# where there's any, and how long it took.
line() {
  printf -- '- **%s** %s%s%s\n' "$1" "$2" "${3:+ [$3]}" "${4:+ ($4 s)}" | tee -a "$out/report.md"
}
note() { line note "$*"; }
# Draws the screen, and what the window says, as $1: $picture is its file.
step() {
  drawn=$((drawn + 1))
  picture=$(printf '%02d' "$drawn")-$1.png
  sleep 1
  screencapture -x "$out/$picture" || true
  {
    echo "== $drawn $1, at $(date '+%H:%M:%S')"
    if [ -n "$(pid)" ]; then "$day" shown "$(pid)" || true; fi
    echo
  } >> "$out/shown.txt" 2>&1
}
# What a step ends with when what it looks for can't be read, where a person
# may still see it: no fault of Ruddr's, nor a sign that it holds.
unread=33
# Whether the command after $1, what should hold, does; and goes on.
holds() {
  local what=$1 from took ended=0
  shift
  from=$(date +%s)
  "$@" >> "$out/steps.log" 2>&1 || ended=$?
  took=$(($(date +%s) - from))
  case $ended in
    0) line held "$what" '' "$took" ;;
    "$unread")
      step cant-read
      line "can't read" "$what" "$picture" "$took"
      ;;
    *)
      missed=$((missed + 1))
      step "no-$missed"
      line failed "$what" "$picture" "$took"
      ;;
  esac
  [ "$ended" = 0 ]
}
# Says of each step named that it isn't taken, as what it stands on didn't hold.
unshown() {
  local each
  for each in "$@"; do line 'not shown' "$each" "it stands on a step that didn't hold"; done
}
rest() { unshown 'The rest of it.'; }
# Whether the command after $1 seconds comes to hold within them.
within() {
  local end=$(($(date +%s) + $1))
  shift
  while ! "$@" > /dev/null 2>&1; do
    if [ "$(date +%s)" -ge "$end" ]; then return 1; fi
    sleep 0.5
  done
}
not() { ! "$@"; }
# A command that takes too long is ended: macOS's own have no timeout.
limited() {
  local most=$1 its
  shift
  "$@" &
  its=$!
  (sleep "$most" && kill "$its") > /dev/null 2>&1 &
  wait "$its"
}

# The app.

pid() { running | awk '{ print $1; exit }'; }
runs() { [ -n "$(pid)" ]; }
opens() { open "$1" && within 60 runs && within 30 on_screen; }
on_screen() { "$day" window "$(pid)" | grep -q ' on$'; }
quits() {
  "$work/hand" quit "$(pid)" || true
  within 20 not runs
}
says() { "$day" find "$(pid)" has "$1"; }
press() { "$day" press "$(pid)" is "$1"; }
press_has() { "$day" press "$(pid)" has "$1"; }
# The box, which the window tells of some time after it was as with nothing
# that reads it (`plain`).
box() { within 10 "$day" box "$(pid)"; }
key() { "$day" key "$1"; }
# Whether $2 comes within $1 seconds.
shows() { within "$1" says "$2"; }
# Writes $1 and sends it, and whether $2 comes within $3 seconds.
sends() {
  box && "$day" type "$1" && key cmd+return && shows "$3" "$2"
}
# Empties the box.
clears() { box && key cmd+a && key delete; }
in_front() { [ "$("$day" front | awk '{ print $1 }')" = "$(pid)" ]; }
answers_there() { curl -s -o /dev/null --max-time 3 http://127.0.0.1:8740/; }
port_of_server() { lsof -nP -iTCP -sTCP:LISTEN 2> /dev/null | grep -E '^(main|ruddr)' || true; }

# What the machine holds of Ruddr at $1, in left.txt.
left() {
  {
    echo "== $1, $(date '+%H:%M:%S')"
    echo "-- its server, to launchd:"
    launchctl print "$server" 2>&1 | grep -E 'state|path|program =|last exit|pid|not find|runs' || true
    echo "-- the programs of its own, hc's and the agents':"
    ps -axo pid,ppid,etime,rss,args | grep -Ei 'ruddr|herdr|[/ ]hc |claude' |
      grep -vE 'grep|day_mac|day_agent|day-look|actions-runner|Runner\.' || true
    echo "-- it listens at:"
    port_of_server
    echo "-- its folders:"
    for folder in "$data" "$HOME/Library/Logs/Ruddr" "$HOME/.local/state/ruddr" \
      "$HOME/.local/share/ruddr" "$HOME/.config/ruddr" "$HOME/.local/bin" \
      "$HOME/Library/Preferences/sh.ruddr.app.plist" "$HOME/Library/Caches/sh.ruddr.app" \
      "$HOME/Library/WebKit/sh.ruddr.app" "$HOME/Library/HTTPStorages/sh.ruddr.app" \
      "$HOME/Library/Saved Application State/sh.ruddr.app.savedState" \
      "$HOME/Library/LaunchAgents"; do
      if [ -e "$folder" ]; then du -sh "$folder" 2> /dev/null; ls -A "$folder" 2> /dev/null | sed 's/^/     /' | head -30; fi
    done
    echo "-- its items in the keychain, by their names alone:"
    security dump-keychain "$keychain" 2> /dev/null | grep -E '"(svce|acct)"' || true
    echo "-- login items macOS knows:"
    limited 20 sudo sfltool dumpbtm 2> /dev/null | grep -iE -A6 'ruddr' | head -40 || true
    echo
  } >> "$out/left.txt" 2>&1
}
# Keeps the logs, whatever happened.
keeps() {
  cp "$HOME/day-look-agent.log" "$out/agent.log" 2> /dev/null || true
  cp "$HOME/Library/Logs/Ruddr/server.log" "$out/server.log" 2> /dev/null || true
  limited 90 log show --last 50m --style compact --predicate 'process == "Ruddr" AND messageType >= 16' \
    2> /dev/null | tail -200 > "$out/app.log" || true
}
trap keeps EXIT

# The machine as Ruddr's first start finds it, or as a day in finds it.

agent_in() {
  mkdir -p "$HOME/.local/bin"
  cp "$here/day_agent.py" "$HOME/.local/bin/claude"
  chmod +x "$HOME/.local/bin/claude"
}
# The app of this commit and of the next one, each in $out, whole, for the walks.
builds() {
  local first
  echo "== The builds"
  ready_to_build
  # Claude's maker's installer is the stand-in's own, here alone.
  sed -i '' -E "s#^(claude	[a-z ]+	).*#\\1sh \"\$HOME/.day-look/install.sh\"#" ruddr_server/config/installers
  grep '^claude' ruddr_server/config/installers
  bakes
  built "$work/built"
  first=$number
  git -c user.name=look -c user.email=look@localhost commit -q --allow-empty -m 'The next version'
  bakes
  built "$work/newer"
  [ "$number" != "$first" ] || failed "both builds are numbered $number"
  ditto -c -k --keepParent "$work/built/Ruddr.app" "$out/Ruddr.zip"
  ditto -c -k --keepParent "$work/newer/Ruddr.app" "$out/Newer.zip"
}
# Those apps, and what presses, reads and draws for you.
ready() {
  mkdir -p "$work/built" "$work/newer"
  ditto -x -k "$apps/Ruddr.zip" "$work/built"
  ditto -x -k "$apps/Newer.zip" "$work/newer"
  hand_built
  cp "$here/day_mac_hand.swift" "$work/main.swift"
  swiftc -swift-version 5 -O -o "$day" \
    "$root/ruddr_flutter/macos/drive.swift" "$work/main.swift"
  printf '#!/bin/sh\nset -e\nsleep 3\nmkdir -p "$HOME/.local/bin"\ncp "%s" "$HOME/.local/bin/claude"\nchmod +x "$HOME/.local/bin/claude"\n' \
    "$here/day_agent.py" > "$state/install.sh"
}
# What's new, which every build of ours carries: without it the app can't
# tell its first start on a Mac from a later one, and shows no first minutes
# until its server answers, then none at all where nothing is left to do.
bakes() {
  dart run tool/changelog.dart bake --for app --out ruddr_flutter/assets/changes.json
}
# An agent signed in, Ruddr in Applications, open on a new chat.
begins() {
  agent_in
  ditto "$work/built/Ruddr.app" "$installed"
  holds "Ruddr opens from Applications." opens "$installed" || return 1
  holds "With an agent there, signed in, it goes on to a new chat by itself." within 240 "$day" box "$(pid)" || return 1
  step new-chat
  holds "A message reaches the agent, and its answer comes." sends 'hello from a mac' 'characters: hello from a mac' 90 || return 1
  step first-answer
}
# Notification Center, which GitHub's image keeps off (check_calls.sh).
notifies() {
  local center=com.apple.notificationcenterui
  launchctl enable "gui/$(id -u)/$center.agent" || true
  launchctl bootstrap "gui/$(id -u)" "/System/Library/LaunchAgents/$center.plist" || true
}
machine() {
  {
    sw_vers
    echo "model $(sysctl -n hw.model), $(sysctl -n hw.ncpu) cores, $(($(sysctl -n hw.memsize) / 1073741824)) GB"
    echo "the shell of $(id -un): $(dscl . -read "/Users/$(id -un)" UserShell 2> /dev/null || true), an administrator: $(id -Gn | grep -qw admin && echo yes || echo no)"
    echo "claude before: $(command -v claude || echo none), hc before: $(command -v hc || echo none)"
    echo "its sizes: $("$day" modes)"
    echo "it sleeps by: $(pmset -g cap | tr -s '\n ' ' ')"
    echo "keyboard: $(defaults read com.apple.HIToolbox AppleSelectedInputSources 2> /dev/null | tr -d '\n' | tr -s ' ' || true)"
  } | tee -a "$out/machine.txt"
}

# The parts.

downloads() {
  "$root/ruddr_flutter/macos/disk_image/make.sh" "$work/built/Ruddr.app" "$work/Ruddr.dmg"
  hdiutil attach -nobrowse "$work/Ruddr.dmg" > /dev/null
  ditto /Volumes/Ruddr/Ruddr.app "$download"
  hdiutil detach /Volumes/Ruddr -force > /dev/null
  marked
}
first() {
  : > "$state/out"
  downloads
  left 'before it ever ran'

  holds "Opened from Downloads, it offers Install Ruddr." opens "$download" || { rest; return; }
  holds "It says so." shows 30 'Install Ruddr' || true
  step offers
  local from
  from=$(date +%s)
  holds "Install opens it from Applications." installs || { rest; return; }
  step setting-up
  # What each stop says on the way, every 2 s.
  for _ in $(seq 150); do
    if says 'Which agent do you use?' > /dev/null 2>&1; then break; fi
    "$day" read "$(pid)" 2> /dev/null | cut -f3 | tr '\n' '|' >> "$out/stops.txt" || true
    echo " $(($(date +%s) - from)) s" >> "$out/stops.txt"
    sleep 2
  done
  holds "Its server and hc's core go in, and it asks which agent you use." says 'Which agent do you use?' || true
  note "from Install to that question: $(($(date +%s) - from)) s"
  step which-agent
  "$day" notices > "$out/notices-after-install.txt" || true
  left 'its server in, no agent'

  holds "Claude Code, pressed, is put in and asks you to sign in." adds_agent || true
  step sign-in
  if holds "Sign in opens its maker's page in your browser." signs_in; then
    step browser
    : > "$state/back"
    sleep 8
    note "signed in there, the app in front is: $("$day" front)"
    step signed-in-there
    # As you come back to it yourself.
    open "$installed"
    holds "Back in Ruddr, it's gone on by itself to a first chat." within 30 "$day" box "$(pid)" || true
    step after-sign-in
    holds "The first message reaches the agent, and its answer comes." sends 'hello from a mac' 'characters: hello from a mac' 90 || true
    step first-answer
    "$day" notices > "$out/notices-after-first-chat.txt" || true
  else
    unshown "Back in Ruddr, it's gone on by itself to a first chat." \
      "The first message reaches the agent, and its answer comes."
  fi
  # Its answer to `claude` in a terminal of yours.
  note "claude in a login shell of yours: $("$SHELL" -lic 'command -v claude' 2> /dev/null | tail -1 || true)"
  note "ruddr in a login shell of yours: $("$SHELL" -lic 'command -v ruddr' 2> /dev/null | tail -1 || true)"
  left 'its first chat answered'
}

# Someone who can't change this Mac's Applications, as one who isn't its
# administrator: a runner has one session, its administrator's, so Applications
# is made what they'd meet.
own() {
  sudo chmod 755 /Applications
  note "in Applications they get: $(touch /Applications/.day 2>&1 || true)"
  installed=$HOME/Applications/Ruddr.app
  agent_in
  downloads
  holds "Opened from Downloads, it offers Install Ruddr." opens "$download" || { rest; return; }
  step offers
  holds "It goes into the Applications of their own folder, and asks for no password." installs || true
  step in-their-own
  holds "Its server is registered from there." within 90 from_own_folder || true
  holds "With an agent there, signed in, it goes on to a new chat by itself." within 120 "$day" box "$(pid)" || true
  step new-chat
  holds "A message reaches the agent, and its answer comes." sends 'hello from a mac' 'characters: hello from a mac' 90 || true
  step first-answer
  left 'installed in their own folder'
  quits || note "it didn't quit in 20 s"
  holds "Opened again from there, it's on that chat." opened_there || true
  step opened-again
}
opened_there() { opens "$installed" && shows 60 'characters: hello from a mac'; }
marked() {
  xattr -w com.apple.quarantine "00c3;$(printf '%x' "$(date +%s)");Safari;" "$download"
}
from_applications() { [ -n "$(in_place)" ] && [ -z "$(running | grep -v " $installed/")" ]; }
installs() {
  "$work/hand" press "$(pid)" && within 60 from_applications && within 60 registered && within 30 on_screen
}
from_own_folder() { ps -o comm= -p "$(server_pid)" | grep -q "^$HOME/Applications/Ruddr.app/"; }
adds_agent() { press 'Claude Code' && shows 90 'Sign in to Claude Code'; }
signs_in() { press 'Sign in' && within 30 browser_in_front; }
browser_in_front() { "$day" front | grep -qE 'Safari|Chrome|Firefox|Edge'; }

# A picture $2 wide by 200, which tells it from the others, as $1.
picture() {
  python3 - "$1" "$2" << 'PY'
import struct, sys, zlib
path, wide = sys.argv[1], int(sys.argv[2])
rows = b"".join(b"\0" + bytes([70, 130, 180]) * wide for _ in range(200))
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
with open(path, "wb") as to:
    to.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", wide, 200, 8, 2, 0, 0, 0))
             + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))
PY
}
# Pastes what the clipboard holds, sends it with $2, and whether $3 comes; its
# pictures named by $1.
pastes() {
  box && key cmd+v && sleep 2
  step "$1-in-the-box"
  "$day" type "$2" && key cmd+return && shows 40 "$3"
}

messages() {
  begins || { rest; return; }
  holds "An Allow? comes in the chat, and your Allow lets the agent go on." asked first allows || true
  step allowed
  holds "Another is denied, and the agent hears it." asked again denies || true
  step denied

  picture "$pictures/shot.png" 320
  "$day" clip image "$pictures/shot.png"
  holds "A picture on the clipboard goes in with ⌘V, and reaches the agent whole." pastes picture ' a picture' '320 by 200' || clears || true
  screencapture -c -x
  note "a screenshot by ⌃⇧⌘3 leaves on the clipboard: $("$day" clip kinds)"
  holds "A screenshot goes in with ⌘V." pastes screenshot ' a screenshot' '1920 by 1080' || clears || true
  step screenshot-answered
  picture "$pictures/copied.png" 330
  copied_in_finder "$pictures/copied.png" || note "Finder copied nothing"
  note "a file copied in Finder leaves: $("$day" clip kinds); as words: $("$day" clip read)"
  holds "A picture's file, copied in Finder, goes in with ⌘V." pastes copied-file ' a copied file' '330 by 200' || clears || true
  holds "Attach an image takes a picture from the system's own dialog." attaches || { key escape; clears; } || true
  holds "A picture dragged from a folder onto the box goes in." drops_picture || { key escape; clears; } || true
  holds "One dropped on the chat's thread goes in its box too." drops_on_thread || { key escape; clears; } || true
  holds "Any other file dropped there reaches the agent by its path." drops_file || { key escape; clears; } || true
  step after-the-drop
  osascript -e 'tell application "Finder" to close every window' || true
  open "$installed"
  "$day" place "$(pid)" 320 117 1280 800

  holds "⌥E then E writes é, by the dead key." dead_key || true
  step dead-key
  clears || true
  "$day" clip text "$(printf 'one line\ntwo lines\n\nfour: café € 👋')"
  holds "Lines copied from another app go in with their breaks." pastes lines '' 'This reached me, 34 characters' || clears || true
  step lines-answered

  # The keys, as the app names them.
  "$day" menus "$(pid)" > "$out/menus.txt" || true
  key cmd+/
  sleep 2
  step keys-sheet
  "$day" read "$(pid)" > "$out/keys-sheet.txt" || true
  key escape
  for each in cmd+n ctrl+tab cmd+1 cmd+2 cmd+3 cmd+4 cmd+k cmd+, cmd+f cmd+w; do
    key "$each"
    sleep 1
    step "key-$(printf '%s' "$each" | tr '+/,`' '----')"
    if ! runs; then note "$each ended Ruddr"; opens "$installed" || { rest; return; }; fi
    if ! on_screen; then note "$each closed its window"; open "$installed"; within 10 on_screen || true; fi
    key escape
  done
  goes_back || note "the first chat couldn't be opened again from the list"

  goes_out
}
# Finder's own ⌘C, which puts more on the clipboard than the file's address.
copied_in_finder() {
  "$day" clip text 'nothing yet'
  osascript -e "tell application \"Finder\"
    activate
    select (POSIX file \"$1\" as alias)
  end tell" || return 1
  sleep 2
  key cmd+c
  sleep 1
  step copied-in-finder
  open "$installed"
  sleep 1
  [ "$("$day" clip read 2> /dev/null)" != 'nothing yet' ]
}
asked() { sends "ask me $1" 'Allow?' 30 && step "asks-$1" && "$2"; }
allows() { press Allow && shows 30 'Made'; }
denies() { press Deny && shows 30 'you said no'; }
goes_back() { press_has 'This reached me' && within 10 box && shows 10 'one line'; }
attaches() {
  picture "$pictures/dialog.png" 350
  press 'Attach an image' && sleep 3
  step attach-dialog
  within 8 "$day" find "$(pid)" is Cancel || return 1
  key cmd+shift+g && sleep 1
  "$day" clip text "$pictures/dialog.png"
  key cmd+v && key return && sleep 1 && key return && sleep 2
  step attached
  box && "$day" type ' from a dialog' && key cmd+return && shows 40 '350 by 200'
}
# Finder's window beside Ruddr's, and the one file in $pictures/$1, by that
# name, dragged to the box, or $2 above it, over the thread.
drags() {
  local at from finder x y
  "$day" place "$(pid)" 640 40 1100 760
  osascript -e "tell application \"Finder\"
    activate
    close every window
    set shelf to make new Finder window to (POSIX file \"$pictures/$1\" as alias)
    set current view of shelf to icon view
    set bounds of shelf to {20, 60, 600, 500}
  end tell"
  sleep 2
  step "finder-beside-$1"
  finder=$(pgrep -x Finder | head -1)
  from=$("$day" find "$finder" has "$1") || return 1
  echo "Finder has $1 at $from"
  # `box` waits for it, and says nothing of where.
  box && at=$("$day" box "$(pid)") || return 1
  echo "The box is at $at"
  open -a Finder
  sleep 1
  # Its icon, over its name where only that is told.
  x=$(printf '%s' "$from" | awk '{ print int($1 + $3 / 2) }')
  y=$(printf '%s' "$from" | awk '{ print ($4 < 40 ? $2 - 36 : int($2 + $4 / 2)) }')
  # Drawn while it's held there.
  (sleep 4; screencapture -x "$out/dragged-$1.png") &
  "$day" drag "$x" "$y" "$(printf '%s' "$at" | awk '{ print $1 }')" "$(printf '%s' "$at" | awk -v up="$2" '{ print $2 - up }')"
  wait $! || true
  step "dropped-$1"
}
drops_picture() {
  mkdir -p "$pictures/onbox" && picture "$pictures/onbox/onbox.png" 360
  drags onbox 0 && box && "$day" type ' dropped' && key cmd+return && shows 20 '360 by 200'
}
drops_on_thread() {
  mkdir -p "$pictures/onchat" && picture "$pictures/onchat/onchat.png" 370
  drags onchat 260 && box && "$day" type ' dropped above' && key cmd+return && shows 20 '370 by 200'
}
drops_file() {
  mkdir -p "$pictures/berths" && echo 'Berth 4: the tide' > "$pictures/berths/berths.txt"
  drags berths 260 && box && "$day" type ' is a file' && key cmd+return &&
    within 20 grep -q 'berths.txt.* is a file' "$HOME/day-look-agent.log"
}
# Alone, for A541.
drops() {
  begins || { rest; return; }
  holds "A picture dragged from a folder onto the box goes in." drops_picture || { key escape; clears; } || true
  holds "One dropped on the chat's thread goes in its box too." drops_on_thread || { key escape; clears; } || true
  holds "Any other file dropped there reaches the agent by its path." drops_file || { key escape; clears; } || true
}
dead_key() { box && "$day" type 'caf' && key opt+e && key e && says 'café'; }

goes_out() {
  if holds "An answer with code, a table, emoji, a link and a path is drawn." sends 'show me the harbor' 'Its page is' 40; then
    step shown
    "$day" clip text 'nothing yet'
    holds "Copy puts the code on the clipboard as it's written." copies || true
    step copied
    holds "A link opens beside the chat, as a live page." opens_link || true
    step link-opened
    press 'Close the panel' || true
    sleep 2
    # What macOS hands a program for vscode:, before VS Code is in.
    holds "A path an answer names opens in Ruddr, with Open in VS Code." opens_path || true
    step file-opened
    if says 'Open in VS Code' >> "$out/steps.log" 2>&1; then
      holds "With no VS Code there, its press says so." says_no_vs_code || true
      step no-vs-code
      note "in front then: $("$day" front)"
      key escape
      limited 300 brew install --cask visual-studio-code > "$out/vs-code-install.log" 2>&1 || note "VS Code didn't go in"
      open "$installed"
      sleep 2
      holds "VS Code, just installed, opens the file." in_vs_code || true
      step vs-code
      osascript -e 'tell application "Visual Studio Code" to quit' || true
      open "$installed"
      sleep 2
    else
      unshown "With no VS Code there, its press says so." "VS Code, just installed, opens the file."
    fi
  else
    unshown "Copy puts the code on the clipboard as it's written." \
      "A link opens beside the chat, as a live page." \
      "A path an answer names opens in Ruddr, with Open in VS Code." \
      "With no VS Code there, its press says so." \
      "VS Code, just installed, opens the file."
  fi
  key escape
  if holds "An agent's page opens on the chat." sends 'page of the harbor' 'The page answered 0' 60; then
    step page-on-the-chat
    holds "It's drawn in Ruddr." page_drawn || true
    step page-drawn
    note "the page's view, by its picture: $("$day" read "$(pid)" | cut -f3 | grep -iE 'harbor|berth|ships' | head -5 | tr '\n' ';')"
    page_scrolls
  else
    unshown "It's drawn in Ruddr."
  fi
  holds "Ctrl+Shift+\` opens a new terminal in the chat." new_terminal || press_new_terminal || true
  step terminal
  holds "A terminal takes what's pasted." pastes_in_terminal || true
  step terminal-pasted
}
# A press on words that a screen reader hears only within others.
sees() { "$day" press "$(pid)" seen "$1"; }
copies() {
  local at
  at=$("$day" find "$(pid)" has 'Ships in the harbor') || return 1
  "$day" move "$(printf '%s' "$at" | awk '{ print $1 + 60 }')" "$(printf '%s' "$at" | awk '{ print $2 + 20 }')"
  sleep 1
  step over-the-code
  press 'Copy the code' && sleep 1
  "$day" clip read > "$out/copied.txt" && grep -q 'int count(List<String> ships)' "$out/copied.txt"
}
opens_link() {
  press 'https://example.com/harbor' || press_has 'example.com/harbor' || return 1
  shows 30 'Example Domain'
}
# Its picture reads the path's l as a capital i now and then.
opens_path() {
  sees 'harbor.dart' || return "$unread"
  shows 30 'Open in VS Code'
}
# macOS says it by a program of its own, over Ruddr's window. Where that one's
# words can't be read, its picture has them, or shows that nobody said it.
says_no_vs_code() {
  press 'Open in VS Code' || return 1
  within 10 no_application || return "$unread"
}
no_application() {
  local each
  for each in $(pgrep -x CoreServicesUIAgent) $(pid); do
    if "$day" shown "$each" | grep -qi 'no application'; then return 0; fi
  done
  return 1
}
in_vs_code() { press 'Open in VS Code' && within 60 vs_code_in_front && sleep 15; }
vs_code_in_front() { "$day" front | grep -q 'Code'; }
page_drawn() {
  sees 'Open page' || return 1
  sleep 5
  "$day" read "$(pid)" | grep -q 'The harbor at noon'
}
# The page's own wheel, by where it's drawn.
page_scrolls() {
  local at
  at=$("$day" read "$(pid)" | grep 'The harbor at noon' | head -1 | cut -f1) || return 0
  "$day" click "$(printf '%s' "$at" | awk '{ print $1 + 20 }')" "$(printf '%s' "$at" | awk '{ print $2 + 60 }')"
  key down && key down && key down && key space
  step page-scrolled
}
new_terminal() {
  open "$installed"
  shells=$(shells_run)
  box && key 'ctrl+shift+`' && terminal_open
}
# The shell it starts, by its process: hc runs it.
terminal_open() { within 10 terminals_more; }
terminals_more() { [ "$(shells_run)" -gt "$shells" ]; }
shells_run() { pgrep -f '^-?(/bin/)?(zsh|bash)( -l)?$' | wc -l | tr -d ' '; }
press_new_terminal() {
  { press 'More' || press_has 'More'; } && sleep 1 && press_has 'New terminal' && sleep 4
}
pastes_in_terminal() {
  "$day" type 'cat > ~/pasted.txt; echo done' && key return && sleep 1
  "$day" clip text "$(printf 'first line\nsecond line\nthird line\n')"
  key cmd+v && sleep 1 && key return && key ctrl+d && sleep 2
  cat -e "$HOME/pasted.txt" > "$out/terminal.txt"
  [ "$(grep -c 'line\$$' "$out/terminal.txt")" = 3 ]
}

window() {
  begins || { rest; return; }
  local at
  at=$("$day" window "$(pid)")
  note "its window stands at $at"
  "$day" dock >> "$out/dock.txt" 2>&1 || true

  # Before anything else was done to its window.
  if holds "Just opened, the green light gives it the whole screen." full_screen; then
    sleep 2
    "$day" plain "$(pid)"
    holds "And ⌃⌘F gives it back where it opened." out_of_full_screen "$at" || true
    step after-the-first-full-screen
  else
    unshown "And ⌃⌘F gives it back where it opened."
  fi
  "$day" place "$(pid)" 320 117 1280 800

  # First as most people have it, with nothing that reads the screen: macOS
  # sizes a window its own way while something does, as this look's hand.
  "$day" plain "$(pid)"
  at=$("$day" window "$(pid)")
  if holds "The green light gives it the whole screen." full_screen; then
    sleep 2
    step full-screen
    "$day" plain "$(pid)"
    holds "⌃⌘F gives the window back where it stood." out_of_full_screen "$at" || true
    step after-full-screen
  else
    unshown "⌃⌘F gives the window back where it stood."
  fi
  "$day" place "$(pid)" 320 117 1280 800
  at=$("$day" window "$(pid)")
  if holds "Again, with something that reads the screen, the green light does." full_screen; then
    box && "$day" type 'slow 8 in full screen' && key cmd+return
    "$day" key cmd+tab || true
    sleep 12
    step another-app-from-full-screen
    open "$installed"
    sleep 2
    holds "And ⌃⌘F gives the window back where it stood." out_of_full_screen "$at" || true
    step after-full-screen-read
  else
    unshown "And ⌃⌘F gives the window back where it stood."
  fi

  looks
  holds "Quit and opened again, it's on the chat it was in, where it stood." again_where_it_was || true
  step opened-again
  calls_minimized
}
# Begins to keep what Notification Center shows, and what macOS says of it, for
# the walk's calls, until `heard`.
listens() {
  notifies
  since=$(date '+%Y-%m-%d %H:%M:%S')
  watches_notices &
  watching=$!
}
heard() {
  kill "$watching" 2> /dev/null || true
  sudo log show --start "$since" --info --style compact --predicate \
    'subsystem ==[c] "com.apple.usernotifications" OR process == "usernoted"' 2>&1 |
    grep -i ruddr > "$out/macos-notifications.txt" || true
}
# What calls you while Ruddr is minimized, behind another app.
calls_minimized() {
  local since watching
  listens
  if holds "Minimized while its agent answers, Ruddr calls you as the answer comes." called_minimized; then
    step called
    holds "A click on the call brings the window back, on its chat." call_opens || true
    step call-opened
    holds "And in front." in_front || true
  else
    unshown "A click on the call brings the window back, on its chat." "And in front."
    "$day" dock press || true
  fi
  heard
}
# What calls you while its window is closed.
closed() {
  local since watching
  listens
  begins || { heard; rest; return; }
  "$day" dock >> "$out/dock.txt" 2>&1 || true
  if holds "Closed as its agent asks, it calls you." called_closed; then
    step asked-while-closed
    "$day" dock >> "$out/dock.txt" 2>&1 || true
    note "the Dock says of Ruddr: $("$day" dock | head -1)"
    holds "The Dock's click brings the window back, on the ask." dock_opens || true
    step from-the-dock
    holds "Allowed there, its notification goes." allowed_goes || true
  else
    unshown "The Dock's click brings the window back, on the ask." "Allowed there, its notification goes."
  fi
  heard
}
# Into full screen and out of it, twice: by ⌃⌘F, then by the green light,
# which macOS shows with the menu bar as the pointer goes up there.
fullscreen() {
  begins || { rest; return; }
  local at
  at=$("$day" window "$(pid)")
  holds "The green light gives it the whole screen." full_screen || { rest; return; }
  sleep 2
  holds "⌃⌘F gives it back where it stood." out_of_full_screen "$at" || true
  "$day" place "$(pid)" 300 90 1200 760
  holds "The place a tool gives its window is kept." within 5 kept_at 300 90 1200 760 || true
  holds "The green light gives it the whole screen again." full_screen || { rest; return; }
  sleep 2
  holds "In full screen, the place kept is the one it stood at." kept_at 300 90 1200 760 || true
  "$day" move 100 0
  sleep 2
  "$day" light "$(pid)" zoom || true
  holds "And the green light gives it back where it stood." within 10 stands_at '300 90 1200 760 on' || true
  step out-by-the-light
  sleep 2
  holds "Back from it, the place kept is still that one." kept_at 300 90 1200 760 || true
}
# Whether Ruddr keeps its window at $1, $2, as wide as $3 and as high as $4,
# for its next start.
kept_at() {
  python3 -I - "$HOME/.local/state/ruddr/window.json" "$@" >> "$out/kept.txt" 2>&1 << 'P'
import json, sys
kept = json.load(open(sys.argv[1]))
print(kept)
sys.exit([round(kept[side]) for side in ("x", "y", "width", "height")] != [int(side) for side in sys.argv[2:]])
P
}
# Sends $1, a turn that takes its time.
slowly() { box && "$day" type "$1" && key cmd+return && sleep 2; }
behind() { osascript -e 'tell application "Finder" to activate' && sleep 1; }
# The calls Notification Center shows, each headed by what it is, after its
# chat's name where it has one (call_words.dart).
calls_shown() { "$day" notices | cut -f2- | grep -E '(^|· )(Finished|Allow\?|Decision|Stopped|Reply)'; }
# What Notification Center shows, each second, whatever a step looks for: a
# banner is gone in a few.
watches_notices() {
  while :; do
    { echo "== $(date '+%H:%M:%S')"; "$day" notices | awk -F'\t' '{ split($1, at, " "); if (at[1] > 1400) print }'; }
    sleep 1
  done >> "$out/notices-each-second.txt" 2>&1
}
called() {
  within "$1" calls_shown || return 1
  { echo "== $(date '+%H:%M:%S')"; "$day" notices; } >> "$out/notices.txt"
}
opens_call() { "$day" notice press "$(calls_shown | tail -1 | cut -c1-40)"; }
# macOS's own question, once, as the first call comes.
allowed_once() {
  [ -z "${allowed:-}" ] || return 0
  if ! within 40 "$day" notice has '“Ruddr” Notifications'; then
    note "macOS asked nothing as the first call came"
    return 0
  fi
  step macos-asks
  "$day" notice rest '“Ruddr” Notifications' || true
  acts 'macOS asks, the pointer on it'
  step macos-asks-under-the-pointer
  if ! "$day" notice press Allow; then
    "$day" notice press Options || true
    sleep 1
    acts 'its Options pressed'
    step macos-asks-options
    "$day" notice press Allow || true
  fi
  sleep 1
  if "$day" notice has '“Ruddr” Notifications'; then
    note "macOS's question still stands: Allow wasn't pressed"
  else
    allowed=1
  fi
  "$day" move 900 500
  acts 'answered'
  # Whether Ruddr may notify, as macOS keeps it.
  defaults export com.apple.ncprefs - 2> /dev/null | grep -A12 'sh.ruddr.app' >> "$out/notices.txt" || true
}
acts() { { echo "== $1, $(date '+%H:%M:%S')"; "$day" notice acts; } >> "$out/notices.txt" 2>&1 || true; }
called_minimized() {
  slowly 'slow 12 please' || return 1
  "$day" light "$(pid)" minimize
  behind
  allowed_once
  called 30
}
call_opens() { opens_call && within 10 on_screen && shows 10 'slow 12 please'; }
called_closed() {
  slowly 'ask in 10 seconds' || return 1
  "$day" light "$(pid)" close
  within 5 not on_screen || return 1
  behind
  allowed_once
  called 40
}
dock_opens() { "$day" dock press && within 10 on_screen && shows 10 'Allow?'; }
allowed_goes() { press Allow && shows 30 'Made' && within 20 not calls_shown; }
whole() { [ "$("$day" window "$(pid)" | cut -d' ' -f1,2)" = '0 0' ]; }
full_screen() { "$day" light "$(pid)" zoom && within 10 whole; }
out_of_full_screen() {
  key ctrl+cmd+f
  for _ in 1 2 3 4 5 6; do
    echo "$(date '+%H:%M:%S') it was $1, and is $("$day" window "$(pid)")"
    sleep 0.5
  done >> "$out/out-of-full-screen.txt"
  within 6 stands_at "$1"
}
stands_at() { [ "$("$day" window "$(pid)")" = "$1" ]; }
# Its look at each size of the screen, light and dark, large and small.
looks() {
  sends 'show me the harbor' 'Its page is' 40 || note "no answer to draw"
  local size
  for size in '1920 1080 1' '1024 768 2' '1280 720 2' '1920 1080 2'; do
    # shellcheck disable=SC2086
    if ! "$day" mode $size; then note "the screen has no $size"; continue; fi
    sleep 3
    note "the screen at $size, its window at $("$day" window "$(pid)")"
    step "look-$(printf '%s' "$size" | tr ' ' '-')"
    dark true
    step "look-$(printf '%s' "$size" | tr ' ' '-')-dark"
    dark false
  done
  "$day" mode 1920 1080 1 || true
  sleep 2
  for size in '960 640' '640 480' '420 700' '320 400'; do
    # shellcheck disable=SC2086
    note "asked for $size, it stands at $("$day" place "$(pid)" 60 60 $size)"
    step "small-$(printf '%s' "$size" | tr ' ' 'x')"
  done
  "$day" place "$(pid)" 60 60 1280 800 > /dev/null
}
dark() {
  osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1" ||
    note "macOS didn't turn dark $1"
  sleep 3
}
again_where_it_was() {
  local was
  open "$installed"
  sleep 1
  was=$("$day" window "$(pid)")
  key cmd+q
  within 20 not runs || return 1
  opens "$installed" || return 1
  sleep 3
  note "it stood at $was, and stands at $("$day" window "$(pid)")"
  [ "$("$day" window "$(pid)")" = "$was" ] && shows 30 'show me the harbor'
}

server() {
  begins || { rest; return; }
  left 'its first chat answered'
  local core
  # Its server, as launchd keeps it.
  slowly 'slow 40 as the server stops'
  holds "Its server, ended as if it failed, is started again by launchd." started_again 9 || true
  step server-back
  holds "The turn it stopped in ends in the chat, its answer there." shows 90 'characters: slow 40 as the server stops' || true
  step answered-after-the-server
  # As Activity Monitor's Quit ends it: well, so launchd leaves it ended.
  # Ruddr, open, gives it the minute a restart takes, then starts it (A539).
  launchctl kill TERM "$server" || true
  sleep 25
  step server-quit
  note "quit, 25 s after, its server's process is: $(server_pid)"
  holds "Quit from Activity Monitor with Ruddr open, its server is started again." within 90 server_runs || true
  step server-started-again
  holds "Its foot says nothing once it's back." within 60 not says_out_of_reach || true
  quits || note "it didn't quit in 20 s"
  launchctl kill TERM "$server" || true
  within 30 not server_runs || note "its server didn't end in 30 s"
  holds "Quit from Activity Monitor with Ruddr closed, its server starts as Ruddr opens." registers_again || true
  step server-after-opening-again
  if ! server_runs; then
    note "so it's started by hand, as the next login would"
    launchctl kickstart "$server" || true
    within 60 not says_out_of_reach
  fi
  holds "With its server back, a message reaches the agent." sends 'hello after the server' 'characters: hello after the server' 90 || true

  # hc's core, gone while an agent works.
  slowly 'slow 60 as the core goes'
  core=$(pgrep -f 'MacOS/herdr-core hold' | head -1 || true)
  note "hc's core is ${core:-not found}"
  if holds "hc's core runs beside it." [ -n "$core" ]; then
    kill -9 "$core"
    sleep 5
    step core-gone
    if holds "Its foot says hc's core isn't running, or it's back by itself." core_said; then
      press_has 'start it' > /dev/null 2>&1 || true
      holds "hc's core runs again." within 60 core_runs || true
    else
      unshown "hc's core runs again."
    fi
    step core-back
    sleep 70
    step agents-after-the-core
    holds "A message reaches the agent after it." sends 'hello after the core' 'characters: hello after the core' 120 || true
    step answered-after-the-core
  else
    unshown "Its foot says hc's core isn't running, or it's back by itself." "hc's core runs again." \
      "A message reaches the agent after it."
  fi
  note "it can sleep: $(pmset -g cap | tr -s '\n ' ' '); asleep it would leave GitHub's runner without its Mac, so it isn't put to sleep"

  newer
  leaves
}
started_again() {
  local was
  was=$(server_pid)
  kill "-$1" "$was" || return 1
  within 60 other_server "$was"
}
server_runs() { [ -n "$(server_pid)" ]; }
says_out_of_reach() { says "Can't reach" || says 'Starting the server'; }
server_pid() { launchctl print "$server" 2> /dev/null | awk '/^\tpid = / { print $3 }'; }
other_server() { local now; now=$(server_pid); [ -n "$now" ] && [ "$now" != "$1" ]; }
registers_again() { opens "$installed" && within 60 server_runs; }
core_runs() { pgrep -f 'MacOS/herdr-core hold'; }
core_said() { within 60 core_said_or_runs; }
core_said_or_runs() { says "core isn't running" || core_runs; }

# The next version over it, open, its agent in a turn: as Sparkle leaves it,
# whose own click look_mac_next.sh does.
newer() {
  slowly 'slow 60 over the update'
  local was
  was=$(server_pid)
  quits || note "it didn't quit in 20 s"
  mv "$installed" "$work/older.app"
  ditto "$work/newer/Ruddr.app" "$installed"
  opens "$installed" || true
  step updating
  holds "Its server is the new version's, by itself." within 120 other_server "$was" || true
  holds "The agent at work over it ends its turn, and the answer comes." shows 120 'characters: slow 60 over the update' || true
  step updated
  holds "After the update, a message reaches the agent." sends 'hello after the update' 'characters: hello after the update' 90 || true
  left 'updated'
}

# To the Trash, as Finder moves it, and what stays.
leaves() {
  quits || note "it didn't quit in 20 s"
  # Moved to another folder it isn't gone: its server goes on (A539).
  local was
  was=$(server_pid)
  mkdir -p "$HOME/Tools"
  mv "$installed" "$HOME/Tools/"
  sleep 100
  holds "Moved to another folder, its server runs on." [ "$(server_pid)" = "$was" ] || true
  mv "$HOME/Tools/$(basename "$installed")" "$installed"
  osascript -e "tell application \"Finder\" to delete (POSIX file \"$installed\" as alias)" ||
    { note "Finder didn't move it, so mv does"; mv "$installed" "$HOME/.Trash/"; }
  sleep 10
  left 'in the Trash, 10 s after'
  note "in the Trash, its server runs on: $(server_pid || true)"
  holds "In the Trash, its server ends by itself." within 240 not server_runs || true
  left 'in the Trash, its server ended'
  holds "Its command goes from ~/.local/bin." [ ! -e "$HOME/.local/bin/ruddr" ] || true
  holds "And no agent runs on." not agent_runs || true
  note "its login item, with its server gone: $(sfltool dumpbtm 2> /dev/null | grep -c 'sh.ruddr.server' || true) in macOS's list"
  # Put Back, as Finder does it, then open again: the item is on, with no job.
  mv "$HOME/.Trash/$(basename "$installed")" "$installed"
  holds "Put back and opened, its server runs again." registers_again || true
  step put-back
  holds "And your chats are there." shows 60 'hello' || true
  quits || note "it didn't quit in 20 s"
  osascript -e "tell application \"Finder\" to delete (POSIX file \"$installed\" as alias)" ||
    mv "$installed" "$HOME/.Trash/"
  holds "In the Trash again, its server ends again." within 240 not server_runs || true
  osascript -e 'tell application "Finder" to empty trash' || true
  sleep 60
  left 'the Trash emptied, a minute after'
  note "the Trash emptied, its server runs on: $(server_pid || true)"
  launchctl kickstart -k "$server" >> "$out/left.txt" 2>&1 || true
  sleep 15
  left 'its server started again, as at your next login'
  step after-the-trash

  ditto "$work/newer/Ruddr.app" "$installed"
  holds "Installed again, it opens on your chats." back_on_your_chats || true
  holds "And its server runs again." within 60 server_runs || true
  step installed-again
  holds "And a message there reaches the agent." sends 'hello from the second install' 'characters: hello from the second install' 90 || true
  step installed-again-answered
}
agent_runs() { pgrep -f 'hooks/claude-settings.json'; }
back_on_your_chats() { opens "$installed" && shows 90 'hello'; }

if [ -z "$part" ]; then
  builds
  exit 0
fi
echo "# A day with Ruddr on a Mac: $part" > "$out/report.md"
ready
# From here on, each step says for itself what didn't hold.
set +e
machine
"$day" mode 1920 1080 1 || note "the screen keeps its own size"
osascript -e 'tell application "Finder" to close every window' || true
"$part"
runs && step at-the-end
note "$missed didn't hold"
echo '- **over**' >> "$out/report.md"
[ "$missed" = 0 ]
