# Sourced by the hooks that call the agents' CLI (S268): its full path, as
# the launch gives it in RUDDR_CLI (S267); else `ruddr` where PATH finds
# it, as for an agent launched before that; else where the install puts
# it, for one of those whose PATH holds none, so its status line and its
# questions go on through the update.
ruddr_cli() {
  if [ -n "${RUDDR_CLI:-}" ]; then
    printf '%s\n' "$RUDDR_CLI"
  elif command -v ruddr >/dev/null 2>&1; then
    printf 'ruddr\n'
  else
    printf '%s\n' "${HOME:-}/.local/bin/ruddr"
  fi
}
