# Watches a look on a GitHub runner from beside it, for first_look.ps1. Each
# minute it writes a line into machine.txt with what GitHub names as it says
# that it lost a machine: its memory and its processor, whether GitHub
# answers, and which of the runner's own programs run.
#
# GitHub keeps nothing of a machine it loses, this file neither. So the look
# $Look, still there after $Minutes, is ended from here, what it hangs on
# with it: the screen is drawn, the report says so, and what the folder $Also
# holds joins the rest, which the job then keeps.
param(
  [Parameter(Mandatory = $true)] [string] $Out,
  [Parameter(Mandatory = $true)] [int] $Look,
  [Parameter(Mandatory = $true)] [int] $Minutes,
  [string] $Also = ''
)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
  Write-Host "look_watch.ps1: it runs on GitHub's own runner alone"
  exit 64
}
$machine = Join-Path $Out 'machine.txt'

# Whether GitHub takes a connection within 5 s.
function Test-GitHub {
  $line = New-Object System.Net.Sockets.TcpClient
  try { return $line.ConnectAsync('github.com', 443).Wait(5000) } catch { return $false } finally { $line.Dispose() }
}

function Get-Machine {
  $windows = Get-CimInstance Win32_OperatingSystem
  $busy = (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
  $running = @(Get-Process)
  $largest = $running | Sort-Object WorkingSet64 -Descending | Select-Object -First 3 |
    ForEach-Object { '{0} {1}' -f $_.ProcessName, [int] ($_.WorkingSet64 / 1MB) }
  $own = @($running | Where-Object { $_.ProcessName -like 'Runner.*' } | ForEach-Object { $_.ProcessName }) -join ', '
  # Windows counts these in KB: its memory, then that with its paging file.
  $free = [int] ($windows.FreePhysicalMemory / 1KB)
  $whole = [int] ($windows.TotalVisibleMemorySize / 1KB)
  $left = [int] ($windows.FreeVirtualMemory / 1KB)
  $most = [int] ($windows.TotalVirtualMemorySize / 1KB)
  "$free MB free of $whole, $left of $most with its paging file; the largest: $($largest -join ', ')" +
  "; processor at $busy%; GitHub answers: $(Test-GitHub); the runner's: $own"
}

function Test-Look { [bool] (Get-Process -Id $Look -ErrorAction SilentlyContinue) }

$ends = (Get-Date).AddMinutes($Minutes)
while (Test-Look) {
  try { $now = Get-Machine } catch { $now = "it couldn't be read: $_" }
  Add-Content -Path $machine -Value "$(Get-Date -Format 'HH:mm:ss')  $now" -Encoding UTF8
  $next = (Get-Date).AddMinutes(1)
  while ((Test-Look) -and (Get-Date) -lt $next -and (Get-Date) -lt $ends) { Start-Sleep -Seconds 1 }
  if ((Get-Date) -lt $ends -or -not (Test-Look)) { continue }

  # The job keeps the folder as the look ends, so what's told of it is first.
  try {
    . (Join-Path $PSScriptRoot 'look.ps1')
    Save-Screen 'not-over'
    Note 'failed' "The look was still at this after $Minutes minutes, and was ended here: not-over.png is its screen then, and machine.txt the machine each minute."
    if ($Also -and (Test-Path $Also)) {
      foreach ($file in Get-ChildItem $Also -Recurse -Include *.png, *.log, report.md, shown.txt) {
        $to = Join-Path $Out $file.Name
        if (Test-Path $to) { $to = Join-Path $Out "harbor-$($file.Name)" }
        Copy-Item $file.FullName $to
      }
    }
  } catch {
    Add-Content -Path $machine -Value "what the look was at couldn't be told whole: $_" -Encoding UTF8
  } finally {
    Stop-Process -Id $Look -Force
  }
}
