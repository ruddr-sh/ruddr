#!/bin/sh
# Removes what Ruddr's install.sh made (S138): the systemd user service
# ruddr-server and its unit; in the data folder, the server, its config,
# migrations, hooks and Grok's reader, with the SDK the server fetched for
# it (S575), what an install that stopped short staged, a backup or a
# restore cut short left, and this script, restore.sh and install.sh; and the
# agents' CLI on PATH, ~/.local/bin/ruddr, with nothing else there touched.
# What the server wrote of its own in the agents' files, as its hooks in
# Codex's hooks.json, its own binary takes out first, before it goes (L709;
# lib/src/codex/codex_leaves.dart): the rest of those files is yours, and stays.
# The data folder keeps what is yours: the database, ruddr.db, with the
# chats, its copy from before the last update (S814), and what a way back to
# the version before set aside of it (S862), the roles in
# roles/ and the record of what they were shipped as, the team's workflow,
# team.yaml, the units' briefs in units/ (S79), settings.yaml, and the
# backups (S176) and what a restore set aside.
#
#   uninstall.sh
#
# The server runs it by itself once the app it goes with is gone from this
# computer (A554; lib/src/machine/app_gone.dart). The word that Linux's app
# left of that, app.removed, goes too.
#
# The data folder is the server's own, as install.sh finds it: ruddr in
# $XDG_DATA_HOME when that's an absolute path, else in ~/.local/share.
# SYSTEMCTL names another command to run, for tests.
set -eu

case ${XDG_DATA_HOME:-} in
  /*) data_home=$XDG_DATA_HOME ;;
  *) data_home=$HOME/.local/share ;;
esac
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
service_dir=$data_home/ruddr
unit_dir=$config_home/systemd/user
unit=ruddr-server.service
systemctl=${SYSTEMCTL:-systemctl}

if [ -e "$unit_dir/$unit" ]; then
  "$systemctl" --user disable --now "$unit"
  # An update, or a way back to the version before it, cut short may have
  # left your data half a version on: it goes back to what it was, or on to
  # what it became, before its copy goes.
  if { [ -d "$service_dir/build.old" ] ||
    [ -e "$service_dir/build.before/.back" ]; } &&
    [ -e "$service_dir/install.sh" ] &&
    ! sh "$service_dir/install.sh" --before-start; then
    printf '%s\n' "uninstall.sh: ruddr-server is stopped, and nothing is removed, as your data couldn't be put back as it was" >&2
    exit 1
  fi
  rm -f "$unit_dir/$unit"
  "$systemctl" --user daemon-reload
fi
rm -f "$unit_dir/$unit.new"
# It says what it took out, and what it couldn't, in a line each.
if [ -x "$service_dir/bundle/bin/main" ]; then
  "$service_dir/bundle/bin/main" --leave-agents ||
    printf '%s\n' "uninstall.sh: Ruddr's hooks may still be in Codex's hooks.json" >&2
fi
# The install, and what an install that stopped short left: build.new/, the
# set it staged, build.old/, the one it was swapping out, and archive.new/,
# the bundle it unpacked; and backup.new/ and restore.new/, what a backup or
# a restore cut short left (S176).
if [ -d "$service_dir" ] && [ ! -L "$service_dir" ]; then
  for part in bundle config migrations hooks grok grok-sdk; do
    rm -rf "${service_dir:?}/$part"
  done
  rm -rf "$service_dir"/*.new "$service_dir"/*.old "$service_dir/build.before" \
    "$service_dir/build.gone.before"
  # What a way back set aside is a build, and your data where that went back
  # too: that stays.
  for aside in "$service_dir"/went-back-*; do
    [ -d "$aside" ] || continue
    for part in bundle config migrations hooks grok install.sh restore.sh \
      uninstall.sh ruddr ruddr-server.service; do
      rm -rf "${aside:?}/$part"
    done
    rmdir "$aside" 2> /dev/null || :
  done
  rm -f "$service_dir/went-back" "$service_dir/last-run" "$service_dir/last-end"
  rm -f "$service_dir/uninstall.sh" "$service_dir/.uninstall.sh.part" \
    "$service_dir/restore.sh" "$service_dir/.restore.sh.part" \
    "$service_dir/install.sh" "$service_dir/app.removed"
fi
rm -f "$HOME/.local/bin/ruddr" "$HOME/.local/bin/.ruddr.new"
kept=""
if [ -e "$service_dir/ruddr.db" ]; then
  kept=" Your data stays in $service_dir."
fi
# hc is a program of its own, which may run more than Ruddr's agents (S953).
if command -v hc > /dev/null 2>&1 || [ -x "$HOME/.local/bin/hc" ]; then
  kept="$kept hc, which ran its agents, stays too."
fi
printf '%s\n' "Ruddr's server is removed.$kept"
