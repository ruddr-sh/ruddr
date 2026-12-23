#!/usr/bin/env bash
# The WSL side of wsl_look.ps1, in each Ubuntu it installs:
#
#   wsl_look_ubuntu.sh user <name>   as root: the plain user <name>, whom
#                                    the next start starts as, with systemd
#   wsl_look_ubuntu.sh state         who it starts as, and what runs in it
set -euo pipefail

case ${1:-} in
  user)
    useradd --create-home --shell /bin/bash "$2"
    printf '[boot]\nsystemd=true\n\n[user]\ndefault=%s\n' "$2" > /etc/wsl.conf
    ;;
  state)
    echo "starts as: $(id)"
    echo "people: $(awk -F: '$3 >= 1000 && $3 < 65000 { print $1 }' /etc/passwd | paste -sd' ')"
    echo "first process: $(ps -p 1 -o comm=)"
    # Not running yet, or with a service that failed, it ends with an error.
    echo "systemd: $(timeout 60 systemctl is-system-running --wait 2>&1 || true)"
    echo "failed services: $(systemctl --failed --plain --no-legend 2>&1 | awk '{ print $1 }' | paste -sd' ')"
    echo "its own systemd: $(timeout 20 systemctl --user is-system-running 2>&1 || true)"
    echo "cloud-init: $(timeout 20 cloud-init status 2>&1 || true)"
    echo "/etc/wsl.conf:"
    sed 's/^/  /' /etc/wsl.conf 2> /dev/null || echo '  none'
    ;;
  *)
    echo "usage: wsl_look_ubuntu.sh user <name> | state" >&2
    exit 2
    ;;
esac
