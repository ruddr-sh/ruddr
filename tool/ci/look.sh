#!/usr/bin/env bash
# Look's first script (L506; .github/workflows/look.yml): the runner's
# system and its version, Flutter's, and one picture of its screen, saved
# into the folder it's given.
uname -srm
flutter --version
case $(uname -s) in Darwin) screencapture -x "$1/screen.png" ;; Linux) import -window root "$1/screen.png" ;; *) LOOK=$1 powershell -NoProfile -Command 'Add-Type -AssemblyName System.Windows.Forms, System.Drawing; $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $p = New-Object System.Drawing.Bitmap $b.Width, $b.Height; [System.Drawing.Graphics]::FromImage($p).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size); $p.Save("$env:LOOK\screen.png")' ;; esac
