# What runs inside look.py's Windows 10, for it: asks outside what to do, does
# it, and says what came of it, until Windows goes. It runs twice: as whoever
# signs in, with their rights and on their screen, and as Windows itself
# ('system'), before anyone does. ready.cmd starts both, at each start of
# Windows and at each sign-in.
#
# Nothing here presses a key or the mouse: that comes from outside, as a
# person's does, and reaches Windows' own prompt too.
param([Parameter(Mandatory = $true)] [string] $Who)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$here = $PSScriptRoot
$Out = Join-Path $here 'out'
New-Item -ItemType Directory -Force $Out | Out-Null
$there = (Get-Content (Join-Path $here 'where.txt') -First 1).Trim()
$start = [guid]::NewGuid().ToString('N')
[System.Net.WebRequest]::DefaultWebProxy = $null
$env:WSL_UTF8 = '1'
# With what the looks share missing, it still answers, and says so.
$wrong = ''
try { . (Join-Path $here 'look.ps1') } catch { $wrong = "; look.ps1 failed: $_" }

if ($Who -ne 'system') {
  # Put in before the restart this start comes after.
  if (Get-AppxPackage -Name $identity) { Find-Installed }

  # Ruddr's window and what stands over it, now: which stop it's at, and all
  # it says, each with its place on the screen.
  function Get-Moment {
    $shown = @(Get-Shown (Get-AppWindow))
    ConvertTo-Json -Compress -Depth 4 @{
      window = Test-Window
      runs   = @(Get-Ruddr).Count
      prompt = Test-Prompt
      stop   = Find-Stop @($shown | ForEach-Object { $_.Name })
      over   = @(Get-Over)
      shown  = @($shown | ForEach-Object {
          @{ name = $_.Name; x = $_.Box.X; y = $_.Box.Y; width = $_.Box.Width; height = $_.Box.Height }
        })
    }
  }

  # Every window on the screen that has a title, Ruddr's or not.
  function Get-Windows {
    foreach ($handle in [Hand]::ShownWindows()) {
      try {
        $window = [System.Windows.Automation.AutomationElement]::FromHandle($handle).Current
        if ($window.Name) { "$((Get-Process -Id $window.ProcessId).ProcessName), '$($window.Name)'" }
      } catch { continue }
    }
  }

  # What WSL keeps for this person: its mark that a restart is due, and each
  # distribution's version.
  function Get-WslKept {
    $lxss = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss'
    $each = Get-ChildItem $lxss -ErrorAction SilentlyContinue | Get-ItemProperty |
      Where-Object { $_.DistributionName } |
      ForEach-Object { "$($_.DistributionName), version $(1 + [int] [bool] ($_.Flags -band 8))" }
    "a restart due by WSL's mark: $(Test-Path "$lxss\InstallStatus"); its distributions: $(if ($each) { $each -join '; ' } else { 'none' })"
  }
} else {
  # The Windows this is, and what WSL stands on here.
  function Get-Pc {
    $windows = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $parts = foreach ($feature in 'VirtualMachinePlatform', 'Microsoft-Windows-Subsystem-Linux') {
      "${feature}: $((Get-WindowsOptionalFeature -Online -FeatureName $feature).State)"
    }
    $services = foreach ($service in 'vmcompute', 'LxssManager', 'WSLService') {
      "${service}: $(Test-Path "HKLM:\SYSTEM\CurrentControlSet\Services\$service")"
    }
    $due = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
    @(
      "$($windows.ProductName) $($windows.DisplayVersion), $($windows.CurrentBuildNumber).$($windows.UBR)"
      "its parts: $($parts -join ', ')"
      "its services: $($services -join ', ')"
      "WSL's own file: $(Test-Path "$env:ProgramFiles\WSL\wsl.exe")"
      "a restart due by Windows' mark: $(Test-Path $due)"
    ) -join '; '
  }

  # Puts in the update $name, from the look's own disc, with no restart; what
  # Windows' installer ended with: 3010 for one that waits for a restart.
  function Install-Update([string] $name) {
    $file = Get-PSDrive -PSProvider FileSystem | ForEach-Object { Join-Path $_.Root "updates\$name" } |
      Where-Object { Test-Path $_ } | Select-Object -First 1
    $ran = Start-Process "$env:SystemRoot\System32\wusa.exe" -ArgumentList "`"$file`" /quiet /norestart" -PassThru -Wait
    $ran.ExitCode
  }
}

while ($true) {
  try {
    $asked = Invoke-WebRequest "$there/next?who=$Who&start=$start" -UseBasicParsing -TimeoutSec 60
    if ($asked.StatusCode -ne 200) { continue }
    $number = $asked.Headers['Number']
    $words = [System.Text.Encoding]::UTF8.GetString($asked.RawContentStream.ToArray())
    $did = 'said'
    try {
      $said = (. ([scriptblock]::Create($words)) | Out-String -Width 8192)
    } catch {
      $did = 'failed'
      $said = "$_$wrong"
    }
    Invoke-WebRequest "$there/said?who=$Who&start=$start&number=$number&did=$did" -UseBasicParsing -TimeoutSec 60 `
      -Method Post -ContentType 'text/plain; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes($said)) | Out-Null
  } catch {
    Start-Sleep -Seconds 1
  }
}
