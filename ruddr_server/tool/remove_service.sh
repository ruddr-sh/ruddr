#!/bin/sh
# Removes what tool/install_service.sh made, as the uninstall.sh of the bundle
# it installed does (S138): the systemd user service ruddr-server, the server
# in the data folder and the agents' CLI on PATH, keeping the data folder's
# database, roles, team.yaml, units' briefs and settings.yaml.
#
#   ruddr_server/tool/remove_service.sh
#
# The owner runs it, or the coordinator with the owner's OK: an agent never
# does (AGENTS.md). SYSTEMCTL names another command to run, for tests.
set -eu

exec "$(cd "$(dirname "$0")" && pwd)/uninstall.sh" "$@"
