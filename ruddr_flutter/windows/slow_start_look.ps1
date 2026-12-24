# The app's own start at a sign-in, over an Ubuntu that takes 60 s more to
# reach its server than WSL's starts do, as on a PC just turned on (A481).
# restart_look.ps1 reads it into its own, for slow_start_look.sh, with the
# built app's folder in $App. In turn: how Start the WSL's command says that
# WSL runs; a sign-in that starts WSL as the app did before, by a wsl.exe
# that ends at once; the app's entry in Startup apps, until its server has
# been up for minutes; WSL ended by its owner after that; and someone who has
# no such Ubuntu, whose start ends at once each time.
Copy-Item $App "$work\ruddr" -Recurse
Install-Ubuntu
Set-Holding $true
Invoke-Step 'slow' "Ubuntu's next starts take 60 s more to reach any service." '& $wsl -d Ubuntu -u root --cd $PWD --exec bash ./restart_look_ubuntu.sh slow' -As harbor
Invoke-Step 'says-it-runs' "Start the WSL's command, with a stay of 5 s: when its first words come, and when it ends." @'
& $wsl -d Ubuntu --exec /bin/sh -c 'echo ruddr-wsl-runs; exec sleep 5' | ForEach-Object { "$(Get-Date -Format HH:mm:ss) $_" }
"$(Get-Date -Format HH:mm:ss) it ended with $LASTEXITCODE"
'@ -As harbor

# What the start at sign-in of $name's left in the app's folder.
function Add-Said([string] $name) {
  Add-Report "`nWhat ${name}'s start says it did:"
  Add-Words (Read-Words "$($people[$name].Variables.LOCALAPPDATA)\ruddr\sign-in-start.log")
}

# Runs $program as $name with $arguments, and goes on.
function Start-As([string] $name, [string] $program, [string] $arguments) {
  return Start-With @{
    FilePath         = $program
    ArgumentList     = $arguments
    WorkingDirectory = $work
    WindowStyle      = 'Hidden'
    PassThru         = $true
    Credential       = $people[$name].Credential
    LoadUserProfile  = $true
  } $people[$name].Variables
}

$exe = "$work\ruddr\ruddr.exe"
$none = $null
Invoke-Part 'start with no Ubuntu' {
  $script:none = Start-As 'tide' $exe '--sign-in-start --distro Ubuntu'
}

Set-NextSignIn 'before' '& $wsl -d Ubuntu --exec /bin/true'
Invoke-Look 'before' 'harbor signs in, and WSL is started by a `wsl.exe` that ends at once, as the app did before.' {
  Reset-Linux
  Invoke-SignIn 'before' { Watch-Linux 120 } 5
}

$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
Set-NextSignIn 'app' "Say `"its entry: `$((Get-ItemProperty '$run').Ruddr)`""
Invoke-Step 'entry' "The app's entry in Startup apps, as it writes it for Ubuntu." @"
if (-not (Test-Path '$run')) { New-Item '$run' | Out-Null }
Set-ItemProperty '$run' Ruddr '"$exe" --sign-in-start --distro Ubuntu'
`$global:LASTEXITCODE = 0
"@ -As harbor
Invoke-Look 'app' "harbor signs in, and the app's entry runs: it waits 3 minutes, then starts WSL. After 10 minutes harbor ends WSL." {
  Reset-Linux
  Invoke-SignIn 'app' {
    Watch-Linux 600
    Add-Said 'harbor'
    Add-Inside
    Add-Report "`nharbor runs ``wsl --shutdown``:"
    (Start-As 'harbor' "$env:SystemRoot\System32\wsl.exe" '--shutdown').WaitForExit(60000) | Out-Null
    Watch-Linux 100
    Add-Said 'harbor'
  } 5
}
Invoke-Look 'no-ubuntu' 'tide, who has no Ubuntu, and whose same start ran meanwhile.' {
  $over = Wait-Until ([math]::Max(1, [math]::Min(300, (Get-SecondsLeft)))) { $script:none.HasExited }
  Add-Report "`nIt is over: $over."
  Add-Said 'tide'
}
Add-Report "`nAll of it took $([math]::Round(((Get-Date) - $started).TotalMinutes)) minutes."
