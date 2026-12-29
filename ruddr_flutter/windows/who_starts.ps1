# Writes into $To who starts each wsl.exe while a GitHub runner has no WSL,
# for first_look.ps1: when, in which session and whether Ruddr is open there,
# its command line, then each program it came from. Windows has a small
# wsl.exe of its own then, and any call of it but its install's opens a window
# over whatever you do: "Press any key to install…". GitHub's own agent there,
# hosted-compute-agent, calls it every 30 s, by a program it starts
# (provjobd.exe; seen on 24 December 2026).
#
# One that neither Ruddr nor the look, the process $Look, started is ended
# there, and it says so. One of Ruddr's is left, for its window to be drawn.
param(
  [Parameter(Mandatory = $true)] [string] $To,
  [Parameter(Mandatory = $true)] [int] $Look
)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
  Write-Host "who_starts.ps1: it runs on GitHub's own runner alone"
  exit 64
}

function Add-Line([string] $line) { Add-Content -Path $To -Value $line -Encoding UTF8 }

# Every program met, by its number, those that ended among them: Windows
# forgets a program as it ends, and it's often what started another.
$met = @{}
function Add-Met([int] $id, [string] $name, [int] $parent, [int] $session, [string] $line) {
  $met[$id] = [pscustomobject] @{ Id = $id; Name = $name; Parent = $parent; Session = $session; Line = $line }
}
function Get-Running([int] $id) {
  Get-CimInstance Win32_Process -Filter "ProcessId=$id" -ErrorAction SilentlyContinue
}

# $id and what it came from, the nearest first.
function Get-Chain([int] $id) {
  $chain = @()
  while ($met.ContainsKey($id) -and $chain.Count -lt 8 -and @($chain | ForEach-Object { $_.Id }) -notcontains $id) {
    $chain += $met[$id]
    $id = $met[$id].Parent
  }
  return $chain
}

# WSL is here once its file and its service both are, as Ruddr reads it.
function Test-Wsl {
  (Test-Path (Join-Path $env:ProgramFiles 'WSL\wsl.exe')) -and
  (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\WSLService')
}

# What can start another here, whose command line is read as it starts.
$told = 'wsl.exe', 'cmd.exe', 'powershell.exe', 'ruddr.exe', 'svchost.exe', 'dllhost.exe', 'msiexec.exe'

try {
  Register-CimIndicationEvent -ClassName Win32_ProcessStartTrace -SourceIdentifier starts
  foreach ($each in Get-CimInstance Win32_Process) {
    Add-Met $each.ProcessId $each.Name $each.ParentProcessId $each.SessionId $each.CommandLine
  }
  Add-Line "watching since $(Get-Date -Format 'HH:mm:ss')"
  while ($true) {
    $came = Wait-Event -SourceIdentifier starts
    Remove-Event -EventIdentifier $came.EventIdentifier
    $new = $came.SourceEventArgs.NewEvent
    $id = [int] $new.ProcessID
    $line = ''
    if ($told -contains $new.ProcessName) { $line = (Get-Running $id).CommandLine }
    Add-Met $id $new.ProcessName $new.ParentProcessID $new.SessionID $line
    if ($new.ProcessName -ne 'wsl.exe' -or (Test-Wsl)) { continue }

    $chain = @(Get-Chain $id)
    $open = [bool] (Get-Process -Name ruddr -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $new.SessionID })
    $whose = 'neither Ruddr nor the look started it'
    if ($chain | Where-Object { $_.Id -eq $Look -or $_.Line -like '*first*.ps1*' }) { $whose = 'the look started it' }
    if ($chain | Where-Object { $_.Name -eq 'ruddr.exe' }) { $whose = 'Ruddr started it' }
    # WSL's install is no call of the small one's that asks, nor is the update
    # that brings WSL in on an older Windows (A508). One that's gone before its
    # line is read, as where a rule of the PC's refuses it, is told by the line
    # of the program that called it, which can name the two in either order.
    $calls = $line
    if (-not $calls -and $chain.Count -gt 1) { $calls = $chain[1].Line }
    $theirs = [bool] ($chain | Where-Object { $_.Name -like 'hosted-compute-agent*' })
    if ($theirs) {
      # GitHub's own, the update its wsl.exe offers by itself among it, which
      # opens the window that asks for a key.
    } elseif ($calls -like '*wsl.exe*' -and $calls -match '--(install|update)\b') {
      $whose = "an install's: $whose"
    } elseif (-not $calls -and $chain.Count -gt 2 -and
      $chain[1].Name -eq 'powershell.exe' -and $chain[2].Name -eq 'ruddr.exe') {
      # Both ended unread. Ruddr calls wsl.exe by a PowerShell for WSL's
      # install alone (wsl_set_up.dart's WindowsInstaller), as Install WSL is
      # pressed: any other call of it is its own child.
      $whose = "the install's, by its press, its command unread"
    }
    Add-Line "`n$(Get-Date -Format 'HH:mm:ss') session $($new.SessionID), Ruddr open there: $open; $whose"
    foreach ($each in $chain) { Add-Line "  $($each.Name) $($each.Id): $($each.Line)" }
    $before = $chain[-1].Parent
    if (-not $met.ContainsKey($before)) { Add-Line "  $before, which ended before the look began" }
    if ($whose -eq 'neither Ruddr nor the look started it') {
      # By an end that says all went well, so that its window goes with it.
      Get-Running $id | Invoke-CimMethod -MethodName Terminate -Arguments @{ Reason = [uint32] 0 } -ErrorAction SilentlyContinue | Out-Null
      Add-Line '  ended here'
    }
  }
} catch {
  Add-Line "the watch failed: $_"
  exit 1
}
