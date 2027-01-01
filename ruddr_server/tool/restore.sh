#!/bin/sh
# Puts one of Ruddr's backups in place (S176): the database and the folders
# the server backs up every hour (lib/src/backups/backups.dart), as the
# backup holds them, into the data folder it's in, where install.sh left it
# beside uninstall.sh, whatever the shell that runs it holds. What it
# replaces is set aside first, in before-restore-<UTC time>/ in the data
# folder, and stays there for you to remove: the database with its -wal and
# -shm, each folder and file the backup holds, and the marks' key, which no
# backup holds (S819). The service is stopped for the swap and started again
# the way an install starts it. No agent runs it, as no `ruddr` call does.
#
# The backup is copied to the data folder's disk, checked and unpacked, with
# the files it keeps in kept/ beside it (S841), before anything changes: one
# that can't be read whole, or holds no ruddr.db, changes nothing. A swap that
# fails puts back what it set aside, each move it made undone, and starts
# the server it stopped.
#
# An update cut short is taken up first (S814), as the service's next start
# would, which would put the data it kept over the backup's; and so is a way
# back to the version before (S862).
#
# The copy of the database that an update keeps, ruddr.db.before-update
# beside it (S814), goes in place the same way, given in a backup's stead: the
# database alone, as the version that runs then brings it to its own.
#
# SYSTEMCTL names another command to run, for tests.
set -eu

help() {
  cat <<'HELP'
usage: restore.sh <backup>.tar.gz | ruddr.db.before-update

Puts the backup, or your data's copy from before the last update, in place in
the data folder restore.sh is in: what it replaces is set aside in
before-restore-<UTC time>/ there, and the service starts again on it.

The folder kept/ beside the backup goes with it: it holds the files the
backups keep once, and a backup can't be put back without them. To copy a
backup aside, copy the whole folder it's in, kept/ with it.

Around it, for your agents:
  1. Before it, Pause all in the app, so no agent works on what it replaces.
  2. After it, resume your agents: each resume gives its agent a token the
     restored data knows, as one launched or resumed since the backup
     carries a token it doesn't.
  3. Bring in the sessions newer than the backup: their chats aren't in it.
HELP
}

case ${1:-} in
  -h | --help)
    help
    exit 0
    ;;
esac
if [ $# -ne 1 ] || [ -z "$1" ]; then
  help >&2
  exit 2
fi
case $1 in
  /*) backup=$1 ;;
  *) backup=$(pwd)/$1 ;;
esac
# The data folder is the one it's in, as install.sh put it there.
service_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P)
unit=ruddr-server.service
systemctl=${SYSTEMCTL:-systemctl}
unpacked=$service_dir/restore.new
aside=$service_dir/before-restore-$(date -u +%Y-%m-%dT%H%M%SZ)
database="ruddr.db ruddr.db-wal ruddr.db-shm ruddr.db-journal"
# What the server marks what your devices hold with (MarkMaker.keyAt): it
# makes another, so that no mark it gave since the backup says anything of
# the backup's older data.
marks=marks.key

# Gives up before anything changed: drops what it unpacked.
fail() {
  rm -rf "$unpacked"
  printf 'restore.sh: %s; nothing changed.\n' "$1" >&2
  exit 1
}

[ -f "$backup" ] || fail "there's no backup at $backup"
[ -x "$service_dir/bundle/bin/main" ] ||
  fail "$service_dir holds no installed server: run the restore.sh install.sh left in the data folder"
[ ! -e "$aside" ] || fail "$aside is there already; run it again in a second"
rm -rf "$unpacked"
mkdir "$unpacked" || fail "making $unpacked failed"

size_of() {
  ls -dnL "$1" | awk 'NR == 1 { print $5 }'
}

copy_failed() {
  fail "copying $backup to $service_dir failed ($1), so check that its disk answers and that yours has room for it, then run it again"
}

if [ "${backup##*/}" = ruddr.db.before-update ]; then
  # The copy an update keeps is the database itself (S862).
  cp -p "$backup" "$unpacked/ruddr.db" || fail "copying $backup failed"
else
  # The backup's copy, read in pieces of 28 KB. WSL reaches Windows' disk over
  # 9p, which takes one stretch of memory for each read: Linux keeps trying for
  # one of up to 32 KB, the read's header in it, and gives up on a larger one
  # when none is free, as gzip's own reads did, with "Cannot allocate memory"
  # (S817).
  copy=$unpacked/.backup.tar.gz
  # Its size as it's asked for: the hourly backup may drop it once it's copied.
  size=$(size_of "$backup" 2> /dev/null)
  [ -n "$size" ] || copy_failed "it can't be found any more"
  if ! said=$(dd if="$backup" of="$copy" bs=28672 2>&1); then
    # The system's words for it end dd's own line.
    copy_failed "$(printf '%s\n' "$said" | awk '/^dd: / { sub(/.*: /, ""); print; exit }')"
  fi
  copied=$(size_of "$copy")
  [ "$copied" = "$size" ] ||
    copy_failed "the copy holds $copied bytes of its $size"
  # gzip holds the digest of what it packed, and checks it here.
  gzip -t "$copy" 2> /dev/null ||
    fail "$backup is damaged and can't be read whole, so run it again with another backup"
  tar -xzf "$copy" -C "$unpacked" || fail "unpacking $backup failed"
  rm -f "$copy"
  # What it names of the files the backups keep once, in kept/ beside them
  # (S841), read back whole and put where it had them. Its database has another
  # name there, so that a restore.sh from before that refuses it. One with no
  # such files holds everything itself.
  if [ -f "$unpacked/.kept" ]; then
    server=$service_dir/bundle/bin/main
    # A server from before that would take the argument for none, and serve. What
    # it takes is read in its code: in the program itself, or since Dart 3.14
    # (A379) beside it, in bundle/lib/, by the program's name.
    grep -qsF -e --put-kept "$server" \
      "$service_dir/bundle/lib/libdartaotmain".* ||
      fail "the server installed here is older than $backup and can't read what it keeps in kept/, so update Ruddr, then run it again"
    why=$("$server" --put-kept "$unpacked" "$(dirname -- "$backup")") ||
      fail "unpacking $backup failed: $why"
    mv "$unpacked/ruddr.needs-kept.db" "$unpacked/ruddr.db" ||
      fail "unpacking $backup failed"
    rm -f "$unpacked/.kept"
  fi
fi
[ -f "$unpacked/ruddr.db" ] ||
  fail "$backup is no backup of Ruddr's: it holds no ruddr.db"
mkdir "$aside" || fail "making $aside failed"

# The service, as systemd's user manager knows it, wherever its unit file
# is. One it doesn't know is no service only once the manager answers:
# without its bus, as in a shell with no XDG_RUNTIME_DIR, nothing is
# swapped under a server that may run.
stopped=""
if "$systemctl" --user cat "$unit" > /dev/null 2>&1; then
  if ! "$systemctl" --user stop "$unit"; then
    rmdir "$aside"
    fail "stopping $unit failed"
  fi
  stopped=1
elif command -v "$systemctl" > /dev/null 2>&1 &&
  ! "$systemctl" --user show-environment > /dev/null 2>&1; then
  rmdir "$aside"
  fail "systemd's user manager doesn't answer here, so $unit can't be stopped: run it from your own login, where systemctl --user works"
fi
if { [ -d "$service_dir/build.old" ] ||
  [ -e "$service_dir/build.before/.back" ]; } &&
  [ -e "$service_dir/install.sh" ] &&
  ! sh "$service_dir/install.sh" --before-start; then
  rmdir "$aside"
  fail "an update cut short couldn't be taken up"
fi

# What the backup puts back, by name in the data folder: each folder and
# file it holds beside the database.
entries() {
  for path in "$unpacked"/*; do
    [ -e "$path" ] || [ -L "$path" ] || continue
    name=${path##*/}
    [ "$name" = ruddr.db ] || printf '%s\n' "$name"
  done
}

# Each move the swap makes, noted before it's made: `aside <name>` for what
# it sets aside, `in <name>` for what it brings in.
moves=$unpacked/.moves

# Moves $3 to $4, noted first as `$1 $2` in $moves.
move() {
  printf '%s %s\n' "$1" "$2" >> "$moves" || return 1
  mv "$3" "$4"
}

# Sets aside what the backup replaces, then moves the backup's in: the
# database first, its -wal and -shm with it, as the server must never read
# another database's log, then the marks' key, which nothing replaces.
swap() {
  : > "$moves" || return 1
  for name in $database $marks; do
    if [ -e "$service_dir/$name" ]; then
      move aside "$name" "$service_dir/$name" "$aside/$name" || return 1
    fi
  done
  move in ruddr.db "$unpacked/ruddr.db" "$service_dir/ruddr.db" || return 1
  entries > "$unpacked/.entries" || return 1
  while IFS= read -r name; do
    if [ -e "$service_dir/$name" ] || [ -L "$service_dir/$name" ]; then
      move aside "$name" "$service_dir/$name" "$aside/$name" || return 1
    fi
    move in "$name" "$unpacked/$name" "$service_dir/$name" || return 1
  done < "$unpacked/.entries"
}

# Undoes the swap's moves, the last first: what came in goes back where it
# was unpacked, and what was set aside comes back. A move noted but never
# made finds nothing to undo, and what it would have moved stays where it
# is.
put_back() {
  [ -f "$moves" ] || return 0
  awk '{ line[NR] = $0 } END { for (i = NR; i > 0; i--) print line[i] }' \
    "$moves" > "$unpacked/.undo" || return 1
  back=0
  while IFS= read -r made; do
    name=${made#* }
    case $made in
      in\ *) from=$service_dir/$name to=$unpacked/$name ;;
      *) from=$aside/$name to=$service_dir/$name ;;
    esac
    [ -e "$from" ] || [ -L "$from" ] || continue
    if [ -e "$to" ] || [ -L "$to" ]; then
      back=1
      continue
    fi
    mv "$from" "$to" || back=1
  done < "$unpacked/.undo"
  return "$back"
}

start() {
  [ -n "$stopped" ] || return 0
  "$systemctl" --user restart "$unit"
}

if ! swap; then
  if put_back; then
    rmdir "$aside" 2> /dev/null || :
    rm -rf "$unpacked"
    start || :
    printf '%s\n' "restore.sh: putting $backup in place failed; the data is as it was." >&2
  else
    start || :
    printf '%s\n' "restore.sh: putting $backup in place failed, and putting back what it replaced failed too: what it set aside is in $aside, and what it brought in from $unpacked." >&2
  fi
  exit 1
fi
rm -rf "$unpacked"

if ! start; then
  printf '%s\n' "restore.sh: $backup is in place, but starting $unit failed; what it replaced is in $aside. Start it with systemctl --user start $unit." >&2
  exit 1
fi
if [ -n "$stopped" ]; then
  printf '%s\n' "ruddr-server runs on $backup; what it replaced is in $aside"
else
  printf '%s\n' "$backup is in place; what it replaced is in $aside. No ruddr-server service is installed here to start."
fi
printf '%s\n' "Now resume your agents, and Bring in the sessions newer than the backup: restore.sh --help says why."
