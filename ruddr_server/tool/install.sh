#!/bin/sh
# Installs Ruddr from its bundle on Linux and WSL (S138), with nothing to
# configure: the server runs as the systemd user service ruddr-server, on
# 127.0.0.1 at the first free port from 8740 to 8742, its migrations applied
# at each start, restarted when it fails, and kept running with no session
# open (linger).
#
#   install.sh [<bundle folder> | <bundle>.tar.gz]
#   install.sh --recover
#
# With no bundle named, it installs the one it sits in. With --recover, it
# only puts back what an install cut short set aside, as every install does
# first: tool/install_service.sh runs it before it builds. tool/build_bundle.sh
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
# stages all five in build.new/ first; only once they're all there does it
# stop the service, swap them in and start it, so the service never runs a
# half-new set. What it replaces, the five parts, the agents' CLI and the
# unit, waits in build.old/ until the new server has started, with cursor/,
# Cursor's reader, which an earlier release installed and none ships since
# Cursor went (S316): the CLI goes in with the parts, so the new server
# finds it as it starts (S267), and a swap or a start that fails puts it all
# back, takes away what the install added where there was none, and starts
# the old server again.
# An install cut short, killed or with the machine down, is taken up by the
# next one, which first puts back the whole set the cut one replaced, and
# starts it. Only once the new server runs do the uninstall.sh and
# restore.sh, and the roles change. The service runs with
# the environment systemd gives it, never a shell's, so it starts no core
# and passes no session's variables to its agents (SPEC §9.1). When this shell
# sets XDG_DATA_HOME, which systemd doesn't, the unit names it, so the two
# find the same folder; and RUDDR_DART too, the Dart a review's language
# server runs (S116), when this shell names one.
#
# The roles, roles/*.md, are yours to change (SPEC §19): one the bundle ships
# that the data folder hasn't is copied in, and one you haven't edited since
# it was shipped is updated, as roles.shipped in the data folder records what
# each was shipped as. One you have edited stays as it is, and so does one
# from before that record, unless it's the bundle's. The record holds an
# update beside what the role was until the role has changed, so a role that
# fails to copy, or an install cut short, leaves it for the next install to
# take up, never for yours. The team's workflow,
# team.yaml (S79), is copied in only when the data folder has none.
#
# The agents' CLI, ruddr (SPEC §20), goes on PATH as ~/.local/bin/ruddr, the
# one file the install writes there.
#
# What the machine needs comes first (S139; platform.md, What every machine
# needs), each asked of you before it changes anything:
#
# - On WSL running without systemd, which the service runs on, it offers to
#   turn systemd on in /etc/wsl.conf, which takes sudo and a restart of
#   WSL. Either way it stops there, with nothing else changed and what to
#   do next said: it never restarts WSL itself, as that ends every program
#   running in it, agents too.
# - The bundle's server, run as its check (--check), names what this
#   machine lacks, as the server finds it at each start (S137). Each tool
#   missing is offered with its own official installer, asked one at a
#   time, and sudo only where the question says it takes it. The install
#   goes on without any you decline.
# - hc's core is made sure to run: when nothing answers on its socket, hc's
#   own `hc server start` runs in a login shell of yours with a clean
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
# the system's own files (/proc, /run, /etc) are read under.
set -eu
# A cd here goes to the folder its path names, never to one your CDPATH
# finds by the same name.
unset CDPATH

here=$(cd "$(dirname "$0")" && pwd)
recover_only=""
if [ "${1:-}" = --recover ]; then recover_only=1; shift; fi
from=${1:-$here}
cli=ruddr
bin_home=$HOME/.local/bin
case ${XDG_DATA_HOME:-} in
  /*) data_home=$XDG_DATA_HOME ;;
  *) data_home=$HOME/.local/share ;;
esac
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
service_dir=$data_home/ruddr
stage=$service_dir/build.new
old=$service_dir/build.old
unpacked=$service_dir/archive.new
record=$service_dir/roles.shipped
parts="bundle config migrations hooks grok"
# The parts an earlier release installed and this one doesn't ship: the swap
# sets each aside in build.old/ with the rest, so it goes once the new server
# starts, and comes back with them when it doesn't.
retired="cursor"
unit_dir=$config_home/systemd/user
unit=ruddr-server.service
systemctl=${SYSTEMCTL:-systemctl}
loginctl=${LOGINCTL:-loginctl}
system_root=${INSTALL_ROOT:-}
user=$(id -un)
tab=$(printf '\t')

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

# Gives up before the swap: drops what was staged, leaves the rest.
fail() {
  rm -rf "$stage" "$unpacked" "$unit_dir/$unit.new"
  printf 'install.sh: %s; the service is as it was.\n' "$1" >&2
  exit 1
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

# Writes /etc/wsl.conf with systemd on, through sudo, whole or not at all:
# beside it first, then moved over it, so a write that fails leaves it as
# it was.
systemd_on() {
  conf=$(mktemp) || return 1
  if with_systemd > "$conf" &&
    sudo tee "$wsl_conf.ruddr.new" < "$conf" > /dev/null &&
    sudo mv -f "$wsl_conf.ruddr.new" "$wsl_conf"; then
    rm -f "$conf"
    return 0
  fi
  sudo rm -f "$wsl_conf.ruddr.new" || :
  rm -f "$conf"
  return 1
}

if grep -qi microsoft "$system_root/proc/sys/kernel/osrelease" 2> /dev/null &&
  [ ! -d "$system_root/run/systemd/system" ]; then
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

mkdir -p "$service_dir" "$unit_dir"

# Puts the CLI at $1 in $bin_home whole: a copy beside it, renamed over it.
replace_cli() {
  if ! { cp -p "$1" "$bin_home/.$cli.new" &&
    mv "$bin_home/.$cli.new" "$bin_home/$cli"; }; then
    rm -f "$bin_home/.$cli.new"
    return 1
  fi
}

# Puts back what an install set aside in build.old/: each part it moved
# there, over what replaced it, the agents' CLI and the unit it replaced;
# and takes away each part, the CLI and the unit it added where there was
# none, as build.old/ marks them with a .none file. A part the swap hadn't
# reached is still the one that ran, and stays. Each part is tried: what
# can't be put back stays in build.old/, for the next install to try again,
# and says so.
put_back() {
  back=0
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
  if [ -e "$old/$unit" ]; then
    mv -f "$old/$unit" "$unit_dir/$unit" || back=1
  elif [ -e "$old/$unit.none" ]; then
    "$systemctl" --user disable "$unit" > /dev/null 2>&1 || :
    rm -f "$unit_dir/$unit" || back=1
  fi
  [ "$back" -eq 0 ] && rm -rf "$old"
}

# An install cut short (killed, or the machine down) may have swapped part
# of the set, or all of it before its server started. Before anything else,
# put the whole set that ran back, so the hooks the agents run are there and
# the service is one release whatever this install does, and start it.
if [ -d "$old" ]; then
  if ! put_back; then
    printf '%s\n' "install.sh: putting back what an install cut short set aside in $old failed; nothing else changed." >&2
    exit 1
  fi
  if [ -e "$unit_dir/$unit" ]; then
    { "$systemctl" --user daemon-reload &&
      "$systemctl" --user restart "$unit"; } ||
      printf '%s\n' "install.sh: starting $unit again, as an install cut short left it, failed." >&2
  fi
fi
rm -rf "$stage" "$unpacked" "$unit_dir/$unit.new"
if [ -n "$recover_only" ]; then exit 0; fi

# The bundle: the folder named, or what the archive named holds, at its top
# or in the one folder there.
case $from in
  *.tar.gz | *.tgz)
    [ -f "$from" ] || fail "there's no archive at $from"
    { mkdir "$unpacked" && tar -xzf "$from" -C "$unpacked"; } ||
      fail "unpacking $from failed"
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
# what that turns off, 4 for its words.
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
# hc's, Claude's and Codex's own scripts; git, gh and Chromium from the
# system's packages, through sudo. None for any other.
installer_of() {
  case $1 in
    hc) printf '%s\n' 'curl -fsSL https://releases.herdr.dev/core/install.sh | sh' ;;
    claude) printf '%s\n' 'curl -fsSL https://claude.ai/install.sh | bash' ;;
    codex) printf '%s\n' 'curl -fsSL https://chatgpt.com/codex/install.sh | sh' ;;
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
    *) return 1 ;;
  esac
}

# Each tool missing, offered one at a time with its installer; the check
# runs again after any you take, for what's still missing.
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
    if ask "$what is missing: $(gap "$i" 3). Install it with $by, $how?"; then
      sh -c "$how" ||
        printf '%s\n' "install.sh: installing $what failed; the install goes on without it." >&2
      took=1
    fi
  fi
  i=$((i + 1))
done
if [ -n "$took" ]; then check; fi

# hc's core: asked on its socket by the check, and when it's silent, started
# by hc's own command in a login shell of yours, with a clean environment,
# by the bundle's hooks/start-core.sh, as the server starts it (S232).
hc=$(found_at hc)
if [ -n "$hc" ] && ! core_answers; then
  printf '%s\n' "Starting hc's core with $hc server start, in a login shell of yours"
  if "$bundle/hooks/start-core.sh" "$hc" "$(shell_found)" > /dev/null; then
    check
  else
    printf '%s\n' "install.sh: starting hc's core failed; the install goes on." >&2
  fi
fi

printf '%s\n' "Staging $from in $stage"
mkdir "$stage" || fail "making $stage failed"
for part in $parts; do
  { mkdir "$stage/$part" && cp -Rp "$bundle/$part/." "$stage/$part/"; } ||
    fail "copying $part/ failed"
done
cp -p "$bundle/$cli" "$stage/$cli" || fail "copying $cli failed"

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

cat > "$unit_dir/$unit.new" <<UNIT || fail "writing $unit_dir/$unit failed"
# Written by Ruddr's install.sh; the uninstall.sh beside its database removes
# it.
[Unit]
Description=The app's server, on 127.0.0.1

[Service]
Type=simple
WorkingDirectory=$(unit_path "$service_dir")
ExecStart="$(unit_path "$service_dir/bundle/bin/main")" --mode production --apply-migrations
${dart_env}${data_env}Restart=on-failure
RestartSec=2

[Install]
WantedBy=default.target
UNIT

# Everything is staged: stop the service, when it's installed, and swap.
stopped=""
if [ -e "$unit_dir/$unit" ]; then
  "$systemctl" --user stop "$unit" || fail "stopping $unit failed"
  stopped=1
fi

# The agents' CLI on PATH, set aside in build.old/ whole, or marked there as
# added where there was none.
set_aside_cli() {
  mkdir -p "$bin_home" || return 1
  if [ -e "$bin_home/$cli" ] || [ -L "$bin_home/$cli" ]; then
    if ! { cp -p "$bin_home/$cli" "$old/$cli.part" &&
      mv "$old/$cli.part" "$old/$cli"; }; then
      rm -f "$old/$cli.part"
      return 1
    fi
  else
    : > "$old/$cli.none"
  fi
}

# Each part, the agents' CLI, and then the unit, set aside in build.old/ as
# it's replaced, or marked there as added where there was none.
cli_kept=""
swap() {
  mkdir "$old" || return 1
  for part in $parts; do
    if [ -e "$service_dir/$part" ] || [ -L "$service_dir/$part" ]; then
      mv "$service_dir/$part" "$old/$part" || return 1
    else
      : > "$old/$part.none" || return 1
    fi
    mv "$stage/$part" "$service_dir/$part" || return 1
  done
  for part in $retired; do
    if [ -e "$service_dir/$part" ] || [ -L "$service_dir/$part" ]; then
      mv "$service_dir/$part" "$old/$part" || return 1
    fi
  done
  # The agents' CLI on PATH, in before the new server starts, which looks
  # for it as it starts (S267): whole or not at all, beside nothing else
  # there, the old one set aside by a copy, so it's never missing. One
  # that can't go in leaves the one before, and the install goes on,
  # saying so once the new server runs.
  set_aside_cli && replace_cli "$stage/$cli" || cli_kept=1
  # The unit's copy is whole or none: a part of it never stands for it.
  if [ -e "$unit_dir/$unit" ]; then
    if ! { cp -p "$unit_dir/$unit" "$old/$unit.part" &&
      mv "$old/$unit.part" "$old/$unit"; }; then
      rm -f "$old/$unit.part"
      return 1
    fi
  else
    : > "$old/$unit.none" || return 1
  fi
  mv "$unit_dir/$unit.new" "$unit_dir/$unit"
}

# Puts the service back as it was after a swap or a start that failed, its
# unit reloaded once the new one was in, and starts the old server again
# when there was one. When what ran can't all be put back, it starts
# nothing, as the set would be half new, and says what failed ($1).
reload=""
restore() {
  rm -rf "$stage" "$unpacked" "$unit_dir/$unit.new"
  if ! put_back; then
    printf '%s\n' "install.sh: $1, and putting back what ran failed: the service is stopped, and what it can't put back is in $old. Run the install again to put it back." >&2
    return 1
  fi
  if [ -n "$reload" ]; then "$systemctl" --user daemon-reload || :; fi
  if [ -n "$stopped" ]; then "$systemctl" --user restart "$unit" || :; fi
  printf '%s\n' "install.sh: $1; the service is as it was." >&2
}
if ! swap; then
  restore "swapping the new server in failed" || :
  exit 1
fi

# The new server, started; the old set goes only once it is.
status=0
reload=1
{ "$systemctl" --user daemon-reload &&
  "$systemctl" --user enable "$unit" &&
  "$systemctl" --user restart "$unit"; } || status=$?
if [ "$status" -ne 0 ]; then
  restore "starting the new server failed" || :
  exit "$status"
fi
rm -rf "$old"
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

# What each shipped role was shipped as, by its file, as roles.shipped
# records it; nothing for one it hasn't.
hash_of() { sha256sum < "$1" | cut -d ' ' -f 1; }

# The hashes roles.shipped records for the role $1, one a line: what it was
# shipped as, and while an install updates it, what it's updated to as well.
recorded() {
  [ -f "$record" ] || return 0
  awk -v name="$1" '$2 == name { print $1 }' "$record"
}

# Whether the hash $2 is one of the lines of $1.
among() { [ -n "$2" ] && printf '%s\n' "$1" | grep -qxF -- "$2"; }

# The hashes $1, one a line, for the role $2 in the record being written.
note() {
  printf '%s\n' "$1" | awk -v name="$2" 'NF { print $0 "  " name }' >> "$record.new"
}

# Writes the record being written in place of roles.shipped, whole.
publish() { mv -f "$record.new" "$record"; }

# The bundle's roles: each one the data folder hasn't, copied in; each one
# unedited since it was shipped, updated; each one yours, left as it is. Each
# goes in whole or not at all: copied beside under a name the server doesn't
# read, then moved into place, so a failed copy leaves no part of it.
#
# The record never takes a role it ships for yours: before any role changes,
# it records each update beside what the role was, so the role is unedited
# whichever of the two it is when an install fails or is cut short; once
# they've all been tried, it records each as it is. A record that can't be
# written changes no role.
copy_roles() {
  set -- "$bundle"/roles/*.md
  [ -e "$1" ] || return 0
  mkdir -p "$service_dir/roles" && : > "$record.new" || return 1
  for role in "$@"; do
    name=${role##*/}
    target=$service_dir/roles/$name
    was=$(recorded "$name")
    shipped=$(hash_of "$role")
    if [ -L "$target" ]; then
      note "$was" "$name"
    elif [ ! -e "$target" ]; then
      note "$shipped" "$name"
    else
      now=$(hash_of "$target")
      if [ "$now" = "$shipped" ]; then
        note "$shipped" "$name"
      elif among "$was" "$now"; then
        note "$was
$shipped" "$name"
      else
        note "$was" "$name"
      fi
    fi || return 1
  done
  publish || return 1

  failed=""
  for role in "$@"; do
    name=${role##*/}
    target=$service_dir/roles/$name
    part=$service_dir/roles/.$name.part
    shipped=$(hash_of "$role")
    if [ -L "$target" ]; then
      continue
    elif [ ! -e "$target" ]; then
      if cp -p "$role" "$part" && mv -n "$part" "$target"; then
        # Left only when one of yours took that name meanwhile: it stays.
        rm -f "$part"
      else
        rm -f "$part"
        failed=1
      fi
    else
      now=$(hash_of "$target")
      if [ "$now" != "$shipped" ] && among "$(recorded "$name")" "$now"; then
        if ! { cp -p "$role" "$part" && mv -f "$part" "$target"; }; then
          rm -f "$part"
          failed=1
        fi
      fi
    fi
  done

  # Each role is read once here: an edit of yours after that read leaves
  # it recorded as it was read, so it stays yours.
  : > "$record.new" || return 1
  for role in "$@"; do
    name=${role##*/}
    target=$service_dir/roles/$name
    kept=$(recorded "$name")
    now=""
    if [ -f "$target" ] && [ ! -L "$target" ]; then now=$(hash_of "$target"); fi
    if among "$kept" "$now"; then
      note "$now" "$name"
    else
      note "$kept" "$name"
    fi || return 1
  done
  publish && [ -z "$failed" ]
}
if ! copy_roles; then
  rm -f "$record.new"
  printf '%s\n' "install.sh: copying the roles into $service_dir/roles failed; the server runs without the missing ones. Run the install again to copy them." >&2
fi

# The bundle's team.yaml, the team's workflow (S79), when the service has
# none: yours stays as it is. Whole or not at all, as a role.
copy_team() {
  [ -e "$bundle/team.yaml" ] || return 0
  target=$service_dir/team.yaml
  part=$service_dir/.team.yaml.part
  if [ ! -e "$target" ] && [ ! -L "$target" ]; then
    if ! { cp -p "$bundle/team.yaml" "$part" && mv -n "$part" "$target"; }; then
      rm -f "$part"
      return 1
    fi
    rm -f "$part"
  fi
}
copy_team ||
  printf '%s\n' "install.sh: copying team.yaml into $service_dir failed; the server runs on its fallback workflow. Run the install again to copy it." >&2
rm -rf "$unpacked"

# Lingering keeps the service running with no session of yours open, after a
# reboot too. Turning it on for yourself takes no sudo.
if [ "$("$loginctl" show-user "$user" --property=Linger --value 2>/dev/null)" != yes ] &&
  ! "$loginctl" enable-linger "$user"; then
  printf '%s\n' "install.sh: turning lingering on for $user failed, so ruddr-server runs only while you're logged in. Run loginctl enable-linger $user to keep it running." >&2
fi
printf '%s\n' "ruddr-server runs; its database is $service_dir/ruddr.db"

# What's still missing, each with what it turns off and what to do.
count=$(gaps)
silent=""
if [ -n "$hc" ] && ! core_answers; then silent=1; fi
if [ "$count" -gt 0 ] || [ -n "$silent" ]; then
  printf '%s\n' "What this machine still lacks:"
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
