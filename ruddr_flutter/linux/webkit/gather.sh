#!/usr/bin/env bash
# Puts what Ruddr's app on Linux carries of WebKit into a folder named for
# what it holds, webkit-<version>-<its hash>, where each part finds the others
# beside it, and says what it weighs and what it asks of the system:
#
#   gather.sh <build.sh's build, unpacked> <to>
#
# It holds WebKit's library, its helper programs, and the libraries that a
# desktop with GTK 3 may lack, as this Ubuntu 22.04 has them now, so that a
# release takes their fixes with no build of WebKit; and NOTICES, the
# copyright and licence of all of it, as the app's own is written
# (ruddr_client/lib/notices.dart), which its Licences list. The page WebKit's
# inspector opens stays out: an app carries it only to let people inspect a
# page.
#
# It runs in Ubuntu 22.04 with those libraries installed (carried.txt) and
# patchelf, and ends where one is missing.
set -euo pipefail

if [ $# -ne 2 ] || [ ! -f "$1/version" ]; then
  echo "usage: gather.sh <build.sh's build, unpacked> <to>" >&2
  exit 2
fi
from=$(cd "$1" && pwd)
mkdir -p "$2"
to=$(mktemp -d "$2/.gathering.XXXXXX")
trap 'rm -rf "$to"' EXIT
version=$(cat "$from/version")

mkdir "$to/gio"
cp -L "$from/lib/libWPEWebKit-2.0.so.1" "$to/"
cp "$from"/lib/wpe-webkit-2.0/WPE*Process "$to/"
cp "$from/lib/wpe-webkit-2.0/injected-bundle/libWPEInjectedBundle.so" "$to/"
# Where each library came from, for its licence: a file here, a file there.
sources=$(mktemp)
tls=/usr/lib/x86_64-linux-gnu/gio/modules/libgiognutls.so
cp "$tls" "$to/gio/"
echo "$tls" > "$sources"
export LD_LIBRARY_PATH=$from/lib

# What any desktop with GTK 3 has, and which has to stay its own, since a
# process holds only one of each: the C and C++ libraries, GLib, GTK's own,
# and the graphics driver's.
system='linux-vdso|ld-linux|libc\.so|libm\.so|libdl\.|libpthread|librt\.'
system+='|libresolv|libstdc\+\+|libgcc_s|libglib-2|libgobject-2|libgio-2'
system+='|libgmodule-2|libgthread-2|libffi|libpcre|libmount|libblkid'
system+='|libselinux|libz\.so|libEGL|libGL|libGLdispatch|libgbm|libdrm'
system+='|libepoxy|libwayland|libX|libxcb|libxkbcommon|libharfbuzz\.so'
system+='|libfreetype|libfontconfig|libexpat|libpng16|libgraphite2|libbrotli'
system+='|libuuid|libbsd|libmd|libsecret|libatk|libatspi|libdbus|libsystemd'
system+='|libudev|libcap'

carried() { find "$to" -type f; }

# Each library brings its own, so it goes round until a round adds none.
before=0
lacks=$(carried | xargs -n 1 ldd | awk '/not found/ {print $1}' | sort -u | paste -sd ' ')
if [ -n "$lacks" ]; then
  echo "gather.sh: this Ubuntu lacks $lacks (carried.txt)" >&2
  exit 1
fi
while [ "$(carried | wc -l)" -ne "$before" ]; do
  before=$(carried | wc -l)
  carried | xargs -n 1 ldd | awk '$2 == "=>" && $3 ~ /^\// {print $3}' \
    | sort -u | while read -r needed; do
      name=$(basename "$needed")
      if [[ $name =~ $system ]] || [ -e "$to/$name" ]; then continue; fi
      cp -L "$needed" "$to/$name"
      echo "$needed" >> "$sources"
    done
done
unset LD_LIBRARY_PATH

# As a RUNPATH, which only the file that has it reads. An RPATH also sends the
# system's libraries that the app loads to this folder, for ones that they may
# need newer than ours: Fedora's libsecret found our GnuTLS so.
chmod -R u+w "$to"
find "$to" -maxdepth 1 -type f -exec patchelf --set-rpath '$ORIGIN' {} \;
find "$to/gio" -type f -exec patchelf --set-rpath '$ORIGIN/..' {} \;

highest() {
  carried | xargs objdump -T | grep -oE "$1_[0-9.]+" | sort -Vu | tail -n 1
}
asked=$(carried | xargs objdump -p | awk '$1 == "NEEDED" {print $2}' | sort -u \
  | while read -r name; do [ -e "$to/$name" ] || echo "$name"; done \
  | paste -sd ' ')
all=$(find "$to" -type f -printf '%s\n' | awk '{all += $1} END {printf "%.0f", all / 1e6}')
largest=$(find "$to" -type f -printf '%s %f\n' | sort -rn | awk 'NR < 5 {printf "%s%s (%.0f MB)", (NR > 1 ? ", " : ""), $2, $1 / 1e6}')
echo "- **Carried:** $all MB in $(carried | wc -l) files, the largest $largest."
echo "- **Asks of the system** $(highest GLIBC), $(highest GLIBCXX), and: $asked."

# One text of NOTICES: the name it's listed under, what it's of, and the
# files it's in.
rule=$(printf '%.0s-' $(seq 80))
said=''
notice() {
  local name=$1 of=$2
  shift 2
  printf '%s%s\n\nOf %s:\n\n' "$said" "$name" "$of"
  # No line of a text may read as the end of it.
  cat "$@" | tr -d '\r' | sed -E 's/^-{80}$/-------------------------------------------------------------------------------/; s/[[:space:]]+$//'
  said=$(printf '\n%s\n.' "$rule")
  said=${said%.}
}
{
  notice WebKit "WebKit $version, built by Ruddr" - << TEXT
WebKit's parts are under the GNU Lesser General Public License, versions 2 and
2.1, and the BSD licences that stand below, each headed by where it's found in
its source. That source is at
https://wpewebkit.org/releases/wpewebkit-$version.tar.xz, and what Ruddr changes
in it, with how it's built, at
https://github.com/ruddr-sh/ruddr/tree/main/ruddr_flutter/linux/webkit. The
library stands in a file of its own, which you may replace with yours.

$(for licence in "$from"/licences/*; do
    printf '%s\n\n' "$(basename "$licence" | sed 's|__|/|g'):"
    cat "$licence"
    printf '\n\n'
  done)
TEXT
  while read -r library; do
    # By its own file's name: ldd says /lib where a package says /usr/lib.
    dpkg -S "*/$(basename "$(readlink -f "$library")")" | sed -n '1s/:.*//p'
  done < "$sources" | sort -u | while read -r package; do
    # shellcheck disable=SC2016 # dpkg's own fields
    of=$(dpkg-query -W -f '${source:Package} ${source:Version}' "$package:amd64")
    notice "$package" "$package, Ubuntu's build of $of, whose source is at https://launchpad.net/ubuntu/+source/${of% *}/${of#* }" \
      "/usr/share/doc/$package/copyright"
  done
} > "$to/NOTICES"
# Ubuntu's name the well-known licences by a path of its own.
grep -ohE '/usr/share/common-licenses/[A-Za-z]+(-[0-9]+(\.[0-9]+)?)?' "$to/NOTICES" \
  | sort -u | while read -r licence; do
    said=$(printf '\n%s\n.' "$rule")
    said=${said%.}
    notice "$(basename "$licence")" "$licence, which Ubuntu's packages name" "$licence"
  done >> "$to/NOTICES"

# Named for what it holds, so that a version that brings the same WebKit
# brings the same folder (install.sh).
hash=$(cd "$to" && find . -type f -print0 | sort -z | xargs -0 sha256sum \
  | sha256sum | cut -c 1-8)
name=webkit-$version-$hash
chmod 755 "$to"
rm -rf "${2:?}/$name"
mv "$to" "$2/$name"
trap - EXIT
rm -f "$sources"
echo "- **Named** \`$name\`."
