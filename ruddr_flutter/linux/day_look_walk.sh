#!/usr/bin/env bash
# day_look.sh's walks, as root on the machine they're walked on: a person for
# each part of one, new to Ruddr, signed in on the machine's own seat, with GNOME
# on a screen in memory (day_look.py, which does what the person does).
#
#   day_look_walk.sh <the releases' folder> <folder> <walk>…
#
# A walk is one that day_look.sh names, or a part of one, by its own name.
set -uo pipefail

releases=$1 out=$2
shift 2
here=$(cd "$(dirname "$0")" && pwd)
parts=
for walk in "$@"; do
  case $walk in
    first) parts+=' first accent start refused no-dialog' ;;
    one) parts+=' one-wayland one-x11' ;;
    keyring) parts+=' keyring-locked keyring-cancelled keyring-none' ;;
    *) parts+=" $walk" ;;
  esac
done
day=/opt/day
say() { echo "== $*"; echo "$(date +%T) $*" >> "$out/walk.log"; }

say "What a desktop has, on $(. /etc/os-release && echo "$PRETTY_NAME")"
if command -v apt-get > /dev/null; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  # GNOME Shell with all it recommends, but no sign-in screen of its own.
  systemctl mask gdm3.service gdm.service 2> /dev/null
  apt-get install -y -qq gnome-shell gjs \
    > "$out/install.log" 2>&1 || say "GNOME didn't all go in"
  apt-get install -y -qq --no-install-recommends \
    gnome-settings-daemon dbus-user-session libpam-systemd polkitd orca \
    at-spi2-core python3-gi gir1.2-atspi-2.0 gir1.2-gtk-3.0 gnome-keyring \
    libsecret-1-0 libsecret-tools libgtk-3-0 ibus ibus-gtk3 ibus-hangul \
    xdg-utils xdg-desktop-portal xdg-desktop-portal-gnome \
    xdg-desktop-portal-gtk nautilus xwayland bubblewrap xdg-dbus-proxy \
    libgl1-mesa-dri libegl1 libgles2 curl openssl tesseract-ocr python3-pil \
    dbus-bin \
    >> "$out/install.log" 2>&1 || say "the desktop's packages didn't all go in"
  # What shows apps' icons in the bar, as Ubuntu's own desktop has it.
  case " $parts " in
    *' closed '*) apt-get install -y -qq --no-install-recommends gnome-shell-extension-appindicator \
      >> "$out/install.log" 2>&1 || say "what shows the icons didn't go in" ;;
  esac
  later='fonts-noto-color-emoji fonts-noto-cjk'
  add='apt-get install -y -qq --no-install-recommends'
else
  dnf install -y --setopt=install_weak_deps=False \
    gnome-shell gnome-settings-daemon dbus-daemon polkit at-spi2-core \
    python3-gobject gtk3 gnome-keyring gnome-keyring-pam libsecret ibus \
    ibus-gtk3 ibus-hangul xdg-utils xdg-desktop-portal \
    xdg-desktop-portal-gnome xdg-desktop-portal-gtk nautilus \
    xorg-x11-server-Xwayland bubblewrap xdg-dbus-proxy orca gjs mesa-dri-drivers \
    mesa-libEGL mesa-libGLES sudo curl openssl python3 procps-ng util-linux \
    glibc-langpack-en tesseract tesseract-langpack-eng python3-pillow dbus-tools \
    > "$out/install.log" 2>&1 || say "the desktop's packages didn't all go in"
  later='google-noto-color-emoji-fonts google-noto-sans-cjk-fonts'
  add='dnf install -y --setopt=install_weak_deps=False'
fi
gnome-shell --version | tee -a "$out/walk.log"
fc-list : family 2> /dev/null | sort -u > "$out/fonts.txt" || true

# The runner's own PATH and variables are no person's.
if [ -f /etc/environment ]; then
  cp /etc/environment /root/environment.kept
  echo 'PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"' > /etc/environment
fi
# Each may use sudo, and is asked for no password, as nobody's there to type it.
echo '%day ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/day-look
groupadd -f day

# The releases, signed by a key made here, never Ruddr's, as a site has them.
rm -rf "$day"
install -d -m 755 "$day" "$day/look" "$day/out"
cp "$here"/day_look.py "$here"/../../tool/ci/day_agent.py "$here"/install.sh "$day/look/"
install -d -m 777 "$day/site" "$day/first" "$day/second"
openssl ecparam -name prime256v1 -genkey -noout -out "$day/key.pem"
openssl pkey -in "$day/key.pem" -pubout -out "$day/key.pub" 2> /dev/null
for each in first second; do
  archive=$day/$each/Ruddr-linux-x64.tar.gz
  cp "$releases/$each/Ruddr-linux-x64.tar.gz" "$archive"
  openssl dgst -sha256 -sign "$day/key.pem" -out "$archive.sig" "$archive"
  printf '{"version": "look", "build": "%s", "buildNumber": %s, "changes": []}\n' \
    "$(tar -xzOf "$archive" ruddr/ruddr.build)" \
    "$(tar -xzOf "$archive" ruddr/ruddr.number)" > "$day/$each/latest.json"
  cp "$here/install.sh" "$day/$each/install.sh"
  say "$each: $(cat "$day/$each/latest.json"), $(stat -c %s "$archive") bytes"
done
chmod -R a+rX "$day"
chmod 600 "$day/key.pem"
systemd-run --quiet --collect --unit=day-site --working-directory="$day/site" \
  python3 -m http.server 8750 --bind 127.0.0.1

# A person: their name, their home, and whether an agent of theirs is there.
person() {
  local name=$1 home=$2 agent=$3
  useradd -m -d "$home" -s /bin/bash -G day "$name"
  echo "$name:harbor" | chpasswd
  chmod 755 "$home"
  if [ "$agent" = agent ]; then
    install -d -o "$name" -g "$name" "$home/.local" "$home/.local/bin"
    install -o "$name" -g "$name" -m 755 "$day/look/day_agent.py" "$home/.local/bin/claude"
  fi
}

# Whether a person's own program may keep itself in a sandbox by bubblewrap, as
# what reads GTK's and GNOME's pictures does from Ubuntu 26.04 on.
sandboxes() {
  sudo -u nobody bwrap --unshare-all --die-with-parent --ro-bind / / \
    --dev /dev true 2>&1
}

# Signs $1 in on the seat, where there's one, and has them walk the part $2.
walks() {
  # They write where they may, and it's brought to <folder> as they end.
  local name=$1 part=$2 home uid folder=$day/out/$2 seat=()
  home=$(getent passwd "$name" | cut -d: -f6)
  uid=$(id -u "$name")
  install -d -m 777 "$folder"
  # The newest release is the first again.
  if [ "$part" != server-again ]; then cp "$day/first"/* "$day/site/"; fi
  chmod 666 "$day/site"/*
  if [ -c /dev/tty7 ]; then
    chvt 7 2> /dev/null || true
    seat=(-p TTYPath=/dev/tty7 -p TTYReset=yes -p TTYVHangup=yes -p StandardInput=tty-force -E XDG_SEAT=seat0 -E XDG_VTNR=7)
  fi
  say "$name walks $part"
  timeout 5400 systemd-run --quiet --collect --wait --unit="day-$part" \
    -p User="$name" -p PAMName=login "${seat[@]}" \
    -p StandardOutput="append:$folder/person.log" -p StandardError="append:$folder/person.log" \
    -p WorkingDirectory="$home" -p RuntimeMaxSec=5300 -p TimeoutStopSec=20 \
    -E HOME="$home" -E LANG=en_US.UTF-8 -E XDG_SESSION_TYPE=wayland -E XDG_SESSION_CLASS=user \
    -E XDG_CURRENT_DESKTOP=GNOME -E XDG_SESSION_DESKTOP=gnome \
    -E XDG_RUNTIME_DIR="/run/user/$uid" -E DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
    -E LIBGL_ALWAYS_SOFTWARE=1 -E RUDDR_RELEASES=http://127.0.0.1:8750 -E RUDDR_RELEASE_KEY="$day/key.pub" \
    -E DAY_FONTS="sudo $add $later" \
    /usr/bin/python3 "$day/look/day_look.py" "$part" "$folder" < /dev/null
  local ended=$?
  say "$part ended with $ended"
  # One stopped on its way has said nothing of the rest, and the last it drew
  # is where it was.
  if [ "$ended" != 0 ]; then
    local last
    last=$(find "$folder" -name '*.png' -printf "%T@ $part/%P\n" | sort -n | tail -n 1 | cut -d' ' -f2-)
    echo "- **failed** The part $part comes to its end. [${last:-it drew no picture}; it was stopped, by $ended]" >> "$folder/report.md"
  fi
  mkdir -p "$out/$part"
  cp -r "$folder/." "$out/$part/"
  chmod -R a+rX "$out/$part"
}

# What stands of $1's with nobody signed in.
stands() {
  local uid
  uid=$(id -u "$1")
  {
    echo "-- $2, $(date +%T)"
    loginctl list-sessions --no-legend
    loginctl show-user "$1" -p Linger -p State 2>&1
    ps -u "$1" -o pid,etimes,rss,args --sort=start_time | cut -c1-200
    sudo -u "$1" XDG_RUNTIME_DIR="/run/user/$uid" systemctl --user is-active ruddr-server.service
  } >> "$out/server/stands.txt" 2>&1
}

# Signs $1 out, and ends what they left, for the next person.
leaves() {
  loginctl terminate-user "$1" 2> /dev/null || true
  loginctl disable-linger "$1" 2> /dev/null || true
  systemctl stop "user@$(id -u "$1").service" 2> /dev/null || true
  sleep 3
}

{
  echo "== as the machine comes"
  sandboxes && echo "bubblewrap's sandbox holds"
  sysctl kernel.apparmor_restrict_unprivileged_userns
  ls -l /etc/apparmor.d/*bwrap* /usr/share/apparmor/extra-profiles/*bwrap*
  dpkg -S bwrap-userns-restrict
  dpkg -l | grep -i -E 'glycin|apparmor|gdk-pixbuf' | cut -c1-120
} > "$out/sandbox.txt" 2>&1
for part in $parts; do
  case $part in
    first)
      # Somebody new, with curl alone: no git, and no agent.
      person mia /home/mia none
      git=$(command -v git || true)
      [ -z "$git" ] || mv "$git" "$git.away"
      walks mia first
      [ -z "$git" ] || mv "$git.away" "$git"
      leaves mia
      ;;
    accent)
      person jose '/home/José Café' agent
      walks jose accent
      leaves jose
      ;;
    messages)
      person ana /home/ana agent
      walks ana messages
      leaves ana
      ;;
    window)
      person kai /home/kai agent
      walks kai window
      leaves kai
      ;;
    looks)
      person lou /home/lou agent
      walks lou looks
      leaves lou
      ;;
    drops)
      person ivy /home/ivy agent
      walks ivy drops
      leaves ivy
      ;;
    no-dialog)
      person noa /home/noa agent
      walks noa no-dialog
      leaves noa
      ;;
    server)
      person ivo /home/ivo agent
      walks ivo server
      stands ivo 'signed out'
      sleep 45
      stands ivo '45 s later'
      walks ivo server-again
      stands ivo 'once Ruddr was taken out, and signed out'
      leaves ivo
      ;;
    gone)
      person tess /home/tess agent
      walks tess gone
      leaves tess
      ;;
    start)
      person teo /home/teo agent
      walks teo start
      leaves teo
      ;;
    refused)
      person ned /home/ned agent
      walks ned refused
      leaves ned
      ;;
    one-*)
      person "uma${part#one-}" "/home/uma${part#one-}" agent
      walks "uma${part#one-}" "$part"
      leaves "uma${part#one-}"
      ;;
    closed)
      person bea /home/bea agent
      walks bea closed
      leaves bea
      ;;
    reader)
      person rio /home/rio agent
      walks rio reader
      leaves rio
      ;;
    keyring-locked | keyring-cancelled | keyring-none)
      person "${part#keyring-}" "/home/${part#keyring-}" agent
      walks "${part#keyring-}" "$part"
      leaves "${part#keyring-}"
      ;;
    *)
      mkdir -p "$out/$part"
      echo "- **failed** The part $part comes to its end. [there's no such part]" >> "$out/$part/report.md"
      ;;
  esac
done

{ dmesg | grep -i 'apparmor.*denied' | tail -n 60; } > "$out/apparmor.log" 2>&1 || true
if [ -f /root/environment.kept ]; then cp /root/environment.kept /etc/environment; fi
rm -f /etc/sudoers.d/day-look
{
  echo "# A day with Ruddr on $(. /etc/os-release && echo "$PRETTY_NAME"), $(gnome-shell --version)"
  echo
  # In the order they were walked.
  for part in $parts; do
    cat "$out/$part/report.md"
    if [ -f "$out/$part-again/report.md" ]; then cat "$out/$part-again/report.md"; fi
  done
  echo '- **over**'
} > "$out/report.md"
cat "$out/report.md"
# A fault is for the report to weigh, and never this run's to fail for.
exit 0
