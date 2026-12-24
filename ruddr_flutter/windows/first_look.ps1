# Goes through $Parts of Ruddr's first start on a GitHub runner with no WSL,
# for first_look.sh, which makes the package and says what it draws; the part
# `package` signs it, and no more. A run whose every check held ends with 0.
#
# The runner's own user is Windows' built-in administrator, whom Windows never
# asks. So two parts are a person's, an administrator as most are on their own
# PC: harbor's, and that of one whose name has a space and an accent. They sign
# in over Remote Desktop, and this file, run there with $Person, goes through
# it, on to the $Agent they pick where one is named, and asks outside for each
# answer to Windows.
param([Parameter(Mandatory = $true)] [string] $Out, [string] $Parts = 'package', [switch] $Person, [string] $Agent = '')
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
  Write-Host "first_look.ps1: it runs on GitHub's own runner alone"
  exit 64
}
$env:WSL_UTF8 = '1'
# A person is made, and signs in, for their own part alone.
$pieces = 'look.ps1'
if (-not $Person -and ($Parts -split ' ' | Where-Object { 'new', 'named' -contains $_ })) { $pieces = 'look_steps.ps1' }
. (Join-Path $PSScriptRoot $pieces)

$package = Join-Path $Out 'Ruddr.msix'
$public = Join-Path $Out 'Ruddr.cer'
$wsl = Join-Path $env:ProgramFiles 'WSL\wsl.exe'
$lxss = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss'

# Each stop of the first minutes, by its heading (lib/src/shell/), and what
# its pictures are named.
$stops = [ordered] @{
  'Ruddr needs WSL'                = 'needs-wsl'
  'Installing WSL'                 = 'installing'
  'Restart your PC'                = 'restart'
  "This PC can't run WSL yet"      = 'cannot-run-it'
  "This PC's rules don't allow it" = 'not-allowed'
  'This PC has an ARM processor'   = 'arm'
  'Setting up Ruddr'               = 'setting-up'
  'Which agent do you use?'        = 'which-agent'
  'Sign in to'                     = 'sign-in'
}

# Begins the part $name of the report, on $says: no stop met yet, and no
# window over Ruddr's.
function Start-Part([string] $name, [string] $says) {
  $script:part = $name
  $script:way = @()
  $script:over = @()
  $script:drawn = 0
  Add-Content -Path $report -Value "`n## $says, from $(Get-Date -Format 'HH:mm:ss')`n" -Encoding UTF8
  Write-Host "== $says"
}

# Draws the screen, and writes what Ruddr's window says then.
function Save-Moment([string] $what) {
  $script:drawn++
  $as = "$($script:part)-$($script:drawn)-$what"
  Save-Screen $as
  Save-Shown $as (Get-AppWindow)
}

# The windows over Ruddr's, each by its program and its title. What Windows'
# own shell keeps over every window, its taskbar among it, has no title, and
# its notifications come over whatever is open: an older Windows tells you so
# that Ruddr's startup task is on.
function Get-Over {
  $app = Get-Ruddr | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if (-not $app) { return }
  foreach ($handle in [Hand]::Over($app.MainWindowHandle)) {
    try {
      $window = [System.Windows.Automation.AutomationElement]::FromHandle($handle).Current
      $title = $window.Name
      if ($window.ProcessId -eq $app.Id) { continue }
      $program = (Get-Process -Id $window.ProcessId).ProcessName
      if ($program -eq 'explorer' -and -not $title) { continue }
      if ($program -eq 'ShellExperienceHost') { continue }
      "$program, '$title', $($window.ClassName)"
    } catch { continue }
  }
}

# The stop Ruddr's window is at, '' for none, drawn as it comes there, with
# each window that has come over it since the last look.
function Get-Stop {
  $said = @(Get-Shown (Get-AppWindow) | ForEach-Object { $_.Name })
  $script:wrong = $said | Where-Object { $_ -match "couldn't" } | Select-Object -First 1
  $stop = ''
  foreach ($heading in $stops.Keys) {
    if ($said | Where-Object { $_.Contains($heading) }) { $stop = $stops[$heading]; break }
  }
  if ($stop -and $stop -ne $script:way[-1]) {
    $script:way += $stop
    Save-Moment $stop
  }
  foreach ($each in Get-Over) {
    if ($script:over -notcontains $each) {
      $script:over += $each
      Save-Moment 'over'
    }
  }
  return $stop
}

# Follows Ruddr's window until it's at $stop, for $seconds at most. One that
# says something couldn't be done, or that never comes there, is drawn.
function Wait-Stop([string] $stop, [int] $seconds) {
  $until = (Get-Date).AddSeconds($seconds)
  while ((Get-Stop) -ne $stop) {
    if ($script:wrong) {
      Save-Moment 'failed'
      throw "it says: $($script:wrong)"
    }
    if ((Get-Date) -gt $until) {
      Save-Moment "no-$stop"
      throw "not there in $seconds s, by $($script:way -join ', ')"
    }
    Start-Sleep -Milliseconds 500
  }
  return $true
}

# Clicks the button that says $words, whether or not one is there in 10 s.
function Invoke-Button([string] $words) {
  $script:button = $null
  $there = Wait-Until 10 {
    $script:button = Find-Shown (Get-AppWindow) $words
    $script:button
  }
  if ($there) { Invoke-Click $script:button }
  return $there
}

function Test-Prompt { [bool](Get-Process -Name consent -ErrorAction SilentlyContinue) }

function Get-Distros {
  if (-not (Test-Path $wsl)) { return }
  $listed = @(& $wsl --list --all --quiet)
  if ($LASTEXITCODE -ne 0) { return }
  $listed | ForEach-Object { $_.Trim() } | Where-Object { $_ }
}

# Which version a new distribution goes in as, and which each one here is, by
# what WSL keeps of them: 8 among one's Flags is version 2, which alone has
# WSL's machine, and a systemd.
function Get-Versions {
  $default = (Get-ItemProperty $lxss -ErrorAction SilentlyContinue).DefaultVersion
  if ($null -eq $default) { $default = 'not named' }
  $each = Get-ChildItem $lxss -ErrorAction SilentlyContinue | Get-ItemProperty |
    Where-Object { $_.DistributionName } |
    ForEach-Object { "$($_.DistributionName) is version $(1 + [int] [bool] ($_.Flags -band 8))" }
  "WSL's default version is $default$(if ($each) { "; $($each -join ', ')" })."
}

# What the shell's line $line says in Ubuntu, as $as, else as whom it starts.
function Get-Inside([string] $line, [string[]] $as = @()) {
  (@(& $wsl -d Ubuntu @as --exec sh -c $line) -join "`n").Trim()
}

# Takes Ruddr out with all it kept, and opens it anew.
function Open-Anew {
  Close-Ruddr
  Get-AppxPackage -Name $identity | Remove-AppxPackage
  Remove-Item "$env:LOCALAPPDATA\ruddr" -Recurse -Force -ErrorAction SilentlyContinue
  Install-Ruddr $package
  return Open-Ruddr
}

# Takes WSL out with every distribution, as on a new PC: Windows is left its
# own small wsl.exe, which opens a window of its own as GitHub's agent on the
# runner calls it (who_starts.ps1).
function Remove-Wsl {
  Close-Ruddr
  foreach ($distro in Get-Distros) { & $wsl --unregister $distro | Out-Null }
  if (Test-Path $wsl) {
    & "$env:SystemRoot\System32\wsl.exe" --uninstall | Out-Null
    # An older Windows' own wsl.exe may not know it.
    if (-not (Wait-Until 30 { -not (Test-Path $wsl) })) { & $wsl --uninstall | Out-Null }
    if (-not (Wait-Until 180 { -not (Test-Path $wsl) })) { throw "WSL couldn't be taken out" }
    Start-Sleep -Seconds 15
  }
  Get-Process -Name wsl, wslsettings -ErrorAction SilentlyContinue | Stop-Process -Force
  Remove-Item $lxss -Recurse -Force -ErrorAction SilentlyContinue
}

# The terminal on the screen that says $words, with all it says; none where
# none does.
function Find-Terminal([string] $words) {
  $speaks = New-Object System.Windows.Automation.PropertyCondition(
    [System.Windows.Automation.AutomationElement]::IsTextPatternAvailableProperty, $true)
  foreach ($handle in [Hand]::ShownWindows()) {
    try {
      $window = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
      # Windows Terminal's tabs have text of their own, beside its screen's.
      foreach ($text in $window.FindAll([System.Windows.Automation.TreeScope]::Descendants, $speaks)) {
        $said = $text.GetCurrentPattern([System.Windows.Automation.TextPattern]::Pattern).DocumentRange.GetText(-1)
        if ($said.Contains($words)) { return [pscustomobject] @{ Window = $window; Said = $said.TrimEnd() } }
      }
    } catch { continue }
  }
}

# What Ubuntu's first start asks for, in the terminal it's in.
$asksName = 'default Unix user account'

# Answers it as you do, by the keyboard: the name it offers, a password twice,
# and no to whatever else it asks, until its shell waits for you, for $seconds
# at most. Its last question, whether Canonical may have reports of the
# system, comes with a y written behind it, "[Y/n/e]: y", which goes first.
# An answer that changes nothing it says in 10 s never reached it, and goes
# again.
function Send-Answers([int] $seconds) {
  $password = "look$([guid]::NewGuid().ToString('N').Substring(0, 12))"
  $script:answered = @{ Said = ''; Asked = ''; At = [datetime]::MinValue; Times = 0 }
  $script:asked = 'nothing'
  $done = Wait-Until $seconds {
    $terminal = Find-Terminal $asksName
    if (-not $terminal) { return $false }
    $script:asked = ($terminal.Said -split "`r?`n")[-1].TrimEnd()
    if ($script:asked -match '\$$') { return $true }
    $same = $terminal.Said -eq $script:answered.Said
    if ($same -and (Get-Date) -lt $script:answered.At.AddSeconds(10)) { return $false }
    $words = $null
    if ($script:asked.Contains($asksName)) { $words = '' }
    if ($script:asked -match 'password:$') { $words = $password }
    $asksWhether = $script:asked -match '[\[(]y/n(/e)?[\])]'
    if ($asksWhether) { $words = 'n' }
    if ($null -eq $words -or -not (Set-WindowFront $terminal.Window)) { return $false }
    # Windows Terminal's title takes the front, and its screen the keys. In the
    # older console a click selects, and the next Enter only ends that.
    if ($terminal.Window.Current.ClassName -ne 'ConsoleWindowClass') {
      Invoke-ClickIn $terminal.Window.Current.BoundingRectangle
    }
    if ($asksWhether) { [Hand]::Press(0x08) }
    if ($words) { [System.Windows.Forms.SendKeys]::SendWait($words) }
    [Hand]::Press(0x0D)
    $times = 1
    if ($same) { $times += $script:answered.Times }
    $script:answered = @{ Said = $terminal.Said; Asked = $script:asked; At = Get-Date; Times = $times }
    return $false
  }
  if (-not $done) {
    Save-Moment 'not-answered'
    $times = 0
    if ($script:answered.Asked -eq $script:asked) { $times = $script:answered.Times }
    throw "Ubuntu's questions weren't all answered: it says '$($script:asked)', which was answered $times times"
  }
  return $true
}

# That there's one distribution, Ubuntu: Ruddr's, whose user has your name
# with Windows, or yours, with nothing of Ruddr's in its settings.
function Test-OneUbuntu([switch] $Yours) {
  $here = @(Get-Distros) -join ', '
  if ($here -ne 'Ubuntu') { throw "there is: $here" }
  $wrote = Get-Inside 'cat /etc/wsl.conf /etc/sudoers.d/ruddr 2> /dev/null | grep -ci ruddr' '-u', 'root'
  $user = Get-Inside 'id -un'
  # Your name as Linux takes it: its accents gone, and its spaces.
  $named = $env:USERNAME.Normalize([System.Text.NormalizationForm]::FormD).ToLower() -replace '[^a-z0-9_-]', ''
  if (($wrote -eq '0') -ne $Yours -or $user -ne $named) {
    throw "it starts as $user, and names Ruddr $wrote times in its settings"
  }
  return $true
}

# Asks outside a person's session for $answer to Windows' prompt, and whether
# the prompt went.
function Request-Answer([string] $answer) {
  New-Item -ItemType File -Force (Join-Path $Out "answer-$answer") | Out-Null
  return Wait-Until 90 { -not (Test-Prompt) }
}

# From a PC with no WSL, by Install WSL alone, to the stop $ends, as $says.
# A person is asked by Windows first, and says No, then Yes.
function Invoke-New([string] $ends, [string] $says) {
  Start-Part 'new' 'A new PC'
  Test-Held 'Ruddr opens on what it needs, with Install WSL.' -As 'opens' {
    (Open-Anew) -and (Wait-Stop 'needs-wsl' 60) -and (Find-Shown (Get-AppWindow) 'Install WSL')
  }
  if ($script:done['opens']) {
    Note 'note' "It's the build of $(Get-Content (Join-Path $installed.InstallLocation 'ruddr.build') -ErrorAction SilentlyContinue)."
  }
  Note 'note' "Before Install WSL, $(Get-Versions)"
  Test-Held "It looks for WSL with no window of Windows' own, in 15 s." -Needs 'opens' {
    Wait-Until 15 { (Get-Stop) -ne 'needs-wsl' -or $script:over } | Out-Null
    if ($script:over) { throw "over it: $($script:over -join '; ')" }
    $true
  }
  if ($Person) {
    Test-Held "Install WSL brings Windows' own prompt, and Ruddr says that Windows is asking you." -As 'asks' -Needs 'opens' {
      (Invoke-Button 'Install WSL') -and (Wait-Until 30 { Test-Prompt }) -and
      (Wait-Until 10 { Find-Shown (Get-AppWindow) 'Windows is asking you' })
    }
    Save-Moment 'windows-asks'
    Test-Held 'Your No brings Install WSL back.' -Needs 'asks' {
      (Request-Answer 'no') -and (Wait-Until 30 { Find-Shown (Get-AppWindow) 'Install WSL' })
    }
  }
  $script:way = @()
  $script:over = @()
  Test-Held $says -As 'new' -Needs 'opens' {
    Invoke-Button 'Install WSL' | Out-Null
    if ($Person -and (Wait-Until 30 { Test-Prompt })) {
      Request-Answer 'yes' | Out-Null
      # Where the Yes didn't reach it, the prompt was ended with no answer,
      # and the next press is given at once.
      Start-Sleep -Seconds 2
      if ((Get-Stop) -eq 'needs-wsl') { Invoke-Button 'Install WSL' | Out-Null }
    }
    Wait-Stop $ends 600
  }
  Note 'note' "After it, $(Get-Versions)"
  Test-Held "No window came over Ruddr's all the while, WSL's own welcome among them." -Needs 'opens' {
    $others = $script:over | Where-Object { $_ -notlike 'consent,*' }
    if ($others) { throw "over it: $($others -join '; ')" }
    -not (Get-Process -Name wslsettings -ErrorAction SilentlyContinue)
  }
}

if ($Person) {
  Invoke-New 'which-agent' 'Your Yes is all: Ruddr goes on by itself to the stop that asks which agent you use.'
  Test-Held 'It said Installing WSL, then Setting up Ruddr.' -Needs 'new' {
    (($script:way | Where-Object { $_ -ne 'needs-wsl' }) -join ', ') -eq 'installing, setting-up, which-agent'
  }
  Test-Held 'There is one Ubuntu, which starts as a user with your Windows name.' -Needs 'new' { Test-OneUbuntu }
  if ($Agent) {
    Test-Held "$Agent goes in, and Ruddr asks to sign in to it." -Needs 'new' {
      (Invoke-Button $Agent) -and (Wait-Stop 'sign-in' 300) -and (Find-Shown (Get-AppWindow) "Sign in to $Agent")
    }
    Test-Held "What Ruddr keeps is in your own folder, its web view's too." -Needs 'opens' {
      Note 'note' "The folder is $kept, with $((Get-ChildItem $kept | ForEach-Object { $_.Name }) -join ', ')."
      Test-Path "$kept\webview2\EBWebView"
    }
  }
  Close-Ruddr
  exit 0
}

Set-Content -Path $report -Value "# Ruddr's first start with no WSL, on $([System.Environment]::OSVersion.VersionString)" -Encoding UTF8
if (-not (Test-Path $public)) { Add-Signature @($package) $public }
if ($Parts -eq 'package') {
  Note 'note' "The package is made and signed. Its first start is first_look_by_itself.sh's, and that of each script beside it."
  exit 0
}
# Where harbor's own run writes, which both can reach.
$there = Join-Path $env:PUBLIC 'ruddr-look\first'
Start-Process powershell.exe -WindowStyle Hidden `
  -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'look_watch.ps1')`" -Out `"$Out`" -Look $PID -Minutes 27 -Also `"$there`""
Add-Trust $public
Hide-PrivacyPage
$who = Start-Process powershell.exe -WindowStyle Hidden -PassThru `
  -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'who_starts.ps1')`" -To `"$(Join-Path $Out 'who.txt')`" -Look $PID"

# The lines of who.txt so far, none before its watch has begun.
function Get-Who { Get-Content (Join-Path $Out 'who.txt') -Encoding UTF8 -ErrorAction SilentlyContinue }

# Whose a window is that came before the watch began, nobody can tell, and it
# took 50 s to begin on Arm: Ruddr opens after it.
$watched = Wait-Until 180 { Get-Who | Where-Object { $_ -like 'watching since*' } }
if (-not $watched) { Note 'note' "who.txt's watch hadn't begun after 180 s, and Ruddr opens without it." }

# What who.txt says at the look's end: each call of Windows' small wsl.exe
# while there was no WSL, and whose it was.
function Test-Who {
  Test-Held "With no WSL, no call of Windows' small wsl.exe but its install's came from Ruddr, by who.txt." {
    $said = @(Get-Who)
    if (-not ($said | Where-Object { $_ -like 'watching since*' })) { throw 'nothing watched' }
    $wrong = $said | Where-Object { $_ -like 'the watch failed*' } | Select-Object -First 1
    if ($wrong) { throw $wrong }
    $others = @($said | Where-Object { $_ -like '*; neither Ruddr nor the look started it' })
    Note 'note' "$($others.Count) came that neither Ruddr nor the look started, each ended: $($others -join ' / ')"
    -not ($said | Where-Object { $_ -like '*; Ruddr started it' })
  }
  & cmd.exe /c "taskkill /F /PID $($who.Id) >nul 2>&1"
}

# Windows on Arm (A495): Ruddr's server isn't made for its processor, so
# nothing is looked for there, nor put in.
function Invoke-Arm {
  Start-Part 'arm' 'A PC with an ARM processor'
  Test-Held "Ruddr says at once that its server doesn't run there yet, with Try a demo and no Install WSL." -As 'arm' {
    (Open-Anew) -and (Wait-Stop 'arm' 60) -and (Find-Shown (Get-AppWindow) 'Try a demo') -and
    -not (Find-Shown (Get-AppWindow) 'Install WSL')
  }
  Test-Held 'It stays there, and puts nothing in, in 30 s.' -Needs 'arm' {
    Wait-Until 30 { (Get-Stop) -ne 'arm' } | Out-Null
    ($script:way -join ', ') -eq 'arm' -and -not (Test-Path $wsl)
  }
  Test-Held 'Its start at sign-in ends at once, where it waits 3 minutes on another PC.' -Needs 'arm' {
    Close-Ruddr
    Invoke-CommandInDesktopPackage -PackageFamilyName $family -AppId 'Ruddr' `
      -Command (Join-Path $installed.InstallLocation 'ruddr.exe') -Args '--sign-in-start'
    Start-Sleep -Seconds 5
    Wait-Until 30 { -not (Get-Ruddr) }
  }
}

# Types $keys, the answer $answer, at Windows' prompt in a person's session,
# whose window is $desktop, twice where the first didn't reach it. A prompt
# neither does is ended from here, and Windows gives the next one at once.
function Send-Answer([string] $answer, [byte[]] $keys, $desktop) {
  Start-Sleep -Seconds 2
  $desktop.Refresh()
  $window = [System.Windows.Automation.AutomationElement]::FromHandle($desktop.MainWindowHandle)
  $went = $false
  foreach ($time in 1, 2) {
    $front = Set-WindowFront $window
    # Windows leaves the keys with the program that had them, its prompt's
    # button flashing in the taskbar, until a click on the prompt, which
    # stands in the middle of their screen.
    $screen = $window.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
      (New-Object System.Windows.Automation.PropertyCondition(
          [System.Windows.Automation.AutomationElement]::ClassNameProperty, 'IHWindowClass')))
    if ($screen) { Invoke-ClickIn $screen.Current.BoundingRectangle }
    Start-Sleep -Seconds 1
    Save-Screen "new-answer-$answer-$time"
    [Hand]::Press($keys)
    $went = Wait-Until 20 { -not (Test-Prompt) }
    Note 'note' "$answer was typed at Windows' prompt over Remote Desktop, in front: $front, on its screen: $([bool] $screen). The prompt went: $went."
    if ($went) { break }
  }
  if (-not $went) {
    Set-Prompts 0 0
    & $end
  }
}

# The part of $name, one of $people, who goes on to $agent where one is named.
# They sign in, and what their sign-in opens runs this file again, with the
# package and a folder to write in, where both can reach them.
function Invoke-Person([string] $name, [string] $agent = '') {
  New-Item -ItemType Directory -Force $there | Out-Null
  Copy-Item (Join-Path $PSScriptRoot 'look.ps1'), (Join-Path $PSScriptRoot 'first_look.ps1') $work
  Copy-Item $package $there
  [System.IO.File]::WriteAllText("$work\first.ps1", (@(
        '$env:GITHUB_ACTIONS = ''true'''
        '$env:RUNNER_ENVIRONMENT = ''github-hosted'''
        "try { & '$work\first_look.ps1' -Out '$there' -Person -Agent '$agent' *> '$there\person.log' }"
        "catch { `"`$_`" | Out-File -Append '$there\person.log' }"
        "finally { New-Item -ItemType File '$there\over' | Out-Null }"
      ) -join "`r`n"))
  # A Windows Server opens its own manager as an administrator signs in.
  if (-not (Test-Path 'HKLM:\SOFTWARE\Microsoft\ServerManager')) {
    New-Item 'HKLM:\SOFTWARE\Microsoft\ServerManager' -Force | Out-Null
  }
  Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\ServerManager' DoNotOpenServerManagerAtLogon 1 -Type DWord
  $opens = "cmd.exe /c start /min powershell.exe -NoProfile -ExecutionPolicy Bypass -File $work\first.ps1"
  $once = Start-Process reg.exe -Credential $people[$name].Credential -LoadUserProfile `
    -WorkingDirectory $work -WindowStyle Hidden -PassThru `
    -ArgumentList "add HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce /v RuddrLook /f /d `"$opens`""
  $once.WaitForExit(60000) | Out-Null

  # Escape, and Alt with Y.
  $answers = [ordered] @{ no = [byte[]] @(0x1B); yes = [byte[]] @(0x12, 0x59) }
  $script:given = @()
  $whole = $false
  $desktop = $null
  try {
    Set-Prompts 5 0
    $desktop = Open-SignIn $name
    # Some 20 s where it goes well. One who isn't in after a minute never will
    # be: a window stands there that nobody answers.
    if (-not (Wait-Until 60 { $null -ne (Get-SessionsOf $name) })) {
      Save-Screen 'new-not-signed-in'
      throw 'they never signed in, and new-not-signed-in.png shows what stood there'
    }
    $whole = Wait-Until 900 {
      foreach ($answer in $answers.Keys) {
        if ($script:given -notcontains $answer -and (Test-Path "$there\answer-$answer")) {
          $script:given += $answer
          Send-Answer $answer $answers[$answer] $desktop | Out-Null
        }
      }
      Test-Path "$there\over"
    }
    if (-not $whole) { Save-Screen 'new-not-over' }
  } catch {
    Note 'note' "$name's session: $_"
  } finally {
    Close-SignIn $name $desktop
    Set-Prompts 0 0
  }
  Get-ChildItem $there -Recurse -Include *.png, *.log | Copy-Item -Destination $Out
  foreach ($file in 'report.md', 'shown.txt') {
    if (Test-Path "$there\$file") {
      Add-Content -Path (Join-Path $Out $file) -Value (Get-Content "$there\$file" -Raw -Encoding UTF8) -Encoding UTF8
    }
  }
  $script:failed += @(Get-Content "$there\report.md" -ErrorAction SilentlyContinue |
      Where-Object { $_.StartsWith('- **failed**') }).Count
  Test-Held "$name went through all of it." { $whole }
}

# One whose name has a space and an accent, which this file, plain ASCII, spells
# by its number: Windows names their folder by it, where Ruddr keeps its files
# and WSL Ubuntu's disk (A508).
function Invoke-Named {
  $name = "Jos$([char] 0xE9) da Silva"
  $people[$name] = New-Person $name 'S-1-5-32-544', 'S-1-5-32-545'
  Invoke-Person $name 'Claude Code'
}

# What Windows' own wsl.exe does as the runner has it: an older Windows can
# have its old WSL on, with no package, and may not know each word of the
# install (A508). What each call returned is said, and what it wrote kept, one
# after the other until WSL's package is in.
function Invoke-OwnWsl {
  Start-Part 'own-wsl' "Windows' own wsl.exe, with no WSL in"
  $own = "$env:SystemRoot\System32\wsl.exe"
  Note 'note' "It's version $((Get-Item $own).VersionInfo.FileVersion)."
  foreach ($name in 'VirtualMachinePlatform', 'Microsoft-Windows-Subsystem-Linux') {
    Note 'note' "Windows' part ${name}: $((Get-WindowsOptionalFeature -Online -FeatureName $name).State)."
  }
  foreach ($name in 'vmcompute', 'LxssManager', 'WSLService') {
    Note 'note' "The service ${name}: $([bool] (Get-Service $name -ErrorAction SilentlyContinue))."
  }
  $calls = '--status', '--help', '--install --no-distribution', '--update', '--update --web-download'
  foreach ($call in $calls) {
    if (Test-Path $wsl) { break }
    $words = Join-Path $Out "own-wsl$($call -replace '[ -]+', '-').txt"
    # Run in a hidden window of its own, as Ruddr runs it: into a pipe it can
    # do less. What it writes there is lost, so where it put nothing in, a
    # second one writes to a file.
    $ran = Start-Process $own -ArgumentList $call -Verb RunAs -WindowStyle Hidden -PassThru
    $ended = $ran.WaitForExit(300000)
    if (-not $ended) { & cmd.exe /c "taskkill /T /F /PID $($ran.Id) >nul 2>&1" }
    $code = $ran.ExitCode
    $atOnce = Test-Path $wsl
    # WSL's package can bring its own files in after the call has ended.
    $there = $atOnce -or ($call -match 'install|update' -and (Wait-Until 60 { Test-Path $wsl }))
    Note 'note' "``wsl.exe $call`` ended by itself: $ended, with $code. WSL's own file is there at once: $atOnce, a minute later: $there, its service: $([bool] (Get-Service WSLService -ErrorAction SilentlyContinue))."
    if (-not $there) { & cmd.exe /c "`"$own`" $call > `"$words`" 2>&1" }
  }
}

function Invoke-Closed {
  Start-Part 'closed' 'Ruddr closed halfway, and opened again'
  Remove-Wsl
  Test-Held 'Its window closes as Ubuntu downloads, and the download goes on.' -As 'closed' {
    $downloads = {
      [bool](Get-CimInstance Win32_Process -Filter "Name='wsl.exe'" | Where-Object { $_.CommandLine -like '*--install Ubuntu*' })
    }
    if (-not ((Open-Anew) -and (Wait-Stop 'needs-wsl' 60) -and (Invoke-Button 'Install WSL'))) { throw 'it never began' }
    if (-not (Wait-Until 300 { & $downloads })) { throw "Ubuntu's download never began" }
    Get-Stop | Out-Null
    Get-Ruddr | ForEach-Object { $_.CloseMainWindow() } | Out-Null
    (Wait-Until 20 { -not (Get-Ruddr) }) -and (& $downloads)
  }
  $script:way = @()
  Test-Held 'Opened again, it goes on by itself, from Installing WSL to which agent you use.' -As 'again' -Needs 'closed' {
    (Open-Ruddr) -and (Wait-Stop 'which-agent' 900) -and $script:way[0] -eq 'installing'
  }
  Note 'note' "After it, $(Get-Versions)"
  Test-Held 'There is still one Ubuntu, which starts as a user with your Windows name.' -Needs 'again' { Test-OneUbuntu }
}

function Invoke-ByHand {
  Start-Part 'by-hand' 'WSL installed by hand beside it (A486)'
  Remove-Wsl
  $script:terminal = $null
  # What there is of WSL as it goes in, in marks.txt, each change as it comes,
  # and what WSL answers once its service is there: Ruddr takes WSL for here by
  # its file and its service.
  $marks = Join-Path $env:RUNNER_TEMP 'ruddr-marks.ps1'
  [System.IO.File]::WriteAllText($marks, @'
param([string] $Wsl, [string] $To)
$clock = [System.Diagnostics.Stopwatch]::StartNew()
$last = ''
while ($clock.Elapsed.TotalMinutes -lt 5) {
  $service = Get-Service WSLService -ErrorAction SilentlyContinue
  $now = "its file $(Test-Path $Wsl), its service $([bool] $service) $($service.Status)"
  if ($service) { $now += ", its list: $(@(& "$env:SystemRoot\System32\wsl.exe" --list --all --quiet)[0]) ($LASTEXITCODE)" }
  if ($now -ne $last) { Add-Content $To ('{0,6:0.0} s: {1}' -f $clock.Elapsed.TotalSeconds, $now) }
  $last = $now
  Start-Sleep -Milliseconds 200
}
'@)
  $watch = Start-Process powershell.exe -WindowStyle Hidden -PassThru `
    -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File $marks -Wsl `"$wsl`" -To $(Join-Path $Out 'marks.txt')"
  Test-Held 'As a terminal installs WSL and its Ubuntu, and for 200 s once it asks for a name, Ruddr stays at Install WSL.' -As 'by-hand' {
    if (-not ((Open-Anew) -and (Wait-Stop 'needs-wsl' 60))) { throw 'Ruddr never opened there' }
    # Windows' old WSL, where it's on, answers `wsl --install` with its help
    # alone, so there someone updates it first, as Microsoft's page says, and
    # puts Ubuntu in once WSL's own files have come.
    $types = 'wsl.exe --install'
    if (Get-Service LxssManager -ErrorAction SilentlyContinue) {
      $types = Join-Path $env:RUNNER_TEMP 'by-hand.cmd'
      [System.IO.File]::WriteAllText($types, (@(
            '@wsl.exe --update'
            ':wait'
            '@if exist "%ProgramFiles%\WSL\wsl.exe" sc.exe query WSLService > nul && goto here'
            '@ping.exe -n 3 127.0.0.1 > nul'
            '@goto wait'
            ':here'
            '@wsl.exe --install Ubuntu'
          ) -join "`r`n"))
    }
    $script:terminal = Start-Process cmd.exe -ArgumentList "/k $types" -PassThru
    $asked = Wait-Until 900 {
      Get-Stop | Out-Null
      $script:way.Count -gt 1 -or (Find-Terminal $asksName)
    }
    # WSL holds back what Ruddr asks inside until the questions are over, and
    # Ruddr waits 3 minutes on it: someone may take longer to come back to them.
    Wait-Until 200 { (Get-Stop) -ne 'needs-wsl' } | Out-Null
    Save-Moment 'ubuntu-asks'
    $asked -and $script:way.Count -eq 1 -and (Find-Shown (Get-AppWindow) 'Install WSL')
  }
  Test-Held 'Once its Ubuntu has a user, Ruddr goes on by itself to which agent you use.' -As 'theirs' -Needs 'by-hand' {
    (Send-Answers 240) -and (Wait-Stop 'which-agent' 600)
  }
  Test-Held 'There is one Ubuntu, whose settings Ruddr left as they are.' -Needs 'theirs' { Test-OneUbuntu -Yours }
  foreach ($each in $watch, $script:terminal) {
    if ($each) { & cmd.exe /c "taskkill /T /F /PID $($each.Id) >nul 2>&1" }
  }
}

function Invoke-NotOpened {
  Start-Part 'not-opened' 'An Ubuntu that nobody has opened (A486)'
  Close-Ruddr
  foreach ($distro in Get-Distros) { & $wsl --unregister $distro | Out-Null }
  if (-not (Test-Path $wsl)) {
    # On a new PC, WSL goes in first, by itself: Ubuntu's own install would
    # open it. It's started as Ruddr starts it, in a hidden window of its own:
    # with its words read from here, Windows' small wsl.exe only said that
    # there's no WSL (24 December 2026).
    $how = '--install --no-distribution'
    if (Get-Service LxssManager -ErrorAction SilentlyContinue) { $how = '--update' }
    $put = Start-Process "$env:SystemRoot\System32\wsl.exe" -ArgumentList $how `
      -Verb RunAs -WindowStyle Hidden -PassThru
    $here = Wait-Until 300 {
      $put.HasExited -and (Test-Path $wsl) -and (Get-Service WSLService -ErrorAction SilentlyContinue)
    }
    if (-not $here) {
      Save-Moment 'no-wsl'
      throw "WSL never went in: its install has ended, $($put.HasExited)"
    }
  }
  & $wsl --install Ubuntu --no-launch | Out-Host
  Test-Held 'Ruddr opens on Install WSL, and opens no window by itself.' -As 'waits' {
    $opened = (Open-Anew) -and (Wait-Stop 'needs-wsl' 60)
    Wait-Until 20 { (Get-Stop) -ne 'needs-wsl' -or (Find-Terminal $asksName) } | Out-Null
    $opened -and $script:way.Count -eq 1 -and -not (Find-Terminal $asksName)
  }
  Test-Held "Install WSL opens Ubuntu in a window of its own, on its questions, and Ruddr says it's installing." -As 'window' -Needs 'waits' {
    (Invoke-Button 'Install WSL') -and (Wait-Until 120 { Find-Terminal $asksName }) -and (Wait-Stop 'installing' 10)
  }
  Save-Moment 'ubuntu-asks'
  Test-Held 'Once they are answered, Ruddr goes on by itself to which agent you use.' -As 'answered' -Needs 'window' {
    $answered = Send-Answers 240
    # WSL's own mark, by which Ruddr knows that they were: 1 until then.
    $mark = Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' | Get-ItemProperty |
      Where-Object { $_.DistributionName -eq 'Ubuntu' }
    Note 'note' "Once they are answered, with Ubuntu's window open still, its RunOOBE is '$($mark.RunOOBE)'."
    $answered -and (Wait-Stop 'which-agent' 600)
  }
  Test-Held 'There is one Ubuntu, whose settings Ruddr left as they are.' -Needs 'answered' { Test-OneUbuntu -Yours }
}

function Invoke-Refused {
  Start-Part 'refused' 'A PC whose rules refuse it'
  Remove-Wsl
  # A rule as a company's: Windows runs no wsl.exe, whoever asks.
  $rules = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Safer\CodeIdentifiers'
  $rule = "$rules\0\Paths\{7f0c1f1e-5d0b-4c1e-9a53-3f5f6c0b7a11}"
  New-Item $rule -Force | Out-Null
  Set-ItemProperty $rules DefaultLevel 0x40000 -Type DWord
  Set-ItemProperty $rules TransparentEnabled 1 -Type DWord
  Set-ItemProperty $rules PolicyScope 0 -Type DWord
  Set-ItemProperty $rules ExecutableTypes @('EXE') -Type MultiString
  Set-ItemProperty $rule ItemData "$env:SystemRoot\System32\wsl.exe" -Type String
  Set-ItemProperty $rule SaferFlags 0 -Type DWord
  Set-Prompts 5 0
  try {
    $came = (Open-Anew) -and (Wait-Stop 'needs-wsl' 60) -and (Invoke-Button 'Install WSL') -and (Wait-Stop 'not-allowed' 30)
  } catch { $came = $false }
  if ($came) {
    Note 'held' "Ruddr says that this PC's rules don't allow it."
  } else {
    Save-Moment 'windows-asks'
    Note 'not shown' "Ruddr saying that this PC's rules don't allow it: Windows didn't refuse by the rule this look set."
  }
  & $end
  Remove-Item $rules -Recurse -Force
  Set-Prompts 0 0
}

function Invoke-Restart {
  $features = @('VirtualMachinePlatform')
  if ([System.Environment]::OSVersion.Version.Build -lt 22000) {
    # Windows' old WSL, on, whose machine never was: its update brings WSL in,
    # and WSL's own install then turns that part on.
    Invoke-Due 'restart-old' "A PC whose old WSL has no part for WSL's machine" $features
    # Before Windows 11, WSL needs its own part of Windows too. Turned off, the
    # old WSL's service is still there until the restart, and does nothing.
    $features += 'Microsoft-Windows-Subsystem-Linux'
  }
  Invoke-Due 'restart' 'A PC that waits for a restart' $features
  Note 'not shown' 'The restart itself, and Ruddr opening again after it: a runner that restarts is gone.'
}

# A PC with the parts of Windows $off turned off: Install WSL ends at Restart
# your PC, before a restart that never comes here.
function Invoke-Due([string] $name, [string] $says, [string[]] $off) {
  Start-Part $name $says
  Remove-Wsl
  foreach ($feature in $off) {
    & dism.exe /Online /Disable-Feature "/FeatureName:$feature" /NoRestart /Quiet
  }
  Note 'note' (Get-Parts)
  Test-Held 'With a part of Windows to finish, Ruddr says Restart your PC, with Restart.' -As $name {
    (Open-Anew) -and (Wait-Stop 'needs-wsl' 60) -and (Invoke-Button 'Install WSL') -and
    (Wait-Stop 'restart' 600) -and (Get-Shown (Get-AppWindow) | Where-Object { $_.Name -eq 'Restart' })
  }
  Note 'note' (Get-Parts)
  if (-not $script:done[$name] -and -not (Test-Path $wsl)) {
    # What Windows' own wsl.exe says there, which its hidden window kept.
    & cmd.exe /c "`"$env:SystemRoot\System32\wsl.exe`" --update > `"$(Join-Path $Out "$name-update.txt")`" 2>&1"
  }
  $script:way = @()
  Test-Held 'Closed and opened again before it, Ruddr still says so.' -Needs $name {
    Close-Ruddr
    (Open-Ruddr) -and (Wait-Stop 'restart' 60)
  }
}

# The parts of Windows WSL stands on, as Windows has them now, and its own mark
# that a restart is due.
function Get-Parts {
  $said = foreach ($feature in 'VirtualMachinePlatform', 'Microsoft-Windows-Subsystem-Linux') {
    "${feature}: $((Get-WindowsOptionalFeature -Online -FeatureName $feature).State)"
  }
  $said += foreach ($service in 'vmcompute', 'LxssManager', 'WSLService') {
    "the service ${service}: $(Test-Path "HKLM:\SYSTEM\CurrentControlSet\Services\$service")"
  }
  $due = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
  "$($said -join ', '); a restart due by Windows' mark: $(Test-Path $due), by WSL's: $(Test-Path "$lxss\InstallStatus")."
}

$goes = $Parts -split ' '
if ($goes -contains 'own-wsl') { Invoke-OwnWsl }
Remove-Wsl
switch -Exact ($goes) {
  'own-wsl' { continue }
  'arm' { Invoke-Arm }
  'new' { Invoke-Person 'harbor' }
  'named' { Invoke-Named }
  'closed' { Invoke-Closed }
  'by-hand' { Invoke-ByHand }
  'not-opened' { Invoke-NotOpened }
  'refused' { Invoke-Refused }
  'restart' { Invoke-Restart }
  default { Note 'failed' "It knows no part '$_'."; $script:failed++ }
}

Start-Part 'who' 'Who called Windows'' small wsl.exe'
Test-Who

Close-Ruddr
Get-AppxPackage -Name $identity | Remove-AppxPackage
Remove-Trust $public
if ($script:failed -gt 0) { exit 1 }
exit 0
