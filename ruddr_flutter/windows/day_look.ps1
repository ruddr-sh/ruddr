# Goes through $Parts of a day with Ruddr on a GitHub runner, for day_look.sh,
# which has the packages and says what it draws. A run whose every check held
# ends with 0.
#
# Each part but `looks` starts as a new PC does, by Install WSL, and puts a
# stand-in for Claude Code in the Ubuntu that brings (tool/ci/day_agent.py). The
# scale of a screen is a person's own, from their sign-in on: `looks` signs
# harbor in over Remote Desktop at each, and this file, run there with $Scale,
# draws it. A runner has one screen: `screens` signs harbor in from WSL, by
# FreeRDP, on two that are Linux's alone, and this file, run there with
# $Screens, goes through them.
param(
  [Parameter(Mandatory = $true)] [string] $Out,
  [Parameter(Mandatory = $true)] [string] $Packages,
  [string] $Parts = '',
  [int] $Scale = 0,
  [switch] $Screens
)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
  Write-Host "day_look.ps1: it runs on GitHub's own runner alone"
  exit 64
}
$env:WSL_UTF8 = '1'

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

// The screens, their sizes and their scales, and a window's place on them.
public static class Desk {
  [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
  [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr window);
  [DllImport("user32.dll")] public static extern uint GetDpiForSystem();

  // Reads and draws the screen by its own pixels, whatever its scale.
  public static void SeePixels() { SetThreadDpiAwarenessContext((IntPtr)(-4)); }

  // DEVMODEW, with a display's own fields.
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
  struct Mode {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Device;
    public ushort SpecVersion, DriverVersion, Size, DriverExtra;
    public uint Fields;
    public int X, Y;
    public uint Orientation, FixedOutput;
    public short Color, Duplex, YResolution, TTOption, Collate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Form;
    public ushort LogPixels;
    public uint Bits, Width, Height, Flags, Frequency;
    public uint IcmMethod, IcmIntent, MediaType, DitherType, Reserved1, Reserved2, PanningWidth, PanningHeight;
  }

  [DllImport("user32.dll", CharSet = CharSet.Unicode)]
  static extern bool EnumDisplaySettingsW(string device, int number, ref Mode mode);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)]
  static extern int ChangeDisplaySettingsW(ref Mode mode, uint flags);

  public static List<string> Sizes() {
    var sizes = new List<string>();
    var mode = new Mode();
    mode.Size = (ushort)Marshal.SizeOf(typeof(Mode));
    for (var at = 0; EnumDisplaySettingsW(null, at, ref mode); at++) {
      var size = mode.Width + "x" + mode.Height;
      if (!sizes.Contains(size)) sizes.Add(size);
    }
    return sizes;
  }

  // What Windows says of the main screen at $width by $height: 0 for done.
  public static int Resize(uint width, uint height) {
    var mode = new Mode();
    mode.Size = (ushort)Marshal.SizeOf(typeof(Mode));
    for (var at = 0; EnumDisplaySettingsW(null, at, ref mode); at++) {
      if (mode.Width == width && mode.Height == height && mode.Bits == 32) return ChangeDisplaySettingsW(ref mode, 0);
    }
    return -100;
  }

  [DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint flags, out uint paths, out uint modes);
  [DllImport("user32.dll")] static extern int QueryDisplayConfig(uint flags, ref uint paths, byte[] path, ref uint modes, byte[] mode, IntPtr topology);
  [DllImport("user32.dll")] static extern int DisplayConfigGetDeviceInfo(byte[] packet);
  [DllImport("user32.dll")] static extern int DisplayConfigSetDeviceInfo(byte[] packet);
  static readonly int[] scales = { 100, 125, 150, 175, 200, 225, 250, 300, 350, 400, 450, 500 };

  // A packet of Settings' own Scale, $type -3 to read it and -4 to set it, of
  // the first screen: its header, then what it holds.
  static byte[] Packet(int type, int size) {
    uint paths, modes;
    if (GetDisplayConfigBufferSizes(2, out paths, out modes) != 0 || paths == 0) return null;
    var path = new byte[paths * 72];
    var mode = new byte[modes * 64];
    if (QueryDisplayConfig(2, ref paths, path, ref modes, mode, IntPtr.Zero) != 0) return null;
    var packet = new byte[size];
    BitConverter.GetBytes(type).CopyTo(packet, 0);
    BitConverter.GetBytes(size).CopyTo(packet, 4);
    Array.Copy(path, 0, packet, 8, 12);
    return packet;
  }

  // The scales Settings offers for the first screen, the one it has last.
  public static List<int> Scales() {
    var offered = new List<int>();
    var packet = Packet(-3, 32);
    if (packet == null || DisplayConfigGetDeviceInfo(packet) != 0) return offered;
    int least = BitConverter.ToInt32(packet, 20), now = BitConverter.ToInt32(packet, 24), most = BitConverter.ToInt32(packet, 28);
    for (var at = 0; at <= most - least && at < scales.Length; at++) offered.Add(scales[at]);
    offered.Add(scales[Math.Min(scales.Length - 1, Math.Max(0, now - least))]);
    return offered;
  }

  // Sets the first screen's scale, as Settings does: 0 for done.
  public static int Rescale(int percent) {
    var read = Packet(-3, 32);
    if (read == null || DisplayConfigGetDeviceInfo(read) != 0) return -100;
    var packet = Packet(-4, 24);
    BitConverter.GetBytes(Array.IndexOf(scales, percent) + BitConverter.ToInt32(read, 20)).CopyTo(packet, 20);
    return DisplayConfigSetDeviceInfo(packet);
  }

  [StructLayout(LayoutKind.Sequential)] public struct Place { public int Left, Top, Right, Bottom; }
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr window, out Place place);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr window, int x, int y, int width, int height, bool draw);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr window, int how);
  [StructLayout(LayoutKind.Sequential)] struct Gui {
    public int Size, Flags;
    public IntPtr Active, Focus, Capture, MenuOwner, MoveSize, Caret;
    public int Left, Top, Right, Bottom;
  }
  [DllImport("user32.dll")] static extern bool GetGUIThreadInfo(uint thread, ref Gui info);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);
  [DllImport("user32.dll")] static extern IntPtr GetLastActivePopup(IntPtr window);
  [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr window, uint which);

  static string NameOf(IntPtr window) {
    if (window == IntPtr.Zero) return "none";
    var name = new System.Text.StringBuilder(200);
    GetClassNameW(window, name, 200);
    return name + " " + window.ToString("X");
  }

  // Which window the thread of $window holds active, and which has its keys,
  // in front or not; and the one Windows would bring back for it.
  public static string ThreadOf(IntPtr window) {
    uint process;
    var info = new Gui();
    info.Size = Marshal.SizeOf(typeof(Gui));
    if (!GetGUIThreadInfo(GetWindowThreadProcessId(window, out process), ref info)) return "not read";
    return "active " + NameOf(info.Active) + ", keys " + NameOf(info.Focus) + ", last popup " + NameOf(GetLastActivePopup(window));
  }

  // Each window of the program of $window that stands on its own.
  public static List<string> WindowsOf(IntPtr window) {
    uint mine;
    GetWindowThreadProcessId(window, out mine);
    var all = new List<string>();
    var each = IntPtr.Zero;
    while ((each = FindWindowExW(IntPtr.Zero, each, null, null)) != IntPtr.Zero) {
      uint its;
      GetWindowThreadProcessId(each, out its);
      if (its == mine) all.Add(NameOf(each) + (IsWindowVisible(each) ? " shown" : " hidden") + ", owner " + NameOf(GetWindow(each, 4)));
    }
    return all;
  }

  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr window);
  [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr window);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr window, StringBuilder text, int most);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, out int process);

  public static string PlaceOf(IntPtr window) {
    Place place;
    GetWindowRect(window, out place);
    var how = IsIconic(window) ? ", minimized" : IsZoomed(window) ? ", maximized" : "";
    return string.Format("{0},{1} {2}x{3}{4}", place.Left, place.Top, place.Right - place.Left, place.Bottom - place.Top, how);
  }

  public static string TitleOf(IntPtr window) {
    var text = new StringBuilder(400);
    GetWindowTextW(window, text, text.Capacity);
    return text.ToString();
  }

  public static int ProcessOf(IntPtr window) {
    int process;
    GetWindowThreadProcessId(window, out process);
    return process;
  }

  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowExW(IntPtr parent, IntPtr after, string kind, string title);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
  [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr window, uint message, IntPtr first, IntPtr second);
  [DllImport("ntdll.dll")] public static extern int NtSuspendProcess(IntPtr process);
  [DllImport("ntdll.dll")] public static extern int NtResumeProcess(IntPtr process);

  // Every window of Ruddr's, shown or not, by its handle.
  public static List<IntPtr> Ruddrs() {
    var all = new List<IntPtr>();
    var window = IntPtr.Zero;
    while ((window = FindWindowExW(IntPtr.Zero, window, "FLUTTER_RUNNER_WIN32_WINDOW", null)) != IntPtr.Zero) all.Add(window);
    return all;
  }

  delegate bool Sees(IntPtr window, IntPtr more);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr parent, Sees sees, IntPtr more);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr window, StringBuilder name, int most);

  public static string KindOf(IntPtr window) {
    var name = new StringBuilder(256);
    GetClassNameW(window, name, name.Capacity);
    return name.ToString();
  }

  // The windows of the class $kind inside $parent, however deep.
  public static List<IntPtr> Inside(IntPtr parent, string kind) {
    var all = new List<IntPtr>();
    EnumChildWindows(parent, (window, more) => {
      if (KindOf(window) == kind && IsWindowVisible(window)) all.Add(window);
      return true;
    }, IntPtr.Zero);
    return all;
  }

  // The place of $window: its left, its top, its width and its height.
  public static int[] BoxOf(IntPtr window) {
    Place place;
    GetWindowRect(window, out place);
    return new[] { place.Left, place.Top, place.Right - place.Left, place.Bottom - place.Top };
  }

  // What runs of Ruddr and the windows it has, read every 10 ms from Watch on
  // until Seen, which gives each change, with when it came.
  static volatile bool watching;
  static List<string> seen;
  [DllImport("user32.dll", SetLastError = true)] static extern IntPtr SendMessageTimeoutW(
      IntPtr window, uint message, IntPtr first, IntPtr second, uint how, uint most, out IntPtr answer);

  // Asks $window what Windows asks as you sign out, WM_QUERYENDSESSION and
  // then WM_ENDSESSION, and says how long its answers took.
  public static string SignsOut(IntPtr window) {
    IntPtr answer;
    var signs = new IntPtr(unchecked((int)0x80000000));
    var from = System.Diagnostics.Stopwatch.StartNew();
    if (SendMessageTimeoutW(window, 0x11, IntPtr.Zero, signs, 0x0002, 5000, out answer) == IntPtr.Zero) return "It never answered whether you may sign out.";
    var may = answer != IntPtr.Zero;
    if (SendMessageTimeoutW(window, 0x16, new IntPtr(1), signs, 0x0002, 5000, out answer) == IntPtr.Zero) return "It never answered that you sign out.";
    return "It answered both, in " + from.ElapsedMilliseconds + " ms, and that you may: " + may + ".";
  }
  static System.Threading.Thread watcher;
  public static void Watch() {
    seen = new List<string>();
    watching = true;
    var from = System.Diagnostics.Stopwatch.StartNew();
    watcher = new System.Threading.Thread(() => {
      var last = "";
      while (watching) {
        var runs = new List<string>();
        foreach (var each in System.Diagnostics.Process.GetProcessesByName("ruddr")) runs.Add(each.Id.ToString());
        var windows = new List<string>();
        foreach (var each in Ruddrs()) windows.Add(ProcessOf(each) + (IsWindowVisible(each) ? "" : " hidden"));
        runs.Sort();
        windows.Sort();
        var now = runs.Count + " run (" + string.Join(", ", runs) + "), windows of " + (windows.Count == 0 ? "none" : string.Join(", ", windows));
        if (now != last) seen.Add(from.ElapsedMilliseconds + " ms: " + now);
        last = now;
        System.Threading.Thread.Sleep(10);
      }
    });
    watcher.Start();
  }
  public static List<string> Seen() {
    watching = false;
    watcher.Join();
    return seen;
  }

  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(uint does, int x, int y, uint data, UIntPtr extra);

  // The mouse's own steps: down, moved to a place as a hand moves it, and up.
  public static void Down(int x, int y) {
    SetCursorPos(x, y);
    System.Threading.Thread.Sleep(200);
    mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
  }
  public static void Glide(int fromX, int fromY, int x, int y) {
    for (var step = 1; step <= 30; step++) {
      SetCursorPos(fromX + (x - fromX) * step / 30, fromY + (y - fromY) * step / 30);
      mouse_event(0x0001, 1, 0, 0, UIntPtr.Zero);
      System.Threading.Thread.Sleep(20);
    }
  }
  public static void Up() { mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero); }
  public static void RightClick(int x, int y) {
    SetCursorPos(x, y);
    mouse_event(0x0008, 0, 0, 0, UIntPtr.Zero);
    mouse_event(0x0010, 0, 0, 0, UIntPtr.Zero);
  }
  public static void Hover(int x, int y) {
    SetCursorPos(x, y);
    mouse_event(0x0001, 1, 0, 0, UIntPtr.Zero);
  }
}
'@
[Desk]::SeePixels()

$goes = @($Parts -split ' ' | Where-Object { $_ })
# A person is made, and signs in, for these two alone.
. (Join-Path $PSScriptRoot $(if ($goes | Where-Object { 'looks', 'screens' -contains $_ }) { 'look_steps.ps1' } else { 'look.ps1' }))
# The functions of the looks before it, read from their files, which would
# run whole otherwise.
foreach ($file in 'first_look.ps1', 'package_look.ps1') {
  $path = Join-Path $PSScriptRoot $file
  if (-not (Test-Path $path)) { continue }
  $read = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref] $null, [ref] $null)
  foreach ($each in $read.EndBlock.Statements) {
    if ($each -is [System.Management.Automation.Language.FunctionDefinitionAst]) {
      . ([scriptblock]::Create($each.Extent.Text))
    }
  }
}
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null

$wsl = Join-Path $env:ProgramFiles 'WSL\wsl.exe'
$lxss = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss'
$newer = Join-Path $Packages 'Ruddr.msix'
$older = Join-Path $Packages 'Older.msix'
$package = $newer
$script:clicks = 0
$script:part = 'day'
$script:way = @()
$script:over = @()
$script:drawn = 0
$stops = [ordered] @{
  'Ruddr needs WSL'         = 'needs-wsl'
  'Installing WSL'          = 'installing'
  'Restart your PC'         = 'restart'
  "This PC can't run WSL"   = 'cannot-run-it'
  'Setting up Ruddr'        = 'setting-up'
  'Which agent do you use?' = 'which-agent'
  'Sign in to'              = 'sign-in'
}

# Has .NET read the screens again: it keeps those it saw first, whatever has
# changed since, in a program with no window of its own.
function Reset-Screens {
  $flags = [System.Reflection.BindingFlags] 'NonPublic, Static'
  foreach ($name in 'screens', 's_screens') {
    $field = [System.Windows.Forms.Screen].GetField($name, $flags)
    if ($field) { $field.SetValue($null, $null) }
  }
}

# The app's window, by its handle; none with none.
function Get-Handle {
  $app = Get-Ruddr | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if ($app) { $app.MainWindowHandle } else { [IntPtr]::Zero }
}

# Whether the app's window comes to say $words within $seconds, and how long
# it took, in $script:took.
function Wait-Shown([string] $words, [int] $seconds) {
  $watch = [System.Diagnostics.Stopwatch]::StartNew()
  $came = Wait-Until $seconds { Find-Shown (Get-AppWindow) $words }
  $script:took = [int] $watch.Elapsed.TotalSeconds
  return $came
}

# Draws the step $what, whether or not it held.
function Save-Step([string] $what) {
  try { Save-Moment $what } catch { Write-Host "  no picture of ${what}: $_" }
}

# Writes $value beside the report, as $name.
function Save-Text([string] $name, $value) {
  Add-Content -Path (Join-Path $Out $name) -Value ($value | Out-String -Width 400) -Encoding UTF8
}

# One line of the report from each line $says gives, or why it gave none.
function Note-Each([string] $what, [scriptblock] $says) {
  try { $said = @(& $says) -join '; ' } catch { $said = "couldn't be read: $_" }
  if (-not $said) { $said = 'none' }
  Note 'note' "${what}: $said."
}

# The path of Windows' $path as WSL has it.
function ConvertTo-Linux([string] $path) {
  '/mnt/' + $path.Substring(0, 1).ToLower() + $path.Substring(2).Replace('\', '/')
}

# What the shell's line $line says in Ubuntu, as you, with your services.
function Get-Yours([string] $line) {
  Get-Inside ('PATH=$HOME/.local/bin:$PATH; XDG_RUNTIME_DIR=/run/user/$(id -u); export PATH XDG_RUNTIME_DIR; ' + $line)
}

# Types $keys, as SendKeys writes them, into what has the focus.
function Send-Typed([string] $keys) { [System.Windows.Forms.SendKeys]::SendWait($keys) }

# Puts $text on the clipboard, tried again while another program holds it.
function Set-Clip([string] $text) {
  Wait-Until 10 { try { [System.Windows.Forms.Clipboard]::SetText($text); $true } catch { $false } } | Out-Null
}
function Get-Clip {
  try { [System.Windows.Forms.Clipboard]::GetText() } catch { Stop-Unread "the clipboard: $_" }
}

# The message box, whose name for a screen reader is what's in it: the line
# over its own clip, Attach an image, the lowest on the screen.
function Find-Box {
  $clip = Get-Shown (Get-AppWindow) | Where-Object { $_.Name -eq 'Attach an image' } |
    Sort-Object { $_.Box.Y } | Select-Object -Last 1
  if (-not $clip) { return }
  $by = $clip.Box.Width / 26
  [pscustomobject] @{ Box = New-Object System.Windows.Rect $clip.Box.X, ($clip.Box.Y - 30 * $by), (300 * $by), (22 * $by) }
}
function Enter-Box {
  $box = Find-Box
  if (-not $box) { throw 'no message box is there' }
  Invoke-Click $box
  Start-Sleep -Milliseconds 500
}

# How Ruddr's window stands: minimized or not, in front or not, and where.
function Get-Stand {
  $handle = Get-Handle
  $front = [Hand]::GetForegroundWindow() -eq $handle
  "minimized $([Desk]::IsIconic($handle)), in front $front, at $([Desk]::PlaceOf($handle)), its thread: $([Desk]::ThreadOf($handle))"
}

# Ruddr's window back from the taskbar by Windows itself, for what comes next.
function Restore-Window {
  if ([Desk]::IsIconic((Get-Handle))) {
    [Desk]::ShowWindow((Get-Handle), 9) | Out-Null
    Start-Sleep -Seconds 1
  }
}

# Whether Ruddr's window is back: on the screen, in front, and what you type
# goes to it.
function Test-Back {
  $handle = Get-Handle
  (-not [Desk]::IsIconic($handle)) -and [Hand]::GetForegroundWindow() -eq $handle -and
    [Desk]::ThreadOf($handle) -like '*keys FLUTTERVIEW*'
}

# Clicks Ruddr's button in the taskbar, and says how its window stands at
# once, and until 6 s after: whether it's back.
function Invoke-TaskbarButton([string] $when) {
  $button = Get-ShownIn 'Shell_TrayWnd' | Where-Object { $_.Name -like '*Ruddr*' } |
    Sort-Object Area | Select-Object -First 1
  if (-not $button) {
    if (-not $script:taskbarSaid) {
      $script:taskbarSaid = $true
      Save-Text 'taskbar.txt' (Get-ShownIn 'Shell_TrayWnd' | ForEach-Object { "$([int] $_.Box.X),$([int] $_.Box.Y) $([int] $_.Box.Width)x$([int] $_.Box.Height) $($_.Name)" })
    }
    throw 'no button of its was found'
  }
  $before = Get-Stand
  Invoke-Click $button
  $stands = foreach ($wait in 0.3, 0.7, 2, 3) { Start-Sleep -Milliseconds (1000 * $wait); Get-Stand }
  Note 'note' "${when}: '$($button.Name)' clicked at $([int] $button.Box.X),$([int] $button.Box.Y) $([int] $button.Box.Width)x$([int] $button.Box.Height). Before: $before. Then, over 6 s: $($stands -join ' | ')."
  Test-Back
}

# Clicks what's named $name, whole, the smallest of that name, or the
# -Largest, whether or not one comes in 10 s.
function Invoke-Named([string] $name, [switch] $Largest) {
  $script:named = $null
  $there = Wait-Until 10 {
    $script:named = Get-Shown (Get-AppWindow) | Where-Object { $_.Name.Trim() -eq $name } |
      Sort-Object Area -Descending:$Largest | Select-Object -First 1
    $script:named
  }
  if ($there) { Invoke-Click $script:named }
  return $there
}

# Clicks the window's own button $which by its place at its top right: it has
# no name for a screen reader (A531).
function Invoke-Bar([string] $which) {
  $app = Get-AppWindow
  if (-not $app) { return $false }
  $view = $app.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
    (New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ClassNameProperty, 'FLUTTERVIEW')))
  $box = $view.Current.BoundingRectangle
  $by = [Desk]::GetDpiForWindow((Get-Handle)) / 96
  $from = @{ Close = 23; Maximize = 69; Minimize = 115 }[$which]
  [Hand]::Click([int] ($box.Right - $from * $by), [int] ($box.Y + 16 * $by))
  return $true
}

# Sends what the box holds, by Ctrl+Enter, and whether $answer comes within
# $seconds.
function Send-Box([string] $answer, [int] $seconds) {
  [Hand]::Press(0x11, 0x0D)
  return Wait-Shown $answer $seconds
}

# Writes $words in the box and sends them.
function Send-Words([string] $words, [string] $answer, [int] $seconds) {
  Enter-Box
  Send-Typed $words
  Start-Sleep -Milliseconds 500
  return Send-Box $answer $seconds
}

# Windows' own dialog Attach an image opens, a window of Ruddr's own; none
# while none is open.
function Get-Dialog {
  foreach ($handle in [Hand]::ShownWindows()) {
    try {
      $window = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
      if ($window.Current.ClassName -eq '#32770' -and $window.Current.Name -eq 'Attach an image') { return $window }
    } catch { continue }
  }
}

# Presses Ctrl+V, and waits for what it brings.
function Send-Paste { [Hand]::Press(0x11, 0x56); Start-Sleep -Seconds 2 }

# Empties the box: all of it chosen, and gone.
function Clear-Box { Enter-Box; [Hand]::Press(0x11, 0x41); [Hand]::Press(0x08); Start-Sleep -Seconds 1 }

# What this machine is, before anything runs on it.
function Save-Machine {
  Note-Each 'Its screens' { [System.Windows.Forms.Screen]::AllScreens | ForEach-Object { "$($_.DeviceName) $($_.Bounds.Width)x$($_.Bounds.Height)" } }
  Note-Each 'The sizes its screen takes' { [Desk]::Sizes() }
  Note-Each 'Made 1920x1080, where 0 is done' { [Desk]::Resize(1920, 1080) }
  Start-Sleep -Seconds 2
  Reset-Screens
  Note-Each 'Its screen then' { $now = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; "$($now.Width)x$($now.Height)" }
  Note-Each 'The scales Settings offers there, the last the one it has' { [Desk]::Scales() }
  Note-Each 'What it can sleep by' { (& powercfg.exe /a) | Where-Object { $_.Trim() } | ForEach-Object { $_.Trim() } }
  Note-Each 'Fonts beyond Windows'' own, of the code and the emoji' {
    $all = (New-Object System.Drawing.Text.InstalledFontCollection).Families | ForEach-Object { $_.Name }
    "$($all.Count) in all"
    $all | Where-Object { $_ -match 'Emoji|Cascadia|Consolas|JetBrains|Geist|Fira|Symbol' }
  }
}

# Begins a day: a PC with no WSL, Ruddr's own way to it, and an agent signed
# in, on to a new chat.
function Start-Day([string] $name, [string] $says) {
  Start-Part $name $says
  Save-Machine
  Test-Held 'From a PC with no WSL, Install WSL alone brings Ruddr to which agent you use.' -As 'set up' {
    Remove-Wsl
    (Open-Anew) -and (Wait-Stop 'needs-wsl' 60) -and (Invoke-Button 'Install WSL') -and (Wait-Stop 'which-agent' 900)
  }
  foreach ($time in 1, 2, 3) {
    if ($script:done['set up'] -or -not (Find-Shown (Get-AppWindow) 'Try again')) { break }
    Note-Each "What Windows' own installer says then, run by itself" {
      $said = & cmd.exe /c "`"$env:SystemRoot\System32\wsl.exe`" --install --no-distribution 2>&1"
      "$(($said -replace "`0", '' | Where-Object { $_.Trim() }) -join ' / ') ($LASTEXITCODE)"
    }
    Start-Sleep -Seconds 20
    Test-Held "Try again, time $time, brings Ruddr to which agent you use." -As 'set up' {
      (Invoke-Named 'Try again') -and (Wait-Until 10 { -not (Find-Shown (Get-AppWindow) "couldn't be") }) -and (Wait-Stop 'which-agent' 600)
    }
  }
  Note-Each 'Its build' { Get-Content (Join-Path $installed.InstallLocation 'ruddr.build') }
  Test-Held 'With an agent there, signed in, it goes on to a new chat by itself.' -As 'day' -Needs 'set up' {
    $from = ConvertTo-Linux (Resolve-Path (Join-Path $PSScriptRoot '..\..\tool\ci\day_agent.py')).ProviderPath
    Get-Yours "mkdir -p ~/.local/bin && cp '$from' ~/.local/bin/claude && chmod +x ~/.local/bin/claude" | Out-Null
    Note-Each 'The stand-in answers' { Get-Yours 'claude --version' }
    # The server looks for your agents as it starts. Ruddr stays open: it's
    # from the stop it shows that it goes on to a new chat.
    Get-Yours 'systemctl --user restart ruddr-server.service' | Out-Null
    (Wait-Server 120) -and (Wait-Until 90 { Find-Box })
  }
  Save-Step 'new-chat'
  if ($script:done['set up'] -and -not $script:done['day']) {
    Test-Held 'New chat opens one, where Ruddr did not by itself.' -As 'day' {
      (Invoke-Named 'New chat') -and (Wait-Until 20 { Find-Box })
    }
    Save-Step 'new-chat-by-hand'
  }
}

# Keeps what reached the stand-in, and what the server said.
function Save-Day {
  Save-Text 'agent.log' (Get-Yours 'cat ~/day-look-agent.log')
  Save-Text 'server.log' (Get-Yours 'journalctl --user -u ruddr-server.service --no-pager -o short -n 400')
}

# The folder of the pictures to paste, attach and drop, whose name has a space
# and an accent.
function New-Folder {
  $script:folder = Join-Path $env:USERPROFILE "Pictures\Harbor caf$([char] 0xE9)"
  New-Item -ItemType Directory -Force $folder | Out-Null
}

# A picture $wide by 200, which tells it from the others, kept there as
# <name>.png too.
function New-Picture([string] $name, [int] $wide) {
  $picture = New-Object System.Drawing.Bitmap $wide, 200
  $graphics = [System.Drawing.Graphics]::FromImage($picture)
  $graphics.Clear([System.Drawing.Color]::SteelBlue)
  $graphics.DrawString($name, (New-Object System.Drawing.Font 'Segoe UI', 40), [System.Drawing.Brushes]::White, 20, 60)
  $graphics.Dispose()
  $picture.Save("$folder\$name.png", [System.Drawing.Imaging.ImageFormat]::Png)
  return $picture
}

# Pastes what the clipboard has into an empty box, draws it, and sends it with
# $words: what the agent says reached it, $reached, is what tells.
function Test-Paste([string] $line, [string] $called, [string] $words, [string] $reached) {
  Test-Held $line -Needs 'day' {
    Enter-Box
    Send-Paste
    Save-Step "$called-in-the-box"
    Send-Typed $words
    $came = Send-Box $reached 40
    Save-Step "$called-answered"
    $came
  }
  if (Find-Box) { Clear-Box }
}

function Invoke-Messages {
  Start-Day 'messages' 'A day of messages'
  New-Folder

  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello from windows' 'This reached me, 18 characters' 60
  }
  Note 'note' "It took $($script:took) s."
  Save-Step 'first-answer'

  Test-Held 'An Allow? comes in the chat, and your Allow lets the agent go on.' -Needs 'answers' {
    $asked = Send-Words 'ask me first' 'Allow?' 30
    Save-Step 'asks'
    $asked -and (Invoke-Named 'Allow') -and (Wait-Shown 'Made' 30)
  }
  Save-Step 'allowed'

  Test-Held 'Another is denied, and the agent hears it.' -Needs 'answers' {
    (Send-Words 'ask me again' 'Allow?' 30) -and (Invoke-Named 'Deny') -and (Wait-Shown 'you said no' 30)
  }

  # What Windows' own programs put on the clipboard.
  [System.Windows.Forms.Clipboard]::SetImage((New-Picture 'shot' 320))
  Test-Paste 'A picture on the clipboard, as a screenshot is, goes in with Ctrl+V, and reaches the agent whole.' 'picture' ' a screenshot' '320 by 200'

  Set-Front | Out-Null
  [Hand]::Press(0x12, 0x2C)
  Start-Sleep -Seconds 2
  Note-Each "What Alt+Print Screen left on the clipboard" { [System.Windows.Forms.Clipboard]::GetDataObject().GetFormats() }
  Test-Paste "Alt+Print Screen's picture of a window goes in too." 'print-screen' ' a window' 'and 1 image: [image 1]  a window'

  $files = New-Object System.Collections.Specialized.StringCollection
  New-Picture 'copied' 330 | Out-Null
  $files.Add("$folder\copied.png") | Out-Null
  [System.Windows.Forms.Clipboard]::SetFileDropList($files)
  Test-Paste "A picture's file, copied in Explorer, goes in with Ctrl+V." 'copied-file' ' a copied file' '330 by 200'

  # As a browser's Copy image: the picture, and the page's HTML of it.
  $both = New-Object System.Windows.Forms.DataObject
  $both.SetData([System.Windows.Forms.DataFormats]::Bitmap, $true, (New-Picture 'browser' 340))
  $both.SetData([System.Windows.Forms.DataFormats]::Html, "Version:0.9`r`nStartHTML:0`r`nEndHTML:0`r`n<html><body><img src=`"https://example.com/harbor.png`"/></body></html>")
  [System.Windows.Forms.Clipboard]::SetDataObject($both, $true)
  Test-Paste "A browser's Copy image goes in with Ctrl+V." 'browser-picture' ' from a browser' '340 by 200'

  Test-Held "Attach an image takes a picture from the system's own dialog." -Needs 'answers' {
    if (-not (Invoke-Button 'Attach an image')) { throw 'no clip is there' }
    if (-not (Wait-Until 20 { Get-Dialog })) { throw 'no dialog came' }
    Start-Sleep -Seconds 2
    Save-Step 'attach-dialog'
    Note-Each 'It opens first at' { Get-Shown (Get-Dialog) | Where-Object { $_.Name -like 'Address: *' } | ForEach-Object { $_.Name } | Select-Object -Unique }
    New-Picture 'dialog' 350 | Out-Null
    Set-Clip "$folder\dialog.png"
    Send-Paste
    [Hand]::Press(0x0D)
    Start-Sleep -Seconds 3
    Save-Step 'attached'
    Enter-Box
    Send-Typed ' from a dialog'
    Send-Box '350 by 200' 40
  }
  if (Get-Dialog) { [Hand]::Press(0x1B); Start-Sleep -Seconds 1 }
  if (Find-Box) { Clear-Box }

  Test-Held "A picture dragged from a folder onto the box goes in." -Needs 'answers' {
    Invoke-Drop 'onbox' 0 ' dropped' '360 by 200' { New-Picture 'onbox' 360 | Out-Null }
  }
  if (Find-Box) { Clear-Box }

  # Lines as Windows writes them, and what's beyond a code page.
  $wide = "one line`r`ntwo lines`r`n`r`nfour: caf$([char] 0xE9) $([char] 0x20AC) $([char]::ConvertFromUtf32(0x1F44B))"
  Set-Clip $wide
  Test-Paste "Lines copied from Windows go in with their breaks, one each, and what's beyond English." 'lines' '' 'This reached me, 34 characters'

  Invoke-Out
  Invoke-TerminalPaste
  Save-Day
}

# What you drag from Explorer, and from a page in Edge, and drop on a chat
# (A541).
function Invoke-Drops {
  Start-Day 'drops' 'What you drop on a chat'
  New-Folder
  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello from windows' 'This reached me, 18 characters' 60
  }
  Test-Held "A picture dragged from a folder onto the box goes in." -Needs 'answers' {
    Invoke-Drop 'onbox' 0 ' dropped' '360 by 200' { New-Picture 'onbox' 360 | Out-Null }
  }
  if (Find-Box) { Clear-Box }
  Test-Held "One dropped on the chat's thread goes in its box too." -Needs 'answers' {
    Invoke-Drop 'onchat' 260 ' dropped above' '370 by 200' { New-Picture 'onchat' 370 | Out-Null }
  }
  if (Find-Box) { Clear-Box }
  Test-Held 'Any other file dropped there reaches the agent by its path.' -Needs 'answers' {
    Invoke-Drop 'berths' 260 ' is a file' '/mnt/c/' { Set-Content "$folder\berths.txt" 'Berth 4: the tide' }
  }
  if (Find-Box) { Clear-Box }
  Test-Held 'A picture dragged from a page in a browser goes in.' -Needs 'answers' {
    Invoke-Drop 'onpage' 260 ' from a page' '380 by 200' -FromEdge {
      New-Picture 'onpage' 380 | Out-Null
      Set-Content "$folder\page.html" ('<title>A picture of the harbor</title><body style="margin:0">' +
        '<img src="onpage.png" style="width:100vw;height:100vh">')
    }
  }
  Save-Day
}

# Drags the file $called, which $makes puts in the folder, from Explorer's
# window, or -FromEdge the picture of page.html there, to $above over the
# middle of the message box, drawn while it's held, then sends it with $words:
# whether $answer comes.
function Invoke-Drop([string] $called, [int] $above, [string] $words, [string] $answer, [scriptblock] $makes, [switch] $FromEdge) {
  $ruddr = Get-Handle
  $was = [Desk]::PlaceOf($ruddr)
  $screen = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
  $split = [int] ($screen.Width * 0.36)
  [Desk]::MoveWindow($ruddr, $split, 0, ($screen.Width - $split), $screen.Height, $true) | Out-Null
  Get-ChildItem $folder | Remove-Item
  & $makes
  if ($FromEdge) {
    $edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
    # Its address with the folder's space and accent written out: as they are,
    # Edge opened a new tab.
    Start-Process $edge '--no-first-run', '--no-default-browser-check', "--user-data-dir=`"$env:TEMP\day-edge`"",
      '--new-window', ([Uri] "$folder\page.html").AbsoluteUri
  } else {
    Start-Process explorer.exe "`"$folder`""
  }
  $kind = if ($FromEdge) { 'Chrome_WidgetWin_1' } else { 'CabinetWClass' }
  $script:explorer = $null
  Wait-Until 20 {
    $script:explorer = Get-OtherWindows | Where-Object {
      $_.Current.ClassName -eq $kind -and (-not $FromEdge -or $_.Current.Name -like 'A picture of the harbor*')
    } | Select-Object -First 1
    $script:explorer
  } | Out-Null
  if (-not $script:explorer) {
    throw "the window to drag from never came: $((Get-OtherWindows | ForEach-Object { $_.Current.Name }) -join '; ')"
  }
  $handle = [IntPtr] $script:explorer.Current.NativeWindowHandle
  try {
    [Desk]::MoveWindow($handle, 0, 0, $split, [int] ($screen.Height * 0.7), $true) | Out-Null
    Start-Sleep -Seconds 2
    if ($FromEdge) {
      # The page is its picture, whole, under Edge's own bars.
      Start-Sleep -Seconds 3
      $item = [pscustomobject] @{ Box = New-Object System.Windows.Rect 0, 0, $split, ([int] ($screen.Height * 0.7)) }
    } else {
      $item = Find-Shown $script:explorer $called
    }
    $box = Find-Box
    if (-not $item -or -not $box) { throw "Explorer's file: $([bool] $item), the box: $([bool] $box)" }
    $fromX = [int] ($item.Box.X + $item.Box.Width / 2); $fromY = [int] ($item.Box.Y + $item.Box.Height / 2)
    $toX = [int] ($box.Box.X + $box.Box.Width / 2); $toY = [int] ($box.Box.Y + $box.Box.Height / 2 - $above)
    [Desk]::Down($fromX, $fromY)
    [Desk]::Glide($fromX, $fromY, $toX, $toY)
    Start-Sleep -Seconds 1
    Save-Step "dragged-$called"
    [Desk]::Up()
    Start-Sleep -Seconds 3
    Save-Step "dropped-$called"
    Enter-Box
    Send-Typed $words
    return Send-Box $answer 40
  } finally {
    [Desk]::Up()
    $script:explorer.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).Close()
    Note 'note' "Ruddr's window had stood at $was."
  }
}

# A project in WSL, by New project, and a new chat in it.
function Open-Project {
  Get-Yours ('git init -q ~/harbor; cd ~/harbor && echo harbor > README.md && git add . && ' +
    'git -c user.name=You -c user.email=you@example.com commit -qm Start') | Out-Null
  if (-not ((Invoke-Named 'Projects') -and (Invoke-Named 'New project'))) { throw 'no New project is there' }
  Start-Sleep -Seconds 1
  if (-not (Invoke-Named "A folder's path, ~ for your home")) { throw "New project didn't open" }
  Set-Clip '~/harbor'
  Send-Paste
  Save-Step 'new-project'
  if (-not (Invoke-Named 'Create the project')) { throw 'no Create the project is there' }
  if (-not (Wait-Shown 'The + in Chats starts one' 20)) { throw "the project didn't open" }
  Save-Step 'project'
  [Hand]::Press(0x11, 0x4E)
  return Wait-Until 10 { Find-Box }
}

# What goes out to Windows: Copy, a link, and a file in VS Code.
function Invoke-Out {
  Test-Held 'A folder in WSL becomes a project, by its path, with a chat in it.' -As 'project' -Needs 'answers' { Open-Project }
  Save-Step 'project-chat'
  Test-Held 'An answer with code, a table, emoji, a link and a path is drawn.' -As 'shown' -Needs 'project' {
    Send-Words 'write me the harbor' 'Its page is' 40
  }
  Save-Step 'shown'

  Test-Held "Copy puts the code on the clipboard as it's written." -Needs 'shown' {
    Set-Clip 'nothing yet'
    $code = Find-Shown (Get-AppWindow) 'Ships in the harbor'
    if ($code) { [Desk]::Hover([int] ($code.Box.X + 60), [int] ($code.Box.Y + 20)); Start-Sleep -Seconds 1 }
    Save-Step 'over-the-code'
    if (-not (Invoke-Named 'Copy the code')) { throw 'no Copy the code is there' }
    Start-Sleep -Seconds 1
    $got = Get-Clip
    Save-Text 'copied.txt' "$got`n-- $($got.Length) characters, CR $(($got -split "`r").Count - 1), LF $(($got -split "`n").Count - 1)"
    $got.Contains('int count(List<String> ships)')
  }

  Test-Held "A link opens in Windows' browser." -Needs 'shown' {
    $before = @(Get-Process | ForEach-Object { $_.Id })
    if (-not (Invoke-Named 'https://example.com/harbor')) { throw 'no link is there' }
    $came = Wait-Until 40 { Get-Process | Where-Object { $before -notcontains $_.Id -and $_.MainWindowTitle } }
    Start-Sleep -Seconds 3
    Save-Step 'link-opened'
    Note-Each 'The windows it opened' { Get-Process | Where-Object { $before -notcontains $_.Id -and $_.MainWindowTitle } | ForEach-Object { "$($_.ProcessName): $($_.MainWindowTitle)" } }
    Get-Process | Where-Object { $before -notcontains $_.Id -and $_.MainWindowTitle } | Stop-Process -Force -ErrorAction SilentlyContinue
    $came
  }

  # What Windows hands a program for vscode:, before VS Code is in: the link
  # alone, written down.
  $class = 'HKCU:\Software\Classes\vscode'
  $wrote = Join-Path $Out 'vscode-link.txt'
  New-Item "$class\shell\open\command" -Force | Out-Null
  Set-ItemProperty $class '(default)' 'URL:vscode'
  Set-ItemProperty $class 'URL Protocol' ''
  Set-ItemProperty "$class\shell\open\command" '(default)' "cmd.exe /c >> `"$wrote`" echo %1"
  # The project's Code, by its row on the left: a chat's own panel has no way
  # to VS Code, and its button there is the smaller of the two.
  Test-Held "The project's Code, then Files, opens the file it wrote, with Open in VS Code." -As 'file' -Needs 'shown' {
    if (-not (Set-Front)) { throw "Ruddr's window didn't come in front" }
    foreach ($step in 'Code', 'Files', 'lib', 'harbor.dart') {
      if (-not (Invoke-Named $step -Largest:($step -eq 'Code'))) { throw "no $step is there" }
      Start-Sleep -Seconds 2
      Save-Step "file-$($step -replace '\W', '-')"
    }
    Wait-Shown 'Open in VS Code' 30
  }
  Save-Step 'file-opened'
  Test-Held 'Open in VS Code gives Windows a link to the file where it is in WSL.' -As 'link' -Needs 'file' {
    if (-not ((Invoke-Button 'Open in VS Code') -and (Wait-Until 30 { Test-Path $wrote }))) { throw 'no link came' }
    $link = (Get-Content $wrote -Raw).Trim()
    Note 'note' "The link is ``$link``."
    if ($link -notmatch '^vscode://vscode-remote/wsl\+([^/]+)(/.+):(\d+)$') { throw 'it is no path in WSL' }
    (Get-Inside "test -f '$($Matches[2])' && echo there") -eq 'there'
  }
  Remove-Item $class -Recurse -Force
  # With no VS Code on the PC, its picture tells what the press does.
  if ($script:done['file']) {
    Set-Front | Out-Null
    Invoke-Button 'Open in VS Code' | Out-Null
    Start-Sleep -Seconds 5
    Save-Step 'no-vs-code'
    Note-Each 'Pressed with no VS Code there, the windows' { Get-Process | Where-Object { $_.MainWindowTitle } | ForEach-Object { "$($_.ProcessName): $($_.MainWindowTitle)" } }
    [Hand]::Press(0x1B)
  }
  if ($script:done['link']) { & choco.exe install vscode -y --no-progress *> (Join-Path $Out 'vscode-install.log') }
  Test-Held 'VS Code, just installed, opens the file from Ruddr.' -Needs 'link' {
    Set-Front | Out-Null
    Invoke-Button 'Open in VS Code' | Out-Null
    $came = Wait-Until 60 { Get-Process -Name Code -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle } }
    Start-Sleep -Seconds 25
    Save-Step 'vs-code'
    Note-Each "VS Code's windows" { Get-Process -Name Code | Where-Object { $_.MainWindowTitle } | ForEach-Object { $_.MainWindowTitle } }
    $came
  }
  Get-Process -Name Code -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

# A new terminal of yours, and what Windows' clipboard brings into it.
function Invoke-TerminalPaste {
  Test-Held 'A new terminal opens in the chat, and takes what you type.' -As 'terminal' -Needs 'answers' {
    if (-not (Set-Front)) { throw "Ruddr's window didn't come in front" }
    # Back on the chat, by its row's last words, from the project's Code.
    if (-not (Find-Box)) {
      $row = Find-Shown (Get-AppWindow) 'Here is'
      if (-not $row) { throw "the chat's row isn't there" }
      Invoke-Click $row
      if (-not (Wait-Until 10 { Find-Box })) { throw "the chat didn't open" }
    }
    Enter-Box
    [Hand]::Press(0x11, 0x10, 0xC0)
    Start-Sleep -Seconds 6
    Send-Typed 'cat > pasted.txt; echo done{ENTER}'
    Start-Sleep -Seconds 2
    Save-Step 'terminal'
    $true
  }
  Test-Held 'Ctrl+V pastes lines of Windows'' into it, each once.' -Needs 'terminal' {
    Set-Clip "first line`r`nsecond line`r`nthird line`r`n"
    Send-Paste
    Save-Step 'terminal-pasted'
    [Hand]::Press(0x11, 0x44)
    Start-Sleep -Seconds 2
    Save-Step 'terminal-after'
    $got = Get-Yours 'f=$(find ~ -name pasted.txt -not -path */proc/* 2> /dev/null | head -1); echo $f; cat -A $f'
    Save-Text 'terminal.txt' $got
    ($got -replace '\^M', '') -match "first line\$\s+second line\$\s+third line"
  }
}

# The notification Windows shows now, of the app's, drawn as $as, within
# $seconds: whether there's one, and how long it took, in $script:took.
function Wait-Toast([string] $as, [int] $seconds) {
  $watch = [System.Diagnostics.Stopwatch]::StartNew()
  $came = Wait-Until $seconds { Get-Toast }
  $script:took = [int] $watch.Elapsed.TotalSeconds
  Start-Sleep -Seconds 1
  Save-Step $as
  if ($came) { Note 'note' "The notification says '$((Get-Toast).Heading)', after $($script:took) s." }
  return $came
}

function Clear-Toasts {
  try { [Windows.UI.Notifications.ToastNotificationManager]::History.Clear($aumid) } catch { Write-Host "  $_" }
}

function Invoke-Window {
  Start-Day 'window' "Ruddr's window, and what calls you"
  Stop-DoNotDisturb
  Set-Front | Out-Null
  if (Find-Box) { Clear-Box }
  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello from the first chat' 'This reached me, 25 characters' 60
  }

  foreach ($time in 1, 2, 3) {
    Test-Held "Minimized, its taskbar button brings the window back, time $time of 3, before any notification." -Needs 'answers' {
      Invoke-Bar 'Minimize' | Out-Null
      if (-not (Wait-Until 10 { [Desk]::IsIconic((Get-Handle)) })) { throw "Minimize didn't" }
      Start-Sleep -Seconds 2
      Invoke-TaskbarButton "Time $time"
    }
    Save-Step "taskbar-$time"
    Restore-Window
  }

  Test-Held 'Minimized while its agent answers, Ruddr calls you as the answer comes.' -As 'called' -Needs 'answers' {
    Enter-Box
    Send-Typed 'slow 15 please'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 3
    # On another chat, so that the click has one to go back to.
    [Hand]::Press(0x11, 0x4E)
    Start-Sleep -Seconds 2
    Save-Step 'another-chat'
    if (-not ((Invoke-Bar 'Minimize') -and (Wait-Until 10 { [Desk]::IsIconic((Get-Handle)) }))) { throw "Minimize didn't" }
    Wait-Toast 'called' 60
  }
  Test-Held 'A click on the call brings the window back, on its chat.' -Needs 'called' {
    $where = Invoke-Toast
    if (-not $where) { throw 'no notification was there to click' }
    Note 'note' "It was clicked $where."
    (Wait-Until 20 { -not [Desk]::IsIconic((Get-Handle)) }) -and (Wait-Until 20 { -not (Find-Shown (Get-AppWindow) 'What should this chat work on?') })
  }
  Save-Step 'clicked'
  Test-Held 'And in front.' -Needs 'called' { [Hand]::GetForegroundWindow() -eq (Get-Handle) }
  Test-Held 'And its notification goes.' -Needs 'called' { Wait-Until 20 { -not (Get-Toast) } }
  Clear-Toasts

  Test-Held 'An Allow? calls you while Ruddr is minimized.' -As 'asked' -Needs 'answers' {
    Enter-Box
    Send-Typed 'ask in 10 seconds'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 2
    Invoke-Bar 'Minimize' | Out-Null
    Wait-Toast 'asked' 60
  }
  # Another program's button first, with the same notification up: whether
  # it's Windows that does so.
  Test-Held "With Ruddr's notification up, another program's taskbar button brings its window back." -Needs 'asked' {
    $pad = Start-Process notepad.exe -PassThru
    Wait-Until 15 { $script:pad = Get-Process -Name notepad -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1; $script:pad } | Out-Null
    $handle = $script:pad.MainWindowHandle
    [Desk]::ShowWindow($handle, 6) | Out-Null
    Start-Sleep -Seconds 2
    $button = Get-ShownIn 'Shell_TrayWnd' | Where-Object { $_.Name -like '*Notepad*' } | Sort-Object Area | Select-Object -First 1
    if (-not $button) { throw 'no button of its was found' }
    $up = [bool] (Find-Shown (Get-ShellWindows) (Get-Toast).Heading)
    Invoke-Click $button
    Start-Sleep -Seconds 2
    $iconic = [Desk]::IsIconic($handle)
    Note 'note' "Ruddr's notification was on the screen: $up. Notepad's window then: minimized $iconic, in front $([Hand]::GetForegroundWindow() -eq $handle)."
    -not $iconic
  }
  Get-Process -Name notepad -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Test-Held "Its taskbar button brings the window back, and the ask is there." -Needs 'asked' {
    Note 'note' "Ruddr's notification is on the screen: $([bool] (Find-Shown (Get-ShellWindows) (Get-Toast).Heading))."
    (Invoke-TaskbarButton 'With an Allow? waiting') -and (Wait-Shown 'Allow?' 20)
  }
  Save-Step 'from-the-taskbar'
  if ([Desk]::IsIconic((Get-Handle))) {
    Test-Held 'A second click on its button does.' { Invoke-TaskbarButton 'The second click' }
    Save-Step 'from-the-taskbar-again'
    if ([Desk]::IsIconic((Get-Handle))) { Test-Held 'A third does.' { Invoke-TaskbarButton 'The third click' } }
  }
  Restore-Window
  Test-Held 'Allowed there, its notification goes.' -Needs 'asked' {
    (Invoke-Named 'Allow') -and (Wait-Shown 'Made' 30) -and (Wait-Until 20 { -not (Get-Toast) })
  }
  Clear-Toasts
  Test-Held 'With an Allow? waiting and its notification put away, the taskbar button brings the window back.' -Needs 'answers' {
    Enter-Box
    Send-Typed 'ask in 10 more'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 2
    Invoke-Bar 'Minimize' | Out-Null
    if (-not (Wait-Until 60 { Get-Toast })) { throw 'no notification came' }
    Start-Sleep -Seconds 2
    Clear-Toasts
    Start-Sleep -Seconds 2
    Invoke-TaskbarButton 'Its notification put away'
  }
  Restore-Window
  Invoke-Named 'Allow' | Out-Null
  Start-Sleep -Seconds 3
  Clear-Toasts
  Test-Held 'With an answer''s notification up, the taskbar button brings the window back.' -Needs 'answers' {
    Enter-Box
    Send-Typed 'slow 8 for the taskbar'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 2
    Invoke-Bar 'Minimize' | Out-Null
    if (-not (Wait-Until 60 { Get-Toast })) { throw 'no notification came' }
    Start-Sleep -Seconds 1
    Invoke-TaskbarButton "With an answer's notification up"
  }
  Restore-Window
  Clear-Toasts
  foreach ($time in 1, 2, 3) {
    Test-Held "Minimized, its taskbar button brings the window back, time $time of 3, after a notification brought it back once." -Needs 'answers' {
      Invoke-Bar 'Minimize' | Out-Null
      if (-not (Wait-Until 10 { [Desk]::IsIconic((Get-Handle)) })) { throw "Minimize didn't" }
      Start-Sleep -Seconds 2
      Invoke-TaskbarButton "After it, time $time"
    }
    Restore-Window
  }

  Invoke-Twice
  Invoke-Places
  Invoke-ClosedWindow
  Save-Day
}

# Minimizes Ruddr, by its button, once $before has run, and writes each change
# of what Windows holds of its window until $until holds, for $seconds at most.
function Watch-Minimized([string] $name, [scriptblock] $first, [scriptblock] $until, [int] $seconds) {
  & $first
  $clock = [System.Diagnostics.Stopwatch]::StartNew()
  Invoke-Bar 'Minimize' | Out-Null
  $last = ''
  $lines = @("== $name")
  while ($clock.Elapsed.TotalSeconds -lt $seconds) {
    $now = "$(Get-Stand), notification $([bool] (Get-Toast))"
    if ($now -ne $last) { $lines += "  $([Math]::Round($clock.Elapsed.TotalSeconds, 2)) s: $now"; $last = $now }
    if ($clock.Elapsed.TotalSeconds -gt 2 -and (& $until)) { break }
    Start-Sleep -Milliseconds 100
  }
  $lines += "  $([Math]::Round($clock.Elapsed.TotalSeconds, 2)) s: over; its windows: $([Desk]::WindowsOf((Get-Handle)) -join ' | ')"
  Save-Text 'taskbar-watch.txt' ($lines -join "`n")
}

# A549: what leaves Ruddr minimized as its taskbar's button is clicked.
function Invoke-Taskbar {
  Start-Day 'taskbar' 'What its button in the taskbar meets'
  Stop-DoNotDisturb
  Set-Front | Out-Null
  if (Find-Box) { Clear-Box }
  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello before the taskbar' 'This reached me, 24 characters' 60
  }
  $send = { Enter-Box; Send-Typed 'slow 6 as it is minimized'; [Hand]::Press(0x11, 0x0D); Start-Sleep -Seconds 2 }
  $toast = { Get-Toast }
  $never = { $false }
  $cases = @(
    @{ Name = 'minimized for 15 s, nothing sent'; First = { Enter-Box }; Until = $never; For = 15 }
    @{ Name = 'an answer comes, its notification up'; First = $send; Until = $toast; For = 40 }
    @{ Name = 'an answer comes, the keys in no box'; First = { & $send; Invoke-Named 'Chats' | Out-Null; Start-Sleep -Seconds 1 }; Until = $toast; For = 40 }
    @{ Name = "another program's notification in Ruddr's name, nothing sent"; First = {
        Enter-Box
        $script:sends = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($aumid)
      }; Until = {
        if (-not $script:sent) {
          $script:sent = $true
          $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
          $xml.LoadXml('<toast><visual><binding template="ToastGeneric"><text>From outside</text></binding></visual></toast>')
          $script:sends.Show((New-Object Windows.UI.Notifications.ToastNotification $xml))
        }
        Get-Toast
      }; For = 20 }
    @{ Name = 'an Allow? comes'; First = { Enter-Box; Send-Typed 'ask in 5 seconds'; [Hand]::Press(0x11, 0x0D); Start-Sleep -Seconds 2 }; Until = $toast; For = 40; Allow = $true }
  )
  [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
  foreach ($case in $cases) {
    Test-Held "Its taskbar button brings it back: $($case.Name)." -Needs 'answers' {
      Watch-Minimized $case.Name $case.First $case.Until $case.For
      Start-Sleep -Seconds 1
      Invoke-TaskbarButton $case.Name
    }
    Restore-Window
    if ($case.Allow) { Invoke-Named 'Allow' | Out-Null; Start-Sleep -Seconds 4 }
    Clear-Toasts
  }
  # What else brings a window back, each once an answer came to it.
  $ways = @(
    @{ Name = 'Alt+Tab'; Go = { [Hand]::Press(0x12, 0x09) } }
    @{ Name = 'its notification'; Go = { Invoke-Toast | Out-Null } }
    @{ Name = 'Win+D, twice, nothing sent'; Go = { Enter-Box; [Hand]::Press(0x5B, 0x44); Start-Sleep -Seconds 3; [Hand]::Press(0x5B, 0x44) }; Desktop = $true }
    @{ Name = 'Win+D, twice, an answer between'; Go = { & $send; [Hand]::Press(0x5B, 0x44); Wait-Until 40 $toast | Out-Null; Start-Sleep -Seconds 1; [Hand]::Press(0x5B, 0x44) }; Desktop = $true }
    @{ Name = 'its button, maximized before'; First = { Invoke-Bar 'Maximize' | Out-Null; Start-Sleep -Seconds 1 }; Then = { Invoke-Bar 'Maximize' | Out-Null }; Like = '*maximized' }
    @{ Name = 'its button, snapped before'; First = { Set-Front | Out-Null; [Hand]::Press(0x5B, 0x25); Start-Sleep -Seconds 1; [Hand]::Press(0x1B); Start-Sleep -Seconds 1 }; Then = { [Desk]::MoveWindow((Get-Handle), 320, 116, 1280, 800, $true) | Out-Null } }
  )
  foreach ($way in $ways) {
    Test-Held "Away, it comes back as it was, with the keys, by $($way.Name)." -Needs 'answers' {
      if ($way.First) { & $way.First }
      $was = [Desk]::PlaceOf((Get-Handle))
      if ($way.Desktop) {
        & $way.Go
      } else {
        Watch-Minimized $way.Name $send $toast 40
        Start-Sleep -Seconds 1
        if ($way.Go) { & $way.Go } else { Invoke-TaskbarButton $way.Name | Out-Null }
      }
      Start-Sleep -Seconds 2
      $now = [Desk]::PlaceOf((Get-Handle))
      Note 'note' "$($way.Name): it was at $was, and is at $now; $(Get-Stand)."
      $now -eq $was -and (Test-Back)
    }
    Save-Step ($way.Name -replace '\W+', '-')
    Restore-Window
    if ($way.Then) { & $way.Then; Start-Sleep -Seconds 1 }
    Clear-Toasts
  }
  # The chat its notification is of isn't the one its window shows, so
  # nothing is taken down as the window comes to the front.
  Test-Held 'Its taskbar button brings it back: an answer comes in another chat than the one shown.' -Needs 'answers' {
    Watch-Minimized 'an answer in another chat' { & $send; [Hand]::Press(0x11, 0x4E); Start-Sleep -Seconds 2 } $toast 40
    Start-Sleep -Seconds 1
    Invoke-TaskbarButton 'an answer in another chat'
  }
  Save-Step 'another-chat'
  Save-Day
}

# Writes each change of how Ruddr's window stands, for $seconds.
function Watch-Stand([string] $name, [int] $seconds) {
  $clock = [System.Diagnostics.Stopwatch]::StartNew()
  $last = ''
  $lines = @("== $name")
  while ($clock.Elapsed.TotalSeconds -lt $seconds) {
    $now = Get-Stand
    if ($now -ne $last) { $lines += "  $([Math]::Round($clock.Elapsed.TotalSeconds, 2)) s: $now"; $last = $now }
    Start-Sleep -Milliseconds 50
  }
  Save-Text 'keys-watch.txt' ($lines -join "`n")
}

# A page with one field as large as itself, which tells what it holds with each
# letter: served from WSL on its localhost, and opened in Ruddr as a new page.
function Open-Field {
  $serves = @'
import http.server, pathlib, urllib.parse
said = pathlib.Path.home() / "typed.txt"
latest = -1
PAGE = b"""<!doctype html><title>A field</title>
<style>html,body{margin:0;height:100%}textarea{box-sizing:border-box;width:100%;height:100%;font-size:40px}</style>
<textarea></textarea><script>
let n = 0; const field = document.querySelector('textarea');
const tell = () => fetch('/typed?' + n++ + '&' + encodeURIComponent(field.value));
field.addEventListener('input', tell); tell();
</script>"""
class Page(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        global latest
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.end_headers()
        if self.path.startswith("/typed?"):
            n, _, holds = self.path[7:].partition("&")
            if int(n) > latest or n == "0":
                latest = int(n)
                said.write_text("[" + urllib.parse.unquote(holds) + "]")
        elif self.path == "/":
            self.wfile.write(PAGE)
    def log_message(self, *_):
        pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8799), Page).serve_forever()
'@
  $packed = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(($serves -replace "`r", '')))
  Get-Yours ("rm -f ~/typed.txt; echo $packed | base64 -d > ~/field.py; " +
    'setsid nohup python3 ~/field.py > /dev/null 2>&1 < /dev/null & sleep 2') | Out-Null
  Enter-Box
  [Hand]::Press(0x11, 0x54)
  Start-Sleep -Seconds 1
  Send-Typed 'http://localhost:8799/{ENTER}'
  $opened = Wait-Until 60 { Get-Field }
  Start-Sleep -Seconds 2
  Save-Step 'page-opened'
  $opened
}

# What the page's field holds, in [ ]; nothing until the page has opened.
function Get-Field { (Get-Yours 'cat ~/typed.txt 2> /dev/null') -join '' }

# Clicks in the page, which is at the right of Ruddr's window.
function Enter-Field {
  $place = [Desk]::PlaceOf((Get-Handle))
  if ($place -notmatch '^(-?\d+),(-?\d+) (\d+)x(\d+)') { throw "its window stands at $place" }
  [Desk]::Down(([int] $Matches[1] + [int] $Matches[3] - 150), ([int] $Matches[2] + [int] ([int] $Matches[4] / 2)))
  [Desk]::Up()
  Start-Sleep -Milliseconds 500
}

# A552 and A562: Ruddr's window comes back with the keys where they were,
# whichever way it comes: a letter typed then goes in at the same place, in the
# message box and in a web page's field.
function Invoke-Keys {
  Start-Day 'keys' 'What you type as its window comes back'
  Stop-DoNotDisturb
  Set-Front | Out-Null
  if (Find-Box) { Clear-Box }
  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello before the keys' 'This reached me, 21 characters' 60
  }
  $toast = { Get-Toast }
  $slow = { Clear-Box; Send-Typed 'slow 12 as it is away'; [Hand]::Press(0x11, 0x0D); Start-Sleep -Seconds 2 }
  $desktop = { [Hand]::Press(0x5B, 0x44) }
  $minimize = {
    Invoke-Bar 'Minimize' | Out-Null
    if (-not (Wait-Until 10 { [Desk]::IsIconic((Get-Handle)) })) { throw "Minimize didn't" }
  }
  # Minimized by the keys alone, nothing in the window clicked.
  $down = {
    [Hand]::Press(0x5B, 0x28)
    if (-not (Wait-Until 10 { [Desk]::IsIconic((Get-Handle)) })) { throw "Win+Down didn't minimize it" }
  }
  $ways = @(
    @{ Name = 'Win+D twice'; Away = $desktop; Back = $desktop }
    @{ Name = 'Win+D twice, maximized'; First = { Invoke-Bar 'Maximize' | Out-Null; Start-Sleep -Seconds 1 }; Away = $desktop; Back = $desktop; Then = { Invoke-Bar 'Maximize' | Out-Null; Start-Sleep -Seconds 1 } }
    @{ Name = 'Win+D twice, an answer between'; Sends = $true; Away = $desktop; Back = $desktop }
    @{ Name = 'Alt+Tab, minimized'; Away = $minimize; Back = { [Hand]::Press(0x12, 0x09) } }
    @{ Name = 'Alt+Tab, minimized by Win+Down'; Away = $down; Back = { [Hand]::Press(0x12, 0x09) } }
    @{ Name = 'its button in the taskbar'; Away = $minimize; Back = { Invoke-TaskbarButton 'The keys' | Out-Null } }
    @{ Name = 'its button in the taskbar, minimized by Win+Down'; Away = $down; Back = { Invoke-TaskbarButton 'The keys, by Win+Down' | Out-Null } }
    @{ Name = 'its button in the taskbar, an answer between'; Sends = $true; Away = $minimize; Back = { Invoke-TaskbarButton 'The keys, after an answer' | Out-Null } }
    @{ Name = 'its notification'; Sends = $true; Away = $minimize; Back = { Invoke-Toast | Out-Null } }
    @{ Name = 'Start, minimized'; Away = $minimize; Back = { Start-Process explorer.exe "shell:AppsFolder\$aumid" } }
    @{ Name = 'another window closed over it'; Away = {
        $script:over = Start-Process notepad.exe -PassThru
        Start-Sleep -Seconds 4
      }; Back = { [Hand]::Press(0x12, 0x73) } }
  )
  $inBox = @{
    Where = 'where the cursor was'; Step = ''; Needs = 'answers'
    Clear = { Clear-Box }
    Read = {
      Set-Clip 'nothing was copied'
      Enter-Box
      [Hand]::Press(0x11, 0x41); Start-Sleep -Milliseconds 300
      [Hand]::Press(0x11, 0x43); Start-Sleep -Milliseconds 700
      Get-Clip
    }
  }
  $inPage = @{
    Where = "where the cursor was in a web page's field"; Step = 'page '; Needs = 'field'
    Clear = {
      Enter-Field
      [Hand]::Press(0x11, 0x41); [Hand]::Press(0x08); Start-Sleep -Seconds 1
      if ((Get-Field) -ne '[]') { throw "the page's field holds $(Get-Field), so a click there didn't take the keys" }
    }
    Read = { Start-Sleep -Seconds 1; (Get-Field).Trim('[', ']') }
  }
  foreach ($place in $inBox, $inPage) {
    if ($place.Needs -eq 'field') {
      Test-Held "A web page with a field opens in Ruddr, and a click there takes the keys." -As 'field' -Needs 'answers' {
        if (-not (Open-Field)) { throw 'no page opened' }
        & $inPage.Clear
        Send-Typed 'abcd'
        Start-Sleep -Seconds 1
        Note 'note' "With the keys in the page: $(Get-Stand). Its field holds $(Get-Field)."
        (Get-Field) -eq '[abcd]'
      }
    }
    foreach ($way in $ways) {
      Test-Held "What you type goes in $($place.Where), back by $($way.Name)." -Needs $place.Needs {
        Set-Front | Out-Null
        if ($way.First) { & $way.First }
        if ($way.Sends) { & $slow }
        & $place.Clear
        Send-Typed 'abcd{LEFT 2}'
        Start-Sleep -Milliseconds 500
        & $way.Away
        Start-Sleep -Seconds 1
        if ($way.Sends) {
          if (-not (Wait-Until 40 $toast)) { throw 'no notification came' }
          Start-Sleep -Seconds 1
        }
        $away = Get-Stand
        & $way.Back
        Watch-Stand "$($place.Step)$($way.Name)" 4
        $back = Get-Stand
        Send-Typed 'X'
        Start-Sleep -Seconds 1
        Save-Step ("$($place.Step)$($way.Name)" -replace '\W+', '-')
        $written = & $place.Read
        Note 'note' "$($way.Name): away, $away. Back, $back. It holds '$written'."
        $written -eq 'abXcd'
      }
      Restore-Window
      if ($way.Then) { & $way.Then }
      Clear-Toasts
    }
  }
  # Another chat's answer comes while the page's chat has the keys in its page:
  # its notification opens that chat, and the page leaves the screen and sleeps.
  # What the page holds is read once its chat shows it again, as it tells
  # nothing asleep.
  Test-Held "What you type goes to Ruddr, not to a web page that left the screen, back by another chat's notification." -As 'slept' -Needs 'field' {
    Set-Front | Out-Null
    Enter-Box
    [Hand]::Press(0x11, 0x4E)
    Start-Sleep -Seconds 2
    Enter-Box
    Send-Typed 'slow 40 in another chat'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 4
    Save-Step 'page-the-other-chat'
    [Hand]::Press(0x11, 0x09)
    Start-Sleep -Seconds 3
    Save-Step 'page-its-chat-again'
    & $inPage.Clear
    Send-Typed 'abcd{LEFT 2}'
    Start-Sleep -Milliseconds 500
    & $minimize
    if (-not (Wait-Until 80 $toast)) { throw 'no notification came' }
    Start-Sleep -Seconds 1
    $away = Get-Stand
    Invoke-Toast | Out-Null
    Watch-Stand "page another chat's notification" 4
    $back = Get-Stand
    $ours = Test-Back
    Send-Typed 'X'
    Start-Sleep -Seconds 1
    Save-Step 'page-another-chats-notification'
    [Hand]::Press(0x11, 0x09)
    Start-Sleep -Seconds 3
    Save-Step 'page-after-another-chat'
    $written = & $inPage.Read
    Note 'note' "Another chat's notification: away, $away. Back, $back. The page holds '$written'."
    $ours -and $written -eq 'abcd'
  }
  Restore-Window
  Clear-Toasts
  Test-Held 'A web page back on the screen takes the keys with a click, as before.' -As 'woke' -Needs 'slept' {
    & $inPage.Clear
    Send-Typed 'wxyz'
    $written = & $inPage.Read
    Note 'note' "With the keys in the page again: $(Get-Stand). It holds '$written'."
    $written -eq 'wxyz'
  }
  # Without Ruddr's window leaving: the page hands Ctrl+Tab to Ruddr.
  Test-Held 'What you type goes to Ruddr as Ctrl+Tab in a web page opens another chat.' -Needs 'woke' {
    [Hand]::Press(0x11, 0x09)
    Watch-Stand 'page Ctrl+Tab' 3
    $stood = Get-Stand
    $ours = Test-Back
    Send-Typed 'X'
    Start-Sleep -Seconds 1
    Save-Step 'page-ctrl-tab'
    [Hand]::Press(0x11, 0x09)
    Start-Sleep -Seconds 3
    $written = & $inPage.Read
    Note 'note' "Ctrl+Tab in the page: $stood. The page holds '$written'."
    $ours -and $written -eq 'wxyz'
  }
  $log = Join-Path $env:TEMP 'ruddr-window.log'
  if (Test-Path $log) { Copy-Item $log (Join-Path $Out 'window.log') }
  Save-Day
}

# What the windows of the class $kind show, as the taskbar's.
function Get-ShownIn([string] $kind) {
  foreach ($handle in [Hand]::ShownWindows()) {
    try {
      $window = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
      if ($window.Current.ClassName -eq $kind) { Get-Shown $window }
    } catch { continue }
  }
}

# Opened from Start while it's open.
function Invoke-Twice {
  Test-Held "Opened again while it's open, it has one window still." -Needs 'day' {
    $before = @(Get-Ruddr).Count
    Start-Process explorer.exe "shell:AppsFolder\$aumid"
    Start-Sleep -Seconds 12
    $after = @(Get-Ruddr)
    Save-Step 'opened-twice'
    Note 'note' "$before ran before, $($after.Count) after, with $(@($after | Where-Object { $_.MainWindowHandle -ne 0 }).Count) windows."
    if ($after.Count -gt $before) {
      # The first stays, as yours would.
      $after | Sort-Object StartTime | Select-Object -Skip $before | Stop-Process -Force
      Start-Sleep -Seconds 2
    }
    $after.Count -eq $before
  }
  Restore-Window
}

# Where the window stands: maximized, snapped, moved, rescaled, and opened
# again.
function Invoke-Places {
  if (-not (Set-Front)) { Note 'note' "Ruddr's window didn't come in front." }
  $before = [Desk]::PlaceOf((Get-Handle))
  Test-Held 'Maximize fills the screen but the taskbar, and Restore down gives its place back.' -Needs 'day' {
    Invoke-Bar 'Maximize' | Out-Null
    Start-Sleep -Seconds 2
    $most = [Desk]::PlaceOf((Get-Handle))
    Save-Step 'maximized'
    Invoke-Bar 'Maximize' | Out-Null
    Start-Sleep -Seconds 2
    $after = [Desk]::PlaceOf((Get-Handle))
    Note 'note' "It stood at $before, then $most, then $after."
    $after -eq $before -and $most -like '*maximized'
  }
  Test-Held 'Win+Left snaps it to half the screen.' -Needs 'day' {
    Set-Front | Out-Null
    [Hand]::Press(0x5B, 0x25)
    Start-Sleep -Seconds 2
    [Hand]::Press(0x1B)
    Start-Sleep -Seconds 1
    Save-Step 'snapped'
    $snapped = [Desk]::PlaceOf((Get-Handle))
    Note 'note' "It stands at $snapped."
    $snapped -ne $before
  }
  foreach ($scale in 150, 100) {
    $said = [Desk]::Rescale($scale)
    Start-Sleep -Seconds 4
    Note 'note' "The screen's scale made $scale % under it, where 0 is done: $said. Its window's is $([int] ([Desk]::GetDpiForWindow((Get-Handle)) / 0.96)) %, at $([Desk]::PlaceOf((Get-Handle)))."
    Save-Step "scale-$scale"
  }
  Test-Held 'Closed and opened again, it stands where it was.' -Needs 'day' {
    [Desk]::ShowWindow((Get-Handle), 9) | Out-Null
    [Desk]::MoveWindow((Get-Handle), 300, 120, 1100, 760, $true) | Out-Null
    Start-Sleep -Seconds 1
    # Taken by its head and dragged, as you do: Ruddr keeps where a drag ends.
    [Desk]::Down(900, 136)
    [Desk]::Glide(900, 136, 960, 186)
    [Desk]::Up()
    Start-Sleep -Seconds 2
    $was = [Desk]::PlaceOf((Get-Handle))
    if ($was -like '300,120 *') { throw 'the drag never moved it' }
    Invoke-Bar 'Close' | Out-Null
    if (-not (Wait-Until 20 { -not (Get-Ruddr) })) { throw "Close didn't end it" }
    Open-Ruddr | Out-Null
    Start-Sleep -Seconds 4
    $now = [Desk]::PlaceOf((Get-Handle))
    Note 'note' "It was at $was, and is at $now."
    $now -eq $was
  }
  Save-Step 'opened-again'
  Test-Held 'Snapped with Win+Left, closed and opened again, it stands snapped still.' -Needs 'day' {
    Set-Front | Out-Null
    [Hand]::Press(0x5B, 0x25)
    Start-Sleep -Seconds 2
    [Hand]::Press(0x1B)
    Start-Sleep -Seconds 1
    $was = [Desk]::PlaceOf((Get-Handle))
    Invoke-Bar 'Close' | Out-Null
    if (-not (Wait-Until 20 { -not (Get-Ruddr) })) { throw "Close didn't end it" }
    Open-Ruddr | Out-Null
    Start-Sleep -Seconds 4
    $now = [Desk]::PlaceOf((Get-Handle))
    Note 'note' "It was at $was, and is at $now."
    $now -eq $was
  }
}

# What `powercfg /requests` lists under $kind, SYSTEM or DISPLAY: each program
# that holds it awake, and why. Its heads are in capitals, and a reason isn't.
function Get-Holds([string] $kind) {
  $under = ''
  foreach ($line in (& powercfg.exe /requests)) {
    if ($line -cmatch '^([A-Z]+):') { $under = $Matches[1] }
    elseif ($under -eq $kind -and $line.Trim()) { $line.Trim() }
  }
}

# Closed while an agent answers: whether anything calls, and what it opens on.
function Invoke-ClosedWindow {
  Clear-Toasts
  Test-Held 'Closed while its agent answers, Ruddr still calls you.' -Needs 'answers' {
    Enter-Box
    Send-Typed 'slow 15 with it closed'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 3
    Invoke-Bar 'Close' | Out-Null
    Start-Sleep -Seconds 4
    Note 'note' "Once closed, $(@(Get-Ruddr).Count) of its programs run."
    Note-Each "The taskbar's corner has" { Get-ShownIn 'Shell_TrayWnd' | Where-Object { $_.Name -like '*Ruddr*' } | ForEach-Object { $_.Name } }
    Wait-Toast 'closed-as-it-answers' 45
  }
  Test-Held 'Opened again, it has the answer, on the chat it was in.' -Needs 'answers' {
    if (-not (Test-Window)) { Open-Ruddr | Out-Null }
    Wait-Shown 'slow 15 with it closed' 60
  }
  Save-Step 'opened-after-it-answered'
}

# What stands of Ruddr, in Windows and in WSL, at $moment, in left.txt.
function Save-Left([string] $moment) {
  Save-Text 'left.txt' "== $moment, $(Get-Date -Format 'HH:mm:ss')"
  Save-Text 'left.txt' (@(
      "its package: $((Get-AppxPackage -Name $identity).PackageFullName)"
      "$env:LOCALAPPDATA\ruddr:"
      # Asked for one that isn't there, -Recurse looks for its name through
      # all of the folder it would be in.
      if (Test-Path "$env:LOCALAPPDATA\ruddr") {
        Get-ChildItem "$env:LOCALAPPDATA\ruddr" -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object { "  $($_.FullName.Substring($env:LOCALAPPDATA.Length)) $($_.Length)" }
      } else { '  it is not there' }
      "its package's folder is there: $(Test-Path $data)"
      "in Windows' Run key: $((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue | Out-String).Trim() -match 'ruddr')"
      "in Windows' credentials: $(@(& cmdkey.exe /list | Select-String 'ruddr').Count)"
      'its distributions:'
      Get-Distros | ForEach-Object { "  $_" }
      'the programs of Windows'' that WSL, or it, started:'
      Get-CimInstance Win32_Process | Where-Object { $_.Name -match '^(wsl|wslhost|wslrelay|vmmem|vmmemWSL|ruddr)' -or $_.CommandLine -match 'ruddr' } |
        Where-Object { $_.CommandLine -notmatch 'day_look|look_watch' } |
        ForEach-Object { "  $($_.Name) $([int] ($_.WorkingSetSize / 1MB)) MB $($_.CommandLine)" }
    ) -join "`n")
}
function Save-LeftInside([string] $moment) {
  Save-Text 'left.txt' "-- in WSL, $moment"
  Save-Text 'left.txt' (Get-Yours (@(
        'systemctl --user is-enabled ruddr-server.service; systemctl --user is-active ruddr-server.service'
        'ls -la ~/.local/bin ~/.config/systemd/user 2>&1'
        'du -sh ~/.local/share/ruddr ~/.claude 2>&1; ls -la ~/.local/share/ruddr 2>&1'
        'cat /etc/wsl.conf; sudo -n ls -la /etc/sudoers.d'
        'ps -eo user,rss,etimes,args --sort=-rss | head -25'
        'free -m'
      ) -join '; '))
}

# What the app says of WSL, its server and its pairing, drawn as $as.
$footSays = 'WSL', 'server', 'paired', 'hc''s core', 'Can''t reach'
function Save-Foot([string] $as) {
  Save-Step $as
  Note-Each "The window says ($as)" {
    Get-Shown (Get-AppWindow) | Where-Object { $name = $_.Name; $footSays | Where-Object { $name -like "*$_*" } } |
      ForEach-Object { ($_.Name -replace '\s+', ' ') -replace '^(.{160}).+$', '$1...' } | Select-Object -Unique
  }
}

function Invoke-Server {
  $script:package = $older
  Add-Trust (Join-Path $Packages 'Older.cer')
  Start-Day 'server' 'What it runs on, stopped, updated and taken out'
  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello before anything stops' 'This reached me, 27 characters' 60
  }

  # WSL stopped under it, with an agent in its turn.
  Enter-Box
  Send-Typed 'slow 300 as wsl stops'
  [Hand]::Press(0x11, 0x0D)
  Start-Sleep -Seconds 8
  Save-Step 'in-its-turn'
  & $wsl --shutdown
  $stopped = Get-Date
  Test-Held "With WSL stopped, Ruddr says WSL isn't running, with Start the WSL." -As 'off' -Needs 'answers' {
    (Wait-Shown 'Start the WSL' 60)
  }
  Note 'note' "It took $([int] ((Get-Date) - $stopped).TotalSeconds) s to say so, once ``wsl --shutdown`` was over."
  Save-Foot 'wsl-off'
  Test-Held 'It leaves WSL stopped until you press.' -Needs 'off' {
    Start-Sleep -Seconds 20
    -not (@(& $wsl --list --running --quiet) | Where-Object { $_.Trim() -eq 'Ubuntu' })
  }
  Test-Held 'Start the WSL brings its server back.' -As 'back' -Needs 'off' {
    $pressed = Get-Date
    if (-not (Invoke-Named 'Start the WSL')) { throw 'no button is there' }
    Start-Sleep -Seconds 3
    Save-Foot 'wsl-starting'
    $answers = Wait-Server 120
    Note 'note' "Its server answers: $answers, $([int] ((Get-Date) - $pressed).TotalSeconds) s after the press."
    $answers -and (Wait-Until 60 { -not (Find-Shown (Get-AppWindow) 'Starting') })
  }
  Save-Foot 'wsl-back'
  Test-Held 'The agent that was in its turn goes on by itself.' -Needs 'back' {
    Wait-Until 150 { Find-Shown (Get-AppWindow) 'WSL restarted' }
  }
  Save-Step 'agent-back'
  Test-Held 'With its server back, a message reaches the agent.' -Needs 'back' {
    Send-Words 'hello after wsl came back' 'This reached me, 25 characters' 120
  }
  Save-Step 'answered-after'

  # WSL stopped, and Ruddr opened after it, as after `wsl --shutdown` by hand.
  Close-Ruddr
  & $wsl --shutdown
  Start-Sleep -Seconds 5
  Test-Held 'Opened with WSL stopped, it says so, and Start the WSL brings all of it back.' -Needs 'back' {
    if (-not ((Open-Ruddr) -and (Wait-Shown 'Start the WSL' 60))) { throw 'it never said so' }
    Save-Foot 'opened-with-wsl-off'
    (Invoke-Named 'Start the WSL') -and (Wait-Server 120) -and (Wait-Shown 'hello after wsl came back' 60)
  }
  Save-Foot 'opened-and-started'
  Note 'not shown' 'The machine sleeps and wakes, and its server is there.' "a runner can't sleep, as its report's first lines say"

  Invoke-Update
  Invoke-Leaving
}

# The next version over it, open, as the Store puts one in: Windows ends the
# app, and it's opened again.
function Invoke-Update {
  $was = Get-Yours 'ruddr --version; readlink -f ~/.local/share/ruddr/bundle; stat -c %y ~/.local/share/ruddr/bundle'
  Add-Trust (Join-Path $Packages 'Ruddr.cer')
  Test-Held 'A newer version goes in over it, while an agent works.' -As 'updated' -Needs 'answers' {
    Enter-Box
    Send-Typed 'slow 60 over the update'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 4
    Add-AppxPackage -Path $newer -ForceApplicationShutdown
    $script:installed = Get-AppxPackage -Name $identity
    $installed.Version -eq '1.0.2.0'
  }
  Test-Held 'Opened, it stands where you left it.' -As 'reopened' -Needs 'updated' {
    (Open-Ruddr) -and (Wait-Shown 'over the update' 60)
  }
  Start-Sleep -Seconds 3
  Save-Foot 'updating'
  if (Find-Shown (Get-AppWindow) "What's new") { Invoke-Named 'Close' | Out-Null }
  Test-Held 'Its server is the new version''s, by itself.' -Needs 'reopened' {
    Wait-Until 240 { (Get-Yours 'stat -c %y ~/.local/share/ruddr/bundle') -and -not $was.Contains((Get-Yours 'stat -c %y ~/.local/share/ruddr/bundle')) }
  }
  Save-Foot 'updated'
  Save-Text 'update.txt' "before: $was`nafter: $(Get-Yours 'ruddr --version; stat -c %y ~/.local/share/ruddr/bundle')"
  Test-Held 'The agent at work over it ends its turn, and the answer comes.' -Needs 'reopened' {
    Wait-Shown 'characters: slow 60 over the update' 150
  }
  Save-Step 'answered-over-the-update'
  Test-Held 'After the update, a message reaches the agent.' -Needs 'reopened' {
    Send-Words 'hello after the update' 'This reached me, 22 characters' 120
  }
}

# Uninstalled as from Settings, what stays, and what a second install finds.
function Invoke-Leaving {
  Save-Day
  Save-Left 'before it is uninstalled'
  Save-LeftInside 'before it is uninstalled'
  Close-Ruddr
  Get-AppxPackage -Name $identity | Remove-AppxPackage
  Start-Sleep -Seconds 10
  Save-Left '10 s after'
  Test-Held "Uninstalled, none of its programs runs on in Windows, but WSL's." {
    -not (Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'ruddr*' })
  }
  Note 'note' "Its server in WSL answers still, 10 s after: $(Test-Server)."
  Start-Sleep -Seconds 120
  Save-Left '2 minutes after'
  Note 'note' "Its server in WSL answers still, 2 minutes after: $(Test-Server)."
  Save-LeftInside 'after it was uninstalled'

  Test-Held 'Installed again, it opens on your chats.' -As 'again' {
    Install-Ruddr $newer
    (Open-Ruddr) -and (Wait-Shown 'hello' 90)
  }
  Start-Sleep -Seconds 15
  Save-Foot 'installed-again'
  Test-Held 'And a message there reaches the agent.' {
    Send-Words 'hello from the second install' 'This reached me, 29 characters' 90
  }
  Save-Foot 'installed-again-sent'
  Save-Text 'server.log' (Get-Yours 'journalctl --user -u ruddr-server.service --no-pager -o short -n 200')
}

# What stands of Ruddr's server in WSL: its unit, its command, its own files,
# its data, hc, and the agents that run. It starts a WSL that stopped.
function Get-ServerLeft {
  # No double quote: Windows PowerShell gives a program none of those it's in.
  Get-Yours (@(
      'echo unit: $(ls ~/.config/systemd/user | grep -cx ruddr-server.service)'
      'echo command: $(ls ~/.local/bin | grep -cx ruddr)'
      'echo files: $(cd ~/.local/share/ruddr && ls -d bundle config hooks 2> /dev/null | wc -l)'
      'echo data: $(ls ~/.local/share/ruddr | grep -cx ruddr.db)'
      'echo boot: $(ls ~/.local/share/ruddr | grep -cx boot)'
      'echo hc: $(command -v hc | wc -l)'
      'echo agents: $(pgrep -fc [b]in/claude)'
    ) -join '; ')
}

# Ruddr taken out of Windows, open or not, and what of it goes, by when: its
# folder in Windows, its server, and WSL itself, which nothing here asks
# anything of meanwhile.
function Watch-Gone([string] $as) {
  Get-AppxPackage -Name $identity | Remove-AppxPackage
  $clock = [System.Diagnostics.Stopwatch]::StartNew()
  $folder = $null; $server = $null; $ended = $null
  while ($clock.Elapsed.TotalSeconds -lt 300 -and $null -eq $ended) {
    $at = [int] $clock.Elapsed.TotalSeconds
    if ($null -eq $folder -and -not (Test-Path $data)) { $folder = $at }
    if ($null -eq $server -and -not (Test-Server)) { $server = $at }
    if ($null -ne $server -and -not (@(& $wsl --list --running --quiet) -replace "`0", '' | Where-Object { $_.Trim() -eq 'Ubuntu' })) { $ended = $at }
    Start-Sleep -Milliseconds 500
  }
  Note 'note' "Uninstalled $as, in seconds: its folder in Windows went at $folder, its server at $server, WSL at $ended."
  Save-Left "uninstalled $as"
  [pscustomobject] @{ Folder = $folder; Server = $server; Wsl = $ended }
}

# A554: uninstalled, Ruddr leaves no agent running; put in again, it opens on
# your chats, the agents held for Resume all.
function Invoke-Gone {
  $script:package = $older
  Add-Trust (Join-Path $Packages 'Older.cer')
  Start-Day 'gone' 'Uninstalled, and put in again'
  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello before it goes' 'This reached me, 20 characters' 60
  }
  $named = 'grep RUDDR_APP ~/.config/systemd/user/ruddr-server.service'
  Note 'note' "Its server's unit names, before the update: '$(Get-Yours $named)'."
  Invoke-Update
  Test-Held "Its server's unit names the app's package." -As 'named' -Needs 'answers' {
    Wait-Until 60 { (Get-Yours $named) -like "*RUDDR_APP=windows:$family*" }
  }
  Test-Held 'Three minutes after an update, its server runs on.' -Needs 'named' {
    $was = Get-Yours 'systemctl --user show -p MainPID --value ruddr-server.service'
    Start-Sleep -Seconds 180
    (Test-Server) -and $was -eq (Get-Yours 'systemctl --user show -p MainPID --value ruddr-server.service')
  }
  Test-Held "The folder of a package whose drive is away is seen from WSL by its name." {
    $away = "$env:LOCALAPPDATA\Packages\Look.Away_0a1b2c3d4e5f6"
    & cmd.exe /c mklink /J $away 'C:\ruddr-look-away' | Out-Null
    $seen = Get-Yours "cd '$(ConvertTo-Linux "$env:LOCALAPPDATA\Packages")' && ls | grep -c ^Look.Away; [ -e Look.Away_0a1b2c3d4e5f6 ] && echo reached || echo away"
    & cmd.exe /c rmdir $away
    Note 'note' "From WSL, it is: $($seen -replace '\s+', ' ')."
    $seen -match '^1\s+away'
  }

  # With an agent in its turn, and the app closed, as Windows closes it.
  Enter-Box
  Send-Typed 'slow 600 as it goes'
  [Hand]::Press(0x11, 0x0D)
  Start-Sleep -Seconds 6
  Save-Step 'in-its-turn'
  Note 'note' "Before: $((Get-ServerLeft) -replace '\s*\n', ', ')."
  Test-Held 'Uninstalled with an agent at work, its server stops, a minute after its folder went.' -As 'gone' -Needs 'named' {
    $gone = Watch-Gone 'with an agent at work'
    $null -ne $gone.Server -and ($gone.Server - $gone.Folder) -ge 45 -and ($gone.Server - $gone.Folder) -le 200
  }
  Test-Held 'WSL then ends, as nothing holds it up.' -Needs 'gone' {
    -not (@(& $wsl --list --running --quiet) -replace "`0", '' | Where-Object { $_.Trim() -eq 'Ubuntu' })
  }
  Test-Held 'Its server, its command and the agents are gone; your data and hc stay.' -Needs 'gone' {
    $left = (Get-ServerLeft) -replace '\s*\n\s*', ', '
    Note 'note' "After: $left."
    $left.Trim().TrimEnd(',') -eq 'unit: 0, command: 0, files: 0, data: 1, boot: 0, hc: 1, agents: 0'
  }
  Save-Text 'gone.log' (Get-Yours 'journalctl --user --no-pager -o short -n 120')
  Save-LeftInside 'after it was uninstalled'

  Test-Held 'Installed again, it sets its server up anew, and says Ruddr is on this PC already, with Pair this app.' -As 'offered' -Needs 'gone' {
    Install-Ruddr $newer
    $opened = Open-Ruddr
    foreach ($at in 1..6) {
      Save-Foot "again-$at"
      if (Find-Shown (Get-AppWindow) 'Pair this app') { break }
      Start-Sleep -Seconds 5
    }
    $opened -and (Wait-Shown 'Ruddr is on this PC already' 180) -and (Find-Shown (Get-AppWindow) 'Pair this app')
  }
  Save-Foot 'again-offered'
  Test-Held 'One press of Pair this app opens on the chats that were there.' -As 'again' -Needs 'offered' {
    (Invoke-Named 'Pair this app') -and (Wait-Shown 'hello before it goes' 90)
  }
  Start-Sleep -Seconds 20
  Save-Foot 'again-paired'
  Save-Step 'again-chats'
  Test-Held 'The agent that was at work is held still, with Resume all.' -As 'held' -Needs 'again' {
    [bool] (Find-Shown (Get-AppWindow) 'Resume all') -and (Get-Yours 'pgrep -fc [b]in/claude').Trim() -eq '0'
  }
  Test-Held 'Resume all brings it back, and a message reaches it.' -As 'resumed' -Needs 'held' {
    if (-not (Invoke-Named 'Resume all')) { throw 'no button is there' }
    Start-Sleep -Seconds 3
    Save-Step 'resuming'
    if (-not (Wait-Until 90 { (Get-Yours 'pgrep -fc [b]in/claude').Trim() -ne '0' })) { throw 'no agent came back' }
    if (-not (Find-Box)) {
      Invoke-Click (Find-Shown (Get-AppWindow) 'hello before it goes')
      Wait-Until 10 { Find-Box } | Out-Null
    }
    Send-Words 'hello from the second time' 'This reached me, 26 characters' 90
  }
  Save-Step 'again-sent'

  # At rest, and closed before.
  Close-Ruddr
  Start-Sleep -Seconds 10
  Test-Held 'Uninstalled at rest, its server stops, a minute after its folder went.' -As 'gone at rest' -Needs 'again' {
    $gone = Watch-Gone 'at rest'
    $null -ne $gone.Server -and ($gone.Server - $gone.Folder) -ge 45 -and ($gone.Server - $gone.Folder) -le 200
  }
  Test-Held 'The same is gone, and the same stays.' -Needs 'gone at rest' {
    $left = (Get-ServerLeft) -replace '\s*\n\s*', ', '
    Note 'note' "After: $left."
    $left.Trim().TrimEnd(',') -eq 'unit: 0, command: 0, files: 0, data: 1, boot: 0, hc: 1, agents: 0'
  }
}

# Its demo, in a person's own session at $Scale: its first stop, its chats,
# light and dark, and a window made small.
function Invoke-Scale([int] $Scale) {
  Start-Part "at-$Scale" "At $Scale %"
  Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' AppsUseLightTheme 1 -Type DWord -ErrorAction SilentlyContinue
  if ($Scale -ne 100) {
    Note 'note' "The screen's scale made $Scale %, where 0 is done: $([Desk]::Rescale($Scale)). It offers $([Desk]::Scales() -join ', '), the last the one it has."
    Start-Sleep -Seconds 4
  }
  Note 'note' "As they signed in, $(@(Get-Ruddr).Count) of its programs ran."
  Test-Held "Ruddr opens there, at $Scale %." -As 'opens' { (Open-Anew) -and (Wait-Stop 'needs-wsl' 60) }
  $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  Note 'note' "The screen is $($bounds.Width)x$($bounds.Height), its window's scale $([int] ([Desk]::GetDpiForWindow((Get-Handle)) / 0.96)) %, at $([Desk]::PlaceOf((Get-Handle)))."
  Test-Held 'Try a demo opens its chats.' -As 'demo' -Needs 'opens' {
    (Invoke-Button 'Try a demo') -and (Wait-Shown 'Release notes' 30)
  }
  Start-Sleep -Seconds 3
  Save-Step 'demo'
  if (-not $script:done['demo']) { return }
  foreach ($chat in 'Map tiles', 'Search', 'Onboarding') {
    if (Invoke-Button $chat) { Start-Sleep -Seconds 3; Save-Step ($chat.ToLower() -replace ' ', '-') }
  }
  $window = Get-Handle
  $row = Find-Shown (Get-AppWindow) 'Map tiles'
  if ($row) {
    [Desk]::RightClick([int] ($row.Box.X + $row.Box.Width / 2), [int] ($row.Box.Y + $row.Box.Height / 2))
    Start-Sleep -Seconds 1
    Save-Step 'row-menu'
    [Hand]::Press(0x1B)
  }
  # Windows' own dark, which Ruddr follows, as it's open.
  $looks = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
  if (-not (Test-Path $looks)) { New-Item $looks -Force | Out-Null }
  Set-ItemProperty $looks AppsUseLightTheme 0 -Type DWord
  Set-ItemProperty $looks SystemUsesLightTheme 0 -Type DWord
  Start-Sleep -Seconds 3
  Save-Step 'dark-as-windows-turns'
  Set-Front | Out-Null
  # Ctrl+Shift+L: light, then dark.
  foreach ($turn in 'light', 'dark') {
    [Hand]::Press(0x11, 0x10, 0x4C)
    Start-Sleep -Seconds 2
    Save-Step "theme-$turn"
  }
  $by = $Scale / 100
  foreach ($size in @(960, 640), @(640, 480), @(420, 700), @(320, 400)) {
    [Desk]::MoveWindow($window, 0, 0, [int] ($size[0] * $by), [int] ($size[1] * $by), $true) | Out-Null
    Start-Sleep -Seconds 2
    Save-Step "small-$($size[0])x$($size[1])"
    Note 'note' "Asked for $($size[0])x$($size[1]) at $Scale %, it's at $([Desk]::PlaceOf($window))."
  }
  Close-Ruddr
}

# Readies harbor's next sign-in: this file run there with $flags, writing into
# $there, on a screen Windows draws at $scale, their own settings' and not the
# one's it's shown on. It leaves `over` there once it went through all of it, or
# `stopped`, with why, where an error ended it before that.
function Set-NextSignIn([string] $there, [string] $flags, [int] $scale) {
  New-Item -ItemType Directory -Force $there | Out-Null
  foreach ($file in 'look.ps1', 'first_look.ps1', 'package_look.ps1', 'day_look.ps1') {
    Copy-Item (Join-Path $PSScriptRoot $file) $work -Force
  }
  Copy-Item (Join-Path $Packages 'Ruddr.msix') $work -Force
  [System.IO.File]::WriteAllText("$work\day.ps1", (@(
        '$env:GITHUB_ACTIONS = ''true'''
        '$env:RUNNER_ENVIRONMENT = ''github-hosted'''
        'try {'
        "  & '$work\day_look.ps1' -Out '$there' -Packages '$work' $flags *> '$there\person.log'"
        "  New-Item -ItemType File '$there\over' | Out-Null"
        '} catch {'
        "  `"`$_`" | Out-File -Append '$there\person.log'"
        "  Set-Content '$there\stopped' `"`$_`" -Encoding UTF8"
        '}'
      ) -join "`r`n"))
  [System.IO.File]::WriteAllText("$work\day.cmd", (@(
        "reg add `"HKCU\Control Panel\Desktop`" /v LogPixels /t REG_DWORD /d $([int] (0.96 * $scale)) /f"
        'reg add "HKCU\Control Panel\Desktop" /v Win8DpiScaling /t REG_DWORD /d 1 /f'
        'reg add HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize /v AppsUseLightTheme /t REG_DWORD /d 1 /f'
        "reg add HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce /v RuddrLook /f /d `"cmd.exe /c start /min powershell.exe -NoProfile -ExecutionPolicy Bypass -File $work\day.ps1`""
      ) -join "`r`n"))
  $once = Start-Process cmd.exe -Credential $people['harbor'].Credential -LoadUserProfile `
    -WorkingDirectory $work -WindowStyle Hidden -PassThru -ArgumentList "/c $work\day.cmd"
  $once.WaitForExit(60000) | Out-Null
  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations' IgnoreClientDesktopScaleFactor 1 -Type DWord
  # A Windows Server opens its own manager as an administrator signs in.
  $manager = 'HKLM:\SOFTWARE\Microsoft\ServerManager'
  if (-not (Test-Path $manager)) { New-Item $manager -Force | Out-Null }
  Set-ItemProperty $manager DoNotOpenServerManagerAtLogon 1 -Type DWord
}

# Whether harbor's own run, which writes into $there, has ended, through all of
# it or not.
function Test-Ended([string] $there) { (Test-Path "$there\over") -or (Test-Path "$there\stopped") }

# Whether it went through all of it; throws why it stopped before that.
function Test-Whole([string] $there) {
  if (Test-Path "$there\stopped") { throw "it stopped: $(@(Get-Content "$there\stopped" -Encoding UTF8)[0])" }
  Test-Path "$there\over"
}

# Brings what harbor's own run wrote into $there, its logs named for $as.
function Copy-Theirs([string] $there, [string] $as) {
  Get-ChildItem $there -Include *.png, *.log -Recurse | ForEach-Object {
    $name = $_.Name
    if ($_.Extension -eq '.log') { $name = "$as-$name" }
    Copy-Item $_.FullName (Join-Path $Out $name)
  }
  foreach ($file in 'report.md', 'shown.txt') {
    if (Test-Path "$there\$file") {
      Add-Content -Path (Join-Path $Out $file) -Value (Get-Content "$there\$file" -Raw -Encoding UTF8) -Encoding UTF8
    }
  }
  $script:failed += @(Get-Content "$there\report.md" -ErrorAction SilentlyContinue |
      Where-Object { $_.StartsWith('- **failed**') }).Count
}

# harbor, signed in over Remote Desktop at $scale.
function Invoke-Person([int] $scale) {
  $there = Join-Path $env:PUBLIC "ruddr-look\day-$scale"
  Set-NextSignIn $there "-Scale $scale" $scale
  # The base of what mstsc.exe opens by its flags: the scale, for a Windows
  # that takes it, and a big desktop drawn whole in a small window.
  $base = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Default.rdp'
  if (Test-Path $base) { Remove-Item $base -Force }
  [System.IO.File]::WriteAllText($base, "desktopscalefactor:i:$scale`r`nsmart sizing:i:1`r`nprompt for credentials:i:0`r`n", [System.Text.Encoding]::Unicode)
  $desktop = $null
  try {
    $desktop = Open-SignIn 'harbor' 2560 1600
    if (-not (Wait-Until 60 { $null -ne (Get-SessionsOf 'harbor') })) {
      Save-Screen "at-$scale-not-signed-in"
      throw 'they never signed in'
    }
    Start-Sleep -Seconds 15
    Save-Screen "at-$scale-from-outside"
    Wait-Until 420 { Test-Ended $there } | Out-Null
    if (-not (Test-Path "$there\over")) { Save-Screen "at-$scale-not-over" }
  } catch {
    Note 'note' "harbor's session at $scale %: $_"
  } finally {
    Close-SignIn 'harbor' $desktop
  }
  Copy-Theirs $there "$scale"
  Test-Held "harbor went through all of it at $scale %." { Test-Whole $there }
}

# Draws all of the screens there are, as one picture.
function Save-Screens([string] $as) {
  $all = [System.Windows.Forms.SystemInformation]::VirtualScreen
  $picture = New-Object System.Drawing.Bitmap $all.Width, $all.Height
  $graphics = [System.Drawing.Graphics]::FromImage($picture)
  $graphics.CopyFromScreen($all.Location, [System.Drawing.Point]::Empty, $all.Size)
  $picture.Save((Join-Path $Out "$as.png"), [System.Drawing.Imaging.ImageFormat]::Png)
  $graphics.Dispose()
  $picture.Dispose()
}

# The screens as Windows has them now, the main one first.
function Get-Screens {
  Reset-Screens
  [System.Windows.Forms.Screen]::AllScreens | Sort-Object { -not $_.Primary } |
    ForEach-Object { "$($_.Bounds.X),$($_.Bounds.Y) $($_.Bounds.Width)x$($_.Bounds.Height)" }
}

# Whether the window's head, by its middle, is on one of the screens.
function Test-InSight {
  $box = (Get-AppWindow).Current.BoundingRectangle
  $head = New-Object System.Drawing.Point ([int] ($box.X + $box.Width / 2)), ([int] ($box.Y + 16))
  [bool] ([System.Windows.Forms.Screen]::AllScreens | Where-Object { $_.WorkingArea.Contains($head) })
}

# In harbor's own session, on two screens, the second gone midway.
function Invoke-TwoScreens {
  Start-Part 'screens' 'On two screens'
  Note-Each 'The screens' { Get-Screens }
  $second = [System.Windows.Forms.Screen]::AllScreens | Where-Object { -not $_.Primary } | Select-Object -First 1
  if (-not $second) { Note 'not shown' 'The rest of it.' 'Windows has one screen here'; return }
  Test-Held 'Ruddr opens there, and its demo.' -As 'opens' {
    (Open-Anew) -and (Wait-Stop 'needs-wsl' 60) -and (Invoke-Button 'Try a demo') -and (Wait-Shown 'Release notes' 30)
  }
  Save-Screens 'screens-opened'
  $x = $second.Bounds.X; $y = $second.Bounds.Y
  [Desk]::MoveWindow((Get-Handle), ($x + 60), ($y + 60), 1000, 760, $true) | Out-Null
  Start-Sleep -Seconds 2
  Test-Held 'Moved to the second screen, a menu opens there, by its row.' -Needs 'opens' {
    $row = Find-Shown (Get-AppWindow) 'Map tiles'
    [Desk]::RightClick([int] ($row.Box.X + $row.Box.Width / 2), [int] ($row.Box.Y + $row.Box.Height / 2))
    Start-Sleep -Seconds 1
    Save-Screens 'screens-menu-on-the-second'
    [Hand]::Press(0x1B)
    $row.Box.X -ge $x
  }
  Test-Held 'Maximize fills the screen it is on.' -Needs 'opens' {
    Invoke-Bar 'Maximize' | Out-Null
    Start-Sleep -Seconds 2
    Save-Screens 'screens-maximized-on-the-second'
    $box = (Get-AppWindow).Current.BoundingRectangle
    Note 'note' "Maximized there, it's at $([Desk]::PlaceOf((Get-Handle)))."
    [Math]::Abs($box.X - $x) -le 12 -and [Math]::Abs($box.Width - $second.Bounds.Width) -le 24
  }
  foreach ($how in 'maximized', 'as it was') {
    if ($how -ne 'maximized') { Invoke-Bar 'Maximize' | Out-Null; Start-Sleep -Seconds 2 }
    Test-Held "Closed there, $how, and opened again, it's on the second screen still." -Needs 'opens' {
      $was = [Desk]::PlaceOf((Get-Handle))
      Invoke-Bar 'Close' | Out-Null
      Wait-Until 20 { -not (Get-Ruddr) } | Out-Null
      Open-Ruddr | Out-Null
      Start-Sleep -Seconds 4
      $now = [Desk]::PlaceOf((Get-Handle))
      Note 'note' "It was at $was, and is at $now."
      Save-Screens "screens-opened-again-$($how -replace ' ', '-')"
      $now -eq $was
    }
  }
  # The second screen goes, as a laptop's does when it's undocked.
  New-Item -ItemType File -Force (Join-Path $Out 'one-screen') | Out-Null
  $gone = Wait-Until 90 { @(Get-Screens).Count -eq 1 }
  Note-Each 'The screens then' { Get-Screens }
  if (-not $gone) { Note 'not shown' 'With the second screen gone, its window is in sight on the first.' 'Windows has both still'; return }
  Start-Sleep -Seconds 5
  Test-Held 'With the second screen gone, its window is in sight on the first.' -Needs 'opens' { Test-InSight }
  Save-Screens 'screens-second-gone'
  Test-Held 'Closed and opened then, it is too.' -Needs 'opens' {
    Close-Ruddr
    (Open-Ruddr) -and (Wait-Until 5 { Test-InSight })
  }
  Save-Screens 'screens-second-gone-opened-again'
  Close-Ruddr
}

# harbor signs in from WSL, on two screens of Linux's own, then on one of
# them.
function Invoke-Screens {
  Start-Part 'two' 'Two screens, by FreeRDP in WSL'
  $linux = 'Ubuntu-24.04'
  & "$env:SystemRoot\System32\wsl.exe" --install $linux --no-launch --web-download | Out-Host
  & $wsl -d $linux -u root --exec sh -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update -qq; apt-get install -y -qq freerdp3-x11 xvfb x11-xserver-utils' *> (Join-Path $Out 'freerdp-install.log')
  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' fDenyTSConnections 0
  Start-Service TermService
  Get-NetFirewallRule -Name 'RemoteDesktop-*' | Enable-NetFirewallRule
  $there = Join-Path $env:PUBLIC 'ruddr-look\screens'
  Set-NextSignIn $there '-Screens' 100
  # WSL's side of the network is one Windows' firewall holds public.
  Get-NetFirewallRule -Name 'RemoteDesktop-*' | Set-NetFirewallRule -Profile Any
  $key = $people['harbor'].Credential.GetNetworkCredential().Password
  # Two of 1440x900 and 1280x900, side by side, or the first alone. What each
  # says goes into a file of its own, which holds up nobody.
  [System.IO.File]::WriteAllText("$work\two.sh", (@(
        'exec > "$2" 2>&1 < /dev/null'
        'export DISPLAY=:9'
        'if [ "$1" = two ]; then'
        '  Xvfb :9 +xinerama -extension RANDR -screen 0 1440x900x24 -screen 1 1280x900x24 & sleep 3'
        '  screens=/multimon'
        'else Xvfb :9 -screen 0 1440x900x24 & sleep 3; screens=/size:1440x900; fi'
        'xfreerdp3 /list:monitor'
        'host=$(ip route show default | cut -d" " -f3)'
        'timeout 10 bash -c ": < /dev/tcp/$host/3389" && echo "$host answers" || echo "$host does not answer"'
        'xfreerdp3 "/v:$host" /u:harbor "/p:$RUDDR_KEY" /cert:ignore $screens /network:lan'
        'echo "it ended with $?"'
      ) -join "`n"))
  $script = ConvertTo-Linux "$work\two.sh"
  $env:RUDDR_KEY = $key
  $env:WSLENV = 'RUDDR_KEY'
  $clients = @()
  try {
    $clients += Start-Process $wsl -WindowStyle Hidden -PassThru `
      -ArgumentList "-d $linux -u root --exec bash $script two $(ConvertTo-Linux "$work\freerdp-two.log")"
    if (-not (Wait-Until 90 { $null -ne (Get-SessionsOf 'harbor') })) { throw 'they never signed in' }
    Wait-Until 420 { (Test-Path "$there\one-screen") -or (Test-Ended $there) } | Out-Null
    if ((Test-Path "$there\one-screen") -and -not (Test-Ended $there)) {
      # The same session, taken over from one screen.
      & $wsl -d $linux -u root --exec pkill -x xfreerdp3
      Start-Sleep -Seconds 5
      & $wsl -d $linux -u root --exec pkill -x Xvfb
      Start-Sleep -Seconds 2
      $clients += Start-Process $wsl -WindowStyle Hidden -PassThru `
        -ArgumentList "-d $linux -u root --exec bash $script one $(ConvertTo-Linux "$work\freerdp-one.log")"
      Wait-Until 240 { Test-Ended $there } | Out-Null
    }
  } catch {
    Note 'note' "harbor's session on two screens: $_"
  } finally {
    Close-SignIn 'harbor' $null
    & $wsl --terminate $linux | Out-Null
    $clients | Where-Object { -not $_.HasExited } | Stop-Process -Force
    foreach ($how in 'two', 'one') {
      $log = "$work\freerdp-$how.log"
      if (Test-Path $log) { Save-Text "freerdp-$how.log" (Get-Content $log -Raw).Replace($key, '') }
    }
  }
  Copy-Theirs $there 'screens'
  Test-Held 'harbor went through all of it on two screens.' { Test-Whole $there }
}

# Opens Remote Desktop as look_steps.ps1 does, on a desktop of $width by
# $height.
function Open-SignIn([string] $name, [int] $width, [int] $height) {
  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' fDenyTSConnections 0
  Start-Service TermService
  $client = 'HKCU:\Software\Microsoft\Terminal Server Client'
  if (-not (Test-Path $client)) { New-Item $client | Out-Null }
  Set-ItemProperty $client AuthenticationLevelOverride 0 -Type DWord
  $there = $people[$name].Credential.GetNetworkCredential()
  [SignIns]::Keep('TERMSRV/127.0.0.2', "$($there.Domain)\$($there.UserName)", $there.Password)
  Hide-Windows
  return Start-Process mstsc.exe -ArgumentList "/v:127.0.0.2 /w:$width /h:$height" -PassThru
}

function Invoke-Looks {
  Start-Part 'looks' 'Its look at each scale'
  Save-Machine
  Remove-Wsl
  # Here, whose screen takes a scale, up to what 1920x1080 offers; and 200 %
  # on harbor's, which is larger, where a remote screen takes one.
  foreach ($each in 100, 150, 175) { Invoke-Scale $each }
  [Desk]::Rescale(100) | Out-Null
  Invoke-Person 200
}

# Closes Ruddr by its own button and opens it again: where its window stands
# then, in Windows' own pixels, and what Ruddr had kept of it.
function Get-PlaceAgain([scriptblock] $Meanwhile = {}) {
  Invoke-Bar 'Close' | Out-Null
  if (-not (Wait-Until 20 { -not (Get-Ruddr) })) { throw "Close didn't end it" }
  Note-Each 'It kept' { Get-Content (Get-KeptFile) -Raw }
  & $Meanwhile | Out-Null
  Open-Ruddr | Out-Null
  Start-Sleep -Seconds 5
  [Desk]::PlaceOf((Get-Handle))
}

# The file Ruddr keeps its window's place in, its package's own.
function Get-KeptFile {
  (Get-Item "$env:LOCALAPPDATA\Packages\*\LocalState\ruddr\window.json" | Select-Object -First 1).FullName
}

# Makes the screen's scale $percent, as Settings does.
function Set-Scale([int] $percent) {
  $said = [Desk]::Rescale($percent)
  Start-Sleep -Seconds 4
  Note 'note' "The screen's scale made $percent %, where 0 is done: $said."
}

# Stands the window at a place, as a window tool does, not maximized.
function Move-Ruddr([int] $left, [int] $top, [int] $width, [int] $height) {
  [Desk]::ShowWindow((Get-Handle), 9) | Out-Null
  [Desk]::MoveWindow((Get-Handle), $left, $top, $width, $height, $true) | Out-Null
  Start-Sleep -Seconds 2
}

# Whether the window stood at $is as $should says, both said.
function Test-Place([string] $should, [string] $is) {
  Note 'note' "It should stand at $should, and stands at $is."
  $is -eq $should
}

# Where the window opens (A548): at the pixels it was left at, at each scale;
# and with its one screen's scale changed while Ruddr was closed, as big to
# the eye. A runner has no second screen for it to cross to.
function Invoke-Kept {
  Start-Part 'kept' 'Where its window opens'
  Save-Machine
  Remove-Wsl
  Test-Held 'Ruddr opens.' -As 'opens' { (Open-Anew) -and (Wait-Stop 'needs-wsl' 60) }
  Note 'note' "It first stands at $([Desk]::PlaceOf((Get-Handle)))."
  Save-Step 'opened-first'
  foreach ($scale in 100, 150) {
    if ($scale -ne 100) { Set-Scale $scale }
    Test-Held "At $scale %, moved, closed and opened again, it stands at the pixels it was left at." -Needs 'opens' {
      Move-Ruddr 301 121 1101 761
      $was = [Desk]::PlaceOf((Get-Handle))
      Test-Place $was (Get-PlaceAgain)
    }
    Save-Step "moved-at-$scale"
    Test-Held "At $scale %, maximized, closed and opened again, it's maximized, and Restore down gives its place back." -Needs 'opens' {
      Move-Ruddr 321 141 1001 701
      $was = [Desk]::PlaceOf((Get-Handle))
      Invoke-Bar 'Maximize' | Out-Null
      Start-Sleep -Seconds 2
      $most = [Desk]::PlaceOf((Get-Handle))
      $same = Test-Place $most (Get-PlaceAgain)
      Save-Step "maximized-at-$scale"
      Invoke-Bar 'Maximize' | Out-Null
      Start-Sleep -Seconds 2
      (Test-Place $was ([Desk]::PlaceOf((Get-Handle)))) -and $same -and $most -like '*maximized'
    }
    Test-Held "At $scale %, on the left half of the screen by Win+Left, closed and opened again, it stands there still." -Needs 'opens' {
      Set-Front | Out-Null
      [Hand]::Press(0x5B, 0x25)
      Start-Sleep -Seconds 2
      [Hand]::Press(0x1B)
      Start-Sleep -Seconds 1
      $was = [Desk]::PlaceOf((Get-Handle))
      Test-Place $was (Get-PlaceAgain)
    }
    Save-Step "left-half-at-$scale"
  }
  Test-Held 'Left at 150 %, and opened with the screen at 100 %, it stands where it was, two thirds as big.' -Needs 'opens' {
    Move-Ruddr 300 120 1200 750
    Test-Place '300,120 800x500' (Get-PlaceAgain { Set-Scale 100 })
  }
  Save-Step 'from-150-at-100'
  Test-Held 'Left at 100 %, and opened with the screen at 150 %, it stands where it was, half as big again.' -Needs 'opens' {
    Move-Ruddr 300 120 800 500
    Test-Place '300,120 1200x750' (Get-PlaceAgain { Set-Scale 150 })
  }
  Save-Step 'from-100-at-150'
  Test-Held 'A place an earlier Ruddr kept, in its own pixels, 200, 80, 700 by 500 at 150 %, opens there.' -Needs 'opens' {
    Test-Place '300,120 1050x750' (Get-PlaceAgain {
        [System.IO.File]::WriteAllText((Get-KeptFile), '{"x":200.0,"y":80.0,"width":700.0,"height":500.0,"maximized":false}')
      })
  }
  Save-Step 'from-an-earlier-one'
  [Desk]::Rescale(100) | Out-Null
}

# Opens $line by Windows' own Run dialog, with real keys: Windows gives the
# front only to what you started by a press. With $Meanwhile, what's done just
# before its Enter.
function Open-ByRun([string] $line, [scriptblock] $Meanwhile = {}) {
  Set-Clip $line
  [Hand]::Press(0x5B, 0x52)
  Start-Sleep -Milliseconds 1500
  [Hand]::Press(0x11, 0x41)
  [Hand]::Press(0x11, 0x56)
  Start-Sleep -Milliseconds 500
  & $Meanwhile | Out-Null
  [Hand]::Press(0x0D)
}

# Another window in front of Ruddr's, over it.
function Open-Over {
  Open-ByRun 'notepad.exe'
  Start-Sleep -Seconds 3
  if ([Desk]::Ruddrs() -contains [Hand]::GetForegroundWindow()) { throw "Ruddr's is in front still" }
}
function Close-Over { Get-Process -Name notepad -ErrorAction SilentlyContinue | Stop-Process -Force }

function Get-Ids { (@(Get-Ruddr | ForEach-Object { $_.Id } | Sort-Object) -join ', ') }

# How $window stands, and whether it's the one in front.
function Get-StandOf([IntPtr] $window) {
  $how = if (-not [Desk]::IsWindowVisible($window)) { 'hidden' } elseif ([Hand]::GetForegroundWindow() -eq $window) { 'in front' } else { 'behind' }
  "$how, at $([Desk]::PlaceOf($window))"
}

# Opens Ruddr again by $line, and whether the same ones run then, none came
# meanwhile with a window, and $window stands as $should.
function Test-Again([string] $line, [IntPtr] $window, [string] $should, [int] $seconds = 6) {
  $before = Get-Ids
  $windows = [Desk]::Ruddrs().Count
  $was = Get-StandOf $window
  [Desk]::Watch()
  Open-ByRun $line
  Start-Sleep -Seconds $seconds
  $seen = [Desk]::Seen()
  $after = Get-Ids
  $now = Get-StandOf $window
  $most = ($seen | ForEach-Object { ($_ -replace '^.*windows of ', '') } | ForEach-Object { if ($_ -eq 'none') { 0 } else { @($_ -split ', ').Count } } | Measure-Object -Maximum).Maximum
  Note 'note' "$before ran, its window $was. After: $after, $now. At most $most windows meanwhile: $($seen -join ' | ')."
  $after -eq $before -and $most -eq $windows -and $now -eq $should
}

# One Ruddr a person (A535): opened again however it stands, five at once, as
# it closes, while it hangs, and beside one with places of its own; and
# Reopen's own way, which only an app with no package takes.
function Invoke-One {
  Start-Part 'one' 'Opened again while it runs'
  Save-Machine
  Remove-Wsl
  $temp = Join-Path $env:PUBLIC 'ruddr-look'
  New-Item $temp -ItemType Directory -Force | Out-Null
  Test-Held 'Ruddr opens.' -As 'opens' { (Open-Anew) -and (Wait-Stop 'needs-wsl' 60) }
  Move-Ruddr 300 120 1100 700
  $window = Get-Handle
  $place = [Desk]::PlaceOf($window)
  # Not $line, which Test-Held calls its own.
  $again = "shell:AppsFolder\$aumid"
  Test-Held 'Behind another window, it comes in front, where it was.' -Needs 'opens' {
    Open-Over
    Save-Step 'behind'
    Test-Again $again $window "in front, at $place"
  }
  Save-Step 'from-behind'
  Close-Over
  Test-Held 'Minimized, it comes back, where it was.' -Needs 'opens' {
    [Desk]::ShowWindow($window, 6) | Out-Null
    Start-Sleep -Seconds 1
    Test-Again $again $window "in front, at $place"
  }
  Save-Step 'from-minimized'
  Test-Held 'Maximized, then minimized, it comes back maximized.' -Needs 'opens' {
    [Desk]::ShowWindow($window, 3) | Out-Null
    Start-Sleep -Seconds 1
    $most = [Desk]::PlaceOf($window)
    [Desk]::ShowWindow($window, 6) | Out-Null
    Start-Sleep -Seconds 1
    Test-Again $again $window "in front, at $most"
  }
  Save-Step 'from-maximized'
  [Desk]::ShowWindow($window, 9) | Out-Null
  Start-Sleep -Seconds 1
  Test-Held 'Hidden, as in the corner of the taskbar, it shows again.' -Needs 'opens' {
    [Desk]::ShowWindow($window, 0) | Out-Null
    Start-Sleep -Seconds 1
    Test-Again $again $window "in front, at $place"
  }
  Save-Step 'from-hidden'
  $five = Join-Path $temp 'five.cmd'
  Set-Content $five -Value (@('@echo off') + (1..5 | ForEach-Object { "start `"`" `"$again`"" })) -Encoding ASCII
  Test-Held 'Opened five times at once, one runs, with one window.' -Needs 'opens' {
    Open-Over
    Test-Again $five $window "in front, at $place" 10
  }
  Save-Step 'five-over-it'
  Close-Over
  Test-Held 'Closed to nothing, then opened five times at once, one runs, with one window.' -Needs 'opens' {
    Invoke-Bar 'Close' | Out-Null
    if (-not (Wait-Until 20 { -not (Get-Ruddr) })) { throw "Close didn't end it" }
    [Desk]::Watch()
    Open-ByRun $five
    Start-Sleep -Seconds 15
    $seen = [Desk]::Seen()
    $many = [Desk]::Ruddrs().Count
    Note 'note' "$(Get-Ids) runs, with $many windows. Meanwhile: $($seen -join ' | ')."
    @(Get-Ruddr).Count -eq 1 -and $many -eq 1
  }
  Save-Step 'five-from-none'
  Test-Held 'Opened just as it closes, one runs.' -Needs 'opens' {
    $before = Get-Ids
    $window = Get-Handle
    [Desk]::Watch()
    Open-ByRun $again { [Desk]::PostMessageW($window, 0x10, [IntPtr]::Zero, [IntPtr]::Zero) }
    Start-Sleep -Seconds 10
    $seen = [Desk]::Seen()
    Note 'note' "$before ran, and $(Get-Ids) after: $($seen -join ' | ')."
    @(Get-Ruddr).Count -eq 1 -and (Get-Ids) -ne $before -and (Test-Window)
  }
  Save-Step 'as-it-closes'
  Test-Held 'While it hangs, a new one opens; and the first ends once it answers again.' -Needs 'opens' {
    $hung = Get-Ruddr | Select-Object -First 1
    # From programs beside this one, both of them: with Ruddr held, whatever
    # here asks a window for something can wait on it, and then never let it go
    # on, as in the first walk. The new start is asked for before the hold.
    $later = Join-Path $temp 'later.cmd'
    Set-Content $later -Value @('@echo off', 'ping -n 9 127.0.0.1 >nul', "start `"`" `"$again`"") -Encoding ASCII
    $holds = Join-Path $temp 'hold.ps1'
    Set-Content $holds -Encoding UTF8 -Value @'
param([int] $Id, [string] $To)
$held = Add-Type -PassThru -Name Held -Namespace Look -MemberDefinition '[DllImport("ntdll.dll")] public static extern int NtSuspendProcess(IntPtr process); [DllImport("ntdll.dll")] public static extern int NtResumeProcess(IntPtr process);'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$app = Get-Process -Id $Id
$held::NtSuspendProcess($app.Handle) | Out-Null
Start-Sleep -Seconds 22
try {
  $all = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $picture = New-Object System.Drawing.Bitmap $all.Width, $all.Height
  [System.Drawing.Graphics]::FromImage($picture).CopyFromScreen($all.Location, [System.Drawing.Point]::Empty, $all.Size)
  $picture.Save($To)
} finally { $held::NtResumeProcess($app.Handle) | Out-Null }
'@
    [Desk]::Watch()
    Open-ByRun $later
    Start-Sleep -Seconds 1
    $holder = Start-Process powershell.exe -WindowStyle Hidden -PassThru `
      -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$holds`" -Id $($hung.Id) -To `"$(Join-Path $Out 'one-beside-one-that-hangs.png')`""
    if (-not $holder.WaitForExit(90000)) { throw 'what holds it never let it go on' }
    $ended = Wait-Until 15 { -not (Get-Process -Id $hung.Id -ErrorAction SilentlyContinue) }
    Start-Sleep -Seconds 1
    $seen = [Desk]::Seen()
    Note 'note' "$($hung.Id) hung for 22 s, and $(Get-Ids) runs once it went on: $($seen -join ' | ')."
    $now = Get-Ids
    $beside = $seen | Where-Object { $_ -match "^\d+ ms: 2 run \(.*\b$($hung.Id)\b" -and $_ -match "\b$now(,|$)" }
    [bool] $beside -and $ended -and @(Get-Ruddr).Count -eq 1
  }
  Save-Step 'the-one-that-stays'

  # The same build with no package keeps its files in a folder of its own.
  $copy = 'C:\ruddr-copy'
  Copy-Item $installed.InstallLocation $copy -Recurse
  $exe = "$copy\ruddr.exe"
  $script:beside = [IntPtr]::Zero
  Test-Held 'One with places of its own opens beside it.' -As 'beside' -Needs 'opens' {
    $before = @([Desk]::Ruddrs())
    Open-ByRun $exe
    $came = Wait-Until 60 { @(Get-Ruddr | Where-Object { $_.MainWindowHandle -ne 0 }).Count -eq 2 }
    Start-Sleep -Seconds 3
    $script:beside = [Desk]::Ruddrs() | Where-Object { $before -notcontains $_ } | Select-Object -First 1
    Note 'note' "$(Get-Ids) run, with $([Desk]::Ruddrs().Count) windows."
    $came
  }
  Save-Step 'beside'
  Test-Held 'And opened again, each brings its own forward.' -Needs 'beside' {
    $first = Test-Again $exe $script:beside "in front, at $([Desk]::PlaceOf($script:beside))"
    $yours = [Desk]::Ruddrs() | Where-Object { $_ -ne $script:beside } | Select-Object -First 1
    (Test-Again $again $yours "in front, at $([Desk]::PlaceOf($yours))") -and $first
  }
  Test-Held 'Your sign-in, after a restart it asked for, leaves the one that runs as it is.' -Needs 'beside' {
    [Desk]::ShowWindow($script:beside, 6) | Out-Null
    Start-Sleep -Seconds 1
    $mark = "$env:LOCALAPPDATA\ruddr\open-again"
    Set-Content $mark ''
    $before = Get-Ids
    Open-ByRun "$exe --sign-in-start"
    $taken = Wait-Until 10 { -not (Test-Path $mark) }
    Start-Sleep -Seconds 5
    Note 'note' "$before ran, and $(Get-Ids) after, its mark taken: $taken. Its window: $(Get-StandOf $script:beside)."
    $taken -and (Get-Ids) -eq $before -and [Desk]::IsIconic($script:beside)
  }

  # Reopen, with that one alone.
  Test-Held 'Reopen puts the new one in the place of the old, with never none nor two left.' -As 'reopened' -Needs 'beside' {
    Get-Ruddr | Where-Object { $_.Path -ne $exe } | Stop-Process -Force
    [Desk]::ShowWindow($script:beside, 9) | Out-Null
    Start-Sleep -Seconds 1
    $before = Get-Ids
    $was = [Desk]::PlaceOf($script:beside)
    # As an install leaves it, over the one that runs.
    Set-Content "$copy\ruddr.build" 'another-build' -Encoding ASCII
    if (-not (Wait-Until 20 { Find-Shown (Get-AppWindow) 'Reopen' })) { throw 'no Reopen came' }
    Save-Step 'reopen'
    [Desk]::Watch()
    Invoke-Button 'Reopen' | Out-Null
    Start-Sleep -Seconds 12
    $seen = [Desk]::Seen()
    $now = [Desk]::PlaceOf((Get-Handle))
    Note 'note' "$before ran at $was, and $(Get-Ids) after at ${now}: $($seen -join ' | ')."
    -not ($seen | Where-Object { $_ -like '*: 0 run*' }) -and @(Get-Ruddr).Count -eq 1 -and (Get-Ids) -ne $before -and $now -eq $was
  }
  Save-Step 'reopened'
  Test-Held 'Opened again after Reopen, the new one comes forward.' -Needs 'reopened' {
    $window = Get-Handle
    $was = [Desk]::PlaceOf($window)
    [Desk]::ShowWindow($window, 6) | Out-Null
    Start-Sleep -Seconds 1
    Test-Again $exe $window "in front, at $was"
  }
  Save-Step 'reopened-and-again'
  Get-Ruddr | Stop-Process -Force
  Test-Held 'Your sign-in, after a restart it asked for, opens it where none runs.' -Needs 'beside' {
    if (-not (Wait-Until 10 { -not (Get-Ruddr) })) { throw 'one still runs' }
    $mark = "$env:LOCALAPPDATA\ruddr\open-again"
    Set-Content $mark ''
    Open-ByRun "$exe --sign-in-start"
    $came = Wait-Until 60 { Get-Ruddr | Where-Object { $_.MainWindowHandle -ne 0 } }
    Start-Sleep -Seconds 3
    Note 'note' "$(Get-Ids) runs, with $([Desk]::Ruddrs().Count) windows, its mark taken: $(-not (Test-Path $mark))."
    $came -and @(Get-Ruddr).Count -eq 1
  }
  Save-Step 'from-your-sign-in'
  Get-Ruddr | Stop-Process -Force

  # What leaves its button in the taskbar with no effect (A549) comes first.
  Start-Day 'one' 'Opened again after it called you'
  Stop-DoNotDisturb
  Set-Front | Out-Null
  if (Find-Box) { Clear-Box }
  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello from the first chat' 'This reached me, 25 characters' 60
  }
  # Whether its view has the keys then, which being in front doesn't say (A552).
  Test-Held 'Minimized from its box and opened again, it takes what you type.' -Needs 'answers' {
    Enter-Box
    [Desk]::ShowWindow((Get-Handle), 6) | Out-Null
    Start-Sleep -Seconds 1
    Open-ByRun "shell:AppsFolder\$aumid"
    Start-Sleep -Seconds 5
    Send-Typed 'typed as it came back'
    Wait-Shown 'typed as it came back' 10
  }
  Save-Step 'typed-as-it-came-back'
  Clear-Box
  Test-Held 'Minimized, and called by an answer, it comes back, where it was.' -Needs 'answers' {
    $window = Get-Handle
    $was = [Desk]::PlaceOf($window)
    Enter-Box
    Send-Typed 'slow 15 please'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 2
    [Desk]::ShowWindow($window, 6) | Out-Null
    if (-not (Wait-Toast 'called' 60)) { throw 'no notification came' }
    Test-Again "shell:AppsFolder\$aumid" $window "in front, at $was"
  }
  Save-Step 'after-a-call'
  Save-Day
}

# What the windows of the class $kind say by IAccessible, or their parts of the
# class $part: UI Automation reads none of the icons in Windows 10's taskbar.
function Get-ReadIn([string] $kind, [string] $part = '') {
  foreach ($handle in [Hand]::ShownWindows()) {
    if ([Desk]::KindOf($handle) -ne $kind) { continue }
    $ones = @(if ($part) { [Desk]::Inside($handle, $part) } else { $handle })
    foreach ($one in $ones) {
      foreach ($each in [Reader]::Read($one)) {
        $box = New-Object System.Windows.Rect $each.X, $each.Y, $each.Width, $each.Height
        [pscustomobject] @{ Name = $each.Name; Box = $box; Area = $box.Width * $box.Height; Element = $null }
      }
    }
  }
}

# Ruddr's icon by the clock: under ^ where Windows keeps a new one, or in the
# taskbar itself. Its button there has more in its name than Ruddr's alone.
function Find-Icon {
  foreach ($kind in 'TopLevelWindowForOverflowXamlIsland', 'NotifyIconOverflowWindow', 'Shell_TrayWnd') {
    $found = Get-Icons $kind | Sort-Object Area | Select-Object -First 1
    if ($found) { return $found }
  }
}
function Get-Icons([string] $kind) {
  @(Get-ShownIn $kind) + @(Get-ReadIn $kind 'ToolbarWindow32') | Where-Object { $_.Name.Trim() -eq 'Ruddr' }
}

# How many icons of its stand by the clock, each at a place of its own: one a
# Ruddr that ended left there would be another.
function Measure-Icons {
  $all = 'TopLevelWindowForOverflowXamlIsland', 'NotifyIconOverflowWindow', 'Shell_TrayWnd' | ForEach-Object { Get-Icons $_ }
  @($all | ForEach-Object { "$([int] ($_.Box.X / 16)),$([int] ($_.Box.Y / 16))" } | Sort-Object -Unique).Count
}

# The taskbar's ^, by its name, or on Windows 10, where it has none, by its
# place: the one button beside the icons.
function Find-Chevron {
  $named = Get-ShownIn 'Shell_TrayWnd' | Where-Object { $_.Name -match 'hidden icons|Chevron' } | Select-Object -First 1
  if ($named) { return $named }
  foreach ($handle in [Hand]::ShownWindows()) {
    if ([Desk]::KindOf($handle) -ne 'Shell_TrayWnd') { continue }
    foreach ($icons in [Desk]::Inside($handle, 'TrayNotifyWnd')) {
      foreach ($button in [Desk]::Inside($icons, 'Button')) {
        $at = [Desk]::BoxOf($button)
        if ($at[2] -gt 0) { return [pscustomobject] @{ Name = '^'; Box = New-Object System.Windows.Rect $at[0], $at[1], $at[2], $at[3] } }
      }
    }
  }
}

# A notification stands over what ^ opens, and takes a click meant for an icon
# there: it goes from the screen by itself, with the pointer off it.
function Wait-NoneOver {
  $heading = (Get-Toast).Heading
  if (-not $heading) { return }
  [Desk]::Hover(960, 300)
  if (-not (Wait-Until 60 { -not (Find-Shown (Get-ShellWindows) $heading) })) { throw "'$heading' still stands over the corner" }
  Start-Sleep -Seconds 1
}

# Opens what's under ^, and gives the icon there, or none in 5 s.
function Open-Corner {
  Wait-NoneOver
  $there = Find-Icon
  if ($there) { return $there }
  $corner = Find-Chevron
  if (-not $corner) {
    Save-Text 'corner.txt' (Get-ShownIn 'Shell_TrayWnd' | ForEach-Object { "$($_.Name) $($_.Box)" })
    throw 'the taskbar has no ^'
  }
  Invoke-Click $corner
  $script:icon = $null
  Wait-Until 5 { $script:icon = Find-Icon; $script:icon } | Out-Null
  if (-not $script:icon) {
    foreach ($kind in 'TopLevelWindowForOverflowXamlIsland', 'NotifyIconOverflowWindow') {
      $has = @(Get-ShownIn $kind) + @(Get-ReadIn $kind 'ToolbarWindow32')
      Save-Text 'corner.txt' "$kind has: $(($has | ForEach-Object { $_.Name }) -join ' | ')"
    }
  }
  return $script:icon
}

# What's under ^ put away, where it's open.
function Close-Corner {
  if ('TopLevelWindowForOverflowXamlIsland', 'NotifyIconOverflowWindow' | Where-Object { Get-ShownIn $_ }) {
    [Hand]::Press(0x1B)
    Start-Sleep -Seconds 1
  }
}

# The rows of the icon's menu, by a right click on it.
function Open-IconMenu {
  $on = Open-Corner
  if (-not $on) { throw 'no icon of its is by the clock' }
  [Desk]::RightClick([int] ($on.Box.X + $on.Box.Width / 2), [int] ($on.Box.Y + $on.Box.Height / 2))
  Wait-Until 5 { Get-ReadIn '#32768' } | Out-Null
  @(Get-ReadIn '#32768' | Where-Object { $_.Name -ne 'Context' })
}

function Invoke-IconMenu([string] $row) {
  $rows = Open-IconMenu
  $found = $rows | Where-Object { $_.Name -eq $row } | Select-Object -First 1
  if (-not $found) { throw "its menu has no ${row}: $(($rows | ForEach-Object { $_.Name }) -join ', ')" }
  Invoke-Click $found
}

# Whether Ruddr stands closed: it runs, and its window isn't shown.
function Test-Closed { (Get-Ruddr) -and -not (@([Desk]::Ruddrs()) | Where-Object { [Desk]::IsWindowVisible($_) }) }

# Whether the Close of $window is red, as under the pointer.
function Test-CloseLit([IntPtr] $window) {
  $at = [Desk]::BoxOf($window)
  $spot = New-Object System.Drawing.Bitmap 1, 1
  $graphics = [System.Drawing.Graphics]::FromImage($spot)
  $graphics.CopyFromScreen(($at[0] + $at[2] - 20), ($at[1] + 14), 0, 0, $spot.Size)
  $color = $spot.GetPixel(0, 0)
  $graphics.Dispose()
  $spot.Dispose()
  Note 'note' "Its Close is $($color.R), $($color.G), $($color.B), with the pointer elsewhere."
  $color.R -gt 150 -and $color.G -lt 90 -and $color.B -lt 90
}

# Closes its window as you do, and whether it's closed, running on, in 10 s.
function Close-ByX {
  Invoke-Bar 'Close' | Out-Null
  Wait-Until 10 { Test-Closed }
}

# Ruddr's window, open on its box: the one it has, or a new one's where a step
# before ended it.
function Get-Opened {
  if (-not (Test-Window)) {
    Close-Corner
    Open-Ruddr | Out-Null
  }
  if (-not (Wait-Until 60 { Find-Box })) { Note 'note' "Ruddr didn't open on its box; $(Get-Ids) runs." }
  Get-Handle
}

# Ruddr with its window closed (A546): what says so, its icon and its menu;
# what calls you then, and each way back; its end by Quit; how it answers
# Windows as you sign out; and a new version, by Windows and by itself.
function Invoke-ByTheClock {
  Start-Day 'closed' 'With its window closed'
  Stop-DoNotDisturb
  Set-Front | Out-Null
  if (Find-Box) { Clear-Box }
  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello from the first chat' 'This reached me, 25 characters' 60
  }
  Move-Ruddr 300 120 1100 700
  $window = Get-Handle
  $place = [Desk]::PlaceOf($window)
  $start = "shell:AppsFolder\$aumid"
  Clear-Toasts

  Test-Held 'Closed for the first time, its window goes, Ruddr runs on, and the system says so.' -As 'closed' -Needs 'answers' {
    Enter-Box
    Send-Typed 'words I began'
    Start-Sleep -Seconds 2
    $before = Get-Ids
    if (-not (Close-ByX)) { throw "its window didn't go, or it ended: $(Get-Ids) runs" }
    if (-not (Wait-Toast 'said-so' 15)) { throw 'no notification came' }
    Save-Shown 'The notification' (Get-ShellWindows)
    (Get-Ids) -eq $before -and (Get-Toast).Heading -eq 'Ruddr still calls you'
  }
  Test-Held 'Its icon is by the clock.' -As 'icon' -Needs 'closed' {
    $found = Open-Corner
    Save-Step 'icon'
    if ($found) { Note 'note' "The icon is $([int] $found.Box.Width)x$([int] $found.Box.Height) at $([int] $found.Box.X),$([int] $found.Box.Y)." }
    [bool] $found
  }
  Test-Held 'A right click on it opens its menu: Open Ruddr, Pause all, Quit Ruddr.' -Needs 'icon' {
    $rows = @(Open-IconMenu | ForEach-Object { $_.Name })
    Save-Step 'menu'
    Note 'note' "Its rows: $($rows -join ' | ')."
    [Hand]::Press(0x1B)
    Start-Sleep -Seconds 1
    (($rows | Where-Object { $_ -match 'Ruddr|all' }) -join ', ') -eq 'Open Ruddr, Pause all, Quit Ruddr'
  }
  Test-Held 'A click on it opens the window where it was, your words in the box.' -As 'opened' -Needs 'icon' {
    Invoke-Click (Open-Corner)
    $back = Wait-Until 10 { [Desk]::IsWindowVisible($window) }
    Start-Sleep -Seconds 1
    Note 'note' "It stands $(Get-StandOf $window); it was at $place."
    $back -and (Get-StandOf $window) -eq "in front, at $place" -and (Wait-Shown 'words I began' 10) -and
      -not (Test-CloseLit $window)
  }
  Save-Step 'opened-by-the-icon'
  Test-Held 'And it takes what you type.' -Needs 'opened' {
    Send-Typed ' and more'
    Wait-Shown 'words I began and more' 10
  }
  Test-Held 'Open, neither its icon nor that notification is left.' -Needs 'opened' {
    Close-Corner
    (Wait-Until 10 { -not (Get-Toast) }) -and -not (Find-Icon)
  }
  Set-Front | Out-Null
  Test-Held 'Closed again, Windows says nothing.' -As 'again' -Needs 'opened' {
    if (-not (Close-ByX)) { throw "its window didn't go" }
    Start-Sleep -Seconds 8
    -not (Get-Toast)
  }
  Test-Held 'Opened from Start, the same window is back, where it was.' -Needs 'again' {
    Test-Again $start $window "in front, at $place"
  }
  Save-Step 'opened-from-start'
  Test-Held 'Maximized and closed, it comes back maximized.' -Needs 'again' {
    [Desk]::ShowWindow($window, 3) | Out-Null
    Start-Sleep -Seconds 1
    $most = [Desk]::PlaceOf($window)
    if (-not (Close-ByX)) { throw "its window didn't go" }
    Test-Again $start $window "in front, at $most"
  }
  $window = Get-Opened
  [Desk]::ShowWindow($window, 9) | Out-Null
  Start-Sleep -Seconds 1

  # What calls you while it's closed.
  if (Find-Box) { Clear-Box }
  Clear-Toasts
  Test-Held 'Closed as its agent answers, it calls you.' -As 'called' -Needs 'closed' {
    Enter-Box
    Send-Typed 'slow 15 with it closed'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 3
    if (-not (Close-ByX)) { throw "its window didn't go" }
    Wait-Toast 'closed-as-it-answers' 60
  }
  Test-Held 'A click on the call opens it in front, on its chat.' -Needs 'called' {
    $where = Invoke-Toast
    if (-not $where) { throw 'no notification was there to click' }
    Note 'note' "It was clicked $where."
    (Wait-Until 15 { [Desk]::IsWindowVisible($window) }) -and (Wait-Shown 'slow 15 with it closed' 20) -and
      (Wait-Until 5 { [Hand]::GetForegroundWindow() -eq $window })
  }
  Save-Step 'opened-by-the-call'
  $window = Get-Opened
  Clear-Toasts
  Test-Held 'Closed with its agent at work, it holds Windows awake, and never the screen.' -As 'held awake' -Needs 'closed' {
    Set-Front | Out-Null
    Enter-Box
    Send-Typed 'slow 20 that holds it awake'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 3
    if (-not (Close-ByX)) { throw "its window didn't go" }
    $held = Wait-Until 15 { @(Get-Holds 'SYSTEM') -match 'Ruddr: agents at work' }
    Note 'note' "What holds the system: '$(@(Get-Holds 'SYSTEM') -join ' | ')'. The screen: '$(@(Get-Holds 'DISPLAY') -join ' | ')'."
    $held -and -not (@(Get-Holds 'DISPLAY') -match 'Ruddr')
  }
  Test-Held 'Minutes after its work ended, it lets Windows sleep.' -Needs 'held awake' {
    Wait-Until 240 { -not (@(Get-Holds 'SYSTEM') -match 'Ruddr') }
  }
  $window = Get-Opened
  Clear-Toasts
  Test-Held 'Closed as its agent asks, it calls you.' -As 'asked' -Needs 'closed' {
    Set-Front | Out-Null
    Enter-Box
    Send-Typed 'ask in 10 seconds'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 2
    if (-not (Close-ByX)) { throw "its window didn't go" }
    Wait-Toast 'closed-as-it-asks' 60
  }
  Test-Held 'Opened by that call, the ask is there, and Allow goes through.' -Needs 'asked' {
    if (-not (Invoke-Toast)) { throw 'no notification was there to click' }
    if (-not (Wait-Until 15 { [Desk]::IsWindowVisible($window) })) { throw "its window didn't come" }
    if (-not (Wait-Shown 'Allow?' 20)) { throw 'no ask is there' }
    Save-Step 'opened-by-the-ask'
    (Invoke-Named 'Allow') -and (Wait-Shown 'Made' 30)
  }
  Save-Step 'allowed'
  $window = Get-Opened
  Clear-Toasts

  # Its menu, and its end.
  Test-Held 'Pause all in its menu opens the window on the sheet that asks.' -Needs 'icon' {
    Set-Front | Out-Null
    Enter-Box
    Send-Typed 'slow 40 as I pause'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 3
    if (-not (Close-ByX)) { throw "its window didn't go" }
    Invoke-IconMenu 'Pause all'
    $back = Wait-Until 15 { [Desk]::IsWindowVisible($window) }
    Start-Sleep -Seconds 2
    Save-Step 'pause-asks'
    $asks = Find-Shown (Get-AppWindow) 'Cancel'
    if ($asks) { Invoke-Click $asks }
    $back -and $asks
  }
  Test-Held 'Quit Ruddr in its menu ends it, and its icon goes.' -As 'quit' -Needs 'icon' {
    Close-Corner
    Set-Front | Out-Null
    if (-not (Close-ByX)) { throw "its window didn't go" }
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    Invoke-IconMenu 'Quit Ruddr'
    $ended = Wait-Until 15 { -not (Get-Ruddr) }
    Note 'note' "It took $([int] $timer.Elapsed.TotalSeconds) s, the menu's opening in it."
    Start-Sleep -Seconds 1
    $left = Find-Icon
    Save-Step 'quit'
    $ended -and -not $left
  }
  Close-Corner
  Get-Ruddr | Stop-Process -Force

  # What Windows asks of each program as you sign out, asked of it alone: this
  # machine can't sign out and go on.
  Test-Held 'Closed, it answers Windows at once as you sign out.' -Needs 'closed' {
    if (-not ((Open-Ruddr) -and (Wait-Until 60 { Find-Box }))) { throw "it didn't open on its chat" }
    if (-not (Close-ByX)) { throw "its window didn't go" }
    $asked = [Desk]::SignsOut(@([Desk]::Ruddrs())[0])
    Note 'note' $asked
    $asked -match '^It answered both, in (\d+) ms' -and [int] $Matches[1] -lt 1000
  }
  Get-Ruddr | Stop-Process -Force
  Start-Sleep -Seconds 2

  Invoke-ByWindows
  Invoke-ByItself
  Save-Day
}

# A newer version that Windows puts in while Ruddr stands closed: this one's
# package, numbered one more.
function Invoke-ByWindows {
  $next = Join-Path $env:PUBLIC 'ruddr-next'
  Test-Held 'Windows puts a newer version in over the closed one, and is not kept waiting.' -Needs 'closed' {
    $makes = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\bin\10.*\x64\makeappx.exe' | Select-Object -Last 1
    & $makes.FullName unpack /p $newer /d $next /o | Out-Null
    $manifest = Join-Path $next 'AppxManifest.xml'
    $has = [version] ([xml] [System.IO.File]::ReadAllText($manifest)).Package.Identity.Version
    $one = [version]::new($has.Major, $has.Minor, $has.Build + 1, $has.Revision)
    [System.IO.File]::WriteAllText($manifest, [System.IO.File]::ReadAllText($manifest).Replace("`"$has`"", "`"$one`""))
    foreach ($made in 'AppxSignature.p7x', 'AppxBlockMap.xml', '[Content_Types].xml', 'AppxMetadata') {
      Remove-Item -LiteralPath (Join-Path $next $made) -Recurse -Force -ErrorAction SilentlyContinue
    }
    & $makes.FullName pack /d $next /p "$next.msix" /o | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "makeappx failed: $LASTEXITCODE" }
    Add-Signature @("$next.msix") "$next.cer"
    Add-Trust "$next.cer"
    if (-not ((Open-Ruddr) -and (Wait-Until 60 { Find-Box }) -and (Close-ByX))) { throw "it didn't stand closed" }
    $before = Get-Ids
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    Add-AppxPackage -Path "$next.msix" -ForceApplicationShutdown
    $took = [int] $timer.Elapsed.TotalSeconds
    Start-Sleep -Seconds 5
    $script:installed = Get-AppxPackage -Name $identity
    Note 'note' "It took $took s, and it's $($installed.Version) now. $before ran, and '$(Get-Ids)' 5 s after; an icon is there: $([bool] (Open-Corner))."
    Save-Step 'put-in-by-windows'
    Close-Corner
    [version] $installed.Version -eq $one -and $took -lt 60 -and (Get-Ids) -ne $before
  }
  Get-Ruddr | Stop-Process -Force
  Start-Sleep -Seconds 2
}

# The app with no package, which takes the build installed over it by itself
# while it stands closed.
function Invoke-ByItself {
  $copy = 'C:\ruddr-copy'
  $exe = "$copy\ruddr.exe"
  $script:aumid = 'io.github.marcelomendoncasoares.ruddr'
  $script:mine = [IntPtr]::Zero
  Test-Held 'With no package, it opens on your chats.' -As 'copy' -Needs 'closed' {
    Copy-Item (Get-AppxPackage -Name $identity).InstallLocation $copy -Recurse
    # The package keeps its pairing where no other app reads it, and the server
    # pairs a second app only once you reset it, as that app says.
    Note 'note' "The pairing's reset says: '$(Get-Yours 'ruddr pairing reset 2>&1')'."
    Open-ByRun $exe
    $came = Wait-Until 90 { Find-Shown (Get-AppWindow) 'slow 15 with it closed' }
    $script:mine = Get-Handle
    $came
  }
  Save-Step 'with-no-package'
  Test-Held 'It calls you while it is closed.' -As 'called there' -Needs 'copy' {
    if (-not (Find-Box)) { Invoke-Named 'New chat' | Out-Null; Wait-Until 20 { Find-Box } | Out-Null }
    Move-Ruddr 340 140 1100 700
    Clear-Box
    Send-Typed 'slow 10 before the new version'
    [Hand]::Press(0x11, 0x0D)
    Start-Sleep -Seconds 3
    Enter-Box
    Send-Typed 'words before it'
    Start-Sleep -Seconds 3
    if (-not (Close-ByX)) { throw "its window didn't go" }
    $script:heading = ''
    Wait-Until 60 { $script:heading = (Get-Toast).Heading; $script:heading -and $script:heading -ne 'Ruddr still calls you' } | Out-Null
    Save-Step 'called-with-no-package'
    Note 'note' "Its notification says '$($script:heading)'."
    [bool] $script:heading
  }
  $was = [Desk]::PlaceOf($script:mine)
  Test-Held 'A new version comes in by itself while it is closed, closed too, with no window seen.' -As 'renewed' -Needs 'copy' {
    if (-not (Test-Closed)) { throw "it isn't closed" }
    $script:before = Get-Ids
    $own = [System.IO.File]::ReadAllText("$copy\ruddr.build")
    [Desk]::Watch()
    [System.IO.File]::WriteAllText("$copy\ruddr.build", 'another-build')
    $came = Wait-Until 150 { (Get-Ids) -ne $script:before -and @(Get-Ruddr).Count -eq 1 }
    # Its own again, as after an install: the one that came is of that build.
    [System.IO.File]::WriteAllText("$copy\ruddr.build", $own)
    Start-Sleep -Seconds 10
    $seen = [Desk]::Seen()
    Note 'note' "$($script:before) ran, and $(Get-Ids) after: $($seen -join ' | ')."
    $showed = $seen | Where-Object { $_ -match 'windows of (.*)$' -and (($Matches[1] -split ', ') | Where-Object { $_ -ne 'none' -and $_ -notlike '* hidden' }) }
    $found = Open-Corner
    $many = Measure-Icons
    Note 'note' "Its icons by the clock: $many."
    Save-Step 'renewed'
    Close-Corner
    $came -and -not $showed -and $found -and $many -eq 1 -and (Test-Closed)
  }
  Test-Held "The old one's call opens its chat in the new one." -Needs 'renewed' {
    if (-not (Invoke-Toast)) { throw 'no notification was there to click' }
    (Wait-Until 15 { -not (Test-Closed) }) -and (Wait-Shown 'before the new version' 20) -and @(Get-Ruddr).Count -eq 1
  }
  Save-Step 'the-call-in-the-new-one'
  Test-Held 'And what you began writing is there, at the place you left.' -Needs 'renewed' {
    if (Test-Closed) { Open-ByRun $exe; Wait-Until 15 { -not (Test-Closed) } | Out-Null }
    $now = [Desk]::PlaceOf((Get-Handle))
    Note 'note' "It's at $now, and was at $was."
    (Wait-Shown 'words before it' 20) -and $now -eq $was
  }
  Save-Step 'opened-in-the-new-one'
  # Opened again, by either way that Windows doesn't tell of by WM_SHOWWINDOW,
  # its window is one you have open, which no new version closes (A664).
  Test-Held 'Minimized, closed from the taskbar and opened again, it stays open as a new version comes.' -Needs 'renewed' {
    if (Test-Closed) { Open-ByRun $exe; Wait-Until 15 { -not (Test-Closed) } | Out-Null }
    Set-Front | Out-Null
    Clear-Box
    Invoke-Bar 'Minimize' | Out-Null
    $window = Get-Handle
    if (-not (Wait-Until 10 { [Desk]::IsIconic($window) })) { throw "it isn't minimized" }
    # WM_SYSCOMMAND with SC_CLOSE, as the taskbar's Close window sends it.
    [Desk]::PostMessageW($window, 0x0112, [IntPtr] 0xF060, [IntPtr]::Zero) | Out-Null
    if (-not (Wait-Until 10 { Test-Closed })) { throw "its window didn't go" }
    Open-ByRun $exe
    if (-not (Wait-Until 15 { -not (Test-Closed) })) { throw "it didn't open" }
    Test-StaysOpen $copy
  }
  Save-Step 'open-after-the-taskbar'
  Test-Held 'Left maximized, it takes a new version closed, opens maximized, and stays open as the next one comes.' -Needs 'renewed' {
    if (Test-Closed) { Open-ByRun $exe; Wait-Until 15 { -not (Test-Closed) } | Out-Null }
    [Desk]::ShowWindow((Get-Handle), 3) | Out-Null
    Start-Sleep -Seconds 2
    if (-not (Close-ByX)) { throw "its window didn't go" }
    $before = Get-Ids
    $own = [System.IO.File]::ReadAllText("$copy\ruddr.build")
    [System.IO.File]::WriteAllText("$copy\ruddr.build", 'another-build')
    $came = Wait-Until 150 { (Get-Ids) -ne $before -and @(Get-Ruddr).Count -eq 1 }
    [System.IO.File]::WriteAllText("$copy\ruddr.build", $own)
    if (-not $came) { throw 'no new version came in' }
    Start-Sleep -Seconds 10
    Open-ByRun $exe
    if (-not (Wait-Until 15 { -not (Test-Closed) })) { throw "it didn't open" }
    if (-not [Desk]::IsZoomed((Get-Handle))) { throw "it isn't maximized" }
    Test-StaysOpen $copy
  }
  Save-Step 'open-maximized'
  # A new version that can't start leaves the one you had on, which says so
  # (A665): here one whose engine is away, of which Windows makes no window.
  $script:before = ''
  $script:own = [System.IO.File]::ReadAllText("$copy\ruddr.build")
  Test-Held "One that can't start, as you press Reopen, leaves the one you had, which says so." -As 'not started' -Needs 'renewed' {
    if (Test-Closed) { Open-ByRun $exe; Wait-Until 15 { -not (Test-Closed) } | Out-Null }
    Set-Front | Out-Null
    $script:before = Get-Ids
    Rename-Item "$copy\flutter_windows.dll" 'flutter_windows.away'
    try {
      [System.IO.File]::WriteAllText("$copy\ruddr.build", 'another-build')
      if (-not (Wait-Until 20 { Find-Shown (Get-AppWindow) 'Reopen' })) { throw 'no Reopen came' }
      Invoke-Button 'Reopen' | Out-Null
      $said = Wait-Shown "didn't start" 60
      Save-Step 'not-started'
    } finally {
      Rename-Item "$copy\flutter_windows.away" 'flutter_windows.dll'
    }
    Note 'note' "It said so after $($script:took) s: $said. $($script:before) ran, and $(Get-Ids) after."
    $said -and (Get-Ids) -eq $script:before -and -not (Test-Closed)
  }
  Test-Held 'The same with its window closed: a notification says so, and it goes on by the clock.' -Needs 'not started' {
    Rename-Item "$copy\flutter_windows.dll" 'flutter_windows.away'
    try {
      [System.IO.File]::WriteAllText("$copy\ruddr.build", 'a-third-build')
      if (-not (Close-ByX)) { throw "its window didn't go" }
      $said = Wait-Until 150 { (Get-Toast).Heading -like "*didn't start" }
      Save-Step 'not-started-closed'
    } finally {
      Rename-Item "$copy\flutter_windows.away" 'flutter_windows.dll'
    }
    Note 'note' "The notification says '$((Get-Toast).Heading)'. $($script:before) ran, and $(Get-Ids) after."
    $said -and (Get-Ids) -eq $script:before -and (Test-Closed)
  }
  Test-Held 'Once it can start, Reopen puts it in the place of the old.' -Needs 'not started' {
    if (Test-Closed) { Open-ByRun $exe; Wait-Until 15 { -not (Test-Closed) } | Out-Null }
    Set-Front | Out-Null
    Invoke-Button 'Reopen' | Out-Null
    $came = Wait-Until 60 { (Get-Ids) -ne $script:before -and @(Get-Ruddr).Count -eq 1 }
    [System.IO.File]::WriteAllText("$copy\ruddr.build", $script:own)
    Note 'note' "$($script:before) ran, and $(Get-Ids) after."
    $came -and (Wait-Until 15 { -not (Test-Closed) })
  }
  Save-Step 'started-after-all'
}

# Has another build beside the Ruddr in $copy, its window open, for half as long
# again as it waits before it takes one by itself: whether that one stays, its
# window shown, and no icon of its is by the clock.
function Test-StaysOpen([string] $copy) {
  $before = Get-Ids
  $own = [System.IO.File]::ReadAllText("$copy\ruddr.build")
  [System.IO.File]::WriteAllText("$copy\ruddr.build", 'another-build')
  Start-Sleep -Seconds 90
  [System.IO.File]::WriteAllText("$copy\ruddr.build", $own)
  $after = Get-Ids
  $shown = -not (Test-Closed)
  # A taskbar with no icon to hide has no ^.
  $many = try { Open-Corner | Out-Null; Measure-Icons } catch { 0 }
  Close-Corner
  Note 'note' "$before ran, and $after after, its window shown: $shown; its icons by the clock: $many."
  $after -eq $before -and $shown -and $many -eq 0
}

# What Ruddr takes, its window open and at rest and then closed, for ten
# minutes each: its memory every 30 s, and the processor's time over them.
function Invoke-Rests {
  Start-Day 'rests' 'What it takes, open and closed'
  Set-Front | Out-Null
  if (Find-Box) { Clear-Box }
  Test-Held 'A message reaches the agent, and its answer comes.' -As 'answers' -Needs 'day' {
    Send-Words 'hello from the first chat' 'This reached me, 25 characters' 60
  }
  if (-not $script:done['answers']) { return }
  Start-Sleep -Seconds 60
  Save-Taken 'open'
  Close-ByX | Out-Null
  Start-Sleep -Seconds 60
  Note 'note' "It stands closed: $([bool] (Test-Closed))."
  Save-Taken 'closed'
  Save-Day
}
function Save-Taken([string] $how) {
  $all = { $ids = @(Get-Ruddr | ForEach-Object { $_.Id }); $ids + @(Get-CimInstance Win32_Process | Where-Object { $ids -contains $_.ParentProcessId } | ForEach-Object { $_.ProcessId }) | ForEach-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue } }
  $first = & $all
  $from = @{}
  $first | ForEach-Object { $from[$_.Id] = $_.TotalProcessorTime.TotalSeconds }
  $reads = for ($read = 0; $read -lt 20; $read++) {
    Start-Sleep -Seconds 30
    $now = & $all
    [pscustomobject] @{ Private = ($now | Measure-Object PrivateMemorySize64 -Sum).Sum / 1MB; Working = ($now | Measure-Object WorkingSet64 -Sum).Sum / 1MB }
  }
  $last = & $all
  $busy = ($last | ForEach-Object { $_.TotalProcessorTime.TotalSeconds - [double] $from[$_.Id] } | Measure-Object -Sum).Sum
  $middle = { param($of) [int] (($reads | ForEach-Object { $_.$of } | Sort-Object)[10]) }
  Save-Text 'taken.txt' ($reads | ForEach-Object { "$how private $([int] $_.Private) MB, working set $([int] $_.Working) MB" })
  Note 'note' "With its window $how, for 10 minutes: $(& $middle 'Private') MB of its own and $(& $middle 'Working') MB in its working set, the middle of 20 readings; $([math]::Round($busy, 1)) s of the processor, over $($last.Count) programs ($(($last | ForEach-Object { $_.ProcessName }) -join ', '))."
}

if ($Scale) { Invoke-Scale $Scale; exit 0 }
if ($Screens) { Invoke-TwoScreens; exit 0 }

Set-Content -Path $report -Value "# A day with Ruddr, on $([System.Environment]::OSVersion.VersionString)" -Encoding UTF8
Start-Process powershell.exe -WindowStyle Hidden `
  -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'look_watch.ps1')`" -Out `"$Out`" -Look $PID -Minutes $(if ($goes -contains 'closed' -or $goes -contains 'rests') { 50 } else { 27 }) -Also `"$(Join-Path $env:PUBLIC 'ruddr-look')`""
Add-Trust (Join-Path $Packages 'Ruddr.cer')
Hide-PrivacyPage
# GitHub's own agent on the runner calls wsl.exe every 30 s, and with no WSL
# each call opens a window over Ruddr's, which takes its clicks: ended there
# as it comes (who_starts.ps1). Ruddr opens once the watch has begun.
Start-Process powershell.exe -WindowStyle Hidden `
  -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'who_starts.ps1')`" -To `"$(Join-Path $Out 'who.txt')`" -Look $PID"
$watched = Wait-Until 90 { Get-Content (Join-Path $Out 'who.txt') -ErrorAction SilentlyContinue }
if (-not $watched) { Note 'note' "The watch on the runner's own wsl.exe never began." }
foreach ($go in $goes) {
  # One that ends early says so, and leaves the next its turn.
  try {
    switch -Exact ($go) {
      'messages' { Invoke-Messages }
      'drops' { Invoke-Drops }
      'window' { Invoke-Window }
      'kept' { Invoke-Kept }
      'one' { Invoke-One }
      'closed' { Invoke-ByTheClock }
      'rests' { Invoke-Rests }
      'taskbar' { Invoke-Taskbar }
      'keys' { Invoke-Keys }
      'gone' { Invoke-Gone }
      'server' { Invoke-Server }
      'looks' { Invoke-Looks }
      'screens' { Invoke-Screens }
      default { throw "there's no such walk" }
    }
  } catch {
    $script:failed++
    Note 'failed' "The walk $go comes to its end." (@(@(Save-Failed) + "$_" | Where-Object { $_ }) -join '; ')
  }
}
Close-Ruddr
Note 'over' ''
if ($script:failed -gt 0) { exit 1 }
exit 0
