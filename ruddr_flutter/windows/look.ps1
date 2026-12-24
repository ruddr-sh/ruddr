# What the looks on GitHub's Windows share (package_look.ps1, look_steps.ps1):
# each reads this file into its own, its folder to write into in $Out.
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

# Whether $holds comes true within $seconds, asked each second.
function Wait-Until([int] $seconds, [scriptblock] $holds) {
  $end = (Get-Date).AddSeconds($seconds)
  do {
    if (& $holds) { return $true }
    Start-Sleep -Seconds 1
  } while ((Get-Date) -lt $end)
  return $false
}

# Puts every window away, the runner's own terminal among them, which stands
# over whatever opens after it and takes its keys.
function Hide-Windows {
  (New-Object -ComObject Shell.Application).MinimizeAll() | Out-Null
  Start-Sleep -Seconds 1
}

# The runner's own message, on its paging file, and the window it comes from:
# up before any look begins, over what opens, and MinimizeAll leaves it
# (A476).
Get-Process -Name SystemPropertiesPerformance -ErrorAction SilentlyContinue | Stop-Process -Force

function Save-Screen([string] $as) {
  $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $picture = New-Object System.Drawing.Bitmap $bounds.Width, $bounds.Height
  $graphics = [System.Drawing.Graphics]::FromImage($picture)
  $graphics.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
  $picture.Save((Join-Path $Out "$as.png"), [System.Drawing.Imaging.ImageFormat]::Png)
  $graphics.Dispose()
  $picture.Dispose()
}
