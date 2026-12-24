# A desktop of Arch with GTK 3 and no WebKit (../try.sh).
FROM docker.io/library/archlinux:base
RUN pacman -Syu --noconfirm \
  gtk3 libsecret mesa ttf-dejavu bubblewrap xdg-dbus-proxy \
  xorg-server-xvfb xdotool openssl procps-ng
RUN useradd -m me && mkdir -p /tmp/.X11-unix && chmod 1777 /tmp/.X11-unix
