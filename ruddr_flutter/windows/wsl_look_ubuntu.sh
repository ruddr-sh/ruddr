#!/usr/bin/env bash
# The WSL side of wsl_look.ps1, in each Ubuntu it installs:
#
#   wsl_look_ubuntu.sh user <name>   as root: the plain user <name>, whom
#                                    the next start starts as, with systemd
#   wsl_look_ubuntu.sh seed          as root: what cloud-init did in its
#                                    first start, and why
#   wsl_look_ubuntu.sh state         who it starts as, and what runs in it
#   wsl_look_ubuntu.sh errors        as root, whom alone the system's journal
#                                    is shown to: its start's errors
set -euo pipefail

# Waits for systemd to answer: right after a start it takes no question yet,
# on a slow PC for a while. Asks for 2 minutes, by the clock, and gives each
# ask 10 s, as one can hang. Says how long it took.
systemd_answers() {
  local from=$SECONDS
  until timeout 10 systemctl show --property=Version > /dev/null 2>&1; do
    if [ $((SECONDS - from)) -ge 120 ]; then
      echo "systemd answers: not in $((SECONDS - from)) s"
      return
    fi
    sleep 2
  done
  echo "systemd answers: after $((SECONDS - from)) s"
}

case ${1:-} in
  user)
    useradd --create-home --shell /bin/bash "$2"
    printf '[boot]\nsystemd=true\n\n[user]\ndefault=%s\n' "$2" > /etc/wsl.conf
    ;;
  seed)
    systemd_answers
    timeout 200 cloud-init status --wait --long 2>&1 || true
    echo "the person's folder, from here:"
    ls -la /mnt/c/Users/*/.cloud-init 2>&1 | sed 's/^/  /' || true
    for log in /run/cloud-init/ds-identify.log /run/cloud-init/cloud-init-generator.log; do
      echo "$log:"
      tail -n 60 "$log" 2>&1 | sed 's/^/  /' || true
    done
    ;;
  state)
    systemd_answers
    echo "starts as: $(id)"
    echo "people: $(awk -F: '$3 >= 1000 && $3 < 65000 { print $1 }' /etc/passwd | paste -sd' ')"
    echo "first process: $(ps -p 1 -o comm=)"
    # Not running yet, or with a service that failed, it ends with an error.
    echo "systemd: $(timeout 60 systemctl is-system-running --wait 2>&1 || true)"
    echo "failed services: $(timeout 20 systemctl --failed --plain --no-legend 2>&1 | awk '{ print $1 }' | paste -sd' ')"
    echo "its own systemd: $(timeout 20 systemctl --user is-system-running 2>&1 || true)"
    echo "cloud-init: $(timeout 20 cloud-init status 2>&1 || true)"
    echo "/etc/wsl.conf:"
    sed 's/^/  /' /etc/wsl.conf 2> /dev/null || echo '  none'
    ;;
  errors)
    echo "its start's errors:"
    (timeout 30 journalctl --boot --priority=err --no-pager --lines=30 2>&1 || true) | sed 's/^/  /'
    ;;
  *)
    echo "usage: wsl_look_ubuntu.sh user <name> | seed | state | errors" >&2
    exit 2
    ;;
esac
