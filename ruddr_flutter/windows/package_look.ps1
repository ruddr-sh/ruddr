# Goes through the Windows app's packages on a GitHub runner, for
# package_look.sh, which makes them and says what it draws. A run whose
# every check held ends with 0; one that shows less than all of it says so in
# its report.
param(
  [Parameter(Mandatory = $true)] [string] $First,
  [Parameter(Mandatory = $true)] [string] $Call,
  [Parameter(Mandatory = $true)] [string] $Next,
  [Parameter(Mandatory = $true)] [string] $Out,
  # The runner's WSL that can take the server; none for one that can't.
  [string] $Distro = ''
)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') {
  Write-Host 'package_look.ps1: it runs on a GitHub runner alone'
  exit 64
}
$env:WSL_UTF8 = '1'
. (Join-Path $PSScriptRoot 'look.ps1')
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, WindowsBase, System.Security
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

[ComImport, Guid("53E31837-6600-4A81-9395-75CFFE746F94")]
[InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface INotificationActivationCallback {
  void Activate(
    [MarshalAs(UnmanagedType.LPWStr)] string app,
    [MarshalAs(UnmanagedType.LPWStr)] string args,
    IntPtr data,
    uint count);
}

public static class ToastClick {
  // What Windows does as you click a notification: it makes the class the
  // app's manifest names, starting the app when it has gone, and calls it.
  public static void Send(string activator, string app, string args) {
    var type = Type.GetTypeFromCLSID(new Guid(activator), true);
    ((INotificationActivationCallback)Activator.CreateInstance(type))
        .Activate(app, args, IntPtr.Zero, 0);
  }
}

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

  // Win and N, which open the notification centre, and shut an open one.
  public static void TurnCentre() {
    keybd_event(0x5B, 0, 0, UIntPtr.Zero);
    keybd_event(0x4E, 0, 0, UIntPtr.Zero);
    keybd_event(0x4E, 0, 2, UIntPtr.Zero);
    keybd_event(0x5B, 0, 2, UIntPtr.Zero);
  }
}
'@

$name = 'Ruddr.Test'
$publisher = 'CN=Ruddr Test'
$activator = 'fd395e00-15e8-4594-9056-e2142725eae1'
$report = Join-Path $Out 'report.md'
$maker = 'LEMON& SOFTWARE LTDA'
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

function Open-Ruddr {
  Hide-Windows
  Start-Process "shell:AppsFolder\$aumid"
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

# The windows of Windows' own shell that show, a notification's and their
# centre's: by their handles, since neither the desktop's list of windows nor
# what stands at a place on it names them (A476).
function Get-ShellWindows {
  foreach ($handle in [Hand]::ShownWindows()) {
    try {
      $window = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
      if ((Get-Process -Id $window.Current.ProcessId).ProcessName -eq 'ShellExperienceHost') { $window }
    } catch { continue }
  }
}

# What $window holds under $id, the name its program gives it, which no
# language changes; none where it has none.
function Find-ById($window, [string] $id) {
  if ($null -eq $window) { return $null }
  $window.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
    (New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::AutomationIdProperty, $id)))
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

# Clicks $found in its middle, as you do.
function Invoke-Click($found) {
  $box = $found.Box
  [Hand]::Click([int] ($box.X + $box.Width / 2), [int] ($box.Y + $box.Height / 2))
}

# Writes what $windows say by name into shown.txt, for a line that found
# nothing to click there.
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

# Brings the app's window in front by a click on its title, in the empty part
# before its buttons, as you do, and whether it is: Windows gives a program
# that asks for the front only its button's flash in the taskbar.
function Set-Front {
  $app = Get-Ruddr | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if (-not $app) { return $false }
  $box = (Get-AppWindow).Current.BoundingRectangle
  [Hand]::Click([int] ($box.X + $box.Width * 0.7), [int] ($box.Y + 14))
  return Wait-Until 5 { [Hand]::GetForegroundWindow() -eq $app.MainWindowHandle }
}

# Draws the page $page of Windows' Settings where it names Ruddr, and says
# how it names it, in shown.txt.
function Save-Settings([string] $page, [string] $as) {
  $settings = { Get-OtherWindows | Where-Object { $_.Current.Name -eq 'Settings' } }
  try {
    Hide-Windows
    Start-Process "ms-settings:$page"
    # Installed apps draws only the rows that show, of a list longer than its
    # window: its own search box, which Startup hasn't, brings Ruddr's up.
    $search = 'SystemSettings_StorageSense_AppSizesListFilter_DisplayStringValue'
    Wait-Until 30 {
      $box = & $settings | ForEach-Object { Find-ById $_ $search } | Select-Object -First 1
      if ($box) {
        $box.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue('Ruddr')
      }
      Find-Shown (& $settings) 'Ruddr'
    } | Out-Null
    foreach ($row in Get-Shown (& $settings) | Where-Object { $_.Name -like '*Ruddr*' }) {
      $pattern = $null
      if ($row.Element.TryGetCurrentPattern(
          [System.Windows.Automation.ScrollItemPattern]::Pattern, [ref] $pattern)) {
        $pattern.ScrollIntoView()
        Start-Sleep -Seconds 1
        break
      }
    }
    Save-Screen $as
    Save-Shown "Settings, $page" (& $settings)
  } catch {
    Note 'note' "Settings' $page couldn't be drawn: $_"
  } finally {
    Get-Process -Name SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force
  }
}

# Every rule in the store $store of Windows' firewall that names the package,
# whatever the rule itself is called: its name, direction, action, whether
# it's on, its networks, its port, its program and its package.
function Get-FirewallRules([string] $store) {
  $programs = @{}
  foreach ($filter in Get-NetFirewallApplicationFilter -PolicyStore $store) {
    $programs[$filter.InstanceID] = $filter
  }
  foreach ($rule in Get-NetFirewallRule -PolicyStore $store) {
    $filter = $programs[$rule.InstanceID]
    if ("$($rule.Name) $($rule.DisplayName) $($rule.Group) $($filter.Program) $($filter.Package)" -notmatch 'ruddr') { continue }
    $port = $rule | Get-NetFirewallPortFilter
    [pscustomobject] @{
      Store     = $store
      Name      = $rule.Name
      Shown     = $rule.DisplayName
      Direction = "$($rule.Direction)"
      Action    = "$($rule.Action)"
      On        = "$($rule.Enabled)"
      Networks  = "$($rule.Profile)"
      Port      = "$($port.Protocol) $($port.LocalPort)"
      Program   = $filter.Program
      Package   = $filter.Package
    }
  }
}

function Add-Firewall([string] $moment, [string] $words) {
  Add-Content -Path (Join-Path $Out 'firewall.txt') -Value "== $moment`n$words`n" -Encoding UTF8
}

# Writes what Windows holds for the package at $moment into firewall.txt,
# whatever the checks of it say after, which read it in $script:rules: null
# where a store couldn't be read, so that none takes it for no rule.
function Save-Firewall([string] $moment) {
  $script:rules = @()
  foreach ($store in 'PersistentStore', 'ActiveStore') {
    try {
      $held = @(Get-FirewallRules $store)
      $words = ($held | Format-List | Out-String -Width 400).Trim()
      if (-not $words) { $words = 'none' }
      if ($null -ne $script:rules) { $script:rules += $held }
    } catch {
      $script:rules = $null
      $words = "the look couldn't read it: $_"
    }
    Add-Firewall "$moment, $store" $words
  }
}

function Get-SavedRules {
  if ($null -eq $script:rules) { throw "the firewall couldn't be read" }
  $script:rules
}

# The rules last saved that aren't among $before, saved earlier: those that
# Windows made of its own since.
function Get-MadeSince($before) {
  if ($null -eq $before) { throw "the firewall couldn't be read" }
  $known = @($before | ForEach-Object { "$($_.Store) $($_.Name)" })
  Get-SavedRules | Where-Object { $known -notcontains "$($_.Store) $($_.Name)" }
}

# Whether the app listens for your phone on this PC's own address: WSL keeps
# the server's own on localhost.
function Test-Listening {
  $ids = @(Get-Ruddr | ForEach-Object { $_.Id })
  [bool](Get-NetTCPConnection -LocalPort 8744 -State Listen -ErrorAction SilentlyContinue |
    Where-Object { $ids -contains $_.OwningProcess })
}

# Whether Windows' own ask about the firewall is on the screen.
function Test-Asked {
  [bool](Get-Process | Where-Object { $_.MainWindowTitle -eq 'Windows Security' })
}

# Has the app listen as it starts, as it does once Pair a phone was opened,
# and what it kept before dropped, so that this start's is what is read;
# then waits for $says in what it keeps, and draws the screen as $as, with
# the windows on it, Windows' own ask among them.
function Open-Listening([string] $as, [string] $says) {
  New-Item -ItemType Directory -Force $kept | Out-Null
  [System.IO.File]::WriteAllText("$kept\wifi.json", '{"allowed":true}')
  $read = (Open-Ruddr) -and (Wait-Until 60 {
      try { (Get-Content "$kept\wifi.json" -Raw).Contains($says) } catch { $false }
    })
  Start-Sleep -Seconds 5
  Save-Screen $as
  $windows = Get-Process | Where-Object { $_.MainWindowTitle } |
    ForEach-Object { "$($_.ProcessName): $($_.MainWindowTitle)" }
  Add-Firewall "$as, the windows" ($windows -join "`n")
  Add-Firewall "$as, what the app read for itself" (Get-Content "$kept\wifi.json" -Raw -ErrorAction SilentlyContinue)
  return $read
}

# Checks the firewall with $version of the package installed: Windows has the
# rule for that version's program, and none for another's; the app reads for
# itself that it may answer; and as it listens, Windows makes no rule of its
# own, as its ask's answer does.
function Test-Firewall([string] $version) {
  Save-Firewall "$version installed"
  $program = Join-Path (Get-AppxPackage -Name $name).InstallLocation 'ruddr.exe'
  Add-Firewall "$version's program" $program
  Test-Held "Windows' firewall lets $version answer on TCP 8744 alone, on Private networks and a workplace's." {
    $own = @(Get-SavedRules | Where-Object { $_.Program -eq $program })
    $own.Count -gt 0 -and -not ($own | Where-Object {
        $_.Direction -ne 'Inbound' -or $_.Action -ne 'Allow' -or $_.On -ne 'True' -or
        $_.Port -ne 'TCP 8744' -or $_.Networks -ne 'Domain, Private'
      })
  }
  Test-Held "It holds no rule for another version than $version." {
    -not (Get-SavedRules | Where-Object { $_.Program -like '*\ruddr.exe' -and $_.Program -ne $program })
  }
  $before = $script:rules
  Test-Held "$version reads for itself, as it starts, that the firewall lets it answer." {
    Open-Listening "firewall-$version" '"let":"allowed"'
  }
  Test-Held "$version listens for your phone on a Private network." -As 'listens' {
    Wait-Until 15 { Test-Listening }
  }
  Close-Ruddr
  Save-Firewall "$version listened"
  Test-Held "Windows makes no rule of its own as $version listens on a Private network." {
    -not (Get-MadeSince $before)
  }
}

# Checks what $version does as its network turns Public, as at a café, where
# the package's rule doesn't hold and Windows would ask of itself: it listens
# only while the network is Private, and Windows neither asks nor makes a
# rule. What Windows made goes after, so that what the package leaves is its
# own; and the network is Private again.
function Test-Public([string] $version) {
  $before = $null
  try {
    Save-Firewall "$version, before a Public network"
    $before = $script:rules
    Open-Listening 'firewall-private' '"let":"allowed"' | Out-Null
    Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Public
    Test-Held "As its network turns Public, $version stops listening." -Needs 'listens' {
      Wait-Until 60 { -not (Test-Listening) }
    }
    Start-Sleep -Seconds 5
    Save-Screen 'firewall-turned-public'
    Test-Held 'And Windows asks nothing as it turns.' { -not (Test-Asked) }
    Get-Process -Name PickerHost -ErrorAction SilentlyContinue | Stop-Process -Force
    Close-Ruddr
    Test-Held "Started on a Public network, $version reads for itself that its mark keeps the phone out, and doesn't listen." {
      (Open-Listening 'firewall-public' '"public":true') -and -not (Test-Listening)
    }
    Test-Held 'And Windows asks nothing there.' { -not (Test-Asked) }
    Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private
    Test-Held "As its network turns Private, $version listens." -Needs 'listens' {
      Wait-Until 60 { Test-Listening }
    }
  } catch {
    Note 'note' "The look at a Public network ended early: $_"
  } finally {
    Close-Ruddr
    Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private -ErrorAction SilentlyContinue
  }
  Start-Sleep -Seconds 2
  Save-Firewall "$version, after a Public network"
  Test-Held 'Windows made no rule of its own through all of that.' { -not (Get-MadeSince $before) }
  try {
    Get-MadeSince $before | Where-Object { $_.Store -eq 'PersistentStore' } |
      ForEach-Object { Remove-NetFirewallRule -Name $_.Name }
  } catch { Write-Host "What Windows made wasn't taken out: $_" }
}

# The pairing's token, as the package keeps it among what its storage locks
# to this user of Windows', in one file: a digest of it alone, as the file
# is another each time anything in it is kept again; '' with none.
function Get-Token {
  $file = Get-ChildItem -Path "$data\LocalCache\Roaming" -Recurse -Filter 'flutter_secure_storage.dat' -ErrorAction SilentlyContinue |
    Select-Object -First 1
  if (-not $file) { return '' }
  $plain = [System.Security.Cryptography.ProtectedData]::Unprotect(
    [System.IO.File]::ReadAllBytes($file.FullName), $null, 'CurrentUser')
  $token = ([System.Text.Encoding]::UTF8.GetString($plain) | ConvertFrom-Json).'ruddr.pairing.token'
  if (-not $token) { return '' }
  $digest = [System.Security.Cryptography.SHA256]::Create()
  [System.BitConverter]::ToString($digest.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($token)))
}

# The call's notification that Windows holds now, or none: what a click on
# it gives the app, and its first line.
function Get-Toast {
  $shown = [Windows.UI.Notifications.ToastNotificationManager]::History.GetHistory($aumid)
  foreach ($toast in $shown) {
    $xml = [xml] $toast.Content.GetXml()
    return [pscustomobject] @{
      Launch  = $xml.toast.launch
      Heading = @($xml.GetElementsByTagName('text'))[0].InnerText
    }
  }
}

# The notification centre, while it's open.
function Get-Centre {
  Get-ShellWindows | Where-Object { Find-ById $_ 'NotificationCenterGrid' } | Select-Object -First 1
}

# Opens the notification centre, or shuts it, where it isn't so already, and
# whether it's so then. One that opened and can't be known is drawn, said in
# shown.txt and shut by the same keys, never left over the app's window.
function Set-Centre([bool] $open) {
  if ([bool] (Get-Centre) -eq $open) { return $true }
  [Hand]::TurnCentre()
  $so = Wait-Until 10 { [bool] (Get-Centre) -eq $open }
  if (-not $so -and $open) {
    Save-Screen 'centre-not-known'
    Save-Shown "The shell's windows, with no centre known among them" (Get-ShellWindows)
    [Hand]::TurnCentre()
  }
  Start-Sleep -Seconds 1
  return $so
}

# Turns off Do not disturb, which the runner starts with, and which keeps a
# notification from the screen: whether a PC of yours has it on is yours.
function Stop-DoNotDisturb {
  try {
    if (-not (Set-Centre $true)) { throw "the notification centre couldn't be opened" }
    $button = Find-ById (Get-Centre) 'DoNotDisturbButton'
    if (-not $button) {
      Save-Shown 'The notification centre, with no switch for Do not disturb' (Get-Centre)
      throw 'its switch was not found'
    }
    $switch = $button.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
    if ($switch.Current.ToggleState -eq 'On') { $switch.Toggle() }
    Start-Sleep -Seconds 1
    Save-Screen 'do-not-disturb'
    Note 'note' "Do not disturb is $($switch.Current.ToggleState.ToString().ToLower())."
  } catch {
    Note 'note' "Do not disturb couldn't be turned off: $_."
  }
  if (-not (Set-Centre $false)) { Note 'note' "The notification centre couldn't be shut." }
}

# Clicks the call's notification, on the screen, or else in the notification
# centre, where it goes after a few seconds. Where it was, or '' where
# neither shows it.
function Invoke-Toast {
  $heading = (Get-Toast).Heading
  $found = Find-Shown (Get-ShellWindows) $heading
  $where = 'on the screen'
  if (-not $found) {
    $where = 'in the notification centre'
    if (Set-Centre $true) { $found = Find-Shown (Get-Centre) $heading }
  }
  $script:clicks++
  Save-Screen "click-$($script:clicks)"
  if (-not $found) {
    Save-Shown "No notification to click that says '$heading'" (Get-ShellWindows)
    Set-Centre $false | Out-Null
    return ''
  }
  Invoke-Click $found
  return $where
}
$script:clicks = 0

# Clicks the notification, or sends the app the click as Windows does where
# none shows, and says which.
function Send-Click {
  $launch = (Get-Toast).Launch
  $where = ''
  try { $where = Invoke-Toast } catch { Write-Host "No notification was clicked: $_" }
  $script:done['clicked'] = [bool] $where
  if ($where) {
    Note 'note' "The next click was made $where."
  } else {
    [ToastClick]::Send($activator, $aumid, $launch)
    Note 'note' 'The next click was sent to the app as Windows sends it: no notification showed to click.'
  }
}

Set-Content -Path $report -Value "# The Windows package, on $([System.Environment]::OSVersion.VersionString)`n" -Encoding UTF8

# A certificate of this run's, which signs the three and is trusted here.
$certificate = New-SelfSignedCertificate -Type Custom -Subject $publisher `
  -KeyUsage DigitalSignature -FriendlyName 'Ruddr look' `
  -CertStoreLocation 'Cert:\CurrentUser\My' `
  -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
$public = Join-Path $env:RUNNER_TEMP 'ruddr-look.cer'
Export-Certificate -Cert $certificate -FilePath $public | Out-Null
Import-Certificate -FilePath $public -CertStoreLocation 'Cert:\LocalMachine\TrustedPeople' | Out-Null
$signtool = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\bin\10.*\x64\signtool.exe' |
  Select-Object -Last 1
foreach ($package in $First, $Call, $Next) {
  & $signtool.FullName sign /fd SHA256 /sha1 $certificate.Thumbprint $package
  if ($LASTEXITCODE -ne 0) { throw "signtool failed on $package" }
}

# Installed, and started for the first time.
Add-AppxPackage -Path $First
$installed = Get-AppxPackage -Name $name
$family = $installed.PackageFamilyName
$aumid = "$family!Ruddr"
$data = Join-Path $env:LOCALAPPDATA "Packages\$family"
$real = Join-Path $env:LOCALAPPDATA 'ruddr'
$kept = "$data\LocalState\ruddr"
$task = "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\$family\RuddrSignIn"
Test-Held '1.0.0 installs, and its window opens.' { Open-Ruddr }
Test-Held "Its program says it's $maker's, as Windows names it where it asks about the app." {
  (Get-Item (Join-Path $installed.InstallLocation 'ruddr.exe')).VersionInfo.CompanyName -eq $maker
}
$manifest = (Get-AppxPackageManifest -Package $installed.PackageFullName).Package
Note 'note' "Windows calls the package '$($manifest.Properties.DisplayName)', from '$($manifest.Properties.PublisherDisplayName)'."
Start-Sleep -Seconds 5
Save-Screen '1-first-start'
Save-Shown 'The first window' (Get-AppWindow)

if ($Distro) {
  Test-Held 'It sets its server up in WSL, which then answers.' -As 'server' { Wait-Server 480 }
  if (-not $script:done['server']) {
    Save-Screen 'server-not-up'
    Save-Shown "The first window, with no server" (Get-AppWindow)
    Close-Ruddr
    Start-Process wsl.exe -ArgumentList '-d', $Distro, '--exec', 'sleep', '1800' -WindowStyle Hidden
    Test-Held 'Opened again with WSL kept running, it sets its server up, which then answers.' -As 'server' {
      (Open-Ruddr) -and (Wait-Server 300)
    }
  }
  Test-Held "Nothing of the archive is left in WSL's temporary folder." -Needs 'server' {
    (& wsl.exe -d $Distro --exec sh -c 'ls -d /tmp/tmp.*/ruddr* 2>/dev/null | wc -l').Trim() -eq '0'
  }
  Test-Held "The pairing's token is kept in the package's folder." -As 'token' -Needs 'server' {
    Wait-Until 60 { Get-Token }
  }
  Test-Held 'The distro its server runs in is kept there, for its start at sign-in.' -Needs 'server' {
    Wait-Until 60 { (Test-Path "$kept\wsl.json") -and (Get-Content "$kept\wsl.json" -Raw).Contains($Distro) }
  }
  Test-Held "The server's first backup goes to the real local app data." -As 'backup' -Needs 'server' {
    Wait-Until 300 { [bool](Get-ChildItem "$real\backups" -ErrorAction SilentlyContinue) }
  }
  Save-Screen '2-server-up'
  Save-Shown 'The window once its server is up' (Get-AppWindow)
} else {
  Note 'not shown' "The server set up in WSL, the pairing's token and the backups: this runner's WSL couldn't take the server (wsl.log)."
}
Test-Held "Its files are in the package's own folder." {
  Wait-Until 30 { [bool](Get-ChildItem $kept -Filter '*.json' -ErrorAction SilentlyContinue) }
}
Test-Held 'The real local app data holds none of them.' {
  -not (Get-ChildItem $real -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'backups' })
}
Test-Held 'It writes no Run key.' {
  $run = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue
  -not ($run -and $run.PSObject.Properties['Ruddr'])
}
Test-Held 'Its startup task is registered, and on.' {
  Wait-Until 30 { (Test-Path $task) -and ((Get-ItemProperty $task).State -in 2, 4) }
}
Close-Ruddr
Save-Settings 'startupapps' 'settings-startup'
Save-Settings 'appsfeatures' 'settings-installed'

# The way in for your phone. The runner's network is marked Private first,
# as a Wi-Fi of yours is; a Public one keeps the phone out.
try {
  Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private
} catch {
  Note 'note' "The runner's network couldn't be marked Private: $_"
}
# The firewall as on a PC of yours: on, and asking as an app listens that no
# rule lets in. A Windows Server, as the runner is, comes with that ask off.
try {
  Set-NetFirewallProfile -All -Enabled True -DefaultInboundAction Block -NotifyOnListen True
} catch {
  Note 'note' "The runner's firewall couldn't be set as a PC's: $_"
}
Add-Firewall "the runner's own settings" (Get-NetFirewallProfile |
    Format-List Name, Enabled, DefaultInboundAction, NotifyOnListen | Out-String).Trim()
Test-Firewall '1.0.0'

# Its start at sign-in, run in the package as its startup task runs it: this
# look never signs out of the PC it runs on.
if ($Distro) {
  & wsl.exe --shutdown
  $exe = Join-Path $installed.InstallLocation 'ruddr.exe'
  Invoke-CommandInDesktopPackage -PackageFamilyName $family -AppId 'Ruddr' -Command $exe -Args '--sign-in-start'
  $script:opened = $false
  Test-Held 'Its start at sign-in starts WSL, after its wait.' {
    Wait-Until 270 {
      if (Test-Window) { $script:opened = $true }
      [bool](& wsl.exe --list --running --quiet | Where-Object { $_.Trim() -eq $Distro })
    }
  }
  Test-Held 'And it opens no window.' { -not $script:opened }
  Close-Ruddr
} else {
  Note 'not shown' 'Its start at sign-in, which starts WSL.'
}
Note 'not shown' "Windows running the startup task at a real sign-in: restart_look.sh shows it, of a small package's."

# Your choice, which each update keeps: the light theme.
New-Item -ItemType Directory -Force $kept | Out-Null
[System.IO.File]::WriteAllText("$kept\theme.json", '{"theme":"light"}')
$token = if ($Distro) { Get-Token }

Stop-DoNotDisturb

# A call, over an update to 1.0.1: taken down as you open its chat yourself.
Add-AppxPackage -Path $Call
$openFile = "$data\LocalState\look-open.txt"
$openedFile = "$data\LocalState\look-opened.txt"
Test-Held '1.0.1 installs over it, and its window opens.' { Open-Ruddr }
Test-Held "A call shows under the package's identity." -As 'call' { Wait-Until 60 { Get-Toast } }
Start-Sleep -Seconds 1
Save-Screen '3-call'
Test-Held "The app's window comes in front." -As 'front' -Needs 'call' { Set-Front }
Test-Held 'Its notification goes as you open its chat there yourself.' -Needs 'front' {
  New-Item -ItemType File -Force $openFile | Out-Null
  (Wait-Until 30 { Test-Path $openedFile }) -and (Wait-Until 30 { -not (Get-Toast) })
}
Save-Screen '4-chat-opened'
Close-Ruddr
Remove-Item $openFile, $openedFile -ErrorAction SilentlyContinue

# And by a click on it.
Open-Ruddr | Out-Null
Test-Held 'A call shows again.' -As 'call' { Wait-Until 60 { Get-Toast } }
Test-Held 'A click on it opens its chat.' -Needs 'call' {
  Send-Click
  Wait-Until 30 { Test-Path $openedFile }
}
Start-Sleep -Seconds 2
Save-Screen '5-call-clicked'
Test-Held 'And Windows takes it down.' -Needs 'clicked' { Wait-Until 30 { -not (Get-Toast) } }
Close-Ruddr
Remove-Item $openedFile -ErrorAction SilentlyContinue

Open-Ruddr | Out-Null
Test-Held 'A call shows once more, and stays once the app has gone.' -As 'call' {
  $came = Wait-Until 60 { Get-Toast }
  Close-Ruddr
  $came -and (Get-Toast)
}
Remove-Item $openedFile -ErrorAction SilentlyContinue
Test-Held 'A click on it then starts the app on its chat.' -Needs 'call' {
  Send-Click
  (Wait-Until 90 { Test-Window }) -and (Wait-Until 30 { Test-Path $openedFile })
}
Start-Sleep -Seconds 2
Save-Screen '6-call-started-the-app'
Close-Ruddr

# An update of the app itself, to 1.0.2.
Add-AppxPackage -Path $Next
Test-Held '1.0.2 installs over it, and its window opens.' {
  (Get-AppxPackage -Name $name).Version -eq '1.0.2.0' -and (Open-Ruddr)
}
Start-Sleep -Seconds 5
Test-Held 'It keeps your choice, the light theme.' {
  (Get-Content "$kept\theme.json" -Raw).Contains('light')
}
if ($Distro) {
  Test-Held 'Its server answers it again.' -As 'again' -Needs 'token' { Wait-Server 240 }
  Start-Sleep -Seconds 15
  Test-Held 'And it keeps its pairing.' -Needs 'again' { $token -and (Get-Token) -eq $token }
}
Save-Screen '7-updated'
Save-Shown 'The window after the update' (Get-AppWindow)
Close-Ruddr
Test-Firewall '1.0.2'
Test-Public '1.0.2'

# Taken out.
if ($Distro) {
  $holds = @(Get-CimInstance Win32_Process -Filter "Name = 'wsl.exe'" |
      Where-Object { $_.CommandLine -like '*--exec /bin/sleep *' }).Count -gt 0
  Note 'note' "As it's removed, the wsl.exe its start at sign-in holds WSL with still runs: $("$holds".ToLower())."
}
Get-AppxPackage -Name $name | Remove-AppxPackage
Test-Held 'Removed, it leaves no app, no files and no startup task.' {
  $left = {
    if (Get-AppxPackage -Name $name) { 'the app' }
    if (Test-Path $task) { 'its startup task' }
    if (Test-Path $data) {
      $data
      Get-ChildItem $data -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName.Substring($data.Length) }
    }
  }
  if (-not (Wait-Until 60 { -not (& $left) })) { throw "left: $((& $left) -join ', ')" }
  $true
}
Test-Held "It leaves no rule in Windows' firewall." {
  Wait-Until 60 { -not (Get-FirewallRules 'PersistentStore') -and -not (Get-FirewallRules 'ActiveStore') }
}
Save-Firewall 'removed'
if ($Distro) {
  Test-Held "The server's backups stay." -Needs 'backup' { [bool](Get-ChildItem "$real\backups") }
}
Remove-Item "Cert:\CurrentUser\My\$($certificate.Thumbprint)"
Remove-Item "Cert:\LocalMachine\TrustedPeople\$($certificate.Thumbprint)"
if ($script:failed -gt 0) { exit 1 }
