# Sourced by Cursor's launch and hooks (S276; platform.md, What every
# machine needs: hooks need neither GNU's `date` nor `jq`): what they read
# of a JSON and the times they stamp, to the millisecond, go through
# `cursor/hook.mjs`, beside the server, on the Node Cursor's CLI carries,
# which its reader runs on too. The script that sources it sets `here`,
# its own folder, this one.

# Sets `node` to the Node beside Cursor's CLI <cli>, through its link, as
# its install links it (probed 2026-11-27): for the launch, which names it
# to the hooks; fails, `node` empty, where there's none.
#
#   cursor_node_beside <cli>
cursor_node_beside() {
  node=$(command -v "$1" 2>/dev/null) &&
    node=$(readlink -f "$node" 2>/dev/null) && node=${node%/*}/node &&
    [ -x "$node" ] && return 0
  node=
  return 1
}

# Sets `node` to Cursor's Node by its full path, never by PATH
# (platform.md, What every machine needs): the one its launch named,
# RUDDR_CURSOR_NODE; else, for an agent launched before its launch named
# one, the one beside the CLI the agent, RUDDR_CURSOR_PID, runs, as its
# command line names it in Linux's `/proc`: Cursor's CLI execs its Node on
# the `index.js` beside it. Its command line is what `/proc` gives anyone,
# as Cursor guards the rest of itself from its own user, its program
# among them (probed 2026-11-30). Fails, `node` empty, where there's none.
cursor_node() {
  [ -n "${node:-}" ] && [ -x "$node" ] && return 0
  node=${RUDDR_CURSOR_NODE:-}
  [ -n "$node" ] && [ -x "$node" ] && return 0
  node=$(tr '\0' '\n' 2>/dev/null <"/proc/${RUDDR_CURSOR_PID:-0}/cmdline" |
    sed -n 's|^\(/.*\)/index\.js$|\1/node|p' | sed -n 1p)
  [ -n "$node" ] && [ -x "$node" ] && return 0
  node=
  return 1
}

# Runs `cursor/hook.mjs` with its arguments on that Node; fails, running
# nothing, where there's none.
cursor_hook() {
  cursor_node || return 1
  "$node" --no-warnings "$here/../../cursor/hook.mjs" "$@"
}
