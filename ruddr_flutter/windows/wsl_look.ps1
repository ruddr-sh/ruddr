# Goes through WSL's install on a GitHub runner, for wsl_look.sh, which says
# what it draws. Nothing here is held or failed: each step says what Windows
# showed, said and returned, and one that breaks says so and lets the next
# go on. In turn: WSL as the runner has it; taken out, as on a new PC; the
# rights asked for, refused by a rule, unanswered and given; an Ubuntu three
# ways; three sign-ins, the last with a person's own No; and last a feature
# of Windows turned off, which waits for a restart no runner has.
param([Parameter(Mandatory = $true)] [string] $Out)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
  Write-Host "wsl_look.ps1: it runs on GitHub's own runner alone"
  exit 64
}
. (Join-Path $PSScriptRoot 'look.ps1')

$report = Join-Path $Out 'report.md'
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
Copy-Item (Join-Path $PSScriptRoot 'wsl_look_ubuntu.sh') $work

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
# With $Console it has a window, as a person's own terminal, and its words
# are in its pictures. The screen is drawn at each of $Shots, in seconds, and
# $Meanwhile runs once after the first.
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
    [System.IO.File]::WriteAllText($file, ($lines -join "`r`n"), (New-Object System.Text.UTF8Encoding $true))
    $start = @{
      FilePath         = 'powershell.exe'
      ArgumentList     = "-NoProfile -ExecutionPolicy Bypass -File $file"
      WorkingDirectory = $work
      PassThru         = $true
    }
    if (-not $Console) {
      $start.WindowStyle = 'Hidden'
      $start.RedirectStandardOutput = Join-Path $work "$step.out"
      $start.RedirectStandardError = Join-Path $work "$step.err"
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
    if (-not $Console) {
      $words = @(Read-Words (Join-Path $work "$step.out")) + @(Read-Words (Join-Path $work "$step.err"))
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

# Ends the prompt that stands, unanswered. Windows lets no program's key
# reach it, and it doesn't go by itself: a person's own No is in the third
# sign-in, below.
$end = {
  Start-Sleep -Seconds 2
  & cmd.exe /c 'taskkill /F /IM consent.exe >nul 2>&1'
}

# harbor has an administrator's account, as most people on their own PC, and
# its programs run with no such rights until Windows asks; tide has none.
$people = @{
  harbor = New-Person 'harbor' 'S-1-5-32-544', 'S-1-5-32-545'
  tide   = New-Person 'tide' 'S-1-5-32-545'
}

# What a program with no rights can read of the PC.
$states = @'
$system = Get-CimInstance Win32_OperatingSystem
"$($system.Caption) $($system.Version)"
"it runs as: $(whoami.exe)"
"its rights: $((whoami.exe /groups | Select-String 'S-1-16-').Line.Trim())"
foreach ($name in 'USERNAME', 'USERPROFILE', 'HOMEPATH', 'APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP') {
  "${name}: $([Environment]::GetEnvironmentVariable($name))"
}
try {
  $file = Join-Path $env:TEMP 'ruddr-look.txt'
  [System.IO.File]::WriteAllText($file, 'a file of its own')
  Remove-Item $file
  'TEMP takes its files: True'
} catch {
  "TEMP takes its files: False, $_"
}
"a hypervisor runs: $((Get-CimInstance Win32_ComputerSystem).HypervisorPresent)"
"virtualization in the firmware: $(@(Get-CimInstance Win32_Processor)[0].VirtualizationFirmwareEnabled)"
foreach ($name in 'VirtualMachinePlatform', 'Microsoft-Windows-Subsystem-Linux', 'HypervisorPlatform') {
  $feature = Get-CimInstance Win32_OptionalFeature -Filter "Name='$name'"
  "feature ${name}: InstallState $($feature.InstallState)"
}
foreach ($name in 'HNS', 'vmcompute', 'vfpext', 'lxssmanager', 'WSLService') {
  "service ${name}: $(Test-Path "HKLM:\SYSTEM\CurrentControlSet\Services\$name")"
}
"WSL's package: $(Test-Path "$env:ProgramFiles\WSL\wsl.exe")"
"Windows waits for a restart: $(Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')"
$policies = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
"prompts: EnableLUA $($policies.EnableLUA), administrator $($policies.ConsentPromptBehaviorAdmin), plain $($policies.ConsentPromptBehaviorUser)"
$lxss = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss'
if (Test-Path $lxss) {
  foreach ($key in @(Get-Item $lxss) + @(Get-ChildItem $lxss -Recurse)) {
    $key.Name.Replace('HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\', '')
    foreach ($value in $key.GetValueNames()) { "  $value = $($key.GetValue($value))" }
  }
} else {
  'Lxss: none'
}
$global:LASTEXITCODE = 0
'@

# What WSL says of itself, and what each call returns.
$words = @'
foreach ($asked in '--version', '--status', '--list --verbose', '--exec true') {
  "> wsl.exe $asked"
  & $wsl $asked.Split(' ')
  "it returned $LASTEXITCODE"
}
$global:LASTEXITCODE = 0
'@

# An app's own ask: WSL's install with an administrator's rights and no
# window, through Windows' prompt.
$ask = @'
$start = New-Object System.Diagnostics.ProcessStartInfo $wsl, '--install --no-distribution'
$start.UseShellExecute = $true
$start.Verb = 'runas'
$start.WindowStyle = 'Hidden'
try {
  $asked = [System.Diagnostics.Process]::Start($start)
  $asked.WaitForExit()
  "given: wsl.exe returned $($asked.ExitCode)"
  $global:LASTEXITCODE = $asked.ExitCode
} catch {
  $why = $_.Exception.GetBaseException()
  "refused: error $($why.NativeErrorCode), $($why.Message)"
  $global:LASTEXITCODE = $why.NativeErrorCode
}
'@
$install = '& $wsl --install --no-distribution'
$inside = "--cd $work --exec bash ./wsl_look_ubuntu.sh"

# $name started again, with no user named: what runs in it, returned as the
# step's own, then its start's errors, which only root is shown.
function Get-Again([string] $name) {
  return @(
    "& `$wsl --terminate $name"
    "& `$wsl -d $name $inside state"
    '$came = $LASTEXITCODE'
    "& `$wsl -d $name -u root $inside errors"
    '$global:LASTEXITCODE = $came'
  ) -join "`r`n"
}

Set-Content -Path $report -Value "# WSL's install, on $([System.Environment]::OSVersion.VersionString)" -Encoding UTF8

# Windows' own first page, its privacy settings, covers a new person's whole
# screen, as it does the runner's on Windows 11.
Invoke-Part 'privacy page' {
  $first = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OOBE'
  New-Item $first -Force | Out-Null
  Set-ItemProperty $first DisablePrivacyExperience 1 -Type DWord
  Get-Process -Name WWAHost, UserOOBEBroker -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep -Seconds 3
  Save-Screen '00-desktop'
}

# 1. WSL as the runner has it, then none, as on a new PC.
Invoke-Step 'runner-states' 'The PC as the runner has it.' $states -As harbor
Invoke-Step 'runner-words' 'What its WSL says.' $words -As harbor -Seconds 300
Invoke-Step 'uninstall' 'WSL taken out, which leaves the small wsl.exe a new Windows has.' '& $wsl --uninstall' -Seconds 300
Invoke-Step 'none-states' 'The PC with no WSL.' $states -As harbor
Invoke-Step 'none-words' "What a new Windows' own wsl.exe says." $words -As harbor -Seconds 400 -Shots 10

# 2. The rights: refused by a rule, unanswered, then given.
Set-Prompts 5 0
Invoke-Step 'refused-by-rule' "An app asks for WSL's install, and Windows refuses by its own rule." $ask -As tide -Shots 5
Invoke-Step 'no-ask' 'wsl.exe --install run with no rights, and none asked for by the app.' $install -As harbor -Seconds 60 -Shots 5, 20 -Meanwhile $end
Invoke-Step 'unanswered' "An app asks for WSL's install, and Windows' prompt ends with no answer." $ask -As harbor -Seconds 60 -Shots 5, 20 -Meanwhile $end
Set-Prompts 0 0
Invoke-Step 'given' "An app asks for WSL's install, and is given it." $ask -As harbor -Seconds 900 -Shots 5, 20, 60
if (-not (Test-Path "$env:ProgramFiles\WSL\wsl.exe")) {
  Invoke-Step 'by-administrator' "WSL's install by the administrator, since the app's put none in." $install -Seconds 900
}
Invoke-Step 'empty-states' 'The PC with WSL and no distribution.' $states -As harbor
Invoke-Step 'empty-words' 'What WSL says with no distribution.' $words -As harbor -Seconds 300

# 3. An Ubuntu three ways: with a user made by root, by cloud-init, and as
# a person's own terminal gets it.
Invoke-Step 'ubuntu' 'Ubuntu, never launched.' '& $wsl --install Ubuntu --no-launch' -As harbor -Seconds 900 -Shots 10
Invoke-Step 'ubuntu-user' 'Its user, made by root in its first start.' "& `$wsl -d Ubuntu -u root $inside user reef" -As harbor -Shots 3, 10
Invoke-Step 'ubuntu-state' 'Started again, with no user named.' (Get-Again 'Ubuntu') -As harbor -Seconds 360 -Shots 5
Invoke-Step 'ubuntu-registry' 'What Windows keeps of it.' $states -As harbor
Invoke-Step 'ubuntu-opened' 'The person opens it later, in a terminal.' '& $wsl -d Ubuntu' -As harbor -Seconds 30 -Shots 1, 8, 20 -Console
Invoke-Step 'ubuntu-told' 'The same, once the registry says it has asked its questions.' @'
Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' |
  Where-Object { $_.GetValue('DistributionName') -eq 'Ubuntu' } |
  Set-ItemProperty -Name RunOOBE -Value 0 -Type DWord
& $wsl --terminate Ubuntu
& $wsl -d Ubuntu
'@ -As harbor -Seconds 30 -Shots 8, 20 -Console

Invoke-Step 'seed' "Ubuntu again, with cloud-init's file waiting for it." @'
$folder = New-Item -ItemType Directory -Force "$env:USERPROFILE\.cloud-init"
$seed = @(
  '#cloud-config',
  'users:',
  '  - name: reef',
  '    shell: /bin/bash',
  '    lock_passwd: true',
  'write_files:',
  '  - path: /etc/wsl.conf',
  '    content: |',
  '      [boot]',
  '      systemd=true',
  '      [user]',
  '      default=reef',
  ''
) -join "`n"
[System.IO.File]::WriteAllText("$folder\Ubuntu-seed.user-data", $seed)
& $wsl --install Ubuntu --name Ubuntu-seed --no-launch
'@ -As harbor -Seconds 900
Invoke-Step 'seed-first' 'Its first start, until cloud-init is done, and why it did or did not run.' "& `$wsl -d Ubuntu-seed -u root $inside seed" -As harbor -Seconds 400
Invoke-Step 'seed-state' 'Started again, with no user named.' (Get-Again 'Ubuntu-seed') -As harbor -Seconds 360
Invoke-Step 'seed-opened' 'The person opens it later, in a terminal.' '& $wsl -d Ubuntu-seed' -As harbor -Seconds 30 -Shots 8, 20 -Console
Invoke-Step 'asks' 'Ubuntu as a terminal installs it, with nothing told.' '& $wsl --install Ubuntu --name Ubuntu-asks' -As harbor -Seconds 180 -Shots 5, 30, 60, 100, 150 -Console
Invoke-Step 'three-registry' 'What Windows keeps of the three.' $states -As harbor

# Whether this PC runs WSL's machine at all, asked with nothing to download:
# a distribution of an empty /etc, which is all WSL asks of one. Windows' own
# tar makes it, by its path, since Git's takes C: for a computer's name.
Invoke-Step 'smallest' "A distribution of an empty /etc, put in to see whether WSL's machine starts." @'
New-Item -ItemType Directory -Force "$env:TEMP\smallest\etc" | Out-Null
& "$env:SystemRoot\System32\tar.exe" -cf "$env:TEMP\smallest.tar" -C "$env:TEMP\smallest" etc
"tar returned $LASTEXITCODE, its archive there: $(Test-Path "$env:TEMP\smallest.tar")"
& $wsl --import ruddr-smallest "$env:LOCALAPPDATA\ruddr-smallest" "$env:TEMP\smallest.tar" --version 2
$came = $LASTEXITCODE
& $wsl --unregister ruddr-smallest | Out-Null
$global:LASTEXITCODE = $came
'@ -As harbor

# 4. Sign-ins, each as harbor's next one after a restart, over Remote Desktop
# from the runner to itself, which only a Windows Server takes. Two more ways
# back can't be tried here: RegisterApplicationRestart opens an app after a
# restart alone, and a package's startup task needs a package.
Invoke-Step 'run-once' 'RunOnce, told to open a program at the next sign-in.' @'
$once = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
if (-not (Test-Path $once)) { New-Item $once | Out-Null }
[System.IO.File]::WriteAllLines("$PWD\again.ps1", @(
    '"opened at $(Get-Date -Format o), in session $((Get-Process -Id $PID).SessionId)" | Add-Content "$PSScriptRoot\again.txt"',
    'whoami.exe /groups | Select-String "S-1-16-" | ForEach-Object { $_.Line.Trim() } | Add-Content "$PSScriptRoot\again.txt"'
  ))
Set-ItemProperty $once RuddrLook "powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PWD\again.ps1"
(Get-ItemProperty $once).RuddrLook
$global:LASTEXITCODE = 0
'@ -As harbor
$again = Join-Path $work 'again.txt'
# The third is a person's own No: the program that opens asks for WSL's
# install, and Escape reaches Windows' prompt through Remote Desktop, as a
# keyboard's does.
[System.IO.File]::WriteAllText("$work\asks.ps1", (@(
      '$wsl = "$env:SystemRoot\System32\wsl.exe"',
      '"asking" | Add-Content "$PSScriptRoot\again.txt"',
      '$(', $ask, ') | Add-Content "$PSScriptRoot\again.txt"'
    ) -join "`r`n"))
Add-Type -Namespace Look -Name Keys -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern void keybd_event(byte key, byte scan, uint flags, System.UIntPtr extra);
'@
function Test-Prompt { [bool](Get-Process -Name consent -ErrorAction SilentlyContinue) }
$times = @()
if ((Get-CimInstance Win32_OperatingSystem).ProductType -ne 1) { $times = 'first', 'second', 'third' }
foreach ($time in $times) {
  if ($time -eq 'third') {
    Set-Prompts 5 0
    Invoke-Step 'run-once-asks' 'RunOnce, told to open the program that asks.' @'
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce' RuddrLook "powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PWD\asks.ps1"
$global:LASTEXITCODE = 0
'@ -As harbor
  }
  $script:number++
  $step = '{0:00}-sign-in-{1}' -f $script:number, $time
  Write-Host "${step}: harbor signs in"
  Add-Report "`n## $step`n`nharbor signs in, the $time time since RunOnce was first told."
  $left = Get-SecondsLeft
  if ($left -lt 60) {
    Add-Report "`nNot reached in this run's time."
    continue
  }
  $desktop = $null
  try {
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' fDenyTSConnections 0
    Start-Service TermService
    $client = 'HKCU:\Software\Microsoft\Terminal Server Client'
    if (-not (Test-Path $client)) { New-Item $client | Out-Null }
    Set-ItemProperty $client AuthenticationLevelOverride 0 -Type DWord
    $there = $people['harbor'].Credential.GetNetworkCredential()
    & cmdkey.exe /generic:TERMSRV/127.0.0.2 "/user:$($there.Domain)\$($there.UserName)" "/pass:$($there.Password)" | Out-Null
    $lines = @(Read-Words $again).Count
    $desktop = Start-Process mstsc.exe -ArgumentList '/v:127.0.0.2 /w:1000 /h:700' -PassThru
    $came = Wait-Until ([math]::Min(120, $left)) { @(Read-Words $again).Count -gt $lines }
    Start-Sleep -Seconds 5
    Invoke-Part 'picture' { Save-Screen $step }
    if ($time -eq 'third') {
      Invoke-Part 'key' {
        $stood = Wait-Until 30 { Test-Prompt }
        Start-Sleep -Seconds 2
        Save-Screen "$step-prompt"
        if (-not $stood) {
          Add-Report "`nNo prompt of Windows' stood in 30 s, so no key was typed. Picture: $step-prompt.png."
          return
        }
        (New-Object -ComObject WScript.Shell).AppActivate($desktop.Id) | Out-Null
        Start-Sleep -Seconds 1
        [Look.Keys]::keybd_event(0x1B, 0x01, 0, [UIntPtr]::Zero)
        [Look.Keys]::keybd_event(0x1B, 0x01, 2, [UIntPtr]::Zero)
        $gone = Wait-Until 20 { -not (Test-Prompt) }
        Start-Sleep -Seconds 2
        Save-Screen "$step-answered"
        Add-Report "`nWindows' prompt stood. Escape, typed into Remote Desktop, ended it: $gone. Pictures: $step-*.png."
      }
    }
    $sessions = & cmd.exe /c 'quser 2>&1'
    Add-Report "`nThe program opened: $came. Picture: $step.png.`n`n``````text`n$($sessions -join "`n")`n$(@(Read-Words $again) -join "`n")`n``````"
  } catch {
    Write-Host "  $_"
    Add-Report "`n**The look itself failed here:** $_"
  } finally {
    # Signed out, so that the next one is a sign-in of its own.
    Invoke-Part 'sign-out' {
      foreach ($line in @(& cmd.exe /c 'quser 2>&1')) {
        if ($line -match '^\s*harbor\s+(?:\S+\s+)?(\d+)\s') { & cmd.exe /c "logoff $($Matches[1]) 2>&1" | Out-Null }
      }
      Start-Sleep -Seconds 5
      Stop-Step $desktop
    }
    Invoke-Part 'what it left' { Stop-Left }
    Set-Prompts 0 0
  }
}

# 5. A part of Windows that WSL needs turned off, which waits for a restart.
Invoke-Step 'feature-off' 'VirtualMachinePlatform turned off, with no restart.' 'dism.exe /Online /Disable-Feature /FeatureName:VirtualMachinePlatform /NoRestart /Quiet' -Seconds 400
Invoke-Step 'off-states' 'The PC then.' $states -As harbor
Invoke-Step 'off-words' 'What WSL says then.' $words -As harbor -Seconds 300
Invoke-Step 'off-refused' "WSL's install asks Windows itself, which refuses by its own rule." $install -As tide -Seconds 300 -Shots 5
Invoke-Step 'off-install' "WSL's install asks Windows itself, and is given it." $install -As harbor -Seconds 600 -Shots 10
Invoke-Step 'off-given' "An app asks for WSL's install, and is given it." $ask -As harbor -Seconds 600
Invoke-Step 'restart-states' 'The PC once a restart is all it needs.' $states -As harbor
Invoke-Step 'restart-words' 'What WSL says then.' $words -As harbor -Seconds 300

Add-Report "`nAll of it took $([math]::Round(((Get-Date) - $started).TotalMinutes)) minutes."
# What a native command returned last is no news of the look's.
exit 0
