#!/bin/sh
# Lets Ruddr draw pages on an Ubuntu that refuses a program the sandbox WebKit
# keeps each page in (platform.md, How people get it), once, for every Ruddr
# that comes after it:
#
#   sudo sh ~/.local/share/ruddr-app/allow-pages.sh
#
# It writes one AppArmor profile, for page-sandbox beside it alone, by its full
# path, and tells AppArmor to read it. Ruddr itself, and what your agents run,
# are as they were. It says what it wrote, and how to take it back.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
sandbox=$here/page-sandbox
profile=/etc/apparmor.d/ruddr-pages

if [ "$(id -u)" -ne 0 ]; then
  echo "allow-pages.sh: it writes $profile, so it runs with sudo: sudo sh $here/allow-pages.sh" >&2
  exit 1
fi
if ! command -v apparmor_parser > /dev/null || [ ! -d /etc/apparmor.d ]; then
  echo "allow-pages.sh: this Linux has no AppArmor, so there's nothing to allow; nothing written." >&2
  exit 1
fi
if [ ! -x "$sandbox" ]; then
  echo "allow-pages.sh: there's no $sandbox, so there's nothing to allow; nothing written." >&2
  exit 1
fi
# AppArmor reads a path with these as a pattern, or not at all.
case $sandbox in
  *[\"\\*?\[\]{}@^,]*)
    echo "allow-pages.sh: AppArmor takes no path like $sandbox; nothing written." >&2
    exit 1
    ;;
esac

cat > "$profile" << EOF
# Lets Ruddr keep each page it draws in a sandbox (ruddr.sh). Written by
# $here/allow-pages.sh.
abi <abi/4.0>,
include <tunables/global>

profile ruddr-pages "$sandbox" flags=(unconfined) {
  userns,
}
EOF
if ! apparmor_parser --replace "$profile"; then
  rm -f "$profile"
  echo "allow-pages.sh: AppArmor refused the profile; nothing stays written." >&2
  exit 1
fi
echo "Ruddr draws pages now. It wrote $profile; to take it back: sudo apparmor_parser --remove $profile && sudo rm $profile"
