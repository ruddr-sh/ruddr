# Goes through what could bring WSL back after a restart that nobody signs in
# to, on a GitHub runner, for restart_look.sh, which says what it draws. A
# runner can't restart, so each start here follows the nearest thing: all of
# WSL ended, its service started again, as Windows starts it by itself, and
# the person signed out. Nothing here is held or failed: each part says what
# Windows showed, said and returned, and one that breaks says so and lets the
# next go on. In turn: who can make a task that runs as a person with nobody
# signed in; how long what it starts stays up, held by nothing and by the
# server; the person signing in over it, and out, and a package's own ways;
# the same start at a sign-in; a task whose WSL ends; and last the task's own
# trigger. With $App, the folder of a built app, it goes through that app's
# own start at a sign-in instead, over a slow Ubuntu, for slow_start_look.sh.
param([Parameter(Mandatory = $true)] [string] $Out, [string] $App = '')
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
  Write-Host "restart_look.ps1: it runs on GitHub's own runner alone"
  exit 64
}
. (Join-Path $PSScriptRoot 'look_steps.ps1')
foreach ($file in 'wsl_look_ubuntu.sh', 'restart_look_ubuntu.sh', 'restart_look_server.py') {
  Copy-Item (Join-Path $PSScriptRoot $file) $work
}
$address = 'http://localhost:18740'

# Runs $does, a part of the report that is no command of its own.
function Invoke-Look([string] $name, [string] $says, [scriptblock] $does) {
  $script:number++
  $script:part = '{0:00}-{1}' -f $script:number, $name
  Write-Host "$($script:part): $says"
  Add-Report "`n## $($script:part)`n`n$says"
  if ((Get-SecondsLeft) -lt 60) {
    Add-Report "`nNot reached in this run's time."
    return
  }
  Invoke-Part 'part' $does
}

function Add-Words($words) {
  Add-Report "`n``````text`n$(@($words) -join "`n")`n``````"
}

function Test-SignedIn([string] $name) {
  return [bool](@(& cmd.exe /c 'quser 2>&1') -match "^\s*$name\s")
}

# What $path answers of the stand-in in Ubuntu; nothing for no answer.
function Get-Answer([string] $path, [int] $seconds) {
  try { return [string](Invoke-RestMethod "$address$path" -TimeoutSec $seconds) } catch { return '' }
}

# What Windows sees of WSL, which starts and holds nothing there: harbor's
# session, WSL's machine, the wsl.exe that hold it, and the stand-in's answer.
function Get-Linux {
  $signed = 'signed out'
  if (Test-SignedIn 'harbor') { $signed = 'signed in' }
  $machine = "WSL's machine is off"
  if (Get-Process -Name 'vmmem*' -ErrorAction SilentlyContinue) { $machine = "WSL's machine runs" }
  $held = @(Get-CimInstance Win32_Process -Filter "Name='wsl.exe'").Count
  $server = Get-Answer '/' 5
  if (-not $server) { $server = 'no answer' }
  return "harbor is $signed; $machine, held by $held wsl.exe; the server: $server"
}

# Reports each change in what Windows sees of WSL, for $seconds.
function Watch-Linux([int] $seconds) {
  $seconds = [math]::Max(0, [math]::Min($seconds, (Get-SecondsLeft)))
  $watch = [System.Diagnostics.Stopwatch]::StartNew()
  $last = ''
  $words = while ($true) {
    $passed = [int] $watch.Elapsed.TotalSeconds
    $now = Get-Linux
    if ($now -ne $last) { '{0,4} s: {1}' -f $passed, $now }
    $last = $now
    if ($passed -ge $seconds) { break }
    Start-Sleep -Seconds 3
  }
  Add-Words (@($words) + ('{0,4} s: as the last line still' -f [int] $watch.Elapsed.TotalSeconds))
}

# Ends all of WSL, and starts its service again, which Windows starts by
# itself: nothing of a person's runs, as after a restart.
function Reset-Linux {
  Get-ScheduledTask -TaskName 'ruddr-look-*' -ErrorAction SilentlyContinue | Stop-ScheduledTask
  Stop-Service WSLService -Force
  $gone = Wait-Until 60 { -not (Get-Process -Name 'vmmem*' -ErrorAction SilentlyContinue) }
  if (-not $gone) { Add-Report "`nWSL's machine still ran 60 s after its service ended." }
  Remove-Item "$work\inside.txt" -ErrorAction SilentlyContinue
  Start-Service WSLService
}

# What Task Scheduler says of the task $name, and the session its wsl.exe is
# in: 0 is where nobody's desktop is.
function Add-Task([string] $name) {
  $task = Get-ScheduledTask -TaskName $name
  $info = $task | Get-ScheduledTaskInfo
  $words = @("${name}: $($task.State), last run $($info.LastRunTime), result 0x$('{0:X}' -f $info.LastTaskResult)")
  foreach ($one in Get-CimInstance Win32_Process -Filter "Name='wsl.exe'") {
    $words += "session $($one.SessionId): $($one.CommandLine)"
  }
  Add-Words $words
}

# What the stand-in can reach from where it runs, by its port, else as it
# left it on C: at its start.
function Add-Inside {
  $inside = Get-Answer '/inside' 200
  if (-not $inside) { $inside = "its port doesn't answer; from its file on C::`n$((Read-Words "$work\inside.txt") -join "`n")" }
  Add-Words $inside
}

# The task $name as a file of Task Scheduler's own: as $who with nobody
# signed in and no password kept (S4U), with none of an administrator's
# rights, at the PC's start where $boots. Its settings undo what Windows sets
# by itself, which would end it on a battery and after three days, and try
# again when it fails.
function Save-Task([string] $name, [string] $who, [bool] $boots, [string] $program, [string] $arguments) {
  $trigger = ''
  if ($boots) { $trigger = '<BootTrigger><Enabled>true</Enabled></BootTrigger>' }
  $task = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Description>Starts WSL for a look at it</Description></RegistrationInfo>
  <Triggers>$trigger</Triggers>
  <Principals>
    <Principal id="Author">
      <UserId>$((Get-LocalUser $who).SID.Value)</UserId>
      <LogonType>S4U</LogonType>
      <RunLevel>LeastPrivilege</RunLevel>
    </Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>
    <RestartOnFailure><Interval>PT1M</Interval><Count>3</Count></RestartOnFailure>
  </Settings>
  <Actions Context="Author">
    <Exec>
      <Command>$program</Command>
      <Arguments>$([System.Security.SecurityElement]::Escape($arguments))</Arguments>
    </Exec>
  </Actions>
</Task>
"@
  [System.IO.File]::WriteAllText("$work\$name.xml", $task, [System.Text.Encoding]::Unicode)
}
function Get-Making([string] $name) { return "/Create /F /TN $name /XML $work\$name.xml" }

$linux = '%SystemRoot%\System32\wsl.exe'
Save-Task 'ruddr-look-hold' 'harbor' $true $linux '-d Ubuntu --exec sleep infinity'
Save-Task 'ruddr-look-true' 'harbor' $true $linux '-d Ubuntu --exec /bin/true'
Save-Task 'ruddr-look-now' 'harbor' $false $linux '-d Ubuntu --exec /bin/true'
Save-Task 'ruddr-look-package' 'harbor' $true $linux '-d Ubuntu --exec /bin/true'
Save-Task 'ruddr-look-spare' 'harbor' $true '%SystemRoot%\System32\cmd.exe' "/c whoami /all > $work\spare.txt"
Save-Task 'ruddr-look-tide' 'tide' $true '%SystemRoot%\System32\cmd.exe' "/c whoami /all > $work\tide.txt"
Save-Task 'ruddr-look-tide-now' 'tide' $false '%SystemRoot%\System32\cmd.exe' "/c whoami /all > $work\tide.txt"

# Has the server hold WSL up itself from its next start, or not.
function Set-Holding([bool] $holds) {
  $does = 'rm -f'
  if ($holds) { $does = 'touch' }
  Invoke-Step 'holding' "The server told to hold WSL up itself: $holds." "& `$wsl -d Ubuntu --cd ~ --exec $does holds" -As harbor
}

# What the next sign-in of harbor's opens, once: $does, its words in $file.
function Set-NextSignIn([string] $name, [string] $does) {
  $lines = @(
    '$ErrorActionPreference = ''Continue'''
    '$env:WSL_UTF8 = ''1'''
    '[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false'
    '$wsl = "$env:SystemRoot\System32\wsl.exe"'
    '$session = (Get-Process -Id $PID).SessionId'
    "function Say(`$words) { Add-Content '$work\$name.txt' `$words -Encoding UTF8 }"
    'Say "$(Get-Date -Format HH:mm:ss) opened in session $session"'
    $does
    'Say "$(Get-Date -Format HH:mm:ss) done"'
  )
  [System.IO.File]::WriteAllText("$work\$name.ps1", ($lines -join "`r`n"), (New-Object System.Text.UTF8Encoding $true))
  Invoke-Step "$name-told" "RunOnce, told what harbor's next sign-in opens." @"
`$once = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
if (-not (Test-Path `$once)) { New-Item `$once | Out-Null }
Set-ItemProperty `$once RuddrLook 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File $work\$name.ps1'
(Get-ItemProperty `$once).RuddrLook
`$global:LASTEXITCODE = 0
"@ -As harbor
}

# Signs harbor in, waits for what that opens to be done, runs $then, and
# signs them out, watching WSL for $after seconds more.
function Invoke-SignIn([string] $name, [scriptblock] $then, [int] $after) {
  $desktop = $null
  try {
    $desktop = Open-SignIn 'harbor'
    $done = Wait-Until ([math]::Max(1, [math]::Min(240, (Get-SecondsLeft)))) {
      [bool](@(Read-Words "$work\$name.txt") -match ' done$')
    }
    Invoke-Part 'picture' { Save-Screen $script:part }
    Add-Report "`nWhat it opened was done: $done. Picture: $($script:part).png."
    Add-Words (Read-Words "$work\$name.txt")
    & $then
  } finally {
    Invoke-Part 'sign-out' { Close-SignIn 'harbor' $desktop }
  }
  Add-Report "`nharbor signs out:"
  Watch-Linux $after
}

# Ubuntu with its user, lingering, and the stand-in for Ruddr's server as
# their service.
function Install-Ubuntu {
  if (-not (Test-Path "$env:ProgramFiles\WSL\wsl.exe")) {
    Invoke-Step 'wsl' "WSL's install, by the administrator." '& $wsl --install --no-distribution' -Seconds 600
  }
  Invoke-Step 'ubuntu' 'Ubuntu, never launched.' '& $wsl --install Ubuntu --no-launch' -As harbor -Seconds 900
  Invoke-Step 'ubuntu-server' 'Its user, lingering, and their service.' @'
& $wsl -d Ubuntu -u root --cd $PWD --exec bash ./wsl_look_ubuntu.sh user reef
& $wsl -d Ubuntu -u root --cd $PWD --exec bash ./restart_look_ubuntu.sh reef
$came = $LASTEXITCODE
& $wsl --shutdown
$global:LASTEXITCODE = $came
'@ -As harbor -Seconds 300
}

$about = 'a restart nobody signs in to'
if ($App) { $about = 'a sign-in to a slow Ubuntu' }
Set-Content -Path $report -Value "# WSL after $about, on $([System.Environment]::OSVersion.VersionString)" -Encoding UTF8
Invoke-Part 'privacy page' { Hide-PrivacyPage }

Invoke-Step 'runner' 'The PC as the runner has it.' @'
$system = Get-CimInstance Win32_OperatingSystem
"$($system.Caption) $($system.Version)"
"it runs as: $(whoami.exe)"
"its rights: $((whoami.exe /groups | Select-String 'S-1-16-').Line.Trim())"
& $wsl --version
foreach ($name in 'WSLService', 'Schedule') {
  $service = Get-CimInstance Win32_Service -Filter "Name='$name'"
  "service ${name}: starts $($service.StartMode), $($service.State)"
}
$global:LASTEXITCODE = 0
'@ -As harbor

if ($App) {
  . (Join-Path $PSScriptRoot 'slow_start_look.ps1')
  exit 0
}

# 1. Who can make the task: harbor, an administrator whose programs have no
# such rights until Windows asks, and tide, who is none.
Invoke-Step 'no-rights' "The task at the PC's start, made with no rights asked for." "& schtasks.exe $(Get-Making 'ruddr-look-hold')" -As harbor
Invoke-Step 'no-rights-now' 'The same with nothing that starts it: whether running with nobody signed in needs the rights too.' "& schtasks.exe $(Get-Making 'ruddr-look-now')" -As harbor
Invoke-Step 'plain' "The task at the PC's start, made by someone who is no administrator." "& schtasks.exe $(Get-Making 'ruddr-look-tide')" -As tide
Invoke-Step 'plain-now' 'And with nothing that starts it.' "& schtasks.exe $(Get-Making 'ruddr-look-tide-now')" -As tide
$tasks = '$env:SystemRoot\System32\schtasks.exe'
Set-Prompts 5 0
Invoke-Step 'asks' "An app asks for the task, and Windows' prompt says who asks. It ends with no answer." (Get-Ask $tasks (Get-Making 'ruddr-look-hold')) -As harbor -Seconds 60 -Shots 5 -Meanwhile $end
Set-Prompts 0 0
foreach ($name in 'ruddr-look-hold', 'ruddr-look-true', 'ruddr-look-spare') {
  Invoke-Step 'given' "An app asks for $name, and is given it." (Get-Ask $tasks (Get-Making $name)) -As harbor
}
# The parts below need them, whatever Windows said to harbor.
foreach ($name in 'ruddr-look-hold', 'ruddr-look-true') {
  if (Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue) { continue }
  Invoke-Part 'own making of a task' {
    Register-ScheduledTask -TaskName $name -Xml (Get-Content "$work\$name.xml" -Raw) | Out-Null
    Add-Report "`nharbor's own $name wasn't made: this one is the administrator's."
  }
}
Invoke-Step 'kept' 'What harbor can do with a task of theirs later, with no rights asked for: read it, run it, turn it off, take it out.' @'
foreach ($asked in '/Query', '/Run', '/Change /DISABLE', '/Delete /F') {
  "> schtasks.exe $asked"
  # Nothing to read, so that one that asks for a password ends there.
  & cmd.exe /c "schtasks.exe $asked /TN ruddr-look-spare <nul 2>&1"
  "it returned $LASTEXITCODE"
  Start-Sleep -Seconds 5
}
"what it ran as:"
Get-Content "$PWD\spare.txt" -ErrorAction SilentlyContinue | Select-String 'S-1-16-|S-1-5-3 |SeBatch|S-1-5-2 |S-1-5-4 ' | ForEach-Object { $_.Line.Trim() }
$global:LASTEXITCODE = 0
'@ -As harbor
Invoke-Step 'for-plain' "tide's task, made by the administrator, as by whoever answers Windows' prompt for them, and run." @"
& schtasks.exe $(Get-Making 'ruddr-look-tide')
"it returned `$LASTEXITCODE"
& schtasks.exe /Run /TN ruddr-look-tide
Start-Sleep -Seconds 10
`$info = Get-ScheduledTask -TaskName ruddr-look-tide | Get-ScheduledTaskInfo
"its result: 0x`$('{0:X}' -f `$info.LastTaskResult), what it wrote is there: `$(Test-Path '$work\tide.txt')"
`$global:LASTEXITCODE = 0
"@

# 2. An Ubuntu with a stand-in for Ruddr's server, first as today: started
# by a program in a session, which holds it.
Install-Ubuntu
Invoke-Step 'in-a-session' 'Started by a program in a session, which holds it.' @"
`$held = Start-Process `$wsl '-d Ubuntu --exec sleep 300' -WindowStyle Hidden -PassThru
`$till = (Get-Date).AddSeconds(180)
do {
  Start-Sleep -Seconds 2
  try { `$answer = Invoke-RestMethod '$address/' -TimeoutSec 10 } catch { `$answer = '' }
} until (`$answer -or (Get-Date) -gt `$till)
if (`$answer) {
  'yes' | Set-Content "`$PWD\ready.txt"
  "it answers: `$answer"
  try { Invoke-RestMethod '$address/inside' -TimeoutSec 90 } catch { "and doesn't say what it can reach: `$_" }
} else { "no answer on its port: `$(`$Error[0])" }
& `$wsl -d Ubuntu --exec systemctl --user --no-pager status ruddr-look
`$global:LASTEXITCODE = 0
"@ -As harbor -Seconds 330

$ready = Test-Path "$work\ready.txt"
$server = (Get-CimInstance Win32_OperatingSystem).ProductType -ne 1
if (-not $ready) { Add-Report "`nWith no server answering in Ubuntu, none of the parts below was tried." }
if (-not $server) { Add-Report "`nThis Windows takes no sign-in from itself, so those parts were not tried." }

if ($ready -and $server) {
  # The package of the third part, registered from its folder.
  Invoke-Part 'package' {
    $unlock = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
    New-Item $unlock -Force | Out-Null
    Set-ItemProperty $unlock AllowDevelopmentWithoutDevLicense 1 -Type DWord
    New-Item -ItemType Directory -Force "$work\package\images" | Out-Null
    foreach ($image in 'StoreLogo.png', 'Square44x44Logo.png', 'Square150x150Logo.png') {
      Copy-Item (Join-Path $PSScriptRoot "package\images\$image") "$work\package\images"
    }
    # Any program would do: Windows' own shell can say that it ran.
    Copy-Item "$env:SystemRoot\System32\cmd.exe" "$work\package\look.exe"
    Set-Content "$work\package\AppxManifest.xml" -Encoding UTF8 -Value @"
<?xml version="1.0" encoding="utf-8"?>
<Package
  xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
  xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
  xmlns:uap10="http://schemas.microsoft.com/appx/manifest/uap/windows10/10"
  xmlns:desktop="http://schemas.microsoft.com/appx/manifest/desktop/windows10"
  xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities">
  <Identity Name="Ruddr.Look" Publisher="CN=Ruddr Look" Version="1.0.0.0" ProcessorArchitecture="neutral" />
  <Properties>
    <DisplayName>Ruddr's look</DisplayName>
    <PublisherDisplayName>Ruddr</PublisherDisplayName>
    <Logo>images\StoreLogo.png</Logo>
  </Properties>
  <Dependencies>
    <TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.19041.0" MaxVersionTested="10.0.26100.0" />
  </Dependencies>
  <Resources><Resource Language="en-us" /></Resources>
  <Applications>
    <Application Id="Look" Executable="look.exe" EntryPoint="Windows.FullTrustApplication">
      <uap:VisualElements DisplayName="Ruddr's look" Description="Ruddr's look" BackgroundColor="transparent"
        Square44x44Logo="images\Square44x44Logo.png" Square150x150Logo="images\Square150x150Logo.png" />
      <Extensions>
        <desktop:Extension Category="windows.startupTask" Executable="look.exe" EntryPoint="Windows.FullTrustApplication"
          uap10:Parameters="/c echo %TIME% it ran in %SESSIONNAME% &gt;&gt; $work\startup-task.txt">
          <desktop:StartupTask TaskId="RuddrLook" Enabled="true" DisplayName="Ruddr's look" />
        </desktop:Extension>
      </Extensions>
    </Application>
  </Applications>
  <Capabilities><rescap:Capability Name="runFullTrust" /></Capabilities>
</Package>
"@
    # What the package's program asks, as Ruddr's would: the task, from the
    # folder Windows keeps for the package, then from one that all can read.
    $own = "$($people['harbor'].Variables.LOCALAPPDATA)\RuddrLook"
    [System.IO.File]::WriteAllText("$work\in-package.ps1", (@(
          "function Say(`$words) { Add-Content '$work\in-package.txt' `$words -Encoding UTF8 }"
          '[Windows.ApplicationModel.Package, Windows.ApplicationModel, ContentType = WindowsRuntime] | Out-Null'
          'Say "it runs as $([Windows.ApplicationModel.Package]::Current.Id.FullName)"'
          "New-Item -ItemType Directory -Force '$own' | Out-Null"
          "Copy-Item '$work\ruddr-look-package.xml' '$own\task.xml'"
          'Say "with the file in its own AppData:"'
          "Say `$($(Get-Ask $tasks "/Create /F /TN ruddr-look-package /XML $own\task.xml"))"
          'Say "with the file where all can read it:"'
          "Say `$($(Get-Ask $tasks (Get-Making 'ruddr-look-package')))"
          'Say "asked"'
        ) -join "`r`n"))
  }

  # 3. The task, with nobody signed in: it runs what Ruddr starts WSL with
  # today, a command that ends at once. First with a server that holds
  # nothing, then with one that holds WSL up itself, as Ruddr's does (S644).
  Invoke-Look 'task-unheld' 'With nobody signed in, the task runs `wsl.exe --exec /bin/true`, as Ruddr starts WSL, and nothing holds it after.' {
    Reset-Linux
    Start-ScheduledTask -TaskName 'ruddr-look-true'
    Watch-Linux 120
    Add-Task 'ruddr-look-true'
  }
  Set-Holding $true
  Set-NextSignIn 'over-the-task' @"
Say "running already: `$(& `$wsl --list --running --quiet)"
Say "WSL's machine, asked from here: boot `$(& `$wsl -d Ubuntu --exec cut -c1-8 /proc/sys/kernel/random/boot_id)"
Say "a program of Windows started in Ubuntu from here: session `$(& `$wsl -d Ubuntu --exec /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe -NoProfile -Command '(Get-Process -Id `$PID).SessionId')"
try {
  Add-AppxPackage -Register '$work\package\AppxManifest.xml' -ErrorAction Stop
  `$family = (Get-AppxPackage -Name Ruddr.Look).PackageFamilyName
  Say "the package: `$family"
  Invoke-CommandInDesktopPackage -PackageFamilyName `$family -AppId Look -Command powershell.exe -Args '-NoProfile -ExecutionPolicy Bypass -File $work\in-package.ps1' -ErrorAction Stop
  `$till = (Get-Date).AddSeconds(60)
  do { Start-Sleep -Seconds 1 } until ((Get-Date) -gt `$till -or (Get-Content '$work\in-package.txt' -ErrorAction SilentlyContinue) -contains 'asked')
  # Windows runs a package's startup task only once its app was opened.
  Start-Process explorer.exe "shell:AppsFolder\`$family!Look"
  Start-Sleep -Seconds 5
  Say "the package's app opened: `$([bool](Get-Process -Name look -ErrorAction SilentlyContinue))"
  Get-Process -Name look -ErrorAction SilentlyContinue | Stop-Process -Force
} catch {
  Say "the package failed: `$_"
}
"@
  Invoke-Look 'task-held' 'With nobody signed in, the same task, and the server holding WSL up itself.' {
    Reset-Linux
    Start-ScheduledTask -TaskName 'ruddr-look-true'
    Wait-Until 60 { [bool](Get-Answer '/' 5) } | Out-Null
    Add-Inside
    Watch-Linux 240
    Add-Task 'ruddr-look-true'
  }
  Invoke-Look 'sign-in-over-the-task' "harbor signs in while the task's WSL runs, then out. A package of theirs asks for a task too." {
    Invoke-SignIn 'over-the-task' {
      Add-Report "`nWhat the package's program asked:"
      Add-Words (Read-Words "$work\in-package.txt")
      Add-Report "`nThe server, asked again:"
      Add-Inside
    } 90
  }

  # 4. Today's start, at a sign-in: held by the server, then by nothing.
  Set-NextSignIn 'today-held' '& $wsl -d Ubuntu --exec /bin/true'
  Invoke-Look 'sign-in-held' 'harbor signs in, that runs `wsl.exe --exec /bin/true`, and the server holds WSL up itself. Then they sign out.' {
    Reset-Linux
    Invoke-SignIn 'today-held' { Watch-Linux 120 } 60
    Add-Report "`nThe package's startup task, since its app was opened:"
    Add-Words (Read-Words "$work\startup-task.txt")
  }
  Set-Holding $false
  Set-NextSignIn 'today' @'
& $wsl -d Ubuntu --exec /bin/true
Get-AppxPackage -Name Ruddr.Look | Remove-AppxPackage
Say "the package is gone: $(-not (Get-AppxPackage -Name Ruddr.Look))"
'@
  Invoke-Look 'sign-in-unheld' 'The same with a server that holds nothing.' {
    Reset-Linux
    Invoke-SignIn 'today' { Watch-Linux 120 } 10
    $left = [bool](Get-ScheduledTask -TaskName 'ruddr-look-package' -ErrorAction SilentlyContinue)
    Add-Report "`nThe task the package made is there, with the package gone: $left."
  }

  # 5. A task that stays for as long as its WSL does, and WSL ended under it,
  # as its own update or `wsl --shutdown` ends it.
  Invoke-Look 'task-stays' 'With nobody signed in, the task runs a `wsl.exe` that stays.' {
    Reset-Linux
    Start-ScheduledTask -TaskName 'ruddr-look-hold'
    Watch-Linux 60
    Add-Task 'ruddr-look-hold'
  }
  Invoke-Step 'shutdown' 'WSL ended.' '& $wsl --shutdown' -As harbor
  Invoke-Look 'after-shutdown' 'Whether Task Scheduler starts it again: the task asks for that, a minute after it fails.' {
    Watch-Linux 150
    Add-Task 'ruddr-look-hold'
  }

  # 6. The trigger itself. Windows' documentation has a task for the PC's
  # start begin as Task Scheduler's service does, and that service can't be
  # stopped, only ended. It's the last part, and left out where the runner's
  # own programs came from that service.
  Invoke-Look 'trigger' "Task Scheduler's service ended and started, with nobody signed in and nothing told to run." {
    $schedule = (Get-CimInstance Win32_Service -Filter "Name='Schedule'").ProcessId
    $line = @()
    $at = $PID
    while ($at -and $line.Count -lt 20) {
      $one = Get-CimInstance Win32_Process -Filter "ProcessId=$at"
      if (-not $one) { $line += 'one that has gone'; break }
      $line += $one.Name
      if ($at -eq $schedule -or $one.Name -eq 'services.exe') { break }
      $at = $one.ParentProcessId
    }
    Add-Report "`nThis look was started by, from the nearest: $($line -join ', ')."
    if ($line[-1] -ne 'services.exe') {
      Add-Report "`nNot tried: the runner's own programs may go with the service."
      return
    }
    Reset-Linux
    Stop-Process -Id $schedule -Force
    Start-Sleep -Seconds 5
    Start-Service Schedule
    Watch-Linux 120
    Add-Task 'ruddr-look-hold'
  }
  Invoke-Step 'alive' "Each start of the server, and until when it ran, by its own files." '& $wsl -d Ubuntu --exec bash -c "cat ~/alive/*.txt"' -As harbor
}

Add-Report "`nAll of it took $([math]::Round(((Get-Date) - $started).TotalMinutes)) minutes."
# What a native command returned last is no news of the look's.
exit 0
