#!/bin/sh
# Puts Ruddr among your apps on Linux (S585; platform.md, How people get
# it), and its next versions in its place:
#
#   curl -fsSL https://ruddr.sh/install.sh | sh
#   curl -fsSL https://ruddr.sh/install.sh | sh -s -- --remove
#
# It goes out among each release's files, where ruddr.sh leads, and inside
# the app, whose look for its next version runs it with --update
# (lib/src/shell/next_versions.dart). Run from a terminal, it takes the
# newest release's Ruddr-linux-x64.tar.gz, checks it against Ruddr's own key
# with openssl before anything's unpacked, puts it in your home folder with
# its entry and its icon among your apps, and opens it where there's a
# desktop to open it on. It asks for no password, and for nothing else. Run
# again, it puts the newest version in place, and a Ruddr that runs turns its
# Reopen gold. The app sets up its own server at its first start.
#
# What it needs and can't add, it names in one line, with the command that
# adds it on your distribution, and changes nothing: a tool or a library
# that's missing, systemd, which the server runs on, or another kind of
# processor. A download cut short, or one our key didn't sign, changes
# nothing either.
#
# The app's folder is ruddr-app in $XDG_DATA_HOME when that's an absolute
# path, else in ~/.local/share, beside the server's own, ruddr. Its entry is
# applications/sh.ruddr.app.desktop there, named as its window is, for the
# dock to show the two as one. The folder holds:
#
#   ruddr, lib/, data/, server/   the app, as Flutter builds it, and the
#                                 server it carries
#   webkit-<version>-<its hash>/  the WebKit it draws pages with, and webkit,
#                                 the link that names it
#   page-sandbox, allow-pages.sh  what a page's sandbox starts with, and what
#                                 allows it on an Ubuntu that refuses one
#   install.sh, ruddr.png         this script, and the icon
#   ruddr.number                  its number, which orders builds
#   ruddr.build                   the commit it was built from
#   .new.*/                       a version on its way in
#   .going/                       what a swap sets aside while it goes on
#   .old.*/                       a version set aside, which a Ruddr that
#                                 still runs from it reads until it ends
#
# A new version goes in as reopen.dart's InstalledApp reads one: each of
# those the release brings is renamed aside and the new one put in its
# place, ruddr.build last and in one step, so a running Ruddr sees a whole
# version or none. A swap that fails puts back what ran, and one cut short,
# with the machine down, is put back by the next run, before anything else.
# One run changes the folder at a time. A WebKit never moves, as the Ruddr that
# draws with it finds its programs by its path: a version that brings the one
# there leaves it, and another goes in beside it, until no Ruddr is left that
# its link names it for.
#
# No version goes in over a newer one, by the number each holds, read once
# the download's signature passed: an older release is still signed by us.
#
# With --update, as the app runs it, the folder is the one this script sits
# in; the version there never goes in again, as it does from a terminal; the
# entry is written again only where it still is; and nothing's said or
# opened.
#
# --remove takes the app, its entry and its icon out, and what allow-pages.sh
# wrote, where it may. It tells the server that app put in, by a word in the
# server's folder, app.removed, which leaves by itself a minute later, its
# agents with it (A554; ruddr_server/lib/src/machine/app_gone.dart), as it
# does where you deleted the app's folder first, which tells no server
# anything. Putting the app in again takes the word back. Any other server
# stays, and it says how to take that out too. Your data stays either way.
#
# For tests: RUDDR_RELEASES names another place the files are downloaded
# from, RUDDR_RELEASE_KEY a file with another public key, and INSTALL_ROOT
# the folder the system's own files (/run, /etc, /proc/sys) are read under.

releases=${RUDDR_RELEASES:-https://github.com/ruddr-sh/ruddr/releases/latest/download}
archive=Ruddr-linux-x64.tar.gz
id=sh.ruddr.app
server=ruddr-server.service
system_root=${INSTALL_ROOT:-}
stage=""

# The public half of the key each release is signed with, which
# release_key.sh made and printed.
release_key() {
  if [ -n "${RUDDR_RELEASE_KEY:-}" ]; then
    cat "$RUDDR_RELEASE_KEY"
    return
  fi
  cat << 'KEY'
-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEmtKTIOBWVwao289KqHExytaDvCFi
LIaViK51thO1kyVbpSrFUHYLw7yDRUUae3CxeNnE5fT6ZoDFkQMOGHCTHA==
-----END PUBLIC KEY-----
KEY
}

# Ends with why, $1, having changed nothing.
stop() {
  printf '%s\n' "$1" >&2
  exit 1
}

# This distribution's package manager, of those whose packages package_of
# knows; none for another.
manager() {
  for each in apt-get dnf pacman zypper; do
    if command -v "$each" > /dev/null 2>&1; then
      printf '%s\n' "$each"
      return
    fi
  done
}

# The package that brings the tool or the library $2 with the manager $1;
# none for one it doesn't know. GTK's own package brings what GTK stands on.
package_of() {
  case $2 in
    curl | openssl | tar | gzip) printf '%s\n' "$2" ;;
    flock | setsid) printf 'util-linux\n' ;;
    libsecret-1.so.*)
      case $1 in
        apt-get | zypper) printf 'libsecret-1-0\n' ;;
        *) printf 'libsecret\n' ;;
      esac
      ;;
    libstdc++.so.* | libgcc_s.so.*)
      case $1 in
        apt-get | zypper) printf 'libstdc++6\n' ;;
        dnf) printf 'libstdc++\n' ;;
        *) printf 'gcc-libs\n' ;;
      esac
      ;;
    libgbm.so.*)
      case $1 in
        dnf) printf 'mesa-libgbm\n' ;;
        pacman) printf 'mesa\n' ;;
        *) printf 'libgbm1\n' ;;
      esac
      ;;
    libdrm.so.*)
      case $1 in
        apt-get | zypper) printf 'libdrm2\n' ;;
        *) printf 'libdrm\n' ;;
      esac
      ;;
    libgtk-3.so.* | libgdk-3.so.* | libgdk_pixbuf-2.0.so.* | \
      libpango*.so.* | libcairo*.so.* | libharfbuzz.so.* | libatk-*.so.* | \
      libepoxy.so.* | libfontconfig.so.* | libgio-2.0.so.* | \
      libgobject-2.0.so.* | libglib-2.0.so.* | libgmodule-2.0.so.* | \
      libX11.so.* | libxkbcommon.so.* | libfreetype.so.* | libpng16.so.* | \
      libexpat.so.* | libbrotlidec.so.*)
      case $1 in
        apt-get | zypper) printf 'libgtk-3-0\n' ;;
        *) printf 'gtk3\n' ;;
      esac
      ;;
  esac
}

# Ends naming each tool and library in $@, which this Linux lacks, by the
# package that brings it where one's known, with the command that adds them
# where all are.
lacks() {
  with=$(manager)
  packages=""
  whole=1
  for need in "$@"; do
    package=$(package_of "$with" "$need")
    if [ -z "$package" ]; then
      whole=""
      package=$need
    fi
    case " $packages " in
      *" $package "*) ;;
      *) packages="$packages $package" ;;
    esac
  done
  names=$(printf '%s\n' "${packages# }" | sed 's/ /, /g')
  case $with in
    pacman) add="sudo pacman -S" ;;
    *) add="sudo $with install" ;;
  esac
  if [ -n "$with" ] && [ -n "$whole" ]; then
    stop "Ruddr needs $names, which this Linux lacks. Add it with $add$packages, then run this again."
  fi
  stop "Ruddr needs $names, which this Linux lacks. Add it, then run this again."
}

# Ends unless Ruddr runs on this machine: Linux on a 64-bit PC, with
# systemd, and the tools this script uses.
check_machine() {
  system=$(uname -s)
  if [ "$system" != Linux ]; then
    stop "This puts Ruddr on Linux, and this is $system. Every other download is at https://ruddr.sh."
  fi
  processor=$(uname -m)
  if [ "$processor" != x86_64 ]; then
    stop "Ruddr runs on 64-bit PCs, x86_64, and this one is $processor."
  fi
  if [ ! -d "$system_root/run/systemd/system" ]; then
    if grep -qi microsoft "$system_root/proc/sys/kernel/osrelease" 2> /dev/null; then
      stop "Ruddr's server runs on systemd, which this WSL runs without. Put [boot] and systemd=true in /etc/wsl.conf on two lines, run wsl.exe --shutdown in Windows, then run this again."
    fi
    stop "Ruddr's server runs on systemd, which this Linux runs without."
  fi
  set --
  for tool in curl openssl tar gzip flock setsid; do
    command -v "$tool" > /dev/null 2>&1 || set -- "$@" "$tool"
  done
  if [ $# -gt 0 ]; then lacks "$@"; fi
}

# Whether a program runs from the folder $1: one that was replaced runs on
# from where it was set aside.
runs_from() {
  # shellcheck disable=SC2010 # one ls for every process, not one each
  ls -l /proc/[0-9]*/exe 2> /dev/null | grep -qF -- "-> $1/"
}

# Puts back what a swap set aside in .going/, over what took its place. The
# ruddr.build there is a copy: the one in the folder never left.
put_back() {
  for kept in "$app/.going"/*; do
    name=${kept##*/}
    # The link to its WebKit names nothing from there.
    if [ ! -e "$kept" ] && [ ! -L "$kept" ]; then continue; fi
    if [ "$name" = ruddr.build ]; then continue; fi
    { rm -rf "$app/$name" && mv "$kept" "$app/$name"; } || return 1
  done
  rm -rf "$app/.going"
}

# Names .going/ as a version set aside, once the new one is in.
set_aside() {
  old=$(mktemp -d "$app/.old.XXXXXX") && mv -T "$app/.going" "$old"
}

# Ends what a swap cut short left in .going/: one that wrote its ruddr.build
# is done, and any other is put back.
take_up() {
  [ -d "$app/.going" ] || return 0
  if [ -e "$app/ruddr.build" ] &&
    [ "$(cat "$app/ruddr.build")" != "$(cat "$app/.going/ruddr.build" 2> /dev/null)" ]; then
    set_aside
  else
    put_back
  fi
}

# Drops each version set aside that no Ruddr runs from, and each WebKit that
# neither the version there nor one still set aside draws with.
drop_unused() {
  for old in "$app"/.old.*; do
    if [ -d "$old" ] && ! runs_from "$old"; then rm -rf "$old"; fi
  done
  for webkit in "$app"/webkit-*; do
    [ -d "$webkit" ] || continue
    drawn=""
    for link in "$app/webkit" "$app"/.old.*/webkit; do
      if [ "$(readlink "$link")" = "${webkit##*/}" ]; then drawn=1; fi
    done
    if [ -z "$drawn" ]; then rm -rf "$webkit"; fi
  done
}

# Takes the folder for this run alone, waiting for another's to end, or,
# with --update, leaving it to that one; then puts back what a swap cut
# short left, and drops a version that didn't make it in, and each that a
# Ruddr ran from until it ended.
take_folder() {
  mkdir -p "$app" || stop "Making $app failed. Nothing changed."
  app=$(cd "$app" && pwd -P)
  exec 9< "$app"
  if [ "$mode" = update ]; then
    flock -n 9 || exit 0
  else
    flock 9
  fi
  take_up ||
    stop "An earlier update was interrupted and couldn't be undone. Run this again."
  rm -rf "$app"/.new.*
  drop_unused
}

# Downloads the release's archive and its signature, checks the one with the
# other, and unpacks it: into $stage/ruddr, whole.
download() {
  stage=$(mktemp -d "$app/.new.XXXXXX") ||
    stop "Making a folder in $app failed. Nothing changed."
  for file in "$archive.sig" "$archive"; do
    # One that stops coming ends, rather than wait for good.
    said=$(curl -fsSL --retry 2 --connect-timeout 30 --speed-limit 1000 \
      --speed-time 60 -o "$stage/$file" "$releases/$file" 2>&1) ||
      stop "Ruddr didn't come down whole: $(printf '%s\n' "$said" | tail -n 1). Nothing changed; run this again."
  done
  release_key > "$stage/key"
  openssl dgst -sha256 -verify "$stage/key" -signature "$stage/$archive.sig" \
    "$stage/$archive" > /dev/null 2>&1 ||
    stop "The download isn't signed with Ruddr's key, so none of it was opened. Nothing changed."
  tar -xzof "$stage/$archive" -C "$stage" ||
    stop "Unpacking Ruddr failed. Nothing changed."
  rm -f "$stage/$archive"
  for need in ruddr lib data install.sh ruddr.png ruddr.number ruddr.build; do
    [ -e "$stage/ruddr/$need" ] ||
      stop "The download holds no $need, so it isn't a whole Ruddr. Nothing changed."
  done
}

# Ends when the app unpacked can't start here, as its own loader says:
# naming each library it misses, or that the C library is too old for it. From
# a terminal, each one its WebKit misses too; with --update, which says nothing,
# the app comes in without, and its pages open in the browser.
check_libraries() {
  own=$stage/ruddr
  set -- "$own/ruddr"
  for library in "$own/lib"/*.so; do
    # The one that draws with the WebKit, which is loaded before it.
    [ "${library##*/}" = libruddr_web_view.so ] || set -- "$@" "$library"
  done
  loaded=$(LD_LIBRARY_PATH="$own/lib" ldd "$@" 2>&1 || :)
  if [ "$mode" = install ] && [ -d "$own/webkit" ]; then
    loaded="$loaded
$(ldd "$own/webkit"/*.so* 2>&1 || :)"
  fi
  if printf '%s\n' "$loaded" | grep -q "version \`GLIBC.*' not found"; then
    stop "Ruddr runs on Ubuntu 22.04, Debian 12 and any Linux as new, and this one's C library is older. Nothing changed."
  fi
  # shellcheck disable=SC2046 # a library a word
  set -- $(printf '%s\n' "$loaded" | awk '/=> not found/ { print $1 }' | sort -u)
  if [ $# -gt 0 ]; then lacks "$@"; fi
}

# The number of the build in the folder $1, which orders builds; 0 without
# one.
number_in() {
  number=$(cat "$1/ruddr.number" 2> /dev/null || :)
  case $number in
    '' | *[!0-9]*) number=0 ;;
  esac
  printf '%s\n' "$number"
}

# Puts each thing the release brings in its place, what's there renamed
# aside into .going/, and ruddr.build last, in one step.
swap() {
  mkdir "$app/.going" || return 1
  if [ -e "$app/ruddr.build" ]; then
    cp "$app/ruddr.build" "$app/.going/ruddr.build" || return 1
  fi
  for new in "$stage/ruddr"/*; do
    name=${new##*/}
    if [ "$name" = ruddr.build ]; then continue; fi
    # The same WebKit, by its name, which a Ruddr that runs may draw with.
    case $name in
      webkit-*) [ ! -d "$app/$name" ] || continue ;;
    esac
    if [ -e "$app/$name" ] || [ -L "$app/$name" ]; then
      mv "$app/$name" "$app/.going/$name" || return 1
    fi
    mv "$new" "$app/$name" || return 1
  done
  mv -f "$stage/ruddr/ruddr.build" "$app/ruddr.build"
}

# $1 as a string of a desktop entry, and as its Exec's one argument, in
# quotes.
entry_string() { printf '%s\n' "$1" | sed 's/\\/\\\\/g'; }
entry_program() {
  printf '%s\n' "$1" |
    sed -e 's/[\\"`$]/\\&/g' -e 's/\\/\\\\/g' -e 's/%/%%/g'
}

# Writes the app's entry, whole or not at all.
write_entry() {
  mkdir -p "${entry%/*}" && cat > "$entry.new" << ENTRY && mv "$entry.new" "$entry"
[Desktop Entry]
Type=Application
Name=Ruddr
Comment=Your AI agents, quietly
Exec="$(entry_program "$app/ruddr")"
Icon=$(entry_string "$app/ruddr.png")
Terminal=false
Categories=Development;
StartupNotify=true
StartupWMClass=$id
ENTRY
}

# Opens Ruddr where there's a desktop, apart from this terminal, unless one
# runs already, which turns its Reopen gold.
open_app() {
  [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || return 0
  if runs_from "$app"; then return 0; fi
  # It never holds this run's folder (9), nor reads the script (0).
  (cd "$HOME" && exec setsid "$app/ruddr" > /dev/null 2>&1 < /dev/null 9<&-) &
}

install_app() {
  check_machine
  if [ "$mode" = install ]; then printf 'Downloading Ruddr…\n'; fi
  take_folder
  download
  came=$(number_in "$stage/ruddr")
  there=$(number_in "$app")
  if [ "$mode" = update ] && [ "$came" -eq "$there" ]; then return 0; fi
  if [ "$came" -lt "$there" ]; then
    stop "The Ruddr in your apps is newer than the one that came down. Nothing changed."
  fi
  check_libraries
  # The swap goes on to its end, once begun.
  trap '' HUP INT TERM
  if ! swap; then
    put_back || stop "The update couldn't be installed or undone. Run this again."
    stop "Putting the new Ruddr in place failed. Nothing changed."
  fi
  rm -f "$removed" || :
  # One left in .going/ is named so by the next run.
  if set_aside; then drop_unused; fi
  trap 'exit 1' HUP INT TERM
  if [ "$mode" = install ] || [ -e "$entry" ]; then
    write_entry || stop "Ruddr is in $app, but writing its entry among your apps, $entry, failed."
  fi
  if [ "$mode" = install ]; then
    printf 'Ruddr is in your apps.\n'
    open_app
  fi
}

# $1 as the one word a shell reads it as, in quotes.
shell_word() { printf "'%s'\n" "$(printf '%s\n' "$1" | sed "s/'/'\\\\''/g")"; }

# Whether the server here is one the app in the folder $1 put in, as its unit
# names it, quoted for systemd as the server's own install.sh quotes it.
serves() {
  named=$(printf '%s\n' "$1" |
    sed -e 's/%/%%/g' -e 's/\\/\\\\/g' -e 's/"/\\"/g')
  grep -qxF -- "Environment=\"RUDDR_APP=linux:$named\"" \
    "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/$server" 2> /dev/null
}

remove_app() {
  leaves=""
  # Its folder as its server's unit names it, which you may have deleted.
  took=$(readlink -f "$app" 2> /dev/null) || took=""
  if [ ! -d "$app" ] && [ ! -e "$entry" ]; then
    printf "Ruddr isn't in your apps.\n"
  else
    rm -f "$entry"
    rm -rf "$app"
    printf 'Ruddr is out of your apps.\n'
  fi
  # One that doesn't run reads it as it next starts.
  if [ -n "$took" ] && serves "$took" &&
    printf 'linux:%s\n' "$took" 2> /dev/null > "$removed" &&
    systemctl --user --quiet is-active "$server" 2> /dev/null; then
    leaves=1
  fi
  profile=/etc/apparmor.d/ruddr-pages
  if [ -e "$system_root$profile" ] && ! rm -f "$system_root$profile" 2> /dev/null; then
    printf '%s\n' "One system file is left. To remove it: sudo rm $profile"
  fi
  if [ -n "$leaves" ]; then
    kept="Your data stays in $data_home/ruddr"
    if command -v hc > /dev/null 2>&1 || [ -x "$HOME/.local/bin/hc" ]; then
      kept="$kept, and hc, which ran its agents, stays too"
    fi
    printf '%s\n' "Its server stops in about a minute, and its agents with it. $kept."
  elif [ -f "$data_home/ruddr/uninstall.sh" ]; then
    printf '%s\n' "Its server stays. To take it out too, and keep your data: sh $(shell_word "$data_home/ruddr/uninstall.sh")"
  fi
}

# Read whole before any of it runs, so a script cut short does nothing.
main() {
  set -eu
  # A cd here goes to the folder its path names, never to one your CDPATH
  # finds by the same name.
  unset CDPATH
  case $# in
    0) mode=install ;;
    1)
      case $1 in
        --update) mode=update ;;
        --remove) mode=remove ;;
        *) stop "usage: install.sh [--remove]" ;;
      esac
      ;;
    *) stop "usage: install.sh [--remove]" ;;
  esac
  if [ "$mode" = update ]; then
    app=$(cd "$(dirname "$0")" && pwd)
    data_home=${app%/*}
  else
    case ${XDG_DATA_HOME:-} in
      /*) data_home=$XDG_DATA_HOME ;;
      *) data_home=$HOME/.local/share ;;
    esac
    app=$data_home/ruddr-app
  fi
  entry=$data_home/applications/$id.desktop
  removed=$data_home/ruddr/app.removed
  if [ "$mode" = remove ]; then
    remove_app
    return 0
  fi
  # A run that ends early takes what it staged with it, and the folder it
  # made for nothing.
  trap 'if [ -n "$stage" ]; then rm -rf "$stage"; fi
    rmdir "$app" 2> /dev/null || :' EXIT
  trap 'exit 1' HUP INT TERM
  install_app
}

main "$@"
