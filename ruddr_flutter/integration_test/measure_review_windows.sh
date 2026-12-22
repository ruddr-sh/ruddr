#!/usr/bin/env bash
# The review measure on the owner's Windows, from WSL (A297; A273's ruling
# 7; review.md, *Round 5*'s *Loading*): a tool run when asked, never part
# of the app's suite or a land's check.
#
#   integration_test/measure_review_windows.sh <side> <tree> [<cloud>] [<rounds>]
#
# Copies <tree>'s ruddr_flutter and ruddr_client, a checkout of the side to
# measure, into %TEMP%\reviewmeasure\<side>, with this folder's measure in
# its integration_test, so a side from before the measure runs it the same,
# and the cloud's packages that side reads by path, from <cloud>, the folder
# of the cloud's packages, kept apart from the app. A side from L500 on
# reads none, its cloud's client from pub.dev, and names no <cloud>: '' for
# none before <rounds>.
# It patches the copy's runner to show its window off screen at the bottom,
# never activated, builds it in profile mode with
# `-t integration_test/measure_review.dart`, and runs it <rounds> times (3)
# with the review whole and with A225 picked, each run's report in
# %TEMP%\reviewmeasure\<side>-<whole|pick>-<round>.json. It stops each run by
# its pid once its report is there. Run the sides back to back, under the
# same load. Remove %TEMP%\reviewmeasure once the unit lands.
#
# Nothing in it takes focus, and a run stops itself, saying so in its
# report, if its window becomes the foreground window or another comes in
# front (measure_review.dart). The focus's process is read before and after
# each run too; a change there, or a run that stopped itself, stops them all.
set -euo pipefail
side=$1
tree=$(cd "$2" && pwd)
cloud=${3:-}
# The cloud's packages this side's pubspecs read by path: one side may read
# more of them than another.
packages=$(sed -n 's|^ *path: \.\./ruddr_cloud/||p' \
  "$tree/ruddr_flutter/pubspec.yaml" "$tree/ruddr_client/pubspec.yaml" |
  sort -u)
for package in $packages; do
  if [ ! -f "$cloud/$package/pubspec.yaml" ]; then
    echo "measure_review_windows.sh: no $package in the cloud's folder," \
      "${cloud:-(none named)}: pass it after <tree>" >&2
    exit 64
  fi
done
if [ -n "$packages" ]; then
  cloud=$(cd "$cloud" && pwd)
fi
rounds=${4:-3}
here=$(cd "$(dirname "$0")/.." && pwd)
cmd=/mnt/c/Windows/System32/cmd.exe
powershell=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
flutter='C:\src\flutter\bin\flutter.bat'
temp=$(cd /mnt/c && wslpath "$("$cmd" /c 'echo %TEMP%' | tr -d '\r')")
root=$temp/reviewmeasure
dest=$root/$side
win() { wslpath -w "$1"; }

# A copy each run, mirrored by Windows' own robocopy, its build kept for
# the next: WSL's cp and rsync can't set a file's mode or time there. The
# plugins' links in each ephemeral folder, which Windows can't follow, are
# made again by the build; with no retries, a file it can't copy fails the
# copy at once rather than after a million. A robocopy exit under 8 is a
# copy made.
copy() {
  local status=0
  (cd /mnt/c && "$cmd" /c robocopy "$(win "$1")" "$(win "$2")" /MIR \
    /XD build .dart_tool ephemeral /R:0 /W:0 /NFL /NDL /NJH /NJS /NP \
    > /dev/null) || status=$?
  [ "$status" -lt 8 ]
}
copy "$tree/ruddr_flutter" "$dest/ruddr_flutter"
copy "$tree/ruddr_client" "$dest/ruddr_client"
for package in $packages; do
  copy "$cloud/$package" "$dest/ruddr_cloud/$package"
done
cp "$here/integration_test/review_measure.dart" \
  "$here/integration_test/measure_review.dart" \
  "$dest/ruddr_flutter/integration_test/"
if [ ! -f "$root/a225.json" ]; then
  (cd "$here" && dart run integration_test/measure_review_fixture.dart \
    "$root/a225.json")
fi

# The runner: shown off screen at the bottom, never activated; the first
# ShowWindow takes what started it asks, Start-Process's -WindowStyle
# Hidden below, whatever it says, then it shows without activating; at the
# size A273 measured.
python3 - "$dest/ruddr_flutter/windows/runner" << 'PY'
import pathlib
import sys

runner = pathlib.Path(sys.argv[1])
window = runner / 'flutter_window.cpp'
text = window.read_text()
anchor = '  // The window stays hidden until'
assert text.count(anchor) == 1, 'flutter_window.cpp changed: patch it anew'
window.write_text(text.replace(anchor, '''  // The review measure's: off screen at the bottom, never activated.
  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    ::ShowWindow(GetHandle(), SW_HIDE);
    ::SetWindowPos(GetHandle(), HWND_BOTTOM, -2700, 0, 0, 0,
                   SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
  });

''' + anchor))
main = runner / 'main.cpp'
text = main.read_text()
for was, now in [
    ('Win32Window::Size size(1280, 800);', 'Win32Window::Size size(2560, 1040);'),
    ('window.Create(L"Ruddr", origin, size)',
     'window.Create(L"Ruddr review measure", origin, size)'),
]:
    assert text.count(was) == 1, 'main.cpp changed: patch it anew'
    text = text.replace(was, now)
main.write_text(text)
PY

(cd "$dest/ruddr_flutter" &&
  "$cmd" /c "$flutter build windows --profile -t integration_test\\measure_review.dart" |
  tr -d '\r' | tail -3)
exe=$dest/ruddr_flutter/build/windows/x64/runner/Profile/ruddr.exe

# The process that holds the keyboard's focus, the foreground window's, by
# its id and name, as UI Automation reads it: read only, nothing compiled.
front() {
  (cd /mnt/c && "$powershell" -NoProfile -Command \
    'Add-Type -AssemblyName UIAutomationClient; $e = [System.Windows.Automation.AutomationElement]::FocusedElement; if ($e) { $p = Get-Process -Id $e.Current.ProcessId; "$($p.Id) $($p.ProcessName)" } else { "none" }' |
    tr -d '\r')
}

for round in $(seq 1 "$rounds"); do
  for how in whole pick; do
    out=$root/$side-$how-$round.json
    rm -f "$out"
    before=$(front)
    args="'--fixture=$(win "$root/a225.json")','--out=$(win "$out")'"
    [ "$how" = pick ] && args="$args,'--pick'"
    pid=$(cd /mnt/c && "$powershell" -NoProfile -Command \
      "(Start-Process -FilePath '$(win "$exe")' -ArgumentList $args -WindowStyle Hidden -PassThru).Id" |
      tr -d '\r')
    for _ in $(seq 1 300); do
      [ -s "$out" ] && break
      sleep 1
    done
    (cd /mnt/c && "$powershell" -NoProfile -Command \
      "Stop-Process -Id $pid -Force -ErrorAction SilentlyContinue")
    after=$(front)
    echo "$side $how $round: $(cat "$out" 2> /dev/null || echo 'no report')"
    # A run that took the foreground, or saw another come in front, stops
    # them all, saying what's in front now.
    if [ "$after" != "$before" ] || grep -q '"stopped"' "$out" 2> /dev/null; then
      echo "stopped: in front before, $before; after, $after"
      exit 1
    fi
  done
done
