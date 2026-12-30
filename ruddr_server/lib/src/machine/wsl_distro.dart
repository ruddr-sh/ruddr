import 'dart:convert';
import 'dart:io';

import '../process_tree.dart' show TookTooLong;
import '../starts/limits.dart';
import '../starts/starts.dart';

/// The WSL distro the server runs in, found once at its start and given to
/// every part that needs it (S141): the machine's loop finds WSL's disk
/// image by it, Files' Open in VS Code on Windows names it
/// (`vscode://vscode-remote/wsl+<distro>/…`), and Machine names it for the
/// Windows app's Start the WSL (S250). Lifted from the machine's
/// loop, which read it alone before (S65); ThisMachine (S137) can take it
/// over as one of its own. With it, what the server asks of the Windows
/// beside it: its PowerShell, by its path, and its local app data, where
/// the backups go (S176).
abstract final class WslDistro {
  /// Windows' own PowerShell, by its path where WSL mounts Windows' drive
  /// C: by default, `/mnt/c` ([powershellOn]): the service's PATH holds
  /// none of Windows' folders. Lifted from the machine's loop (S176), which
  /// runs it from the drive [drive] finds (S270), as [localAppData] does
  /// (S547).
  static const powershell =
      '/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe';

  /// Windows' own PowerShell on Windows' drive C: as WSL mounts it at
  /// [drive].
  static String powershellOn(String drive) =>
      '$drive/Windows/System32/WindowsPowerShell/v1.0/powershell.exe';

  /// Windows' own `wsl.exe` on Windows' drive C: as WSL mounts it at
  /// [drive], as [powershellOn] is found (S644; WslHold).
  static String wslOn(String drive) => '$drive/Windows/System32/wsl.exe';

  /// Windows' drive C: as WSL mounts it (S270): `/mnt/c`, or under the
  /// root `/etc/wsl.conf` names for its mounts, as `wslpath -u 'C:\'`
  /// gives it, its trailing slash left out. Null where it can't tell, as
  /// outside WSL.
  static Future<String?> drive() async {
    try {
      return await driveInTime();
    } on TookTooLong {
      return null;
    }
  }

  /// [drive], asked of [wslpath], and throwing [TookTooLong] where it took
  /// more than [within]: for who'd do something else for good with no drive,
  /// as this machine's id for the cloud (S902).
  static Future<String?> driveInTime({
    String wslpath = 'wslpath',
    Duration within = answersWithin,
  }) async {
    final path = await _turned(r'C:\', wslpath: wslpath, within: within);
    if (path == null) return null;
    return path.length > 1 && path.endsWith('/')
        ? path.substring(0, path.length - 1)
        : path;
  }

  /// [windows], a path as Windows names it, as WSL reaches it, `wslpath
  /// -u`'s: `/mnt/c/Users` for `C:\Users`, `/tmp` for
  /// `\\wsl.localhost\<distro>\tmp`. Null where it can't turn it, as on a
  /// drive WSL doesn't mount, or outside WSL. Lifted from [localAppData]
  /// (S332), for [drive] and the machine's reading of what WSL's disk
  /// image holds.
  static Future<String?> pathOf(String windows) async {
    try {
      return await _turned(windows);
    } on TookTooLong {
      return null;
    }
  }

  /// [pathOf], throwing [TookTooLong] where [wslpath] took more than
  /// [within].
  static Future<String?> _turned(
    String windows, {
    String wslpath = 'wslpath',
    Duration within = answersWithin,
  }) async {
    try {
      final turned = await Starts.here.run(wslpath, [
        '-u',
        windows,
      ], within: within);
      final path = '${turned.stdout}'.trim();
      return turned.exitCode == 0 && path.startsWith('/') ? path : null;
    } on TookTooLong {
      rethrow;
    } on ProcessException {
      return null;
    }
  }

  /// Windows' `%LOCALAPPDATA%`, the folder the app keeps its own settings
  /// in (window.json, rail.json), as WSL reaches it
  /// (`/mnt/c/Users/<you>/AppData/Local`): asked of Windows' PowerShell on
  /// drive C: wherever WSL mounts it ([windowsDrive], [drive] by default;
  /// [powershellOn]), as the machine's loop runs it (S270), in UTF-8, and
  /// turned into WSL's path ([pathOf]). Null where any fails, as with no
  /// Windows beside the server, or none WSL names a drive of, as for a
  /// test's server (S547).
  static Future<String?> localAppData({
    Future<String?> Function() windowsDrive = drive,
    Duration within = windowsAnswersWithin,
  }) async => switch (await _windowsNames(
    r'$env:LOCALAPPDATA',
    windowsDrive,
    within: within,
  )) {
    final windows? => pathOf(windows),
    null => null,
  };

  /// Your folder on the Windows beside the server, as Windows names it,
  /// `C:\Users\<you>`, and as WSL reaches it, `/mnt/c/Users/<you>`, asked as
  /// [localAppData] is (L649). None where that fails.
  static Future<List<String>> userFolder({
    Future<String?> Function() windowsDrive = drive,
  }) async {
    final windows = await _windowsNames(r'$env:USERPROFILE', windowsDrive);
    if (windows == null) return const [];
    return [windows, ?await pathOf(windows)];
  }

  /// The folder Windows' PowerShell says for [variable]; null where it
  /// can't be asked, or says none.
  static Future<String?> _windowsNames(
    String variable,
    Future<String?> Function() windowsDrive, {
    Duration within = windowsAnswersWithin,
  }) async => switch (await _asked(
    variable,
    windowsDrive: windowsDrive,
    within: within,
  )) {
    final windows? when windows.isNotEmpty => windows,
    _ => null,
  };

  /// Whether Windows has the package [family], as its Store or a `.msix` put
  /// it in for you: asked of its PowerShell, as [localAppData] is. Null where
  /// it doesn't say.
  static Future<bool?> hasPackage(
    String family, {
    Future<String?> Function() windowsDrive = drive,
  }) async => switch (await _asked(
    r"$ErrorActionPreference = 'Stop'; "
    'if (@(Get-AppxPackage | '
    "Where-Object PackageFamilyName -eq '$family').Count) "
    "{ 'here' } else { 'gone' }",
    windowsDrive: windowsDrive,
  )) {
    'here' => true,
    'gone' => false,
    _ => null,
  };

  /// What Windows' PowerShell writes, run with [command]; null where it can't
  /// run, fails, or says nothing [within] its time.
  static Future<String?> _asked(
    String command, {
    required Future<String?> Function() windowsDrive,
    Duration within = windowsAnswersWithin,
  }) async {
    final folder = await windowsDrive();
    if (folder == null) return null;
    final powershell = powershellOn(folder);
    if (!File(powershell).existsSync()) return null;
    try {
      final asked = await Starts.here.run(
        powershell,
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          '[Console]::OutputEncoding = [Text.Encoding]::UTF8; $command',
        ],
        // Windows' own folder: a WSL one is a UNC path PowerShell warns of.
        workingDirectory: folder,
        stdoutEncoding: const Utf8Codec(allowMalformed: true),
        within: within,
      );
      return asked.exitCode == 0 ? '${asked.stdout}'.trim() : null;
    } on ProcessException {
      return null;
    }
  }

  /// Its name: `WSL_DISTRO_NAME` in [environment] when set; else the one
  /// [windowsRoot] gives, `wslpath -w /`'s `\\wsl.localhost\<name>\`, or
  /// older WSL's `\\wsl$\<name>\`; null for neither, as outside WSL. A
  /// service's environment has no `WSL_DISTRO_NAME`.
  static String? find(
    Map<String, String> environment, {
    String? Function()? windowsRoot,
  }) {
    final named = environment['WSL_DISTRO_NAME'];
    if (named != null && named.isNotEmpty) return named;
    final root = windowsRoot?.call();
    if (root == null) return null;
    return _distroRoot.firstMatch(root.trim())?.group(1);
  }

  /// A distro's root as Windows names it, `\\wsl.localhost\<name>\` or
  /// `\\wsl$\<name>\`.
  static final _distroRoot = RegExp(
    r'^\\\\wsl(?:\.localhost|\$)\\([^\\]+)\\?$',
    caseSensitive: false,
  );

  /// The distro the server runs in, as [find] reads it, WSL asked for its
  /// root, by [wslpath], only where [environment] doesn't name it.
  static Future<String?> here(
    Map<String, String> environment, {
    String wslpath = 'wslpath',
  }) async {
    if (find(environment) case final named?) return named;
    final root = await _windowsRoot(wslpath);
    return find(environment, windowsRoot: () => root);
  }

  /// `wslpath -w /`: WSL's root as Windows names it; null without it.
  ///
  /// With no limit, unlike what else is asked of WSL (S902): it's asked once,
  /// as the server starts, and a computer that has just started is slow. With
  /// none in time, the server would take itself for a plain Linux until its
  /// next start: nothing would hold WSL up, and its backups would go on WSL's
  /// own disk (S996).
  static Future<String?> _windowsRoot(String wslpath) async {
    try {
      final result = await Starts.here.run(wslpath, ['-w', '/'], within: null);
      return result.exitCode == 0 ? '${result.stdout}' : null;
    } on ProcessException {
      return null;
    }
  }
}
