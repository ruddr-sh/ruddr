#!/bin/sh
# Installs Ruddr from its bundle on Linux and WSL (S138), with nothing to
# configure: the server runs as the systemd user service ruddr-server, on
# 127.0.0.1 at the first free port from 8740 to 8742, its migrations applied
# at each start, restarted when it fails, and kept running with no session
# open (linger).
#
#   install.sh [<bundle folder> | <bundle>.tar.gz]
#   install.sh --recover
#   install.sh --before-start
#   install.sh --back [--data-before]
#   install.sh --stood
#
# With no bundle named, it installs the one it sits in. With --recover, it
# only takes up an install cut short, as every install does first:
# tool/install_service.sh runs it before it builds. With --before-start, the
# service itself has it do so before its server starts, and uninstall.sh and
# restore.sh before their own work, in the data folder it sits in, starting
# nothing. --back puts the version before the last update back (below), and
# --stood, the server's own word, lets that version go. tool/build_bundle.sh
# builds one from a checkout, and tool/install_service.sh builds one and
# installs it. Run it again with a newer bundle to update in place: the
# agents running keep running, and the server reconnects to them (SPEC §8.6).
# uninstall.sh, which it leaves in the data folder, undoes it, and keeps the
# data; restore.sh, left beside it, puts one of the server's hourly backups
# in place (S176).
#
# The data folder is the server's own, as it finds it (S137;
# ruddr_client/lib/local_server.dart): ruddr in $XDG_DATA_HOME when that's an
# absolute path, else in ~/.local/share. The database there, ruddr.db,
# outlives every reinstall. Beside it go the bundle's server, bundle/, and its
# config/, migrations/, hooks/ and grok/, Grok's reader (S317). An install
# stages all five in build.new/ first, with every other copy it makes; only
# once they're all there does it stop the service, swap them in, by renames
# alone, and start it, so the service never runs a half-new set. What it
# replaces, the five parts, the agents' CLI and the
# unit, waits in build.old/ until the new server has answered, with cursor/,
# Cursor's reader, which an earlier release installed and none ships since
# Cursor went (S316): the CLI goes in with the parts, so the new server
# finds it as it starts (S267).
#
# An update is done once the new server's whole start has gone through and it
# answers, as the app asks a server who it is, and until then the one before
# can come back whole (S814):
#
# - The new server copies the database before it changes it, migrates it or
#   not, to ruddr.db.way-back (lib/src/backups/way_back.dart). With no room
#   for that copy, the install stops before it changes anything.
# - The install waits for its answer, ANSWER_WITHIN seconds at most, 120
#   unless named: on a busy PC, with 120 MB of data, a server answers in under
#   2 s, its migrations applied (S809), and a longer migration has the rest. A
#   server that's there and busy has all of it for its one answer (S942).
# - One that ends, or hasn't answered by then, is taken back: it's stopped,
#   what build.old/ holds and the database's copy go back, what the install
#   added where there was none goes, and the server before it starts again.
#   The install says so, and fails.
# - Once it answers, what ran before it stays whole in build.before/ until
#   the new server has run for an hour without a stop, or the next update is
#   done (S862), and the copy stays as ruddr.db.before-update until that one,
#   one of each at most.
#
# From then on nothing goes back by itself: the new server sends, answers and
# pauses, and its agents act on it. `install.sh --back`, which you run, puts
# the version before back on your data as it is today, or with --data-before
# on the copy from before the update, which has nothing done since. What it
# replaces, the build and with --data-before the data, its journal too, is
# set aside whole in went-back-<time>/, a bundle that install.sh puts in
# again. It only renames, so it works on a full disk, and all it has to do is
# noted in build.before/.back first: one cut short is gone on with by the
# service's next start or the next install, never undone. On today's data it
# goes only to a version whose server was started on such data, as the new
# one's names them, and says so of any other. The app doesn't put
# in by itself the version you went back from, or an older one (--unasked,
# as the app runs this), as went-back in the data folder names it.
#
# An install cut short, killed or with the machine down, is taken up by the
# service's next start or the next install, whichever comes first, so no
# half-new set ever runs: the unit goes in before the rest, and has the copy
# of this script in the data folder run before its server, which finds
# build.old/ there and puts it all back, or, where the new server had said
# that it answers, ends the update. An install at work holds a lock on the
# data folder (flock), which tells it from one cut short, and holds a second
# one back.
#
# Only once the new server runs do the uninstall.sh and
# restore.sh, and the roles change. The service runs with
# the environment systemd gives it, never a shell's, so it starts no core
# and passes no session's variables to its agents (SPEC §9.1). When this shell
# sets XDG_DATA_HOME, which systemd doesn't, the unit names it, so the two
# find the same folder; and RUDDR_DART too, the Dart a review's language
# server runs (S116), when this shell names one. A shell that names neither,
# as the app's own update runs in (S282), keeps what the installed unit
# names: the service stays beside its database, its reviews on their Dart.
#
# The app that puts the server in names itself in RUDDR_APP, and the unit
# keeps it: windows:<its package's family>, or linux:<its folder>. Once that
# app has been gone from this computer for a minute, the server leaves with
# it (A554; lib/src/machine/app_gone.dart). An app that can't be told by
# either names itself empty, and the server goes with none. A shell that
# names none, as yours, keeps what the installed unit has: a server put in by
# hand has none, and stays until its uninstall.sh.
#
# The roles, roles/*.md, are yours to change (SPEC §19): one the bundle ships
# that the data folder hasn't is copied in, and one you haven't edited since
# it was shipped is updated, as roles.shipped in the data folder records what
# each was shipped as. One you have edited stays as it is, and so does one
# from before that record, unless it's the bundle's. The record holds an
# update beside what the role was until the role has changed, so a role that
# fails to copy, or an install cut short, leaves it for the next install to
# take up, never for yours. The team's workflow,
# team.yaml (S79), is copied in only when the data folder has none. The
# bundle's server copies both, by the rules the Mac app's server fills its
# own data folder by (S282).
#
# The agents' CLI, ruddr (SPEC §20), goes on PATH as ~/.local/bin/ruddr, the
# one file the install writes there.
#
# What the machine needs comes first (S139; platform.md, What every machine
# needs), each asked of you before it changes anything:
#
# - Your own systemd, which runs the service: where it doesn't answer, the
#   install says what to do, and stops with nothing changed (S953).
# - On WSL running without systemd, which the service runs on, it offers to
#   turn systemd on in /etc/wsl.conf, which takes sudo and a restart of
#   WSL. Either way it stops there, with nothing else changed and what to
#   do next said: it never restarts WSL itself, as that ends every program
#   running in it, agents too. `install.sh --systemd` turns it on and does
#   nothing else, with nothing asked: the Windows app runs it so, as root, by
#   your click, and then restarts that Linux (A510).
# - The bundle's server, run as its check (--check), names what this
#   machine lacks, as the server finds it at each start (S137). Each tool
#   missing is offered with its own official installer, asked one at a
#   time, and sudo only where the question says it takes it. The install
#   goes on without any you decline.
# - hc's core is made sure to run: when nothing answers on its socket, hc's
#   own `hc server start` runs in your login shell with a clean
#   environment, never this shell's, which may be an agent's (SPEC §9.1),
#   through the bundle's hooks/start-core.sh, which the server runs too
#   (S232): where no systemd user manager answers, it starts nothing.
#
# It ends with what's still missing, each with what it turns off and what
# to do. Offers are asked only in a terminal, and with none, each is named
# with its command instead.
#
# SYSTEMCTL and LOGINCTL name other commands to run, for tests; ANSWERS a
# file of answers to the offers, a line each, and INSTALL_ROOT the folder
# the system's own files (/proc, /run, /etc) are read under. ANSWER_WITHIN
# names another wait for the new server, in seconds.
set -eu
# A cd here goes to the folder its path names, never to one your CDPATH
# finds by the same name.
unset CDPATH

here=$(cd "$(dirname "$0")" && pwd)
recover_only=""
if [ "${1:-}" = --recover ]; then recover_only=1; shift; fi
before_start=""
if [ "${1:-}" = --before-start ]; then before_start=1; shift; fi
systemd_only=""
if [ "${1:-}" = --systemd ]; then systemd_only=1; shift; fi
stood=""
if [ "${1:-}" = --stood ]; then stood=1; shift; fi
unasked=""
if [ "${1:-}" = --unasked ]; then unasked=1; shift; fi
go_back=""
data_before=""
if [ "${1:-}" = --back ]; then
  go_back=1
  shift
  if [ "${1:-}" = --data-before ]; then data_before=1; shift; fi
  if [ $# -gt 0 ]; then
    printf '%s\n' "install.sh: --back takes --data-before or nothing after it, not $1; nothing changed." >&2
    exit 1
  fi
fi
from=${1:-$here}
cli=ruddr
bin_home=$HOME/.local/bin
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
unit_dir=$config_home/systemd/user
unit=ruddr-server.service

# What unit_quoted quoted, as it was.
unit_unquoted() {
  awk '{
    out = ""
    for (i = 1; i <= length($0); i++) {
      c = substr($0, i, 1)
      d = substr($0, i + 1, 1)
      if ((c == "%" && d == "%") || (c == "\\" && (d == "\\" || d == "\""))) {
        out = out d
        i++
      } else {
        out = out c
      }
    }
    printf "%s", out
  }'
}

# The value the installed unit gives the variable $1, as an earlier install
# wrote it; empty with no unit, or none for it.
installed_env() {
  [ -f "$unit_dir/$unit" ] || return 0
  sed -n "s/^Environment=\"$1=\\(.*\\)\"\$/\\1/p" "$unit_dir/$unit" |
    sed -n 1p | unit_unquoted
}

# A shell that names no data folder or Dart keeps the installed unit's.
case ${XDG_DATA_HOME:-} in
  /*) ;;
  *)
    kept=$(installed_env XDG_DATA_HOME)
    case $kept in /*) XDG_DATA_HOME=$kept && export XDG_DATA_HOME ;; esac
    ;;
esac
if [ -z "${RUDDR_DART:-}" ]; then
  kept=$(installed_env RUDDR_DART)
  if [ -n "$kept" ]; then RUDDR_DART=$kept && export RUDDR_DART; fi
fi
if [ -z "${RUDDR_APP+named}" ]; then RUDDR_APP=$(installed_env RUDDR_APP); fi

case ${XDG_DATA_HOME:-} in
  /*) data_home=$XDG_DATA_HOME ;;
  *) data_home=$HOME/.local/share ;;
esac
service_dir=$data_home/ruddr
# The data folder's own copy of this script takes up what's in that folder.
if [ -n "$before_start$stood" ]; then service_dir=$here; fi
stage=$service_dir/build.new
old=$service_dir/build.old
# Where build.old/ goes at once as its install ends, on its way out.
gone=$service_dir/build.gone.old
unpacked=$service_dir/archive.new
db=$service_dir/ruddr.db
# The new server's copy of the database, while its update isn't done, and
# once it is.
way_back=$db.way-back
db_before=$db.before-update
# The version before the last update, whole, once that update is done, and
# where it goes at once as it's let go, on its way out.
before=$service_dir/build.before
before_gone=$service_dir/build.gone.before
# The build you went back from, as its changes.json has it.
went_back=$service_dir/went-back
# Why a server couldn't start, as it says there itself (way_back.dart).
not_started=$service_dir/not-started
answer_within=${ANSWER_WITHIN:-120}
parts="bundle config migrations hooks grok"
# The parts an earlier release installed and this one doesn't ship: the swap
# sets each aside in build.old/ with the rest, so it goes once the new server
# answers, and comes back with them when it doesn't.
retired="cursor"
systemctl=${SYSTEMCTL:-systemctl}
loginctl=${LOGINCTL:-loginctl}
system_root=${INSTALL_ROOT:-}
user=$(id -un)
tab=$(printf '\t')
nl='
'

# systemd refuses quotes, backslashes and control characters in the path of
# the program it runs (ExecStart), so such a folder can't hold the service.
refuse() {
  printf '%s\n' "install.sh: the service's folder, $service_dir, holds $1, which systemd refuses in the path of the program it runs; nothing changed. Set XDG_DATA_HOME to a folder without one." >&2
  exit 1
}
case "$service_dir" in *[[:cntrl:]]*) refuse 'a control character' ;; esac
case "$service_dir" in *'"'*) refuse 'a double quote (")' ;; esac
case "$service_dir" in *"'"*) refuse "a single quote (')" ;; esac
case "$service_dir" in *'\'*) refuse 'a backslash (\)' ;; esac

# Drops what an install staged: build.new/, and the unit and the agents' CLI,
# each beside the one it goes over.
drop_staged() {
  rm -rf "$stage" "$unit_dir/$unit.new" "$bin_home/.$cli.new"
}

# Gives up before the swap: drops what was staged, leaves the rest.
fail() {
  drop_staged
  rm -rf "$unpacked"
  as_it_is="nothing was installed"
  if [ -e "$unit_dir/$unit" ]; then as_it_is="the service is as it was"; fi
  printf 'install.sh: %s; %s.\n' "$1" "$as_it_is" >&2
  exit 1
}

# The full disk that $1, what a command said, names; nothing where it doesn't.
full_in() {
  printf '%s\n' "$1" |
    sed -n 's/.*\(No space left on device\).*/\1/p; s/.*\(Disk quota exceeded\).*/\1/p' |
    head -n 1
}

# Why a command failed, from what it said, $1, in a few words: a full disk,
# wherever it names it, as tar can warn of a file's time first; else how its
# first line ends. None of the others, one for each file (S953).
why_of() {
  why=$(full_in "$1")
  if [ -z "$why" ]; then
    why=${1%%"$nl"*}
    why=${why##*: }
  fi
  printf '%s' "$why"
}

# A step before the swap, $1 in words, then its command, which gives up where
# it fails, saying why once, in the words every system has them in (S953).
step() {
  doing=$1
  shift
  said=$(LC_ALL=C; export LC_ALL; "$@" 2>&1) || {
    why=$(why_of "$said")
    fail "$doing failed${why:+: $why}"
  }
}

# A unit file takes % as a specifier, in WorkingDirectory and in ExecStart,
# whose program path is a word in double quotes. An Environment value in
# double quotes takes a backslash and a quote escaped too.
unit_path() { printf '%s' "$1" | sed 's/%/%%/g'; }
unit_quoted() { printf '%s' "$1" | sed -e 's/%/%%/g' -e 's/\\/\\\\/g' -e 's/"/\\"/g'; }

# The offers are asked in your terminal, or of the file ANSWERS names; with
# neither, nothing is offered.
asks=""
if [ -n "${ANSWERS:-}" ]; then
  exec 3< "$ANSWERS"
  asks=1
elif [ -t 0 ] && [ -t 1 ]; then
  exec 3<&0
  asks=1
fi

# Asks the question $1: yes only for y or yes; no where nothing can ask.
ask() {
  [ -n "$asks" ] || return 1
  printf '%s [y/N] ' "$1"
  answer=""
  read -r answer <&3 || :
  [ -t 0 ] || printf '%s\n' "$answer"
  case $answer in [Yy] | [Yy][Ee][Ss]) return 0 ;; esac
  return 1
}

# The service runs on systemd, which WSL can run without. Turning it on
# takes sudo and a restart of WSL, which ends every program in it: the
# install asks, and stops either way, before anything else changes.
wsl_conf=$system_root/etc/wsl.conf

# /etc/wsl.conf as it is, with systemd=true in its [boot] section, which is
# added when there's none: printed.
with_systemd() {
  if [ ! -f "$wsl_conf" ]; then
    printf '[boot]\nsystemd=true\n'
    return
  fi
  awk '
    function add() { if (!done) { print "systemd=true"; done = 1 } }
    /^[[:space:]]*\[/ {
      if (boot) add()
      boot = $0 ~ /^[[:space:]]*\[boot\][[:space:]]*$/
      print
      next
    }
    boot && /^[[:space:]]*systemd[[:space:]]*=/ { add(); next }
    { print }
    END {
      if (boot) add()
      if (!done) {
        if (NR > 0) print ""
        print "[boot]"
        print "systemd=true"
      }
    }
  ' "$wsl_conf"
}

# Runs a command as root: through sudo, which a Linux whose user is root may
# not have.
as_root() {
  if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi
}

# Writes /etc/wsl.conf with systemd on, as root, whole or not at all: beside
# it first, then moved over it, so a write that fails leaves it as it was.
systemd_on() {
  conf=$(mktemp) || return 1
  if with_systemd > "$conf" &&
    as_root tee "$wsl_conf.ruddr.new" < "$conf" > /dev/null &&
    as_root mv -f "$wsl_conf.ruddr.new" "$wsl_conf"; then
    rm -f "$conf"
    return 0
  fi
  as_root rm -f "$wsl_conf.ruddr.new" || :
  rm -f "$conf"
  return 1
}

if [ -n "$systemd_only" ]; then
  if systemd_on; then exit 0; fi
  printf '%s\n' "install.sh: writing /etc/wsl.conf failed" >&2
  exit 1
fi

in_wsl() {
  grep -qi microsoft "$system_root/proc/sys/kernel/osrelease" 2> /dev/null
}

if in_wsl && [ ! -d "$system_root/run/systemd/system" ]; then
  if ask "WSL runs without systemd, which Ruddr's service runs on. Turn it on? That writes [boot] systemd=true in /etc/wsl.conf, which takes sudo, and then WSL needs a restart, which ends every program running in it."; then
    if systemd_on; then
      printf '%s\n' "install.sh: systemd is on in /etc/wsl.conf from WSL's next start; nothing else changed. Restart WSL: run wsl.exe --shutdown in Windows, open WSL again, and run this install again." >&2
    else
      printf '%s\n' "install.sh: writing /etc/wsl.conf failed; nothing changed. Put [boot] and systemd=true in it on two lines, run wsl.exe --shutdown in Windows, open WSL again, and run this install again." >&2
    fi
    exit 1
  fi
  printf '%s\n' "install.sh: Ruddr's service runs on systemd, which this WSL runs without; nothing changed. To turn it on, put [boot] and systemd=true in /etc/wsl.conf on two lines, run wsl.exe --shutdown in Windows, open WSL again, and run this install again." >&2
  exit 1
fi

# Your own systemd, which runs the service, asked before anything changes. It
# isn't there in a shell opened by su or sudo, nor where signing in starts none.
if [ -z "$before_start$stood$recover_only" ] &&
  ! "$systemctl" --user show-environment > /dev/null 2>&1; then
  if [ ! -d "$system_root/run/systemd/system" ]; then
    printf '%s\n' "install.sh: Ruddr's server runs on systemd, which this Linux runs without; nothing changed. Ubuntu, Debian and Fedora run it." >&2
  elif in_wsl; then
    printf '%s\n' "install.sh: Ruddr's server runs on your own systemd, which doesn't answer; nothing changed. Run wsl.exe --shutdown in Windows, which ends every program in WSL, then try again." >&2
  else
    printf '%s\n' "install.sh: Ruddr's server runs on your own systemd, which doesn't answer; nothing changed. Sign out and in again as $user, not by su or sudo, then try again." >&2
  fi
  exit 1
fi

mkdir -p "$service_dir" "$unit_dir"
# What this script locks, until it ends, however it ends.
exec 9< "$service_dir"

# Puts the CLI at $1 in $bin_home whole: a copy beside it, renamed over it.
replace_cli() {
  if ! { cp -p "$1" "$bin_home/.$cli.new" &&
    mv "$bin_home/.$cli.new" "$bin_home/$cli"; }; then
    rm -f "$bin_home/.$cli.new"
    return 1
  fi
}

# Takes build.old/ away whole, so a removal cut short is never found as an
# install's, and why the new server couldn't start, which is over.
drop_old() {
  rm -f "$not_started"
  rm -rf "$gone" && mv "$old" "$gone" && rm -rf "$gone"
}

# Puts back what an install set aside in build.old/: each part it moved
# there, over what replaced it, the agents' CLI and the unit it replaced,
# and the database, from the copy the new server made before it migrated it
# (one it didn't migrate stays, with what was done in it, as .data says);
# and takes away each part, the CLI, the unit and the database it added
# where there was none, as build.old/ marks them with a .none file. A part
# the swap hadn't reached is still the one that ran, and stays. Each part is
# tried: what can't be put back stays in build.old/, for the next start or
# install to try again, and says so. The unit goes back last, once all else
# has: the new one is what has a start take this up.
put_back() {
  back=0
  if [ -e "$way_back" ] && grep -qsx 'as it was' "$old/.data"; then
    rm -f "$way_back" || back=1
  elif [ -e "$way_back" ]; then
    # The marks' key first (MarkMaker.keyAt): the server makes another, so
    # that no mark given since the copy says anything of its older data. One
    # that can't go never keeps your data from coming back.
    rm -f "$service_dir/marks.key" || :
    { rm -f "$db-wal" "$db-shm" "$db-journal" && mv -f "$way_back" "$db"; } ||
      back=1
  elif [ -e "$old/ruddr.db.none" ]; then
    # Once: a database made after this is yours.
    { rm -f "$db" "$db-wal" "$db-shm" "$db-journal" &&
      rm -f "$old/ruddr.db.none"; } || back=1
  fi
  for part in $parts $retired; do
    if [ -e "$old/$part" ] || [ -L "$old/$part" ]; then
      { rm -rf "${service_dir:?}/$part" &&
        mv "$old/$part" "$service_dir/$part"; } || back=1
    elif [ -e "$old/$part.none" ]; then
      rm -rf "${service_dir:?}/$part" || back=1
    fi
  done
  if [ -e "$old/$cli" ]; then
    replace_cli "$old/$cli" || back=1
  elif [ -e "$old/$cli.none" ]; then
    rm -f "$bin_home/$cli" || back=1
  fi
  [ "$back" -eq 0 ] || return 1
  if [ -e "$old/$unit" ]; then
    mv -f "$old/$unit" "$unit_dir/$unit" || return 1
  elif [ -e "$old/$unit.none" ]; then
    "$systemctl" --user disable "$unit" > /dev/null 2>&1 || :
    rm -f "$unit_dir/$unit" || return 1
  fi
  if [ -e "$old/install.sh.none" ]; then
    rm -f "$service_dir/install.sh" || return 1
  fi
  drop_old
}

# Lets the version before go whole, the same way: its database's copy stays.
drop_before() {
  rm -rf "$before_gone"
  [ -d "$before" ] || return 0
  mv "$before" "$before_gone" && rm -rf "$before_gone"
}

# Ends an update whose server has answered: the database's copy becomes the
# one from before the update, which .data says is this one's, and what the
# update replaced becomes the version before, in the place of an earlier one.
# A first install replaced none.
keep_new() {
  if [ -e "$way_back" ]; then
    { { [ -e "$old/.data" ] || : > "$old/.data"; } &&
      mv -f "$way_back" "$db_before"; } || return 1
  fi
  if [ -e "$old/bundle" ]; then
    { drop_before && mv "$old" "$before"; } || return 1
    rm -f "$not_started"
  else
    drop_old || return 1
  fi
  rm -f "$went_back"
}

# The build in $1, a bundle or a version set aside, as its changes.json has
# it (build_bundle.sh): its id, then its number. Nothing for one with none.
build_in() {
  sed -n 's/^{"build": "\([^"]*\)", "buildNumber": \([0-9][0-9]*\).*/\1 \2/p' \
    "$1/config/changes.json" 2> /dev/null | head -n 1
}

# Moves $1, by its name in the data folder, as --back has to: what's there
# goes to $out, and the version before's in its place, or none where that one
# had none. Done again, it goes on from where it was cut short.
swap_back() {
  if [ -e "$before/$1" ] || [ -L "$before/$1" ]; then
    if [ -e "$service_dir/$1" ] || [ -L "$service_dir/$1" ]; then
      mv "$service_dir/$1" "$out/$1" || return 1
    fi
    mv "$before/$1" "$service_dir/$1"
  elif [ -e "$before/$1.none" ]; then
    if [ -e "$service_dir/$1" ] || [ -L "$service_dir/$1" ]; then
      mv "$service_dir/$1" "$out/$1" || return 1
    fi
    rm -f "$before/$1.none"
  fi
}

# Gives the file $1 the name $2 too, which takes no room, or a copy where
# that's on another disk.
name_too() {
  rm -f "$2"
  ln "$1" "$2" 2> /dev/null && return
  cp -p "$1" "$2.part" && mv "$2.part" "$2"
}

# The same as swap_back for $1's file $2, by way of $3 beside it: whole there
# at every moment, as the agents run the CLI, and the service's start the unit
# and this script.
swap_back_at() {
  [ -e "$before/$1" ] || [ -e "$before/$1.none" ] || return 0
  if [ -e "$2" ] && [ ! -e "$out/$1" ]; then
    name_too "$2" "$out/$1" || return 1
  fi
  if [ -e "$before/$1" ]; then
    # In place already where it was cut short after that: one file by two
    # names, which mv refuses to put over each other.
    [ "$before/$1" -ef "$2" ] ||
      { name_too "$before/$1" "$3" && mv -f "$3" "$2"; } || return 1
    rm -f "$before/$1" "$3"
  else
    rm -f "$2" "$before/$1.none"
  fi
}

# Goes on with a --back to its end, from where it is: build.before/.back
# holds the folder that what it replaces goes to, and `data` where the data
# from before the update goes back too. Renames alone, so it needs no room.
# The unit goes back near the end, since the one before may not have a start
# take this up, and this script after it, for the start that does.
finish_back() {
  { read -r name && { read -r what || :; }; } < "$before/.back" || return 1
  out=$service_dir/$name
  mkdir -p "$out" || return 1
  for part in $parts $retired; do swap_back "$part" || return 1; done
  # The database with its journal, which no other database may read.
  if [ "$what" = data ] && [ -e "$db_before" ]; then
    for name in ruddr.db ruddr.db-wal ruddr.db-shm ruddr.db-journal; do
      [ ! -e "$service_dir/$name" ] ||
        mv "$service_dir/$name" "$out/$name" || return 1
    done
    # With the marks' key, as in put_back.
    rm -f "$service_dir/marks.key" || :
    mv "$db_before" "$db" || return 1
  fi
  for script in restore.sh uninstall.sh; do
    swap_back "$script" || return 1
  done
  swap_back_at "$cli" "$bin_home/$cli" "$bin_home/.$cli.new" || return 1
  build=$(build_in "$out")
  if [ -n "$build" ]; then
    { printf '%s\n' "$build" > "$went_back.part" &&
      mv "$went_back.part" "$went_back"; } || return 1
  fi
  swap_back_at "$unit" "$unit_dir/$unit" "$unit_dir/$unit.new" || return 1
  swap_back_at install.sh "$service_dir/install.sh" \
    "$service_dir/install.sh.new" || return 1
  drop_before
}

# Takes up an install cut short, by what it left in build.old/: done where
# its server had said that it answers, else put back.
take_up() {
  if [ -e "$old/.answered" ]; then keep_new; else put_back; fi
}

# How long this machine has been up, in hundredths of a second: setting its
# clock changes no wait.
up() {
  read -r since rest < /proc/uptime
  printf '%s' "${since%.*}${since#*.}"
}

# Whether the server the service started has ended, as systemd has it,
# whether or not it starts it again.
ended() {
  "$systemctl" --user show "$unit" --property=ActiveState \
    --property=SubState --property=NRestarts 2> /dev/null |
    awk -F= '
      $1 == "ActiveState" && ($2 == "failed" || $2 == "inactive") { over = 1 }
      $1 == "SubState" && $2 ~ /^auto-restart/ { over = 1 }
      $1 == "NRestarts" && $2 > 0 { over = 1 }
      END { exit !over }'
}

# The service's log, which its user's journal may keep by its unit alone.
log="journalctl --user-unit=ruddr-server"
its_log="Its log: $log"

# Whether the new server said that the update is done, its start through: once it
# answered, or once its time was over with no answer (WayBack.answered). From then
# on what you do is in the data, so nothing ends that server, whatever comes
# after, and nobody needs to ask it (S862; S871; S942).
said_done() {
  [ -e "$old/.answered" ]
}

# Asks the server the service started whether it answers, by the one in
# $bundle, which waits for that answer $1 s at most: a busy server takes its
# time, and one that isn't there refuses at once (S942). It's a job that sh
# waits for, so that a stop asked of this script ends it ($asking, below): sh
# hears a signal only after a command it runs itself.
asking=""
asks() {
  (cd "$bundle" && ANSWER_WITHIN=$1 exec ./bundle/bin/main --answers "$service_dir") \
    > /dev/null 2>&1 9<&- &
  asking=$!
  # Stopped before its number was known.
  [ -z "$cut" ] || kill "$asking" 2> /dev/null || :
  if wait "$asking"; then
    asking=""
    return 0
  fi
  asking=""
  return 1
}

# Waits for the server the service started to answer; $why says how one that
# doesn't fared. Nothing is asked once the time is over, or once this install
# was stopped.
cut=""
answered() {
  deadline=$(($(up) + answer_within * 100))
  while ! said_done; do
    if ended; then
      why="ended as it started"
      return 1
    fi
    # After that look, which a busy machine can hold up.
    left=$((deadline - $(up)))
    if [ -n "$cut" ]; then
      why="hadn't answered when this install was stopped"
      return 1
    elif [ "$left" -le 0 ]; then
      why="hadn't answered after $answer_within s"
      return 1
    fi
    if asks "$(((left + 99) / 100))"; then return 0; fi
    [ -n "$cut" ] || sleep 1
  done
}

# The server's word that it has run for an hour without a stop: the version
# before goes. An install at work has the lock, and says itself what goes.
if [ -n "$stood" ]; then
  if [ ! -d "$old" ] && [ ! -e "$before/.back" ] && flock -n 9; then
    drop_before
  fi
  exit
fi

# The service's own start (ExecStartPre), which runs this only with an
# install or a --back not done. One at work has the lock, and starts its
# server itself. Nothing is reloaded, as systemd is in the middle of a start.
if [ -n "$before_start" ]; then
  if [ -e "$before/.back" ] && flock -s -n 9 && ! finish_back; then
    printf '%s\n' "install.sh: going on back to the version before failed, so ruddr-server doesn't start; what's left to put back is in $before. Run install.sh --back again to go on." >&2
    exit 1
  fi
  if [ -d "$old" ] && flock -s -n 9; then
    if ! take_up; then
      printf '%s\n' "install.sh: putting back what an install cut short set aside in $old failed, so ruddr-server doesn't start. Run the install again to put it back." >&2
      exit 1
    fi
    # Left there, the app takes it for an install at work.
    drop_staged || :
  fi
  exit 0
fi

if ! flock -w 3 9; then
  printf '%s\n' "install.sh: another install of Ruddr is at work here; nothing changed. Run this one again once it ends." >&2
  exit 1
fi

# An install cut short (killed, or the machine down) may have swapped part
# of the set, or all of it before its server answered. Before anything else,
# put the whole set that ran back, so the hooks the agents run are there and
# the service is one release whatever this install does, and start it; one
# whose server had answered is done, and runs on. A --back cut short is gone
# on with to its end first.
went=""
if [ -e "$before/.back" ]; then
  if [ -e "$unit_dir/$unit" ] && ! "$systemctl" --user stop "$unit"; then
    printf '%s\n' "install.sh: stopping $unit, to go on back to the version before, failed; nothing changed." >&2
    exit 1
  fi
  if ! finish_back; then
    printf '%s\n' "install.sh: going on back to the version before failed: the service is stopped, and what's left to put back is in $before. Run install.sh --back again to go on." >&2
    exit 1
  fi
  went=1
  { "$systemctl" --user daemon-reload &&
    "$systemctl" --user restart "$unit"; } ||
    printf '%s\n' "install.sh: starting $unit again, on the version before, failed." >&2
fi
again=""
if [ -d "$old" ]; then
  if [ ! -e "$old/.answered" ] && [ -e "$unit_dir/$unit" ]; then
    if ! "$systemctl" --user stop "$unit"; then
      printf '%s\n' "install.sh: An earlier update was interrupted and couldn't be undone. Run this again." >&2
      exit 1
    fi
    again=1
  fi
  if ! take_up; then
    printf '%s\n' "install.sh: An earlier update was interrupted and couldn't be undone. Run this again." >&2
    exit 1
  fi
  if [ -n "$again" ] && [ -e "$unit_dir/$unit" ]; then
    { "$systemctl" --user daemon-reload &&
      "$systemctl" --user restart "$unit"; } ||
      printf '%s\n' "install.sh: starting $unit again, as an install cut short left it, failed." >&2
  fi
fi
rm -rf "$gone" "$unpacked"
drop_staged
if [ -n "$recover_only" ]; then exit 0; fi

# Going back, by your hand: the version before in, on your data as it is
# today or on its copy from before the update, and what runs now set aside.
if [ -n "$go_back" ]; then
  stay() {
    printf '%s\n' "install.sh: $1; nothing changed." >&2
    exit 1
  }
  if [ -n "$again" ]; then
    printf '%s\n' "install.sh: an install cut short was taken back, so the version before it runs again. To go back from that one too, run install.sh --back again." >&2
    exit 1
  fi
  if [ -z "$went" ]; then
    if [ ! -e "$before/bundle" ]; then
      if [ -n "$data_before" ] && [ -e "$db_before" ]; then
        stay "the version before is gone, and its data from before the update is what's left, in $db_before. To put that under the version that runs, run: sh '$service_dir/restore.sh' '$db_before'"
      fi
      stay "there's no version before to go back to: it stays until the one after it has run for an hour"
    fi
    [ -e "$unit_dir/$unit" ] || stay "there's no $unit to go back with"
    if [ -n "$data_before" ]; then
      [ -e "$before/.data" ] && [ -e "$db_before" ] ||
        stay "there's no copy of your data from before that update in $db_before"
    else
      why=$("$service_dir/bundle/bin/main" --back-on-data "$before" 2> /dev/null) ||
        why="the server that runs couldn't say whether it can"
      [ -z "$why" ] ||
        stay "the version before can't go back on your data as it is today: $why. install.sh --back --data-before goes back on the data from before the update, with nothing done since"
    fi
    "$systemctl" --user stop "$unit" || stay "stopping $unit failed"
    # Whole at once: from here on, it's gone on with to its end.
    name=went-back-$(date -u +%Y-%m-%dT%H%M%SZ)
    if ! { printf '%s\n%s\n' "$name" "${data_before:+data}" > "$before/.back.part" &&
      mv "$before/.back.part" "$before/.back"; }; then
      "$systemctl" --user start "$unit" || :
      stay "writing in $before failed"
    fi
    sync -f "$before" 2> /dev/null || sync || :
    trap '' HUP INT TERM
    if ! finish_back; then
      printf '%s\n' "install.sh: going back to the version before failed: the service is stopped, and what's left to put back is in $before. Run install.sh --back again to go on." >&2
      exit 1
    fi
    trap - HUP INT TERM
    "$systemctl" --user daemon-reload || :
    "$systemctl" --user reset-failed "$unit" > /dev/null 2>&1 || :
    "$systemctl" --user start "$unit" || :
  fi
  # Asked by the one it replaced: a server from before S814 starts as one on
  # an ask it doesn't know.
  bundle=$out
  if ! answered; then
    printf '%s\n' "install.sh: the version before is back, but it $why; its log: $log. What it replaced is in $out; to put that in again, run: sh '$out/install.sh'" >&2
    exit 1
  fi
  printf '%s\n' "The version before runs again. What it replaced is in $out; to put that in again, run: sh '$out/install.sh'"
  exit 0
fi

# The bundle: the folder named, or what the archive named holds, at its top
# or in the one folder there.
case $from in
  *.tar.gz | *.tgz)
    [ -f "$from" ] || fail "there's no archive at $from"
    unpack() { mkdir "$unpacked" && tar -xzf "$from" -C "$unpacked"; }
    step "unpacking Ruddr's server" unpack
    bundle=$unpacked
    if [ ! -e "$bundle/bundle" ]; then
      set -- "$unpacked"/*
      if [ $# -eq 1 ] && [ -d "$1" ]; then bundle=$1; fi
    fi
    ;;
  *) bundle=$from ;;
esac
for need in bundle/bin/main $cli; do
  [ -f "$bundle/$need" ] && [ -x "$bundle/$need" ] ||
    fail "$from is no bundle of Ruddr's: it has no $need to run"
done
for need in $parts; do
  [ -d "$bundle/$need" ] ||
    fail "$from is no bundle of Ruddr's: it has no $need/"
done

# The app puts in by itself what it carries, but not the build you went back
# from, nor an older one: by your hand alone.
if [ -n "$unasked" ] && [ -f "$went_back" ]; then
  read -r gone_id gone_number < "$went_back" || :
  build=$(build_in "$bundle")
  its_id=${build%% *}
  its_number=${build##* }
  if [ -n "$build" ] &&
    { [ "$its_id" = "$gone_id" ] || [ "$its_number" -le "$gone_number" ]; }; then
    drop_staged
    rm -rf "$unpacked"
    printf '%s\n' "install.sh: You went back from this version, so it's installed again only when you ask." >&2
    exit 1
  fi
fi

# What this machine lacks, as the bundle's server finds it at each start:
# its check's lines (lib/src/machine/machine_check.dart), fields split by
# tabs, run in the bundle's folder, its server folder, as the service runs
# in its own: it finds its hooks there. Its CLI is the bundle's, which goes
# in $bin_home as the new server goes in (S267), named from that folder. A
# check that fails knows nothing missing, and says so.
report=""
check() {
  report=$(cd "$bundle" && RUDDR_CLI="$PWD/$cli" ./bundle/bin/main --check 2> /dev/null) || {
    report=""
    printf '%s\n' "install.sh: the server's check of this machine failed, so what it lacks isn't known; the install goes on." >&2
  }
}

# How many tools and settings the check found missing.
gaps() {
  printf '%s\n' "$report" |
    awk -F "$tab" '$1 == "missing" { n++ } END { print n + 0 }'
}

# The field $2 of the check's $1th missing line: 2 for what's missing, 3 for
# what that turns off, 4 for its words, 5 for what it is.
gap() {
  printf '%s\n' "$report" |
    awk -F "$tab" -v n="$1" -v f="$2" '$1 == "missing" && ++i == n { print $f; exit }'
}

# The full path the check found the tool $1 at; none when it's missing.
found_at() {
  printf '%s\n' "$report" |
    awk -F "$tab" -v what="$1" '$1 == "found" && $2 == what { print $3; exit }'
}

# Your login shell, as the check found it, the server's own way: none when
# it knows none.
shell_found() {
  printf '%s\n' "$report" | awk -F "$tab" '$1 == "shell" { print $2; exit }'
}

# Whether hc's core answered the check on its socket.
core_answers() {
  printf '%s\n' "$report" | awk -F "$tab" '$1 == "core" { print $2; exit }' |
    grep -qx answers
}

# The system's id, as os-release names it: ubuntu, debian, fedora…
system_id() {
  sed -n 's/^ID=//p' "$system_root/etc/os-release" 2> /dev/null |
    tr -d '"' | head -n 1
}

# The command that installs the tool $1 with its own official installer:
# hc's and each agent's maker's own script, as the bundle's
# config/installers lists it for Linux, the list the server runs from too
# (S580); git, gh and Chromium from the system's packages, through sudo.
# None for any other.
installer_of() {
  case $1 in
    git | gh | chromium)
      # Ubuntu's Chromium is a snap: apt's only installs that.
      if [ "$1" = chromium ] && [ "$(system_id)" = ubuntu ] &&
        command -v snap > /dev/null 2>&1; then
        printf '%s\n' 'sudo snap install chromium'
      elif command -v apt-get > /dev/null 2>&1; then
        printf 'sudo apt-get install -y %s\n' "$1"
      elif command -v dnf > /dev/null 2>&1; then
        printf 'sudo dnf install -y %s\n' "$1"
      elif command -v pacman > /dev/null 2>&1; then
        case $1 in gh) package=github-cli ;; *) package=$1 ;; esac
        printf 'sudo pacman -S --noconfirm %s\n' "$package"
      elif command -v zypper > /dev/null 2>&1; then
        printf 'sudo zypper --non-interactive install %s\n' "$1"
      else
        return 1
      fi
      ;;
    *)
      awk -F "$tab" -v what="$1" '
        !/^#/ && $1 == what && (" " $2 " ") ~ / linux / && $3 != "" {
          print $3; found = 1; exit
        }
        END { exit !found }' "$bundle/config/installers" 2> /dev/null
      ;;
  esac
}

# Each tool missing, offered one at a time with its installer; the check
# runs again after any you take, for what's still missing. What an installer
# leaves running has no hold on the lock, nor has hc's core below.
check
took=""
i=1
count=$(gaps)
while [ "$i" -le "$count" ]; do
  what=$(gap "$i" 2)
  if how=$(installer_of "$what"); then
    case $how in
      sudo\ *) by="your system's packages, which takes sudo" ;;
      *) by="its official installer" ;;
    esac
    is=$(gap "$i" 5)
    if ask "$what is missing: ${is:+$is. }$(gap "$i" 3). Install it with $by, $how?"; then
      sh -c "$how" 9<&- ||
        printf '%s\n' "install.sh: installing $what failed; the install goes on without it." >&2
      took=1
    fi
  fi
  i=$((i + 1))
done
if [ -n "$took" ]; then check; fi

# hc's core: asked on its socket by the check, and when it's silent, started
# by hc's own command in your login shell, with a clean environment,
# by the bundle's hooks/start-core.sh, as the server starts it (S232).
hc=$(found_at hc)
if [ -n "$hc" ] && ! core_answers; then
  printf '%s\n' "Starting hc, which runs your agents"
  if "$bundle/hooks/start-core.sh" "$hc" "$(shell_found)" > /dev/null 9<&-; then
    check
  else
    printf '%s\n' "install.sh: starting hc's core failed; the install goes on." >&2
  fi
fi

printf '%s\n' "Installing Ruddr's server"
step "making $stage" mkdir "$stage"
stage_part() { mkdir "$stage/$1" && cp -Rp "$bundle/$1/." "$stage/$1/"; }
for part in $parts; do step "copying $part/" stage_part "$part"; done
step "copying install.sh" cp -p "$bundle/install.sh" "$stage/install.sh"

# build.old/ as the swap starts it: the unit there now, and a mark for each
# thing this install adds where there was none.
staged_old=$stage/old
mark_none() { step "writing in $staged_old" touch "$staged_old/$1.none"; }
step "making $staged_old" mkdir "$staged_old"
[ -e "$db" ] || mark_none ruddr.db
# The scripts too, for the version before to come back with its own (S862):
# one that asks a server what an older one doesn't know starts it instead.
for script in install.sh restore.sh uninstall.sh; do
  if [ -e "$service_dir/$script" ]; then
    step "copying $script" cp -p "$service_dir/$script" "$staged_old/$script"
  else
    mark_none "$script"
  fi
done
if [ -e "$unit_dir/$unit" ]; then
  step "copying $unit" cp -p "$unit_dir/$unit" "$staged_old/$unit"
else
  mark_none "$unit"
fi
for part in $parts; do
  [ -e "$service_dir/$part" ] || [ -L "$service_dir/$part" ] || mark_none "$part"
done

# The agents' CLI, copied beside the one on PATH, and a copy of that one for
# build.old/, so it's never missing. With either copy failed, the one before
# stays and the install goes on, saying so once the new server runs.
stage_cli() {
  mkdir -p "$bin_home" || return 1
  if [ -e "$bin_home/$cli" ] || [ -L "$bin_home/$cli" ]; then
    cp -p "$bin_home/$cli" "$stage/$cli.old" || return 1
  else
    mark_none "$cli"
  fi
  cp -p "$bundle/$cli" "$bin_home/.$cli.new"
}
cli_kept=""
if ! stage_cli; then
  rm -f "$stage/$cli.old" "$bin_home/.$cli.new"
  cli_kept=1
fi

# The data folder and the Dart for a review's language server as this shell
# has them, for the server to find the same: lines of the unit, or none.
data_env=""
case ${XDG_DATA_HOME:-} in
  /*) data_env="Environment=\"XDG_DATA_HOME=$(unit_quoted "$XDG_DATA_HOME")\"
" ;;
esac
dart_env=""
if [ -n "${RUDDR_DART:-}" ]; then
  dart_env="Environment=\"RUDDR_DART=$(unit_quoted "$RUDDR_DART")\"
"
fi
# The app it goes with.
app_env=""
if [ -n "$RUDDR_APP" ]; then
  app_env="Environment=\"RUDDR_APP=$(unit_quoted "$RUDDR_APP")\"
"
fi

write_unit() {
  cat > "$unit_dir/$unit.new" <<UNIT
# Written by Ruddr's install.sh; the uninstall.sh beside its database removes
# it.
[Unit]
Description=The app's server, on 127.0.0.1

[Service]
Type=simple
WorkingDirectory=$(unit_path "$service_dir")
ExecStartPre=/bin/sh -c '[ ! -d build.old ] && [ ! -e build.before/.back ] || exec /bin/sh ./install.sh --before-start'
ExecStart="$(unit_path "$service_dir/bundle/bin/main")" --mode production --apply-migrations
ExecStopPost=/bin/sh -c 'printf "%%s %%s %%s\n" "\$\$SERVICE_RESULT" "\$\$EXIT_CODE" "\$\$EXIT_STATUS" > last-end'
${dart_env}${data_env}${app_env}Restart=on-failure
RestartSec=2
TimeoutStopSec=10

[Install]
WantedBy=default.target
UNIT
}
step "writing $unit_dir/$unit" write_unit

# Cursor's SDK, which reads Grok's chats, kept from the grok/ the swap
# replaces, for a server from before S575, which held it there: the new one
# looks for it in the data folder's grok-sdk/, and fetches it from npm where
# it isn't. One that can't be kept is said, and the install goes on.
if [ -d "$service_dir/grok/node_modules" ]; then
  (cd "$bundle" && ./bundle/bin/main --keep-grok-sdk "$service_dir") ||
    printf '%s\n' "install.sh: keeping Cursor's SDK failed; the new server fetches it from npm." >&2
fi

# On the disk before anything is swapped, so a machine that goes down once the
# new set is in finds it whole.
sync -f "$stage" 2> /dev/null || sync || :

# The new server copies the database before it changes it: with no room for
# that beside all that's staged, nothing changes. Every copy this install
# makes before that server starts is made by now, and the swap only renames,
# so the room it finds is the server's. A look that fails leaves it to the
# server's start.
short=$(cd "$bundle" && ./bundle/bin/main --update-room "$service_dir" 2> /dev/null) || short=""
[ -z "$short" ] || fail "$short"

# From here on, a stop asked of this script, as the app asks of one that takes
# too long, waits for the swap, then takes the update back.
cut=""
trap 'cut=1; [ -z "$asking" ] || kill "$asking" 2> /dev/null || :' HUP INT TERM

# Everything is staged: stop the service, when it's installed, and swap.
stopped=""
if [ -e "$unit_dir/$unit" ]; then
  "$systemctl" --user stop "$unit" || fail "stopping $unit failed"
  stopped=1
fi

# Moves $1 to $2; $said is why it couldn't.
moves() {
  said=$(LC_ALL=C mv "$1" "$2" 2>&1)
}

# The agents' CLI staged beside the one on PATH, renamed over it once that
# one's copy is in build.old/.
swap_cli() {
  if [ -e "$stage/$cli.old" ]; then
    moves "$stage/$cli.old" "$old/$cli" || return 1
  fi
  moves "$bin_home/.$cli.new" "$bin_home/$cli"
}

# The unit, then each part and the agents' CLI, set aside in build.old/ as
# it's replaced, by renames alone, which take no room. The unit is first,
# with the script it runs before its server and systemd told of it, so any
# start from here on finds build.old/ and takes this up.
reload=""
swap() {
  moves "$staged_old" "$old" || return 1
  moves "$stage/install.sh" "$service_dir/install.sh" || return 1
  moves "$unit_dir/$unit.new" "$unit_dir/$unit" || return 1
  reload=1
  said=$(LC_ALL=C "$systemctl" --user daemon-reload 2>&1) || return 1
  for part in $parts; do
    if [ -e "$service_dir/$part" ] || [ -L "$service_dir/$part" ]; then
      moves "$service_dir/$part" "$old/$part" || return 1
    fi
    moves "$stage/$part" "$service_dir/$part" || return 1
  done
  for part in $retired; do
    if [ -e "$service_dir/$part" ] || [ -L "$service_dir/$part" ]; then
      moves "$service_dir/$part" "$old/$part" || return 1
    fi
  done
  # The agents' CLI on PATH, in before the new server starts, which looks
  # for it as it starts (S267): whole or not at all, beside nothing else
  # there. One that can't go in leaves the one before, and the install goes
  # on, saying so once the new server runs.
  if [ -z "$cli_kept" ] && ! swap_cli; then
    rm -f "$bin_home/.$cli.new"
    cli_kept=1
  fi
}

# Puts the service back as it was after a swap or a new server that failed,
# its unit reloaded once the new one was in, and starts the old server again
# when there was one, whatever stopped this install: $down says how one that
# doesn't answer fared. When what ran can't all be put back, it starts nothing,
# as the set would be half new, and says so.
down=""
restore() {
  drop_staged
  if ! put_back; then
    if [ -n "$stopped" ]; then
      printf '%s\n' "install.sh: The update couldn't be installed or undone, so Ruddr's server is stopped. Run this again." >&2
    else
      printf '%s\n' "install.sh: Ruddr's server couldn't be installed, and part of it is left. Run this again." >&2
    fi
    return 1
  fi
  if [ -n "$reload" ]; then "$systemctl" --user daemon-reload || :; fi
  [ -n "$stopped" ] || return 0
  cut=""
  if ! "$systemctl" --user restart "$unit"; then
    down="couldn't be started"
  elif ! answered; then
    down=$why
  fi
}
if ! swap; then
  if [ -n "$stopped" ]; then what="The update"; else what="Ruddr's server"; fi
  why=$(why_of "$said")
  what="$what couldn't be installed${why:+: $why}"
  if restore; then
    if [ -n "$down" ]; then
      printf '%s\n' "install.sh: $what. The version before it is back, but $down. Run this again. $its_log" >&2
    else
      printf '%s\n' "install.sh: $what. Nothing changed." >&2
    fi
  fi
  rm -rf "$unpacked"
  exit 1
fi

# Takes the update back, as its server $1: that server is killed, since
# nothing it holds stays, then what ran before it comes back and answers.
# Why is a line of its own, before what it comes to, which the app shows. One
# that said that the update is done, as take_up has it, is never taken back: this
# fails, and that server runs on, or, where it said so as it was killed, is
# started again. Where $barred says why it couldn't start, its log says nothing
# of it: that's in what the app shows (S953).
unstarted=""
barred=""
take_back() {
  if said_done; then return 1; fi
  "$systemctl" --user kill --signal=KILL "$unit" > /dev/null 2>&1 || :
  if ! "$systemctl" --user stop "$unit"; then
    printf '%s\n' "The new server $1." \
      "install.sh: The update didn't start and couldn't be undone. Run this again. $its_log" >&2
    return
  fi
  "$systemctl" --user reset-failed "$unit" > /dev/null 2>&1 || :
  # That server is gone, so it says nothing more.
  if said_done; then
    keep_new || :
    "$systemctl" --user start "$unit" || unstarted=1
    return 1
  fi
  # Why, where the server said it (sayNotStarted, way_back.dart).
  said=$(cat "$not_started" 2> /dev/null) || said=""
  if [ -z "$barred" ]; then
    printf '%s\n' "The new server $1${said:+, as $said}." >&2
    barred=$(full_in "$said")
  fi
  restore || return 0
  if [ -z "$stopped" ]; then
    if [ -n "$barred" ]; then
      printf '%s\n' "install.sh: Ruddr's server couldn't be started: $barred; nothing was installed." >&2
    else
      printf '%s\n' "install.sh: Ruddr's server didn't start, so nothing was installed. $its_log" >&2
    fi
    return
  fi
  [ -z "$down" ] || printf '%s\n' "The one before it $down." >&2
  if [ -n "$barred" ] && [ -z "$down" ]; then
    printf '%s\n' "install.sh: The update couldn't be started: $barred. The version before it runs again, with your data." >&2
  elif [ -n "$barred" ]; then
    printf '%s\n' "install.sh: The update couldn't be started: $barred. The version before it didn't start either. Your data is as it was. $its_log" >&2
  elif [ -z "$down" ]; then
    printf '%s\n' "install.sh: The update didn't start, so the version before it runs again, with your data. $its_log" >&2
  else
    printf '%s\n' "install.sh: The update didn't start, and neither did the version before it. Your data is as it was. $its_log" >&2
  fi
}

# The new server, started: the update is done once it answers. The copy of
# the data that the update before kept stays until then, or until the server
# finds no room for its own beside it.
rm -f "$not_started"
status=0
fared=""
said=$(LC_ALL=C "$systemctl" --user enable "$unit" 2>&1) || status=$?
if [ "$status" -ne 0 ]; then
  barred=$(why_of "$said")
else
  said=$(LC_ALL=C "$systemctl" --user restart "$unit" 2>&1) || status=$?
  if [ "$status" -ne 0 ]; then barred=$(full_in "$said"); fi
fi
if [ "$status" -ne 0 ]; then
  fared="couldn't be started"
  [ -n "$barred" ] || [ -z "$said" ] || printf '%s\n' "$said" >&2
else
  status=1
  printf '%s\n' "Waiting for the new server to answer, $answer_within s at most"
  answered || fared=$why
fi
if [ -n "$fared" ] && take_back "$fared"; then
  rm -rf "$unpacked"
  exit "$status"
fi
# What can't go now goes at the next start, as the new server has started.
# Nothing is left to do where take_back kept it.
[ ! -d "$old" ] || keep_new || :
trap - HUP INT TERM
if [ -n "$cli_kept" ]; then
  printf '%s\n' "install.sh: putting $cli in $bin_home failed; the server runs, but its agents can't call it. Run the install again." >&2
fi
rm -rf "$stage"

# The uninstall beside the database, for when the bundle is gone, and the
# restore of a backup (S176): each whole or not at all.
for script in uninstall.sh restore.sh; do
  if ! { cp -p "$bundle/$script" "$service_dir/.$script.part" &&
    mv "$service_dir/.$script.part" "$service_dir/$script"; }; then
    rm -f "$service_dir/.$script.part"
    printf '%s\n' "install.sh: copying $script into $service_dir failed; the server runs. Run the install again to copy it." >&2
  fi
done

# The roles and the team's workflow, by the server's own rules (S282;
# lib/src/machine/data_fill.dart, which the Mac app's server fills its data
# folder by too): the bundle's server, run in the bundle's folder as its
# check is, copies them in and names each it couldn't copy whole, roles or
# team.yaml, saying why. A fill that fails names both.
filled=$(cd "$bundle" && ./bundle/bin/main --fill-roles "$service_dir") ||
  filled=$(printf 'roles\nteam.yaml')
if printf '%s\n' "$filled" | grep -qx roles; then
  printf '%s\n' "install.sh: copying the roles into $service_dir/roles failed; the server runs without the missing ones. Run the install again to copy them." >&2
fi
if printf '%s\n' "$filled" | grep -qx team.yaml; then
  printf '%s\n' "install.sh: copying team.yaml into $service_dir failed; the server runs on its fallback workflow. Run the install again to copy it." >&2
fi
rm -rf "$unpacked"

# Lingering keeps the service running with no session of yours open, after a
# reboot too. Turning it on for yourself takes no sudo, but where a system
# refuses you that, only root turns it on. The app reads this line's command
# (stopsAtSignOutIn, server_setup.dart). WSL's own session of yours stays open
# as long as that Linux runs, and nothing there stops without lingering.
if [ "$("$loginctl" show-user "$user" --property=Linger --value 2>/dev/null)" != yes ] &&
  ! "$loginctl" enable-linger "$user" > /dev/null 2>&1 && ! in_wsl; then
  printf '%s\n' "install.sh: Ruddr stops when you sign out, and its agents with it. To keep them running, run: sudo loginctl enable-linger $user" >&2
fi
if [ -n "$unstarted" ]; then
  printf '%s\n' "install.sh: The update is installed, with your data, but its server couldn't be started. $its_log" >&2
  exit 1
fi
printf '%s\n' "Ruddr's server is installed and running. Your data is in $service_dir."

# What's still missing, each with what it turns off and what to do.
count=$(gaps)
silent=""
if [ -n "$hc" ] && ! core_answers; then silent=1; fi
if [ "$count" -gt 0 ] || [ -n "$silent" ]; then
  printf '%s\n' "What your PC still lacks:"
  i=1
  while [ "$i" -le "$count" ]; do
    printf -- '- %s\n' "$(gap "$i" 4)"
    if how=$(installer_of "$(gap "$i" 2)"); then
      printf '  Its installer: %s\n' "$how"
    fi
    i=$((i + 1))
  done
  if [ -n "$silent" ]; then
    printf -- '- %s\n' "hc's core doesn't run, so agents can't start: run $hc server start in a terminal of yours."
  fi
fi
