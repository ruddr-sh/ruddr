#!/usr/bin/env bash
# Puts a WebKit, its helper programs and the libraries that a desktop may
# lack into one folder, where each finds the others beside it, and says what
# the folder weighs and what it asks of the system:
#
#   gather.sh <its library's folder> <its helpers'> <GIO's TLS module> <to>
#
# The page WebKit's inspector opens, inspector.gresource, stays out: an app
# carries it only to let people inspect a page.
set -euo pipefail

library=$1 helpers=$2 tls=$3 to=$4
mkdir -p "$to/gio"
cp -L "$library/libWPEWebKit-2.0.so.1" "$to/"
cp "$helpers"/WPE*Process "$to/"
cp "$library/wpe-webkit-2.0/injected-bundle/libWPEInjectedBundle.so" "$to/"
cp "$tls" "$to/gio/"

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
while [ "$(carried | wc -l)" -ne "$before" ]; do
  before=$(carried | wc -l)
  carried | xargs -n 1 ldd | awk '$2 == "=>" && $3 ~ /^\// {print $3}' \
    | sort -u | while read -r needed; do
      name=$(basename "$needed")
      [[ $name =~ $system ]] || [ -e "$to/$name" ] || cp -L "$needed" "$to/$name"
    done
done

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
