#!/bin/sh
# Stops the systemd user service ruddr-server and removes what
# tool/install_service.sh made, staged or left by a failed install too, but
# the database: $XDG_DATA_HOME/ruddr/ruddr.db (by default under
# ~/.local/share) stays, with the chats, and so do the roles in roles/ and
# the team's workflow, team.yaml, which are yours to change, and the units'
# briefs in units/ (S79). The agents' CLI it put on PATH, ~/.local/bin/ruddr,
# goes; nothing else there is touched. So does command-server, the service
# from before the rename to Ruddr, wherever an install hasn't replaced it yet:
# its unit and build go, and its database, command.db, stays.
#
#   ruddr_server/tool/remove_service.sh
#
# The owner runs it, or the coordinator with the owner's OK: an agent never
# does (AGENTS.md). SYSTEMCTL names another command to run, for tests.
set -eu

data_home=${XDG_DATA_HOME:-$HOME/.local/share}
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
service_dir=$data_home/ruddr
former_dir=$data_home/command
unit_dir=$config_home/systemd/user
systemctl=${SYSTEMCTL:-systemctl}

reload=""
for unit in ruddr-server.service command-server.service; do
  if [ -e "$unit_dir/$unit" ]; then
    "$systemctl" --user disable --now "$unit"
    rm -f "$unit_dir/$unit"
    reload=1
  fi
done
if [ -n "$reload" ]; then "$systemctl" --user daemon-reload; fi
rm -f "$unit_dir/ruddr-server.service.new"
# The install, and what an install that stopped short left: build.new/, the
# set it staged, and build.old/, the one it was swapping out. In the former
# service's folder, its build, or the link to these hooks an install left.
for folder in "$service_dir" "$former_dir"; do
  [ -d "$folder" ] && [ ! -L "$folder" ] || continue
  for part in bundle config migrations hooks; do
    rm -rf "${folder:?}/$part"
  done
  rm -rf "$folder"/*.new "$folder"/*.old
done
rm -f "$HOME/.local/bin/ruddr" "$HOME/.local/bin/.ruddr.new"
if [ -e "$service_dir/ruddr.db" ]; then
  printf '%s\n' "ruddr-server is removed; its database stays at $service_dir/ruddr.db"
else
  printf '%s\n' "ruddr-server is removed"
fi
if [ -e "$former_dir/command.db" ]; then
  printf '%s\n' "The database from before the rename stays at $former_dir/command.db"
fi
