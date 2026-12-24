#!/bin/sh
# Starts hc's core, the one hc names for its session, with hc's own
# `hc server start`, in your login shell with a clean environment (S232;
# docs/features/startup.md, The server starts hc's default core; SPEC §7.1).
# The install runs it when nothing answers on hc's socket, and so does the
# server at its start, and on your click at the foot.
#
#   start-core.sh [--without-unit] <hc> [<login shell>] [<session>]
#   start-core.sh --where [<login shell>] [<session>]
#   start-core.sh --update <version> <hc> [<login shell>] [<session>]
#
# <hc> is the hc to run, by its full path; <login shell> yours, sh when it's
# empty; <session> the HC_SESSION its core is named by, none for hc's
# default, the official one your hc and herdr use. Your home, your name, a
# bare PATH, the folders hc keeps its socket in, the runtime folder and,
# where none is set, as on macOS, the state folder, and the session when
# one is named go in, and your profile adds the rest: nothing else of the
# caller's, which may be the server's or an agent's, reaches the core, whose
# agents would inherit it (SPEC §15). On a core that runs, hc's start leaves
# it as it is.
#
# On Linux, hc gives its core a unit of its own where your systemd user
# manager answers, so it outlives whatever started it. Where none answers,
# the core would end with its starter: started by the server, the server's
# next restart, which every install makes, would end every agent. So with
# none it starts nothing, says why and exits 3. --without-unit starts it
# anyway, for a test's scratch core, which no user manager serves: the
# server and the install never pass it. On macOS, as uname names it, hc
# gives its core a launchd job of its own (S277), with no manager to ask.
#
# --where starts nothing: it prints where hc's start would put the core's
# socket, the variables hc reads it by as your login shell leaves them,
# one `ruddr-hc:<name>=<value>` line each, empty for one unset. Your profile
# may name those folders itself, so the server and the install's check ask
# here for the socket they reach the core on (S277).
#
# --update <version> runs hc's own update to that release,
# `hc update --version <version>`, in the same clean login shell (S602).
# hc swaps itself for the release and asks the core that runs to restart:
# that core hands its terminals over and stops, and the update itself
# starts the new one, as a start does, which adopts them. The update to
# 0.1.19 or later takes the updater's environment once (hc's CHANGELOG,
# 0.1.19), so the core it starts takes none of the caller's, as a start
# takes none. No user manager is asked here, so with none answering that
# core lands in the caller's own unit, as a start would (S603 asks).
set -eu

usage() {
  printf '%s\n' "usage: start-core.sh [--without-unit] <hc> [<login shell>] [<session>]" \
    "       start-core.sh --where [<login shell>] [<session>]" \
    "       start-core.sh --update <version> <hc> [<login shell>] [<session>]" >&2
  exit 2
}
anyway=""
where=""
update=""
while :; do
  case ${1:-} in
    --without-unit) anyway=1 ;;
    --where) where=1 ;;
    --update)
      [ $# -ge 2 ] && [ -n "$2" ] || usage
      update=$2
      shift
      ;;
    *) break ;;
  esac
  shift
done
[ -z "$update" ] || [ -z "$where$anyway" ] || usage
if [ -n "$where" ]; then
  [ $# -le 2 ] || usage
  hc=""
  login_shell=${1:-}
  session=${2:-}
else
  if [ $# -lt 1 ] || [ $# -gt 3 ] || [ -z "$1" ]; then usage; fi
  hc=$1
  login_shell=${2:-}
  session=${3:-}
fi
[ -n "$login_shell" ] || login_shell=/bin/sh
user=$(id -un)
# The state folder decides hc's socket only where no runtime folder is set.
state=""
[ -n "${XDG_RUNTIME_DIR:-}" ] || state=${XDG_STATE_HOME:-}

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
    ${state:+"XDG_STATE_HOME=$state"} \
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

if [ -n "$where" ]; then
  in_your_shell --exec /bin/sh -c '
    printf "ruddr-hc:HC_SOCKET=%s\n" "${HC_SOCKET:-}"
    printf "ruddr-hc:HC_SESSION=%s\n" "${HC_SESSION:-}"
    printf "ruddr-hc:XDG_RUNTIME_DIR=%s\n" "${XDG_RUNTIME_DIR:-}"
    printf "ruddr-hc:XDG_STATE_HOME=%s\n" "${XDG_STATE_HOME:-}"'
fi

if [ -n "$update" ]; then
  in_your_shell --exec "$hc" update --version "$update"
fi

if [ -z "$anyway" ] && [ "$(uname -s)" != Darwin ] && ! manager_answers; then
  printf '%s\n' "start-core.sh: no systemd user manager answers here, so hc can't give its core a unit of its own, and the core would end with whatever started it: nothing started" >&2
  exit 3
fi

# hc's start in this script's place: the server's limit, which ends this
# script, ends hc's start itself, so none goes on after the server said it
# failed, nor beside its next try.
in_your_shell --exec "$hc" server start
