#!/bin/sh
# Builds the server for production and runs it as the systemd user service
# ruddr-server (SPEC §16): the API on 127.0.0.1, at the first free port from
# 8740 to 8742, its migrations applied at each start, restarted when it fails.
#
#   ruddr_server/tool/install_service.sh
#
# The owner runs it, or the coordinator with the owner's OK: an agent never
# does (AGENTS.md). Run it again after an update; tool/remove_service.sh
# undoes it.
#
# The service runs from its own folder, $XDG_DATA_HOME/ruddr (by default
# ~/.local/share/ruddr), so the database there, ruddr.db, outlives a clean
# checkout and every reinstall. Beside it are the built server, bundle/, and
# copies of config/ (production.yaml; models.yaml, the models a chat's card
# lists; with changes.json, the build and its changes, baked from the
# checkout's git), migrations/ and hooks/. An install
# stages all four in build.new/ first; only once they're all there does it
# stop the service, swap them in and start it, so the service never runs a
# half-new set, and a failed build or copy leaves the installed one as it was.
# It runs with the environment systemd gives it, never a shell's, so it starts
# no core and passes no session's variables to its agents (SPEC §9.1). The
# server finds its folder itself, as XDG's (S137; lib/src/machine/
# this_machine.dart): when this shell sets XDG_DATA_HOME, which systemd
# doesn't, the unit names it, so the two find the same folder.
#
# The roles, roles/*.md, are yours to change (SPEC §19): an install copies the
# checkout's into the service's roles/ only when one of that name is missing,
# and never overwrites one; tool/remove_service.sh leaves them with the
# database. The team's workflow, team.yaml (S79), goes the same way: the
# checkout's is copied in only when the service has none.
#
# The agents' CLI, ruddr (SPEC §20), is built from ruddr_client beside this
# folder, staged with the rest, and put on PATH as ~/.local/bin/ruddr, the one
# file the install writes there; tool/remove_service.sh removes it.
#
# Before the rename to Ruddr (2026-11-08) the service was command-server, run
# from $XDG_DATA_HOME/command with its database, command.db. The first install
# after it stops that service with this one, and while both are stopped moves
# its database here as ruddr.db, with its write-ahead log, and its roles/.
# Its folder's hooks/ becomes a link to these hooks, for the agents it
# launched, which still run them from there. Then its unit goes, so the two
# never start together on 8740. A failure before that puts everything back
# and starts what was running. An install cut short is taken up by the next
# one, which first puts back what the cut one set aside. The server renames
# the database's migrations record itself (lib/src/former_migrations.dart).
#
# SYSTEMCTL and DART name other commands to run, for tests.
set -eu

source_dir=$(cd "$(dirname "$0")/.." && pwd)
client_dir=$(dirname "$source_dir")/ruddr_client
cli=ruddr
bin_home=$HOME/.local/bin
data_home=${XDG_DATA_HOME:-$HOME/.local/share}
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
service_dir=$data_home/ruddr
stage=$service_dir/build.new
old=$service_dir/build.old
parts="bundle config migrations hooks"
unit_dir=$config_home/systemd/user
unit=ruddr-server.service
former_dir=$data_home/command
former_unit=command-server.service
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
# percent-encoded, so it holds no spaces or quotes. An Environment value in
# double quotes takes a backslash and a quote escaped too.
unit_path() { printf '%s' "$1" | sed 's/%/%%/g'; }
unit_quoted() { printf '%s' "$1" | sed -e 's/%/%%/g' -e 's/\\/\\\\/g' -e 's/"/\\"/g'; }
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

[ -d "$client_dir" ] ||
  fail "there's no ruddr_client beside ruddr_server to build $cli from"
mkdir -p "$service_dir" "$unit_dir"

# The former service's folder, while it is one: not a link to another.
former() { [ -d "$former_dir" ] && [ ! -L "$former_dir" ]; }

# An install cut short (killed, or the machine down) may have set parts of the
# service, or the former folder's hooks/, aside without putting what replaces
# them in place. Before anything else, put back what is missing, so the hooks
# the agents run, from either folder, are there whatever this install does;
# what was set aside goes only once it is replaced.
if [ -d "$old" ]; then
  for part in $parts; do
    if [ ! -e "$service_dir/$part" ] && [ ! -L "$service_dir/$part" ] &&
      [ -e "$old/$part" ]; then
      mv "$old/$part" "$service_dir/$part"
    fi
  done
fi
if former && [ ! -e "$former_dir/hooks" ] && [ ! -L "$former_dir/hooks" ] &&
  [ -d "$former_dir/hooks.old" ]; then
  mv "$former_dir/hooks.old" "$former_dir/hooks"
fi
if former && [ -L "$former_dir/hooks.new" ]; then
  rm -f "$former_dir/hooks.new"
fi
# Until command.db itself moves, after its journal, log and index, the
# database is the former folder's: those of them an install cut short moved
# here go back beside it, unless it has its own again.
if former && [ -e "$former_dir/command.db" ] &&
  [ ! -e "$service_dir/ruddr.db" ]; then
  for suffix in -journal -wal -shm; do
    if [ -e "$service_dir/ruddr.db$suffix" ] &&
      [ ! -e "$former_dir/command.db$suffix" ]; then
      mv "$service_dir/ruddr.db$suffix" "$former_dir/command.db$suffix"
    fi
  done
fi
rm -rf "$stage" "$old"

printf '%s\n' "Building the server into $stage"
(cd "$source_dir" && "$dart" build cli --target bin/main.dart \
  --output "$stage") || fail "the build failed"
[ -x "$stage/bundle/bin/main" ] || fail "the build made no bundle/bin/main"
mkdir "$stage/config" "$stage/migrations" "$stage/hooks" ||
  fail "build.new/ already held config/, migrations/ or hooks/"
cp -p "$source_dir/config/production.yaml" "$stage/config/" ||
  fail "copying config/production.yaml failed"
cp -p "$source_dir/config/models.yaml" "$stage/config/" ||
  fail "copying config/models.yaml failed"
# The server's build and its changes (S90), baked from the checkout's own git
# at the commit it installs, into config/changes.json: the commit, and the
# entries of changelog.d that landed with the server or the client, as
# tool/changelog.dart bake --for server gives them. Nothing is fetched. A
# checkout that isn't a repository of its own bakes none: its server answers
# with no build and no changes.
repo_dir=$(dirname "$source_dir")
if build=$(GIT_CEILING_DIRECTORIES=$(dirname "$repo_dir") \
  git -C "$repo_dir" rev-parse --verify --quiet HEAD 2>/dev/null); then
  printf '%s\n' "Baking the server's changes at $build"
  (cd "$repo_dir" && "$dart" run tool/changelog.dart bake --for server \
    --out "$stage/changes.part") || fail "baking the server's changes failed"
  {
    printf '{"build": "%s", "changes": ' "$build" &&
      cat "$stage/changes.part" && printf '}\n'
  } > "$stage/config/changes.json" || fail "writing config/changes.json failed"
  rm -f "$stage/changes.part"
fi
cp -Rp "$source_dir/migrations/." "$stage/migrations/" ||
  fail "copying migrations/ failed"
cp -Rp "$source_dir/hooks/." "$stage/hooks/" || fail "copying hooks/ failed"
printf '%s\n' "Building the agents' CLI, $cli, into $stage"
(cd "$client_dir" && "$dart" compile exe "bin/$cli.dart" -o "$stage/$cli") ||
  fail "building $cli failed"
[ -x "$stage/$cli" ] || fail "the build made no $cli"

# The Dart that built the server runs a review's Dart language server (S116):
# systemd's PATH holds no SDK's, so the unit names it as RUDDR_DART, as this
# shell finds it, a link such as fvm's default followed at each start.
dart_path=$(command -v "$dart") || fail "there's no $dart to name in the unit"

# The data folder as this shell has it, for the server to find the same one:
# a line of the unit, or none.
data_env=""
if [ -n "${XDG_DATA_HOME:-}" ]; then
  data_env="Environment=\"XDG_DATA_HOME=$(unit_quoted "$XDG_DATA_HOME")\"
"
fi

cat > "$unit_dir/$unit.new" <<UNIT || fail "writing $unit_dir/$unit failed"
# Written by ruddr_server/tool/install_service.sh; tool/remove_service.sh
# removes it.
[Unit]
Description=The app's server, on 127.0.0.1
Documentation=$(doc_url "$source_dir/README.md")

[Service]
Type=simple
WorkingDirectory=$(unit_path "$service_dir")
ExecStart="$(unit_path "$service_dir/bundle/bin/main")" --mode production --apply-migrations
Environment="RUDDR_DART=$(unit_quoted "$dart_path")"
${data_env}Restart=on-failure
RestartSec=2

[Install]
WantedBy=default.target
UNIT

# Everything is staged: stop the service, and the one from before the rename,
# whichever are installed, and swap.
stopped=""
for installed in "$unit" "$former_unit"; do
  [ -e "$unit_dir/$installed" ] || continue
  if ! "$systemctl" --user stop "$installed"; then
    for again in $stopped; do "$systemctl" --user restart "$again"; done
    fail "stopping $installed failed"
  fi
  stopped="$stopped $installed"
done

moved_db=""
moved_roles=""
relinked=""
swap() {
  # The database moves last, after its journal, write-ahead log and index:
  # until it does, the next install moves the rest of them. A failure moves
  # it back first.
  if former && [ -e "$former_dir/command.db" ] &&
    [ ! -e "$service_dir/ruddr.db" ]; then
    for suffix in -journal -wal -shm ""; do
      [ -e "$former_dir/command.db$suffix" ] || continue
      mv "$former_dir/command.db$suffix" "$service_dir/ruddr.db$suffix" ||
        return 1
      moved_db="x$suffix $moved_db"
    done
  fi
  if former && [ -e "$former_dir/roles" ] && [ ! -e "$service_dir/roles" ]; then
    mv "$former_dir/roles" "$service_dir/roles" || return 1
    moved_roles=1
  fi
  mkdir "$old" || return 1
  for part in $parts; do
    if [ -e "$service_dir/$part" ]; then
      mv "$service_dir/$part" "$old/$part" || return 1
    fi
    mv "$stage/$part" "$service_dir/$part" || return 1
  done
  if former && [ -d "$former_dir/hooks" ] && [ ! -L "$former_dir/hooks" ]; then
    ln -s "$service_dir/hooks" "$former_dir/hooks.new" || return 1
    mv "$former_dir/hooks" "$former_dir/hooks.old" || return 1
    relinked=1
    mv "$former_dir/hooks.new" "$former_dir/hooks" || return 1
  fi
}
if ! swap; then
  if [ -n "$relinked" ]; then
    rm -f "$former_dir/hooks" && mv "$former_dir/hooks.old" "$former_dir/hooks"
  fi
  rm -f "$former_dir/hooks.new"
  for part in $parts; do
    if [ -e "$old/$part" ]; then
      rm -rf "$service_dir/$part" && mv "$old/$part" "$service_dir/$part"
    fi
  done
  if [ -n "$moved_roles" ]; then mv "$service_dir/roles" "$former_dir/roles"; fi
  for moved in $moved_db; do
    suffix=${moved#x}
    mv "$service_dir/ruddr.db$suffix" "$former_dir/command.db$suffix"
  done
  rm -rf "$stage" "$old" "$unit_dir/$unit.new"
  for again in $stopped; do "$systemctl" --user restart "$again"; done
  echo "install_service.sh: swapping the new server in failed; the service is as it was." >&2
  exit 1
fi
mv "$unit_dir/$unit.new" "$unit_dir/$unit"

# The agents' CLI on PATH, whole or not at all, beside nothing else there.
install_cli() {
  mkdir -p "$bin_home" && cp -p "$stage/$cli" "$bin_home/.$cli.new" &&
    mv "$bin_home/.$cli.new" "$bin_home/$cli"
}
if ! install_cli; then
  rm -f "$bin_home/.$cli.new"
  printf '%s\n' "install_service.sh: putting $cli in $bin_home failed; the server runs, but its agents can't call it. Run the install again." >&2
fi
rm -rf "$old" "$stage"

# The checkout's roles that the service hasn't one of: yours stay as they are.
# Each goes in whole or not at all: copied beside under a name the server
# doesn't read, then moved into place, so a failed copy leaves no part of it.
copy_roles() {
  for role in "$source_dir"/roles/*.md; do
    [ -e "$role" ] || continue
    target=$service_dir/roles/${role##*/}
    part=$service_dir/roles/.${role##*/}.part
    if [ ! -e "$target" ] && [ ! -L "$target" ]; then
      if ! { mkdir -p "$service_dir/roles" && cp -p "$role" "$part" &&
        mv -n "$part" "$target"; }; then
        rm -f "$part"
        return 1
      fi
      # Left only when one of yours took that name meanwhile: it stays.
      rm -f "$part"
    fi
  done
}
copy_roles ||
  printf '%s\n' "install_service.sh: copying the roles into $service_dir/roles failed; the server runs without the missing ones. Run the install again to copy them." >&2

# The checkout's team.yaml, the team's workflow (S79), when the service has
# none: yours stays as it is. Whole or not at all, as a role.
copy_team() {
  [ -e "$source_dir/team.yaml" ] || return 0
  target=$service_dir/team.yaml
  part=$service_dir/.team.yaml.part
  if [ ! -e "$target" ] && [ ! -L "$target" ]; then
    if ! { cp -p "$source_dir/team.yaml" "$part" && mv -n "$part" "$target"; }; then
      rm -f "$part"
      return 1
    fi
    rm -f "$part"
  fi
}
copy_team ||
  printf '%s\n' "install_service.sh: copying team.yaml into $service_dir failed; the server runs on its fallback workflow. Run the install again to copy it." >&2

# What is left of the service from before the rename: its unit goes, and of
# its folder, the build it ran and the hooks/ the link replaced.
if [ -e "$unit_dir/$former_unit" ]; then
  "$systemctl" --user disable "$former_unit"
  rm -f "$unit_dir/$former_unit"
fi
if former; then
  for part in bundle config migrations hooks.old build.new build.old; do
    rm -rf "${former_dir:?}/$part"
  done
fi

"$systemctl" --user daemon-reload
"$systemctl" --user enable "$unit"
"$systemctl" --user restart "$unit"
printf '%s\n' "ruddr-server runs; its database is $service_dir/ruddr.db"
if [ -n "$moved_db" ]; then
  printf '%s\n' "It is $former_dir/command.db, from before the rename, moved here."
elif former && [ -e "$former_dir/command.db" ]; then
  printf '%s\n' "$former_dir/command.db, from before the rename, stays there: this service already had its own."
fi
