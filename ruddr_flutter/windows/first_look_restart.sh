#!/usr/bin/env bash
# Ruddr's first start on a Windows 10 that restarts (A511; startup.md, *The
# first minutes*): from Install WSL to Restart your PC, through the restart,
# to what Ruddr says after it. GitHub's own Windows can't show it: WSL's
# parts of Windows are on there, one that restarts is gone, and none is a
# Windows 10. So this makes one, a virtual machine on GitHub's Linux, through
# the Look workflow (.github/workflows/look.yml), for up to 330 minutes, with
# a run of first_look.sh's in `from` for its package:
#
#   ruddr_flutter/windows/first_look_restart.sh <folder>
#
# The Windows is Microsoft's own evaluation of Windows 10 Enterprise 22H2,
# whose terms it accepts, from Microsoft's own server, and so are its updates.
# They go in on a disk the run makes and throws away: neither they nor the disk
# are ever kept. windows_10/look.py drives it from outside, by its screen, its
# keys and its mouse, through these:
#
#   - as it came, from before November 2022: Update Windows first;
#   - brought up to date, to the last update Windows 10 had for everyone;
#   - restarted by Ruddr's own button, with virtualization on where the runner
#     lets a machine on it have its own;
#   - and by its person, Ruddr closed before it, with virtualization off, then
#     turned on.
#
# What it draws into <folder>:
#
#   report.md    a line for each thing checked: held, failed, or a note
#   *.png        the screen at each stop, named by its part and its stop
#   film/        the screen each 10 s, where it changed, by the time
#   shown.txt    what Ruddr's window says at each stop, as it tells a screen
#                reader
#   *-wsl.txt    what WSL says of itself where each part ends
#   machine.txt  the runner, and qemu.log, what ran on it
set -euo pipefail

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_OS:-}" != Linux ] ||
  [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "first_look_restart.sh: it runs on GitHub's Linux runner alone" >&2
  exit 64
fi
if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: first_look_restart.sh <folder>" >&2
  exit 2
fi
out=$(cd "$1" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
if [ ! -f "$out/Ruddr.msix" ] || [ ! -f "$out/Ruddr.cer" ]; then
  echo "first_look_restart.sh: name in \`from\` a run of first_look.sh's on windows-latest, which makes the package" >&2
  exit 2
fi
# The rest of what the earlier look drew is its own.
find "$out" -mindepth 1 -maxdepth 1 ! -name 'Ruddr.*' -exec rm -rf {} +

# Where the runner has the most room, for some 45 GB of discs and disks.
room() { df --output=avail -B1M "$1" | tail -n 1; }
work=$RUNNER_TEMP/windows-10
if mountpoint -q /mnt && [ "$(room /mnt)" -gt "$(room "$RUNNER_TEMP")" ]; then
  work=/mnt/windows-10
fi
sudo install -d -o "$(id -un)" "$work"
if [ "$(room "$work")" -lt 50000 ]; then
  # GitHub's own copies of what nothing here uses.
  sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc \
    /usr/share/swift /opt/hostedtoolcache/CodeQL
fi

# What runs the machine. The runner's own user may not use its KVM; and a
# Windows can ask its processor what KVM has no answer to, and stop there.
sudo apt-get update -qq
sudo apt-get install -y -qq --no-install-recommends \
  qemu-system-x86 qemu-utils xorriso > /dev/null
sudo chmod 666 /dev/kvm
echo 1 | sudo tee /sys/module/kvm/parameters/ignore_msrs > /dev/null
{
  date
  lscpu
  grep -H . /sys/module/kvm_*/parameters/nested || true
  free -m
  df -h
  qemu-system-x86_64 --version
} > "$out/machine.txt"

# From Microsoft's own servers: the file, its sum as Microsoft gives it, SHA-256
# for Windows (Windows10Enterprise22H2HashValues.pdf) and SHA-1 in an update's
# own name, and where it is.
fetch() {
  local name=$1 sum=$2 from=$3
  curl --proto '=https' -sSfL --retry 5 --retry-all-errors -o "$work/$name" "$from"
  case ${#sum} in
    40) echo "$sum  $work/$name" | sha1sum --check --quiet ;;
    *) echo "$sum  $work/$name" | sha256sum --check --quiet ;;
  esac
}
catalog=https://catalog.s.download.windowsupdate.com/c/msdownload/update/software/secu
# The second needs the first.
updates=(kb5031539.msu kb5066791.msu)
fetches=()
fetch windows.iso ef7312733a9f5d7d51cfa04ac497671995674ca5e1058d5164d6028f0938d668 \
  'https://go.microsoft.com/fwlink/p/?LinkID=2208844&clcid=0x409&culture=en-us&country=US' &
fetches+=($!)
fetch "${updates[0]}" de23c91f483b2e609cec3e4a995639d13205f867 \
  "$catalog/2023/10/ssu-19041.3562-x64_de23c91f483b2e609cec3e4a995639d13205f867.msu" &
fetches+=($!)
fetch "${updates[1]}" 3210d264091be5effb3253d05397c4daefba44c8 \
  "$catalog/2025/10/windows10.0-kb5066791-x64_3210d264091be5effb3253d05397c4daefba44c8.msu" &
fetches+=($!)
for each in "${fetches[@]}"; do wait "$each"; done

exec python3 "$here/windows_10/look.py" "$out" "$work" "${updates[@]}"
