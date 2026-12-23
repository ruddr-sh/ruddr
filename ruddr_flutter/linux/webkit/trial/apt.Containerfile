# A desktop of Ubuntu or Debian with GTK 3 and no WebKit (../try.sh). The
# first lines of apt.txt are what the app takes from it; the last three open
# it here.
ARG SYSTEM
FROM docker.io/library/${SYSTEM}
ENV DEBIAN_FRONTEND=noninteractive
COPY apt.txt /
RUN apt-get update -q && xargs apt-get install -yq \
  --no-install-recommends -o Acquire::Retries=5 < /apt.txt
RUN useradd -m me && mkdir -p /tmp/.X11-unix && chmod 1777 /tmp/.X11-unix
