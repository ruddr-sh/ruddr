#!/bin/sh
# Builds the server for production and runs it as the systemd user service
# command-server (SPEC §16): the API on 127.0.0.1:8740, its migrations applied
# at each start, restarted when it fails.
#
#   command_server/tool/install_service.sh
#
# The owner runs it, or the coordinator with the owner's OK: an agent never
# does (AGENTS.md). Run it again after an update; tool/remove_service.sh
# undoes it.
#
# The service runs from its own folder, $XDG_DATA_HOME/command (by default
# ~/.local/share/command), so the database there, command.db, outlives a clean
# checkout and every reinstall. Beside it are the built server, bundle/, and
# copies of config/production.yaml, migrations/ and hooks/. An install stages
# all four in build.new/ first; only once they're all there does it stop the
# service, swap them in and start it, so the service never runs a half-new
# set, and a failed build or copy leaves the installed one as it was. It runs
# with the environment systemd gives it, never a shell's, so it starts no core
# and passes no session's variables to its agents (SPEC §9.1).
#
# SYSTEMCTL and DART name other commands to run, for tests.
set -eu

source_dir=$(cd "$(dirname "$0")/.." && pwd)
data_home=${XDG_DATA_HOME:-$HOME/.local/share}
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
service_dir=$data_home/command
stage=$service_dir/build.new
old=$service_dir/build.old
parts="bundle config migrations hooks"
unit_dir=$config_home/systemd/user
unit=command-server.service
systemctl=${SYSTEMCTL:-systemctl}
dart=${DART:-dart}

# systemd refuses quotes, backslashes and control characters in the path of
# the program it runs (ExecStart), so such a folder can't hold the service.
refuse() {
  printf '%s\n' "install_service.sh: the service's folder, $service_dir, holds $1, which systemd refuses in the path of the program it runs; nothing changed. Set XDG_DATA_HOME to a folder without one." >&2
  exit 1
}
case "$service_dir" in *[[:cntrl:]]*) refuse 'a control character' ;; esac
case "$service_dir" in *'"'*) refuse 'a double quote (")' ;; esac
case "$service_dir" in *"'"*) refuse "a single quote (')" ;; esac
case "$service_dir" in *'\'*) refuse 'a backslash (\)' ;; esac

# Gives up before the swap: drops what was staged, leaves the rest.
fail() {
  rm -rf "$stage" "$unit_dir/$unit.new"
  printf 'install_service.sh: %s; the service is as it was.\n' "$1" >&2
  exit 1
}

# A unit file takes % as a specifier, in WorkingDirectory and in ExecStart,
# whose program path is a word in double quotes; a Documentation URL is
# percent-encoded, so it holds no spaces or quotes.
unit_path() { printf '%s' "$1" | sed 's/%/%%/g'; }
doc_url() {
  printf 'file://'
  printf '%s' "$1" | od -An -v -tx1 | tr -s ' \n' '\n\n' | while read -r byte
  do
    [ -n "$byte" ] || continue
    case $byte in
      2[d-f] | 3[0-9] | 4[1-9a-f] | 5[0-9a] | 5f | 6[1-9a-f] | 7[0-9a] | 7e)
        printf "\\$(printf '%03o' "0x$byte")" ;;
      *) printf '%%%%%s' "$(printf '%s' "$byte" | tr a-f A-F)" ;;
    esac
  done
}

mkdir -p "$service_dir" "$unit_dir"
rm -rf "$stage" "$old"

printf '%s\n' "Building the server into $stage"
(cd "$source_dir" && "$dart" build cli --target bin/main.dart \
  --output "$stage") || fail "the build failed"
[ -x "$stage/bundle/bin/main" ] || fail "the build made no bundle/bin/main"
mkdir "$stage/config" "$stage/migrations" "$stage/hooks" ||
  fail "build.new/ already held config/, migrations/ or hooks/"
cp -p "$source_dir/config/production.yaml" "$stage/config/" ||
  fail "copying config/production.yaml failed"
cp -Rp "$source_dir/migrations/." "$stage/migrations/" ||
  fail "copying migrations/ failed"
cp -Rp "$source_dir/hooks/." "$stage/hooks/" || fail "copying hooks/ failed"

cat > "$unit_dir/$unit.new" <<UNIT || fail "writing $unit_dir/$unit failed"
# Written by command_server/tool/install_service.sh; tool/remove_service.sh
# removes it.
[Unit]
Description=The app's server, on 127.0.0.1:8740
Documentation=$(doc_url "$source_dir/README.md")

[Service]
Type=simple
WorkingDirectory=$(unit_path "$service_dir")
ExecStart="$(unit_path "$service_dir/bundle/bin/main")" --mode production --apply-migrations
Restart=on-failure
RestartSec=2

[Install]
WantedBy=default.target
UNIT

# Everything is staged: stop the service, if it's installed, and swap.
if [ -e "$unit_dir/$unit" ]; then
  "$systemctl" --user stop "$unit" || fail "stopping $unit failed"
fi
swap() {
  mkdir "$old" || return 1
  for part in $parts; do
    if [ -e "$service_dir/$part" ]; then
      mv "$service_dir/$part" "$old/$part" || return 1
    fi
    mv "$stage/$part" "$service_dir/$part" || return 1
  done
}
if ! swap; then
  for part in $parts; do
    if [ -e "$old/$part" ]; then
      rm -rf "$service_dir/$part" && mv "$old/$part" "$service_dir/$part"
    fi
  done
  rm -rf "$stage" "$old" "$unit_dir/$unit.new"
  if [ -e "$unit_dir/$unit" ]; then "$systemctl" --user restart "$unit"; fi
  echo "install_service.sh: swapping the new server in failed; the service is as it was." >&2
  exit 1
fi
mv "$unit_dir/$unit.new" "$unit_dir/$unit"
rm -rf "$old" "$stage"

"$systemctl" --user daemon-reload
"$systemctl" --user enable "$unit"
"$systemctl" --user restart "$unit"
printf '%s\n' "command-server runs; its database is $service_dir/command.db"
