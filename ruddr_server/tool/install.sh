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
# data.
#
# The data folder is the server's own, as it finds it (S137;
# ruddr_client/lib/local_server.dart): ruddr in $XDG_DATA_HOME when that's an
# absolute path, else in ~/.local/share. The database there, ruddr.db,
# outlives every reinstall. Beside it go the bundle's server, bundle/, and its
# config/, migrations/ and hooks/. An install stages all four in build.new/
# first; only once they're all there does it stop the service, swap them in
# and start it, so the service never runs a half-new set. What it replaces,
# the four parts and the unit, waits in build.old/ until the new server has
# started: a swap or a start that fails puts it all back, takes away what
# the install added where there was none, and starts the old server again.
# An install cut short, killed or with the machine down, is taken up by the
# next one, which first puts back the whole set the cut one replaced, and
# starts it. Only once the new server runs do the agents' CLI, the
# uninstall.sh and the roles change. The service runs with the
# environment systemd gives it, never a shell's, so it starts no core and
# passes no session's variables to its agents (SPEC §9.1). When this shell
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
# SYSTEMCTL and LOGINCTL name other commands to run, for tests.
set -eu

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
parts="bundle config migrations hooks"
unit_dir=$config_home/systemd/user
unit=ruddr-server.service
systemctl=${SYSTEMCTL:-systemctl}
loginctl=${LOGINCTL:-loginctl}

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

mkdir -p "$service_dir" "$unit_dir"

# Puts back what an install set aside in build.old/: each part it moved
# there, over what replaced it, and the unit it replaced; and takes away
# each part, and the unit, it added where there was none, as build.old/
# marks them with a .none file. A part the swap hadn't reached is still the
# one that ran, and stays. Each part is tried: what can't be put back stays
# in build.old/, for the next install to try again, and says so.
put_back() {
  back=0
  for part in $parts; do
    if [ -e "$old/$part" ] || [ -L "$old/$part" ]; then
      { rm -rf "${service_dir:?}/$part" &&
        mv "$old/$part" "$service_dir/$part"; } || back=1
    elif [ -e "$old/$part.none" ]; then
      rm -rf "${service_dir:?}/$part" || back=1
    fi
  done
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

# Each part, and then the unit, set aside in build.old/ as it's replaced,
# or marked there as added where there was none.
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

# The agents' CLI on PATH, whole or not at all, beside nothing else there.
install_cli() {
  mkdir -p "$bin_home" && cp -p "$stage/$cli" "$bin_home/.$cli.new" &&
    mv "$bin_home/.$cli.new" "$bin_home/$cli"
}
if ! install_cli; then
  rm -f "$bin_home/.$cli.new"
  printf '%s\n' "install.sh: putting $cli in $bin_home failed; the server runs, but its agents can't call it. Run the install again." >&2
fi
rm -rf "$stage"

# The uninstall beside the database, for when the bundle is gone: whole or not
# at all.
if ! { cp -p "$bundle/uninstall.sh" "$service_dir/.uninstall.sh.part" &&
  mv "$service_dir/.uninstall.sh.part" "$service_dir/uninstall.sh"; }; then
  rm -f "$service_dir/.uninstall.sh.part"
  printf '%s\n' "install.sh: copying uninstall.sh into $service_dir failed; the server runs. Run the install again to copy it." >&2
fi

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
user=$(id -un)
if [ "$("$loginctl" show-user "$user" --property=Linger --value 2>/dev/null)" != yes ] &&
  ! "$loginctl" enable-linger "$user"; then
  printf '%s\n' "install.sh: turning lingering on for $user failed, so ruddr-server runs only while you're logged in. Run loginctl enable-linger $user to keep it running." >&2
fi
printf '%s\n' "ruddr-server runs; its database is $service_dir/ruddr.db"
