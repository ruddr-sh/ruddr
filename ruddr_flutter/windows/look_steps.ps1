# The steps the looks at WSL share (wsl_look.ps1, restart_look.ps1): each
# reads this file into its own, its folder to write into in $Out. It makes
# the folder the steps run from and the two people they run as.
. (Join-Path $PSScriptRoot 'look.ps1')

$script:number = 0
$started = Get-Date
# The job ends at 60 minutes, its setup's among them, and what the look drew
# by then is to be kept.
$ends = $started.AddMinutes(50)
function Get-SecondsLeft { return [int] ($ends - (Get-Date)).TotalSeconds }

# Where each person can read the steps and write what they said.
$work = Join-Path $env:PUBLIC 'ruddr-look'
New-Item -ItemType Directory -Force $work | Out-Null
& icacls.exe $work /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null

function Add-Report([string] $text) {
  Add-Content -Path $report -Value $text -Encoding UTF8
}

# What the runner has downloaded so far, in bytes: its busiest adapter's,
# since two can count the same ones.
function Get-Received {
  $most = Get-NetAdapterStatistics | Measure-Object -Property ReceivedBytes -Maximum
  return [long] $most.Maximum
}

# What a step wrote to $file, as a person reads it: with none of the zeros
# of UTF-16, no colours, and each line as its progress left it.
function Read-Words([string] $file) {
  if (-not (Test-Path $file)) { return @() }
  # Shared, since what WSL leaves running can hold it open still.
  $stream = [System.IO.File]::Open($file, 'Open', 'Read', 'ReadWrite, Delete')
  $reader = New-Object System.IO.StreamReader $stream, ([System.Text.Encoding]::UTF8)
  try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }
  $text = $text -replace "`0", '' -replace "$([char] 27)\[[0-9;?]*[A-Za-z]", '' -replace "$([char] 0xFEFF)", ''
  return @($text -split "`r?`n" | ForEach-Object {
      ($_ -split "`r" | Where-Object { $_.Trim() } | Select-Object -Last 1)
    } | Where-Object { $_ })
}

# Runs $does, the $what of a step, which can fail with the rest still told.
function Invoke-Part([string] $what, [scriptblock] $does) {
  try { & $does } catch {
    Write-Host "  the ${what}: $_"
    Add-Report "`n**The look's $what failed here:** $_"
  }
}

# Starts a process as $start says, with $variables for it alone.
function Start-With([hashtable] $start, [hashtable] $variables) {
  $kept = @{}
  foreach ($name in $variables.Keys) {
    $kept[$name] = [Environment]::GetEnvironmentVariable($name)
  }
  try {
    foreach ($name in $variables.Keys) {
      [Environment]::SetEnvironmentVariable($name, $variables[$name])
    }
    return Start-Process @start
  } finally {
    foreach ($name in $kept.Keys) {
      [Environment]::SetEnvironmentVariable($name, $kept[$name])
    }
  }
}

# Stops $process, and what it started, where it still runs.
function Stop-Step($process) {
  if ($null -eq $process -or $process.HasExited) { return }
  & cmd.exe /c "taskkill /T /F /PID $($process.Id) >nul 2>&1"
  $process.WaitForExit(10000) | Out-Null
}

# Runs $Command, PowerShell of its own, as the person $As, else as the
# runner's administrator, for $Seconds at most, and reports it, $Says first.
# With $Console it has a window, as a person's own terminal, whose words are
# in its pictures, and in the report too where it ends by itself. The screen
# is drawn at each of $Shots, in seconds, and $Meanwhile runs once after the
# first.
function Invoke-Step {
  param(
    [string] $Name,
    [string] $Says,
    [string] $Command,
    [string] $As = '',
    [int] $Seconds = 120,
    [int[]] $Shots = @(),
    [scriptblock] $Meanwhile,
    [switch] $Console
  )
  $script:number++
  $step = '{0:00}-{1}' -f $script:number, $Name
  Write-Host "${step}: $Says"
  Add-Report "`n## $step`n`n$Says"
  $left = Get-SecondsLeft
  if ($left -lt 60) {
    Add-Report "`nNot reached in this run's time."
    return
  }
  if ($Seconds -gt $left) {
    Add-Report "`nIt has $left s, all that's left of this run's time."
    $Seconds = $left
  }
  $process = $null
  try {
    $file = Join-Path $work "$step.ps1"
    $code = Join-Path $work "$step.code"
    $lines = @(
      '$env:WSL_UTF8 = "1"',
      '$wsl = "$env:SystemRoot\System32\wsl.exe"',
      '[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false',
      $Command,
      "[System.IO.File]::WriteAllText('$code', [string] `$LASTEXITCODE)"
    )
    $window = Join-Path $work "$step.window"
    $terminal = Join-Path $work "$step.terminal"
    if ($Console) {
      # Whether its window is what it reads and writes, said before it does
      # anything, since a step stopped at its time says nothing after; and
      # what the window shows as it ends, before its code is written.
      $lines = $lines[0..2] + @(
        "[System.IO.File]::WriteAllText('$terminal', `"input `$(-not [Console]::IsInputRedirected), output `$(-not [Console]::IsOutputRedirected)`")"
        $lines[3]
        'try {'
        '  $screen = $Host.UI.RawUI'
        '  $wide = $screen.BufferSize.Width'
        '  $cells = $screen.GetBufferContents((New-Object System.Management.Automation.Host.Rectangle 0, 0, ($wide - 1), $screen.CursorPosition.Y))'
        '  $rows = foreach ($y in 0..$screen.CursorPosition.Y) { (-join (0..($wide - 1) | ForEach-Object { $cells[$y, $_].Character })).TrimEnd() }'
        "  [System.IO.File]::WriteAllLines('$window', [string[]] `$rows)"
        '} catch { Write-Host "The window could not be read: $_" }'
        $lines[4]
      )
    }
    [System.IO.File]::WriteAllText($file, ($lines -join "`r`n"), (New-Object System.Text.UTF8Encoding $true))
    $runs = $file
    if ($Console) {
      Hide-Windows
      # A program started as another person takes over the runner's own input
      # and output, which are pipes, even in a new window, and WSL then gives
      # Ubuntu no terminal: its window stays blank (S630). So a hidden step,
      # as that person, opens the terminal, with nothing of its own named:
      # Windows then gives the new window's.
      $runs = Join-Path $work "$step.opens.ps1"
      [System.IO.File]::WriteAllText($runs,
        "Start-Process powershell.exe -Wait -WorkingDirectory '$work' -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File $file'",
        (New-Object System.Text.UTF8Encoding $true))
    }
    $start = @{
      FilePath               = 'powershell.exe'
      ArgumentList           = "-NoProfile -ExecutionPolicy Bypass -File $runs"
      WorkingDirectory       = $work
      PassThru               = $true
      WindowStyle            = 'Hidden'
      RedirectStandardOutput = Join-Path $work "$step.out"
      RedirectStandardError  = Join-Path $work "$step.err"
    }
    $variables = @{}
    if ($As) {
      $start.Credential = $people[$As].Credential
      $start.LoadUserProfile = $true
      $variables = $people[$As].Variables
    }
    $before = Get-Received
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $process = Start-With $start $variables
    $drawn = 0
    $over = $false
    while (-not (Test-Path $code)) {
      $passed = $watch.Elapsed.TotalSeconds
      if ($drawn -lt $Shots.Count -and $passed -ge $Shots[$drawn]) {
        Invoke-Part 'picture' { Save-Screen "$step-$($Shots[$drawn])s" }
        $drawn++
        if ($drawn -eq 1 -and $Meanwhile) { Invoke-Part 'key' $Meanwhile }
      }
      if ($process.HasExited) { Start-Sleep -Seconds 1; break }
      if ($passed -ge $Seconds) { $over = $true; break }
      Start-Sleep -Milliseconds 250
    }
    $watch.Stop()
    # Its files are whole once it has gone.
    if (-not $over) { $process.WaitForExit(10000) | Out-Null }
    $took = [math]::Round($watch.Elapsed.TotalSeconds, 1)
    $megabytes = [math]::Round(((Get-Received) - $before) / 1e6, 1)
    if ($over) {
      Invoke-Part 'picture' { Save-Screen "$step-over" }
      Stop-Step $process
    }
    $returned = 'returned nothing'
    if ($over) { $returned = 'was still going, and was stopped' }
    if (Test-Path $code) { $returned = "returned $([System.IO.File]::ReadAllText($code))" }
    $who = 'the administrator'
    if ($As) { $who = $As }
    Add-Report "`nRun by $who. It $returned, after $took s and $megabytes MB downloaded."
    if (Test-Path (Join-Path $Out "$step-*.png")) { Add-Report "Pictures: $step-*.png." }
    if ($Console) {
      $own = @(Read-Words $terminal) -join ' '
      if (-not $own) { $own = 'not said, so it never opened' }
      Add-Report "Whether its window was its terminal: $own."
    }
    $words = @(foreach ($each in 'window', 'out', 'err') { Read-Words (Join-Path $work "$step.$each") })
    if ($words -or -not $Console) {
      Add-Report "`n``````text`n$($words -join "`n")`n``````"
    }
  } catch {
    Write-Host "  $_"
    Add-Report "`n**The look itself failed here:** $_"
  } finally {
    # Nothing of it goes on under the next step, nor stands over its pictures.
    Invoke-Part 'end of the step' { Stop-Step $process }
    Invoke-Part 'what it left' { Stop-Left }
  }
}

# Ends what a step left on the screen, and says what it was: Windows' prompt,
# which goes neither with the one who asked nor by itself, and a wsl.exe of
# its own, with who started it.
function Stop-Left {
  $left = @(Get-CimInstance Win32_Process -Filter "Name='consent.exe' OR Name='wsl.exe'")
  if ($left.Count -eq 0) { return }
  $words = foreach ($one in $left) {
    $parent = Get-CimInstance Win32_Process -Filter "ProcessId=$($one.ParentProcessId)"
    $by = 'one that has gone'
    if ($parent) { $by = "$($parent.Name) $($parent.CommandLine)" }
    "$($one.CreationDate.ToString('HH:mm:ss')) $($one.CommandLine), started by $by"
  }
  Add-Report "`nIt left these going, ended before the next step:`n`n``````text`n$($words -join "`n")`n``````"
  foreach ($one in $left) { & cmd.exe /c "taskkill /F /PID $($one.ProcessId) >nul 2>&1" }
  Start-Sleep -Seconds 1
}

# Makes $name, one of $groups, with a password no one is told, and its
# folders. A process started as another person keeps the variables of the one
# who starts it, so its Variables name its own: WSL downloads to TEMP, and
# the runner's is closed to it.
function New-Person([string] $name, [string[]] $groups) {
  $password = ConvertTo-SecureString "Aa1!$([guid]::NewGuid())" -AsPlainText -Force
  New-LocalUser -Name $name -Password $password | Out-Null
  foreach ($group in $groups) { Add-LocalGroupMember -SID $group -Member $name }
  $credential = New-Object System.Management.Automation.PSCredential "$env:COMPUTERNAME\$name", $password
  # Windows makes a person's folders as their first program starts.
  $first = Start-Process cmd.exe '/c exit' -Credential $credential -LoadUserProfile `
    -WorkingDirectory $work -WindowStyle Hidden -PassThru
  if (-not $first.WaitForExit(120000)) { throw "${name}'s folders weren't made in 2 minutes" }
  $list = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'
  $folder = (Get-ItemProperty "$list\$((Get-LocalUser $name).SID.Value)").ProfileImagePath
  $temporary = "$folder\AppData\Local\Temp"
  New-Item -ItemType Directory -Force $temporary | Out-Null
  return @{
    Credential = $credential
    Variables  = @{
      USERNAME     = $name
      USERPROFILE  = $folder
      HOMEPATH     = $folder.Substring(2)
      APPDATA      = "$folder\AppData\Roaming"
      LOCALAPPDATA = "$folder\AppData\Local"
      TEMP         = $temporary
      TMP          = $temporary
    }
  }
}

# harbor has an administrator's account, as most people on their own PC, and
# its programs run with no such rights until Windows asks; tide has none.
$people = @{
  harbor = New-Person 'harbor' 'S-1-5-32-544', 'S-1-5-32-545'
  tide   = New-Person 'tide' 'S-1-5-32-545'
}

# An app's own ask: $program, a system tool, run with $arguments, an
# administrator's rights and no window, through Windows' prompt.
function Get-Ask([string] $program, [string] $arguments) {
  return @(
    "`$start = New-Object System.Diagnostics.ProcessStartInfo `"$program`", '$arguments'"
    '$start.UseShellExecute = $true'
    '$start.Verb = ''runas'''
    '$start.WindowStyle = ''Hidden'''
    'try {'
    '  $asked = [System.Diagnostics.Process]::Start($start)'
    '  $asked.WaitForExit()'
    '  "given: it returned $($asked.ExitCode)"'
    '  $global:LASTEXITCODE = $asked.ExitCode'
    '} catch {'
    '  $why = $_.Exception.GetBaseException()'
    '  "refused: error $($why.NativeErrorCode), $($why.Message)"'
    '  $global:LASTEXITCODE = $why.NativeErrorCode'
    '}'
  ) -join "`r`n"
}

# Keeps who signs in at a computer where Windows does, as they're named:
# Remote Desktop found nothing of what `cmdkey.exe` kept for a name with a
# space and an accent, and asked for it in a window nobody answers (A508).
Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

public static class SignIns {
  // CREDENTIALW.
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
  struct Credential {
    public uint Flags, Type;
    public string Target, Comment;
    public long Written;
    public uint Size;
    public IntPtr Blob;
    public uint Persist, AttributeCount;
    public IntPtr Attributes;
    public string Alias, User;
  }

  [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
  static extern bool CredWriteW(ref Credential credential, uint flags);

  // A generic one (1), for this computer alone (2).
  public static void Keep(string target, string user, string password) {
    var bytes = Encoding.Unicode.GetBytes(password);
    var blob = Marshal.AllocHGlobal(bytes.Length);
    try {
      Marshal.Copy(bytes, 0, blob, bytes.Length);
      var kept = new Credential {
        Type = 1, Target = target, User = user, Size = (uint)bytes.Length, Blob = blob, Persist = 2
      };
      if (!CredWriteW(ref kept, 0)) throw new Win32Exception(Marshal.GetLastWin32Error());
    } finally {
      Marshal.FreeHGlobal(blob);
    }
  }
}
'@

# Signs $name in over Remote Desktop, from the runner to itself, which only
# a Windows Server takes. Returns the window it's in.
function Open-SignIn([string] $name) {
  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' fDenyTSConnections 0
  Start-Service TermService
  $client = 'HKCU:\Software\Microsoft\Terminal Server Client'
  if (-not (Test-Path $client)) { New-Item $client | Out-Null }
  Set-ItemProperty $client AuthenticationLevelOverride 0 -Type DWord
  $there = $people[$name].Credential.GetNetworkCredential()
  [SignIns]::Keep('TERMSRV/127.0.0.2', "$($there.Domain)\$($there.UserName)", $there.Password)
  Hide-Windows
  return Start-Process mstsc.exe -ArgumentList '/v:127.0.0.2 /w:1000 /h:700' -PassThru
}

# The sessions $name is signed in to, by whose shell runs there: what `quser`
# writes of a name with a space or an accent can't be read back.
function Get-SessionsOf([string] $name) {
  $whose = (Get-LocalUser $name).SID.Value
  Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" |
    Where-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid -ErrorAction SilentlyContinue).Sid -eq $whose } |
    ForEach-Object { $_.SessionId } | Select-Object -Unique
}

# Signs $name out, and closes $desktop, the window they were in.
function Close-SignIn([string] $name, $desktop) {
  Get-SessionsOf $name | ForEach-Object { & cmd.exe /c "logoff $_ 2>&1" | Out-Null }
  Start-Sleep -Seconds 5
  Stop-Step $desktop
}
