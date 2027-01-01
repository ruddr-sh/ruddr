#!/bin/bash
# Takes podman's place for tool/ci/day_linux.py's tests (S954): keeps images,
# containers and networks in $HERE, with the label they're given, and answers as
# a fresh system does whose Ruddr goes in, updates, goes back and goes, from the
# files of the site it's given. A file in $HERE named for a fault gives it that
# one:
#
#   one_line        the words the one line says, with one_line_exit its end
#   hangs           the one line says it's fetching, and never ends
#   asks_for_more   the release's one line asks for libgbm1, which the version
#                   before it went without, until it's added
#   unreachable     the base images that can't be fetched, a line each
#   stays_updated   install.sh --back ends well, and the release runs on
#   falls_too_far   an update that doesn't start leaves the version before the
#                   one it replaced
#   app_stays       --remove ends well and stops the server, with the app there
#   open_to_all     every account reads the person's files
#   nobody_else     no other account can be made
#   no_words        another account finds no chat's name in a file it can read
#   stuck           a container can't be removed
#   slow_to_make    a system's image is never made; `making` is there meanwhile
#
# What it's told to hold a system to, and an image being made, goes in `cpus`.

# Each image is a line: its name, `-` for none, its label's, and the base it was
# made from. A name is its id here too.
image() { case $1 in */*) echo "$1" ;; *) echo "localhost/$1" ;; esac; }
has() { grep -q "^$(image "$1") " "$HERE/images"; }
images() {
  "$@" "$HERE/images" > "$HERE/images.new"
  mv "$HERE/images.new" "$HERE/images"
}
# What follows the flag $1 among the rest.
after() {
  local flag=$1
  shift
  while (($#)); do
    if [[ $1 == "$flag" ]]; then echo "$2"; fi
    shift
  done
}
label() { after --label "$@" | cut -d= -f1; }
fault() { [[ -e $HERE/$1 ]]; }
# The file $2 of the release $1's server, and of its app.
of_server() { tar -xOzf "$(< "$box/site")/$1/server.tar.gz" "ruddr/$2"; }
of_app() { tar -xOzf "$(< "$box/site")/$1/Ruddr-linux-x64.tar.gz" "ruddr/$2"; }

last=${*: -1}
case $1 in
  image) has "$last" ;;
  images)
    label=$(after --filter "$@")
    awk -v label="${label#label=}" '$2 == label { print $1, $1 }' "$HERE/images"
    ;;
  pull)
    if grep -qsxF "$last" "$HERE/unreachable"; then
      echo 'Error: no route to host' >&2
      exit 125
    fi
    echo "$last - -" >> "$HERE/images"
    ;;
  # Its line stays, for what was made from it, with no name.
  untag) images awk -v name="$last" '$1 == name { $1 = "-"; $3 = name } { print }' ;;
  build)
    cat > "$HERE/made_from"
    if fault slow_to_make; then
      touch "$HERE/making"
      exec sleep 600
    fi
    echo "made: $(($(after --cpu-quota "$@") / $(after --cpu-period "$@")))" >> "$HERE/cpus"
    base=$(sed -n 's/^FROM //p' "$HERE/made_from")
    echo "$(image "$(after -t "$@")") $(label "$@") $base" >> "$HERE/images"
    ;;
  rmi)
    # With it goes the base it was made from, where that has no name.
    has "$last" || exit 1
    images awk -v name="$(image "$last")" '
      NR == FNR { if ($1 == name) base = $3; next }
      $1 != name && !($1 == "-" && $3 == base)' "$HERE/images"
    ;;
  run)
    echo "runs: $(after --cpus "$@")" >> "$HERE/cpus"
    box=$HERE/containers/$(after --name "$@")
    mkdir "$box"
    label "$@" > "$box/label"
    site=$(after -v "$@")
    echo "${site%%:*}" > "$box/site"
    cp "$HERE/empty.db" "$box/ruddr.db"
    ;;
  rm)
    if fault stuck; then
      echo 'Error: device or resource busy' >&2
      exit 1
    fi
    rm -rf "$HERE/containers/${last:?}"
    ;;
  ps)
    label=$(after --filter "$@")
    for box in "$HERE/containers"/*/; do
      if [[ $(cat "$box/label" 2> /dev/null) == "${label#label=}" ]]; then echo "$(basename "$box") $(basename "$box")"; fi
    done
    ;;
  network)
    case $2 in
      create) label "$@" > "$HERE/network" ;;
      ls)
        label=$(after --filter "$@")
        if grep -qsx "${label#label=}" "$HERE/network"; then echo 'ruddr-walk ruddr-walk'; fi
        ;;
      rm) rm "$HERE/network" ;;
    esac
    ;;
  cp)
    # The database alone; the files SQLite keeps beside it aren't there.
    case $2 in
      ruddr-walk-*.db) cp "$HERE/containers/${2%%:*}/ruddr.db" "$3" ;;
      ruddr-walk-*) exit 1 ;;
      *) cp "$2" "$HERE/containers/${3%%:*}/ruddr.db" ;;
    esac
    ;;
  exec)
    for each in "$@"; do
      if [[ $each == ruddr-walk-* ]]; then break; fi
    done
    box=$HERE/containers/$each
    who=$(after - "$@")
    case $last in
      is-system-running) echo running ;;
      'user@'*) echo active ;;
      'sleep infinity') exec sleep 600 ;;
      'id -u '*) echo 1000 ;;
      'stat '*) echo 600 ;;
      'useradd -m -s /bin/bash bob') if ! fault nobody_else; then touch "$box/bob"; fi ;;
      *'| sh -s -- --remove')
        rm -f "$box/runs"
        if ! fault app_stays; then rm -f "$box/app"; fi
        ;;
      *'/install.sh | sh')
        if fault hangs; then
          printf 'Fetching Ruddr.\nIt is nearly th'
          exec sleep 600
        fi
        if fault one_line; then
          cat "$HERE/one_line"
          exit "$(< "$HERE/one_line_exit")"
        fi
        which=${last#*file:///site/}
        which=${which%% *}
        if fault asks_for_more && [[ $which == release && ! -e $box/libgbm1 ]]; then
          echo 'Ruddr needs libgbm1, which this Linux lacks. Add it with sudo apt-get install libgbm1, then run this again.'
          exit 1
        fi
        echo "$which" > "$box/app"
        echo 'Ruddr is in your apps.'
        ;;
      'sudo apt-get install libgbm1') touch "$box/libgbm1" ;;
      *'RUDDR_APP='*) cp "$box/app" "$box/runs" ;;
      *'/site/bad/server.tar.gz'*)
        if fault falls_too_far; then echo before > "$box/runs"; fi
        echo "The update didn't start, so the version before it runs again."
        exit 1
        ;;
      *'install.sh --back') if ! fault stays_updated; then echo before > "$box/runs"; fi ;;
      'systemctl --user is-active '*) if [[ -e $box/runs ]]; then echo active; else echo inactive; fi ;;
      *' --answers '*) [[ -e $box/runs ]] ;;
      'p=/proc/'*'sha256sum < '*) of_server "$(< "$box/runs")" bundle/lib/libdartaotmain.so | sha256sum ;;
      *'/config/changes.json') of_server "$(< "$box/runs")" config/changes.json ;;
      'cat '*'/ruddr.build '*) of_app "$(< "$box/app")" ruddr.build && of_app "$(< "$box/app")" ruddr.number ;;
      'test ! -e '*'/ruddr-app"'*) [[ ! -e $box/app ]] ;;
      'ps -u '*) if [[ -e $box/runs ]]; then echo '7 60 70000 /home/mia/.local/share/ruddr/bundle/bin/main'; fi ;;
      'id -un; grep '*)
        if [[ $who == bob && ! -e $box/bob ]]; then
          echo 'su: user bob does not exist' >&2
          exit 1
        fi
        echo "$who"
        if [[ $who == bob ]] && fault no_words; then
          echo 0
          exit 1
        fi
        if [[ $who == bob ]] && ! fault open_to_all; then
          echo 'grep: /home/mia/.local/share/ruddr/ruddr.db: Permission denied' >&2
          exit 2
        fi
        grep -ac 'Moor the ferry' "$box/ruddr.db"
        ;;
    esac
    ;;
esac
