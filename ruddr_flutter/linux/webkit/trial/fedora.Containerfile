# A desktop of Fedora with GTK 3 and no WebKit (../try.sh).
FROM registry.fedoraproject.org/fedora:45
RUN dnf install -y --setopt=install_weak_deps=False \
  gtk3 libsecret mesa-libEGL mesa-libGLES mesa-dri-drivers \
  libwayland-server dejavu-sans-fonts bubblewrap xdg-dbus-proxy \
  dbus-daemon xorg-x11-server-Xvfb xdotool openssl \
  procps-ng
RUN useradd -m me && mkdir -p /tmp/.X11-unix && chmod 1777 /tmp/.X11-unix
