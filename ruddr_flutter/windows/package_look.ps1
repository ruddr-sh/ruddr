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
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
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

# Whether $holds comes true within $seconds, asked each second.
function Wait-Until([int] $seconds, [scriptblock] $holds) {
  $end = (Get-Date).AddSeconds($seconds)
  do {
    if (& $holds) { return $true }
    Start-Sleep -Seconds 1
  } while ((Get-Date) -lt $end)
  return $false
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

function Save-Screen([string] $as) {
  $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $picture = New-Object System.Drawing.Bitmap $bounds.Width, $bounds.Height
  $graphics = [System.Drawing.Graphics]::FromImage($picture)
  $graphics.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
  $picture.Save((Join-Path $Out "$as.png"), [System.Drawing.Imaging.ImageFormat]::Png)
  $graphics.Dispose()
  $picture.Dispose()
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

# Taken out.
Get-AppxPackage -Name $name | Remove-AppxPackage
Test-Held 'Removed, it leaves no app, no files and no startup task.' {
  Wait-Until 60 { -not (Get-AppxPackage -Name $name) -and -not (Test-Path $data) -and -not (Test-Path $task) }
}
if ($Distro) {
  Test-Held "The server's backups stay." { [bool](Get-ChildItem "$real\backups") }
}
Remove-Item "Cert:\CurrentUser\My\$($certificate.Thumbprint)"
Remove-Item "Cert:\LocalMachine\TrustedPeople\$($certificate.Thumbprint)"
if ($script:failed -gt 0) { exit 1 }
