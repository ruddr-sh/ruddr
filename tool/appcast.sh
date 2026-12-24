#!/bin/sh
# Writes the feed that tells a Mac's Ruddr of its next version (A409;
# platform.md, How people get it), as Sparkle reads it: one entry, the newest
# release's, with the disk image it names signed, and the feed itself signed.
# tool/release.sh makes a release's with it, and tool/ci/look_mac_next.sh a
# rehearsal's.
#
#   tool/appcast.sh --image <Ruddr.dmg> --url <address> --version <version>
#     --number <number> --macos <version> --latest <latest.json> --key <key>
#     <feed>
#
#   --url      where the disk image will be;
#   --version  the release's, as 1.1.0, and --number its build's, which its
#              Info.plist has as its version, and which orders them;
#   --macos    the oldest macOS it runs on;
#   --latest   what the release says of itself, its lines among it, which
#              Reopen's tip lists;
#   --key      the Ed25519 key, a PEM file, whose public half the app holds
#              as SUPublicEDKey in ruddr_flutter/macos/Runner/Info.plist.
#              It's read by openssl alone, and neither it nor its path is
#              printed.
#
# It needs OpenSSL 3, which OPENSSL names where another comes first on PATH.
set -eu

usage() {
  echo "usage: appcast.sh --image <Ruddr.dmg> --url <address> --version <version> --number <number> --macos <version> --latest <latest.json> --key <key> <feed>" >&2
  exit 2
}
image='' url='' version='' number='' macos='' latest='' key='' feed=''
while [ $# -gt 0 ]; do
  case $1 in
    --image | --url | --version | --number | --macos | --latest | --key)
      [ $# -ge 2 ] || usage
      case $1 in
        --image) image=$2 ;;
        --url) url=$2 ;;
        --version) version=$2 ;;
        --number) number=$2 ;;
        --macos) macos=$2 ;;
        --latest) latest=$2 ;;
        --key) key=$2 ;;
      esac
      shift 2
      ;;
    -* | '') usage ;;
    *)
      [ -z "$feed" ] || usage
      feed=$1
      shift
      ;;
  esac
done
for each in "$image" "$url" "$version" "$number" "$macos" "$latest" "$key" "$feed"; do
  [ -n "$each" ] || usage
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM

# Prints the key's signature of the file $1, in base64, on one line.
signature() {
  "${OPENSSL:-openssl}" pkeyutl -sign -rawin -inkey "$key" -in "$1" \
    -out "$work/signature" 2> /dev/null || {
    echo "appcast.sh: the key signed nothing" >&2
    return 1
  }
  "${OPENSSL:-openssl}" base64 -A -in "$work/signature"
}
length() { wc -c < "$1" | tr -d ' '; }
# Prints the text of the file $1 as XML holds it.
text() { sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' "$1"; }

signed=$(signature "$image")
{
  cat << XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:ruddr="https://ruddr.sh/appcast">
  <channel>
    <title>Ruddr</title>
    <sparkle:bundleIdentifier>sh.ruddr.app</sparkle:bundleIdentifier>
    <item>
      <title>$version</title>
      <sparkle:version>$number</sparkle:version>
      <sparkle:shortVersionString>$version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$macos</sparkle:minimumSystemVersion>
      <enclosure url="$url" length="$(length "$image")" type="application/octet-stream" sparkle:edSignature="$signed"/>
XML
  printf '      <ruddr:latest>'
  text "$latest"
  cat << XML
</ruddr:latest>
    </item>
  </channel>
</rss>
XML
} > "$work/feed"
# Sparkle reads the signature of all that comes before this comment.
signed=$(signature "$work/feed")
printf '<!-- sparkle-signatures:\nedSignature: %s\nlength: %s\n-->\n' \
  "$signed" "$(length "$work/feed")" > "$work/signatures"
cat "$work/feed" "$work/signatures" > "$feed"
