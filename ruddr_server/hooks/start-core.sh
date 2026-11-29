#!/bin/sh
# Starts hc's core, the one hc names for its session, with hc's own
# `hc server start`, in your login shell with a clean environment (S232;
# docs/features/startup.md, The server starts hc's default core; SPEC §7.1).
# The install runs it when nothing answers on hc's socket, and so does the
# server at its start, and on your click at the foot.
#
#   start-core.sh [--without-unit] <hc> [<login shell>] [<session>]
#
# <hc> is the hc to run, by its full path; <login shell> yours, sh when it's
# empty; <session> the HC_SESSION its core is named by, none for hc's
# default, the official one your hc and herdr use. Your home, your name, a
# bare PATH, the runtime folder hc keeps its socket in, and the session when
# one is named go in, and your profile adds the rest: nothing of the
# caller's, which may be the server's or an agent's, reaches the core, whose
# agents would inherit it (SPEC §15). On a core that runs, hc's start leaves
# it as it is.
#
# hc gives its core a unit of its own where your systemd user manager
# answers, so it outlives whatever started it. Where none answers, the core
# would end with its starter: started by the server, the server's next
# restart, which every install makes, would end every agent. So with none it
# starts nothing, says why and exits 3. --without-unit starts it anyway, for
# a test's scratch core, which no user manager serves: the server and the
# install never pass it.
set -eu

anyway=""
if [ "${1:-}" = --without-unit ]; then
  anyway=1
  shift
fi
if [ $# -lt 1 ] || [ $# -gt 3 ] || [ -z "$1" ]; then
  printf '%s\n' "usage: start-core.sh [--without-unit] <hc> [<login shell>] [<session>]" >&2
  exit 2
fi
hc=$1
login_shell=${2:-}
session=${3:-}
[ -n "$login_shell" ] || login_shell=/bin/sh
user=$(id -un)

# Runs "$@" in your login shell with a clean environment, as hc's start runs
# below: what your profile sets is what it sees, and nothing else. With
# --exec first, it runs in this script's place, on its pid.
in_your_shell() {
  run=
  if [ "$1" = --exec ]; then
    run=exec
    shift
  fi
  case $login_shell in
    *fish) set -- -l -c 'exec $argv' "$@" ;;
    *) set -- -l -c 'exec "$@"' sh "$@" ;;
  esac
  $run env -i HOME="$HOME" USER="$user" LOGNAME="$user" PATH=/usr/bin:/bin \
    ${XDG_RUNTIME_DIR:+"XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR"} \
    ${session:+"HC_SESSION=$session"} \
    "$login_shell" "$@"
}

# Whether your systemd user manager answers on its bus, asked with busctl as
# hc asks it, where hc runs: in your login shell, with the clean environment
# its start gets, so the answer is the one hc meets.
manager_answers() {
  in_your_shell busctl --user --timeout=1 get-property \
    org.freedesktop.systemd1 /org/freedesktop/systemd1 \
    org.freedesktop.systemd1.Manager Version > /dev/null 2>&1
}

if [ -z "$anyway" ] && ! manager_answers; then
  printf '%s\n' "start-core.sh: no systemd user manager answers here, so hc can't give its core a unit of its own, and the core would end with whatever started it: nothing started" >&2
  exit 3
fi

# hc's start in this script's place: the server's limit, which ends this
# script, ends hc's start itself, so none goes on after the server said it
# failed, nor beside its next try.
in_your_shell --exec "$hc" server start
