#!/usr/bin/env bash
# The WSL side of restart_look.ps1, as root in the Ubuntu it installs:
#
#   restart_look_ubuntu.sh <name>   the stand-in for Ruddr's server
#                                   (restart_look_server.py), a service of
#                                   <name>'s own, and <name> lingering
#   restart_look_ubuntu.sh slow     its next starts take 60 s more to reach
#                                   any service, as after days of temporary
#                                   files to clear
#
# As ruddr_server/tool/install.sh leaves a machine, by the files systemd
# reads at its start: a service of the person's, and their systemd started
# with nobody signed in.
set -euo pipefail

if [ "$1" = slow ]; then
  cat > /etc/systemd/system/ruddr-look-slow.service <<'UNIT'
[Unit]
Description=A slow start, for a look at it
DefaultDependencies=no
Before=sysinit.target

[Service]
Type=oneshot
ExecStart=/bin/sleep 60
UNIT
  mkdir -p /etc/systemd/system/sysinit.target.wants
  ln -sf ../ruddr-look-slow.service /etc/systemd/system/sysinit.target.wants/
  exit
fi

install -m 755 "$(dirname "$0")/restart_look_server.py" /usr/local/bin/ruddr-look-server
cat > /etc/systemd/user/ruddr-look.service <<'UNIT'
[Unit]
Description=The stand-in for Ruddr's server

[Service]
Environment=LOOK_DISTRO=Ubuntu
ExecStart=/usr/local/bin/ruddr-look-server
Restart=on-failure

[Install]
WantedBy=default.target
UNIT
mkdir -p /etc/systemd/user/default.target.wants /var/lib/systemd/linger
ln -sf ../ruddr-look.service /etc/systemd/user/default.target.wants/
touch "/var/lib/systemd/linger/$1"
