#!/bin/sh
# Stops the systemd user service command-server and removes what
# tool/install_service.sh made, staged or left by a failed install too, but
# the database: $XDG_DATA_HOME/command/command.db (by default under
# ~/.local/share) stays, with the chats.
#
#   command_server/tool/remove_service.sh
#
# The owner runs it, or the coordinator with the owner's OK: an agent never
# does (AGENTS.md). SYSTEMCTL names another command to run, for tests.
set -eu

data_home=${XDG_DATA_HOME:-$HOME/.local/share}
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
service_dir=$data_home/command
unit_file=$config_home/systemd/user/command-server.service
systemctl=${SYSTEMCTL:-systemctl}

if [ -e "$unit_file" ]; then
  "$systemctl" --user disable --now command-server.service
  rm -f "$unit_file"
  "$systemctl" --user daemon-reload
fi
rm -f "$unit_file.new"
# The install, and what an install that stopped short left: build.new/, the
# set it staged, and build.old/, the one it was swapping out.
for part in bundle config migrations hooks; do
  rm -rf "$service_dir/$part"
done
rm -rf "$service_dir"/*.new "$service_dir"/*.old
if [ -e "$service_dir/command.db" ]; then
  printf '%s\n' "command-server is removed; its database stays at $service_dir/command.db"
else
  printf '%s\n' "command-server is removed"
fi
