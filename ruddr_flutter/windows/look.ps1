# What the looks on GitHub's Windows share (package_look.ps1, first_look.ps1,
# look_steps.ps1): each reads this file into its own, its folder to write
# into in $Out.
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, Accessibility
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, WindowsBase
Add-Type -ReferencedAssemblies ([Accessibility.IAccessible].Assembly.Location) -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using Accessibility;

// The runner's own mouse, keys and window in front.
public static class Hand {
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(uint does, uint x, uint y, uint data, UIntPtr extra);
  [DllImport("user32.dll")] static extern void keybd_event(byte key, byte scan, uint does, UIntPtr extra);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();

  public static void Click(int x, int y) {
    SetCursorPos(x, y);
    mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
    mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
  }

  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string kind, string title);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr window, int what, out int value, int size);

  // Each window that shows, Windows' own shell's among them, in their order:
  // one that's cloaked (DWMWA_CLOAKED, 14) is up, but not on the screen.
  public static List<IntPtr> ShownWindows() {
    var shown = new List<IntPtr>();
    var window = IntPtr.Zero;
    while ((window = FindWindowEx(IntPtr.Zero, window, null, null)) != IntPtr.Zero) {
      int cloaked;
      DwmGetWindowAttribute(window, 14, out cloaked, 4);
      if (IsWindowVisible(window) && cloaked == 0) shown.Add(window);
    }
    return shown;
  }

  [StructLayout(LayoutKind.Sequential)] struct Place { public int Left, Top, Right, Bottom; }
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr window, out Place place);

  // Those that stand over some of a window, the one in front first.
  public static List<IntPtr> Over(IntPtr window) {
    Place own;
    GetWindowRect(window, out own);
    var over = new List<IntPtr>();
    foreach (var each in ShownWindows()) {
      if (each == window) break;
      Place place;
      if (GetWindowRect(each, out place)
          && Math.Max(own.Left, place.Left) < Math.Min(own.Right, place.Right)
          && Math.Max(own.Top, place.Top) < Math.Min(own.Bottom, place.Bottom)) over.Add(each);
    }
    return over;
  }

  [DllImport("user32.dll")] static extern uint MapVirtualKey(uint key, uint into);

  // Presses $keys together, in their order, each with the keyboard's own code
  // for it, which is what Remote Desktop takes to the other side, and what a
  // terminal needs to take Enter for yours.
  public static void Press(params byte[] keys) {
    foreach (var key in keys) keybd_event(key, (byte)MapVirtualKey(key, 0), 0, UIntPtr.Zero);
    for (var at = keys.Length - 1; at >= 0; at--) {
      keybd_event(keys[at], (byte)MapVirtualKey(keys[at], 0), 2, UIntPtr.Zero);
    }
  }
}

// One thing a window says, and its place on the screen.
public class Said {
  public string Name;
  public int X, Y, Width, Height;
}

// What the app draws, as it tells a screen reader. Flutter's own window tells
// it by IAccessible alone, and UI Automation finds nothing in it (A466).
public static class Reader {
  [DllImport("oleacc.dll")] static extern int AccessibleObjectFromWindow(
      IntPtr window, uint part, ref Guid kind, [MarshalAs(UnmanagedType.IUnknown)] out object found);
  [DllImport("oleacc.dll")] static extern int AccessibleChildren(
      IAccessible parent, int first, int count, [Out] object[] children, out int got);

  // All that $window's inside, OBJID_CLIENT, says by name.
  public static List<Said> Read(IntPtr window) {
    var said = new List<Said>();
    var kind = typeof(IAccessible).GUID;
    object inside;
    if (AccessibleObjectFromWindow(window, 0xFFFFFFFC, ref kind, out inside) == 0) {
      Add(inside as IAccessible, said);
    }
    return said;
  }

  static void Add(IAccessible parent, List<Said> said) {
    if (parent == null) return;
    AddOne(parent, 0, said);
    try {
      var children = new object[parent.accChildCount];
      int got;
      if (children.Length == 0 || AccessibleChildren(parent, 0, children.Length, children, out got) < 0) return;
      for (var at = 0; at < got; at++) {
        if (children[at] is int) AddOne(parent, children[at], said);
        else Add(children[at] as IAccessible, said);
      }
    } catch (Exception) {
      // It went as it was read.
    }
  }

  static void AddOne(IAccessible parent, object child, List<Said> said) {
    try {
      var name = parent.get_accName(child);
      int x, y, width, height;
      parent.accLocation(out x, out y, out width, out height, child);
      if (!string.IsNullOrEmpty(name) && width > 0 && height > 0) {
        said.Add(new Said { Name = name, X = x, Y = y, Width = width, Height = height });
      }
    } catch (Exception) {
      // It went as it was read.
    }
  }
}
'@

# Whether $holds comes true within $seconds, asked each second. What $holds
# runs reads this function's own names before the look's, $end among them.
function Wait-Until([int] $seconds, [scriptblock] $holds) {
  $waitedOut = (Get-Date).AddSeconds($seconds)
  do {
    if (& $holds) { return $true }
    Start-Sleep -Seconds 1
  } while ((Get-Date) -lt $waitedOut)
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
Get-Process -Name SystemPropertiesPerformance -ErrorAction SilentlyContinue |
  Stop-Process -Force -ErrorAction SilentlyContinue

function Save-Screen([string] $as) {
  $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $picture = New-Object System.Drawing.Bitmap $bounds.Width, $bounds.Height
  $graphics = [System.Drawing.Graphics]::FromImage($picture)
  $graphics.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
  $picture.Save((Join-Path $Out "$as.png"), [System.Drawing.Imaging.ImageFormat]::Png)
  $graphics.Dispose()
  $picture.Dispose()
}

$report = Join-Path $Out 'report.md'
$script:failed = 0
# Whether each line that others rest on held, by the name they call it.
$script:done = @{}

function Note([string] $mark, [string] $line) {
  Add-Content -Path $report -Value "- **${mark}** $line" -Encoding UTF8
  Write-Host "${mark}: $line"
}

# Says whether $line holds, as $holds answers, and keeps it as $As for the
# lines that rest on it. One that $Needs a line that didn't hold isn't tried:
# it would fail by that line's cause, and tell nothing of its own.
function Test-Held([string] $line, [scriptblock] $holds, [string] $As = '', [string] $Needs = '') {
  if ($Needs -and -not $script:done[$Needs]) {
    Note 'not shown' "$line What it rests on, above, didn't happen."
    if ($As) { $script:done[$As] = $false }
    return
  }
  $why = ''
  try { $held = [bool](& $holds) } catch { $held = $false; $why = " ($_)" }
  if ($As) { $script:done[$As] = $held }
  if ($held) {
    Note 'held' $line
  } else {
    $script:failed++
    Note 'failed' "$line$why"
  }
}


function Get-Ruddr { Get-Process -Name ruddr -ErrorAction SilentlyContinue }

function Test-Window {
  [bool](Get-Ruddr | Where-Object { $_.MainWindowHandle -ne 0 })
}

# Opens the app as you do from Start: by Windows' own shell, so that it runs
# with your rights, never the look's, which are an administrator's.
function Open-Ruddr {
  Hide-Windows
  Start-Process explorer.exe "shell:AppsFolder\$aumid"
  Wait-Until 90 { Test-Window }
}

function Close-Ruddr {
  Get-Ruddr | Stop-Process -Force
  Wait-Until 30 { -not (Get-Ruddr) } | Out-Null
}

# The app's window, as Windows' accessibility reads it out; none with none.
function Get-AppWindow {
  $app = Get-Ruddr | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if ($app) { [System.Windows.Automation.AutomationElement]::FromHandle($app.MainWindowHandle) }
}

# The windows on the screen that aren't the app's, as a notification's is.
function Get-OtherWindows {
  $ids = @(Get-Ruddr | ForEach-Object { $_.Id })
  [System.Windows.Automation.AutomationElement]::RootElement.FindAll(
    [System.Windows.Automation.TreeScope]::Children,
    [System.Windows.Automation.Condition]::TrueCondition) |
    Where-Object { $ids -notcontains $_.Current.ProcessId }
}


# The windows over Ruddr's, each by its program and its title. What Windows'
# own shell keeps over every window, its taskbar among it, has no title, and
# its notifications come over whatever is open: an older Windows tells you so
# that Ruddr's startup task is on.
function Get-Over {
  $app = Get-Ruddr | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if (-not $app) { return }
  foreach ($handle in [Hand]::Over($app.MainWindowHandle)) {
    try {
      $window = [System.Windows.Automation.AutomationElement]::FromHandle($handle).Current
      $title = $window.Name
      if ($window.ProcessId -eq $app.Id) { continue }
      $program = (Get-Process -Id $window.ProcessId).ProcessName
      if ($program -eq 'explorer' -and -not $title) { continue }
      if ($program -eq 'ShellExperienceHost') { continue }
      "$program, '$title', $($window.ClassName)"
    } catch { continue }
  }
}

# Each stop of the first minutes, by its heading (lib/src/shell/), and what
# its pictures are named.
$stops = [ordered] @{
  'Ruddr needs WSL'                = 'needs-wsl'
  'Installing WSL'                 = 'installing'
  'Restart your PC'                = 'restart'
  "This PC can't run WSL yet"      = 'cannot-run-it'
  'Update Windows first'           = 'old-windows'
  "This PC's rules don't allow it" = 'not-allowed'
  'This PC has an ARM processor'   = 'arm'
  'Setting up Ruddr'               = 'setting-up'
  'Which agent do you use?'        = 'which-agent'
  'Sign in to'                     = 'sign-in'
}

# The stop a window that says $said is at, '' for none.
function Find-Stop([string[]] $said) {
  foreach ($heading in $stops.Keys) {
    if ($said | Where-Object { $_.Contains($heading) }) { return $stops[$heading] }
  }
  return ''
}

# What $window holds under $id, the name its program gives it, which no
# language changes; none where it has none.
function Find-ById($window, [string] $id) {
  if ($null -eq $window) { return $null }
  $window.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
    (New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::AutomationIdProperty, $id)))
}

# What the app's own view, $view, says, each with its name and its place. It
# says nothing until it was asked once, and then a moment later.
function Get-ViewShown([IntPtr] $view) {
  for ($asked = 0; $asked -lt 3; $asked++) {
    $said = [Reader]::Read($view)
    if ($said.Count -gt 1) { break }
    Start-Sleep -Seconds 1
  }
  foreach ($each in $said) {
    $box = New-Object System.Windows.Rect $each.X, $each.Y, $each.Width, $each.Height
    [pscustomobject] @{ Name = $each.Name; Box = $box; Area = $box.Width * $box.Height; Element = $null }
  }
}

# What stands in $windows and has a place on the screen, each with its name.
function Get-Shown($windows) {
  foreach ($window in $windows) {
    if ($null -eq $window) { continue }
    try {
      $all = $window.FindAll([System.Windows.Automation.TreeScope]::Subtree,
        [System.Windows.Automation.Condition]::TrueCondition)
    } catch { continue }
    foreach ($each in $all) {
      try {
        if ($each.Current.ClassName -eq 'FLUTTERVIEW') {
          Get-ViewShown ([IntPtr] $each.Current.NativeWindowHandle)
        }
        $box = $each.Current.BoundingRectangle
        if (-not $each.Current.Name -or $box.IsEmpty) { continue }
        [pscustomobject] @{ Name = $each.Current.Name; Box = $box; Area = $box.Width * $box.Height; Element = $each }
      } catch { continue }
    }
  }
}

# The smallest thing in $windows whose name holds $words; none where none
# does.
function Find-Shown($windows, [string] $words) {
  $like = '*' + [System.Management.Automation.WildcardPattern]::Escape($words) + '*'
  Get-Shown $windows | Where-Object { $_.Name -like $like } |
    Sort-Object Area | Select-Object -First 1
}

# Clicks $box, a place on the screen, in its middle, as you do; and $found.
function Invoke-ClickIn($box) {
  [Hand]::Click([int] ($box.X + $box.Width / 2), [int] ($box.Y + $box.Height / 2))
}
function Invoke-Click($found) { Invoke-ClickIn $found.Box }

# Writes what $windows say by name into shown.txt.
function Save-Shown([string] $moment, $windows) {
  $names = @(Get-Shown $windows | ForEach-Object { $_.Name -replace '\s+', ' ' }) -join "`n"
  Add-Content -Path (Join-Path $Out 'shown.txt') -Value "== $moment`n$names`n" -Encoding UTF8
}

function Test-Server {
  try {
    (Invoke-WebRequest 'http://localhost:8740/readyz' -UseBasicParsing -TimeoutSec 5).StatusCode -eq 200
  } catch { $false }
}

# Waits $seconds at most until the server in WSL answers. The app starts a
# WSL that stopped by itself, as while the packages were built (A459).
function Wait-Server([int] $seconds) {
  Wait-Until $seconds { Test-Server }
}

# Brings $window in front by a click on its title, in the empty part before
# its buttons, as you do, and whether it is: Windows gives a program that
# asks for the front only its button's flash in the taskbar.
function Set-WindowFront($window) {
  $box = $window.Current.BoundingRectangle
  $handle = [IntPtr] $window.Current.NativeWindowHandle
  [Hand]::Click([int] ($box.X + $box.Width * 0.7), [int] ($box.Y + 14))
  return Wait-Until 5 { [Hand]::GetForegroundWindow() -eq $handle }
}

function Set-Front {
  $app = Get-AppWindow
  if (-not $app) { return $false }
  return Set-WindowFront $app
}

# The identity package.sh gives a package with none of the Store's named.
$identity = 'Ruddr.Test'

# Signs $packages with a certificate made for them alone, and keeps in the
# file $public what a PC that installs one has to trust.
function Add-Signature([string[]] $packages, [string] $public) {
  $certificate = New-SelfSignedCertificate -Type Custom -Subject 'CN=Ruddr Test' `
    -KeyUsage DigitalSignature -FriendlyName 'Ruddr look' `
    -CertStoreLocation 'Cert:\CurrentUser\My' `
    -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
  try {
    $signtool = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\bin\10.*\x64\signtool.exe' |
      Select-Object -Last 1
    foreach ($package in $packages) {
      & $signtool.FullName sign /fd SHA256 /sha1 $certificate.Thumbprint $package | Out-Host
      if ($LASTEXITCODE -ne 0) { throw "signtool failed on $package" }
    }
    Export-Certificate -Cert $certificate -FilePath $public | Out-Null
  } finally {
    Remove-Item "Cert:\CurrentUser\My\$($certificate.Thumbprint)"
  }
}

# Has this PC trust what $public is the certificate of, or no more.
function Add-Trust([string] $public) {
  Import-Certificate -FilePath $public -CertStoreLocation 'Cert:\LocalMachine\TrustedPeople' | Out-Null
}
function Remove-Trust([string] $public) {
  Remove-Item "Cert:\LocalMachine\TrustedPeople\$((Get-PfxCertificate $public).Thumbprint)"
}

# Installs the app's package at $path for this user.
function Install-Ruddr([string] $path) {
  Add-AppxPackage -Path $path
  Find-Installed
}

# Names what Windows has of the app's package: the package, what starts it, and
# its own folder, with the files the app keeps there.
function Find-Installed {
  $script:installed = Get-AppxPackage -Name $identity
  $script:family = $installed.PackageFamilyName
  $script:aumid = "$family!Ruddr"
  $script:data = Join-Path $env:LOCALAPPDATA "Packages\$family"
  $script:kept = "$data\LocalState\ruddr"
}

# Windows' own first page, its privacy settings, covers a new person's whole
# screen, as it does the runner's on Windows 11: closed, and never shown.
function Hide-PrivacyPage {
  $first = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OOBE'
  New-Item $first -Force | Out-Null
  Set-ItemProperty $first DisablePrivacyExperience 1 -Type DWord
  Get-Process -Name WWAHost, UserOOBEBroker -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep -Seconds 3
}

# What Windows asks before it gives a program an administrator's rights:
# someone who is one, 5 for its usual prompt or 0 for none, given at once;
# and someone who isn't, 0 to refuse. A prompt stands on the desktop, where
# it can be drawn, never on Windows' own.
$policies = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
function Set-Prompts([int] $administrator, [int] $plain) {
  Set-ItemProperty $policies ConsentPromptBehaviorAdmin $administrator -Type DWord
  Set-ItemProperty $policies ConsentPromptBehaviorUser $plain -Type DWord
  Set-ItemProperty $policies PromptOnSecureDesktop 0 -Type DWord
}

# Whether one stands.
function Test-Prompt { [bool](Get-Process -Name consent -ErrorAction SilentlyContinue) }

# Ends the prompt that stands, unanswered: Windows lets no program's key
# reach it, and it doesn't go by itself.
$end = {
  Start-Sleep -Seconds 2
  & cmd.exe /c 'taskkill /F /IM consent.exe >nul 2>&1'
}
