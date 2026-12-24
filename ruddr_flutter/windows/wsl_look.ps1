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
. (Join-Path $PSScriptRoot 'look_steps.ps1')
Copy-Item (Join-Path $PSScriptRoot 'wsl_look_ubuntu.sh') $work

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

# An app's own ask for WSL's install.
$ask = Get-Ask '$wsl' '--install --no-distribution'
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

# $call, then a while for the window it may leave, which can come some seconds
# after it returned (S630), so that it's told under its own step.
function Get-Waited([string] $call) {
  return @(
    $call
    '$came = $LASTEXITCODE'
    'Start-Sleep -Seconds 15'
    '$global:LASTEXITCODE = $came'
  ) -join "`r`n"
}

Set-Content -Path $report -Value "# WSL's install, on $([System.Environment]::OSVersion.VersionString)" -Encoding UTF8

Invoke-Part 'privacy page' {
  Hide-PrivacyPage
  Save-Screen '00-desktop'
}

# 1. WSL as the runner has it, then none, as on a new PC.
Invoke-Step 'runner-states' 'The PC as the runner has it.' $states -As harbor
Invoke-Step 'runner-words' 'What its WSL says.' $words -As harbor -Seconds 300
Invoke-Step 'uninstall' 'WSL taken out, which leaves the small wsl.exe a new Windows has, and 15 s after it.' (Get-Waited '& $wsl --uninstall') -Seconds 300
Invoke-Step 'none-states' 'The PC with no WSL.' $states -As harbor
# By itself, since of several calls the window they leave names none.
Invoke-Step 'none-asked' 'What the app asks as it opens, whether a distribution runs, and 15 s after it.' (Get-Waited '& $wsl --list --running --quiet') -As harbor -Seconds 60 -Shots 5, 14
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
[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern System.IntPtr GetForegroundWindow();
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
    $lines = @(Read-Words $again).Count
    $desktop = Open-SignIn 'harbor'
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
        # The key goes to the window in front, so whether that's Remote
        # Desktop's is said with what it did.
        (New-Object -ComObject WScript.Shell).AppActivate($desktop.Id) | Out-Null
        Start-Sleep -Seconds 1
        $desktop.Refresh()
        $front = [Look.Keys]::GetForegroundWindow() -eq $desktop.MainWindowHandle
        [Look.Keys]::keybd_event(0x1B, 0x01, 0, [UIntPtr]::Zero)
        [Look.Keys]::keybd_event(0x1B, 0x01, 2, [UIntPtr]::Zero)
        $gone = Wait-Until 20 { -not (Test-Prompt) }
        Start-Sleep -Seconds 2
        Save-Screen "$step-answered"
        Add-Report "`nWindows' prompt stood. Remote Desktop was in front: $front. Escape, typed there, ended it: $gone. Pictures: $step-*.png."
      }
    }
    $sessions = & cmd.exe /c 'quser 2>&1'
    Add-Report "`nThe program opened: $came. Picture: $step.png.`n`n``````text`n$($sessions -join "`n")`n$(@(Read-Words $again) -join "`n")`n``````"
  } catch {
    Write-Host "  $_"
    Add-Report "`n**The look itself failed here:** $_"
  } finally {
    # Signed out, so that the next one is a sign-in of its own.
    Invoke-Part 'sign-out' { Close-SignIn 'harbor' $desktop }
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
