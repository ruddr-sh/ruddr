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
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
Add-Type -TypeDefinition @'
using System;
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
'@

$name = 'Ruddr.Test'
$publisher = 'CN=Ruddr Test'
$activator = 'fd395e00-15e8-4594-9056-e2142725eae1'
$report = Join-Path $Out 'report.md'
$script:failed = 0

function Note([string] $mark, [string] $line) {
  Add-Content -Path $report -Value "- **${mark}** $line" -Encoding UTF8
  Write-Host "${mark}: $line"
}

function Test-Held([string] $line, [scriptblock] $holds) {
  $why = ''
  try { $held = [bool](& $holds) } catch { $held = $false; $why = " ($_)" }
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
  Start-Process "shell:AppsFolder\$aumid"
  Wait-Until 90 { Test-Window }
}

function Close-Ruddr {
  Get-Ruddr | Stop-Process -Force
  Wait-Until 30 { -not (Get-Ruddr) } | Out-Null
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
  Close-Ruddr
  Save-Firewall "$version listened"
  Test-Held "Windows makes no rule of its own as $version listens on a Private network." {
    -not (Get-MadeSince $before)
  }
}

# What Windows does as $version listens on a network marked Public, as a
# café's, where the package's rule doesn't hold: whether it asks of its own,
# in the picture and among the windows, and which rules it makes then. It
# only says so. What Windows made goes after, so that what the package
# leaves is its own; and the network is Private again.
function Show-Public([string] $version) {
  try {
    Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Public
    Save-Firewall "$version, on a Public network"
    $before = $script:rules
    $read = Open-Listening 'firewall-public' '"public":true'
    Close-Ruddr
    Start-Sleep -Seconds 2
    Save-Firewall "$version listened on a Public network"
    $made = @(Get-MadeSince $before)
    $said = @($made | ForEach-Object { "$($_.Action) $($_.Port) on $($_.Networks), $($_.Store)" }) -join '; '
    if (-not $said) { $said = 'none' }
    Note 'note' "On a Public network, the app read for itself that its mark keeps the phone out: $read. The rules Windows made of its own as it listened: $said. Whether it asked is in firewall-public.png and firewall.txt."
    $made | Where-Object { $_.Store -eq 'PersistentStore' } |
      ForEach-Object { Remove-NetFirewallRule -Name $_.Name }
  } catch {
    Note 'note' "The look at a Public network failed: $_"
  } finally {
    Close-Ruddr
    Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private -ErrorAction SilentlyContinue
  }
}

# The pairing's token, as the package keeps it: each file's hash.
function Get-Tokens {
  Get-ChildItem -Path "$data\LocalCache\Roaming" -Recurse -Filter '*.secure' -ErrorAction SilentlyContinue |
    ForEach-Object { (Get-FileHash $_.FullName).Hash }
}

# The launch of the call's notification that shows now, or none.
function Get-Launch {
  $shown = [Windows.UI.Notifications.ToastNotificationManager]::History.GetHistory($aumid)
  foreach ($toast in $shown) {
    return ([xml] $toast.Content.GetXml()).toast.launch
  }
}

# Presses the notification on the screen through its accessibility, as a
# click does; false where none is found to press.
function Invoke-Toast {
  $root = [System.Windows.Automation.AutomationElement]::RootElement
  $named = New-Object System.Windows.Automation.PropertyCondition(
    [System.Windows.Automation.AutomationElement]::ClassNameProperty, 'FlexibleToastView')
  $toast = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $named)
  if ($null -eq $toast) { return $false }
  $pattern = $null
  if (-not $toast.TryGetCurrentPattern(
      [System.Windows.Automation.InvokePattern]::Pattern, [ref] $pattern)) {
    return $false
  }
  $pattern.Invoke()
  return $true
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
Start-Sleep -Seconds 5
Save-Screen '1-first-start'

if ($Distro) {
  Test-Held 'It sets its server up in WSL, which then answers.' {
    Wait-Until 420 {
      try {
        (Invoke-WebRequest 'http://localhost:8740/readyz' -UseBasicParsing -TimeoutSec 5).StatusCode -eq 200
      } catch { $false }
    }
  }
  Test-Held "Nothing of the archive is left in WSL's temporary folder." {
    (& wsl.exe -d $Distro --exec sh -c 'ls -d /tmp/tmp.*/ruddr* 2>/dev/null | wc -l').Trim() -eq '0'
  }
  Test-Held "The pairing's token is kept in the package's folder." {
    Wait-Until 60 { @(Get-Tokens).Count -gt 0 }
  }
  Test-Held 'The distro its server runs in is kept there, for its start at sign-in.' {
    Wait-Until 60 { (Test-Path "$kept\wsl.json") -and (Get-Content "$kept\wsl.json" -Raw).Contains($Distro) }
  }
  Test-Held "The server's first backup goes to the real local app data." {
    Wait-Until 300 { [bool](Get-ChildItem "$real\backups" -ErrorAction SilentlyContinue) }
  }
  Save-Screen '2-server-up'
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

# Its start at sign-in, run in the package as its startup task runs it: no
# runner can sign out and in.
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
Note 'not shown' 'Windows running the startup task at a real sign-in: a runner has none to give.'

# Your choice, which each update keeps: the light theme.
New-Item -ItemType Directory -Force $kept | Out-Null
[System.IO.File]::WriteAllText("$kept\theme.json", '{"theme":"light"}')
$tokens = (Get-Tokens) -join ' '

# A call, over an update to 1.0.1.
Add-AppxPackage -Path $Call
$openedFile = "$data\LocalState\look-opened.txt"
Test-Held '1.0.1 installs over it, and its window opens.' { Open-Ruddr }
Test-Held "A call shows under the package's identity." { Wait-Until 60 { Get-Launch } }
Start-Sleep -Seconds 1
Save-Screen '3-call'
$launch = Get-Launch
$how = 'pressed on the screen'
$pressed = $false
try { $pressed = Invoke-Toast } catch { Write-Host "No notification to press: $_" }
Test-Held 'A click on it opens its chat.' {
  if (-not $pressed) {
    [ToastClick]::Send($activator, $aumid, $launch)
  }
  Wait-Until 30 { Test-Path $openedFile }
}
if (-not $pressed) { $how = 'sent to the app as Windows sends it' }
Note 'note' "That click was $how."
Start-Sleep -Seconds 2
Save-Screen '4-call-opened'
Test-Held 'Its notification is taken down as its chat opens.' {
  Wait-Until 30 { -not (Get-Launch) }
}
Close-Ruddr
Remove-Item $openedFile -ErrorAction SilentlyContinue

Open-Ruddr | Out-Null
Test-Held 'A call shows again, and stays once the app has gone.' {
  $came = Wait-Until 60 { Get-Launch }
  Close-Ruddr
  $came -and (Get-Launch)
}
Remove-Item $openedFile -ErrorAction SilentlyContinue
$launch = Get-Launch
Test-Held 'A click on it in the notification centre starts the app on its chat.' {
  [ToastClick]::Send($activator, $aumid, $launch)
  (Wait-Until 90 { Test-Window }) -and (Wait-Until 30 { Test-Path $openedFile })
}
Start-Sleep -Seconds 2
Save-Screen '5-call-started-the-app'
Close-Ruddr

# An update of the app itself, to 1.0.2.
Add-AppxPackage -Path $Next
Test-Held '1.0.2 installs over it, and its window opens.' {
  (Get-AppxPackage -Name $name).Version -eq '1.0.2.0' -and (Open-Ruddr)
}
Start-Sleep -Seconds 10
Save-Screen '6-updated'
Test-Held 'It keeps your choice, the light theme.' {
  (Get-Content "$kept\theme.json" -Raw).Contains('light')
}
if ($Distro) {
  Test-Held 'And its pairing.' { $tokens -and ((Get-Tokens) -join ' ') -eq $tokens }
}
Close-Ruddr
Test-Firewall '1.0.2'
Show-Public '1.0.2'

# Taken out.
Get-AppxPackage -Name $name | Remove-AppxPackage
Test-Held 'Removed, it leaves no app, no files and no startup task.' {
  Wait-Until 60 { -not (Get-AppxPackage -Name $name) -and -not (Test-Path $data) -and -not (Test-Path $task) }
}
Test-Held "It leaves no rule in Windows' firewall." {
  Wait-Until 60 { -not (Get-FirewallRules 'PersistentStore') -and -not (Get-FirewallRules 'ActiveStore') }
}
Save-Firewall 'removed'
if ($Distro) {
  Test-Held "The server's backups stay." { [bool](Get-ChildItem "$real\backups") }
}
Remove-Item "Cert:\CurrentUser\My\$($certificate.Thumbprint)"
Remove-Item "Cert:\LocalMachine\TrustedPeople\$($certificate.Thumbprint)"
if ($script:failed -gt 0) { exit 1 }
