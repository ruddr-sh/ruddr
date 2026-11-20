import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:yaml/yaml.dart';

import '../generated/protocol.dart';
import 'programs.dart';

/// The kind of machine the server runs on, for its data folder and the
/// usual places its tools are in.
enum MachineOs { linux, macOS }

/// A program the server runs, or that runs its agents (S137), and what
/// turns off without it.
enum Tool {
  hc(label: 'hc', off: 'Agents can\'t start: hc runs them'),
  claude(label: 'claude', off: 'Claude agents can\'t start'),
  codex(label: 'codex', off: 'Codex agents can\'t start'),
  git(
    label: 'git',
    off: 'Projects, reviews, worktrees and lands can\'t read a repository',
  ),
  gh(
    label: 'gh',
    off: 'Reviews of pull requests can\'t read GitHub',
  ),
  orca(label: 'orca', off: 'Bring in lists no Orca worktrees'),
  chromium(
    label: 'Chromium or Chrome',
    off: 'Pages are kept without their pictures',
    programs: [
      'chromium',
      'chromium-browser',
      'google-chrome',
      'google-chrome-stable',
    ],
    apps: [
      'Chromium.app/Contents/MacOS/Chromium',
      'Google Chrome.app/Contents/MacOS/Google Chrome',
    ],
    also: ['CHROME_PATH'],
  ),
  dart(
    label: 'dart',
    off: 'A review\'s Dart goes without its symbols, definitions and hovers',
  );

  const Tool({
    required this.label,
    required this.off,
    this.programs,
    this.apps = const [],
    this.also = const [],
  });

  /// Its name in words.
  final String label;

  /// What turns off without it, in words.
  final String off;

  /// The programs it may be, by name, the first first; null for its own
  /// [name] alone.
  final List<String>? programs;

  /// The program inside an app in macOS's Applications that it may be.
  final List<String> apps;

  /// The variables besides its own ([variable]) that name it, as
  /// Chromium's `CHROME_PATH`.
  final List<String> also;

  /// The variable that names its path over everything else: `RUDDR_` and
  /// its name, as `RUDDR_DART`, which the service's unit sets (S116).
  String get variable => 'RUDDR_${name.toUpperCase()}';
}

/// What can't be found that the server can't do without: it doesn't start.
final class MachineException implements Exception {
  const MachineException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// This machine as the server needs it, found once at its start (S137;
/// platform.md, What every machine needs), and asked by every other part:
/// no part looks up a folder, a port or a program on its own.
///
/// - **Its data folder:** an installed server's ([installed]) is the
///   system's ([installedDataFolder]): XDG's on Linux, Application Support
///   on macOS. A development run's is the server's own folder.
/// - **Its settings file:** `settings.yaml` there, never needed, holds
///   overrides alone: the `port`, the `shell` and `tools`, each tool's path
///   by its name, `~/` for the home. A variable still wins over it.
/// - **The port:** `SERVERPOD_API_SERVER_PORT`'s, as Serverpod reads it,
///   else the settings', else the first free of [serverPorts].
/// - **The login shell:** `RUDDR_SHELL`, else the settings', else the
///   user's own as the system has it (`getent` on Linux, `dscl` on macOS),
///   else `SHELL`.
/// - **Each [Tool]:** its variable, else the settings', else found as a
///   full path: on the login shell's PATH, as an interactive login shell
///   has it, as the agents' launches run it; then in the system's usual
///   places ([usualPlaces]); then on the server's own PATH; then, on macOS,
///   as an app in Applications.
///
/// What it couldn't find is [missing], each with what it turns off, logged
/// once and in what the app reads of the machine.
final class ThisMachine {
  const ThisMachine({
    required this.os,
    required this.home,
    required this.dataFolder,
    required this.port,
    required this.shell,
    required this.tools,
    required this.missing,
    required this.claudeHome,
    required this.codexHome,
    this.host,
    this.system,
    this.vm,
  });

  final MachineOs os;

  /// The user's home, `HOME`; null without one.
  final String? home;

  /// Where the server keeps its database and everything it keeps.
  final String dataFolder;

  /// The settings file, in [dataFolder].
  String get settingsFile => '$dataFolder/$settingsName';

  /// The API's port; null when `SERVERPOD_API_SERVER_PORT` names it,
  /// which Serverpod reads itself.
  final int? port;

  /// The login shell, a full path; null for none known.
  final String? shell;

  /// Each tool found, by its full path.
  final Map<Tool, String> tools;

  /// What wasn't found, each with what it turns off, in words.
  final List<MachineGap> missing;

  /// Where Claude and Codex keep their settings and sessions, as each finds
  /// it itself: `CLAUDE_CONFIG_DIR`, else `~/.claude`; `CODEX_HOME`, else
  /// `~/.codex`. Null without a home.
  final String? claudeHome;
  final String? codexHome;

  /// The machine's name, as the network knows it (S143; machine.md, Its
  /// head).
  final String? host;

  /// Its system, by name and version, such as "Ubuntu 24.04" or "macOS
  /// 27" ([systemOf]); null inside a VM, whose host's the machine's loop
  /// reads, as Windows' is, or for one not known.
  final String? system;

  /// The VM it runs in ([vmOf]): "WSL" inside Windows; null on a machine
  /// of its own.
  final String? vm;

  /// [tool]'s full path; null when it wasn't found.
  String? operator [](Tool tool) => tools[tool];

  /// The settings file's name.
  static const settingsName = 'settings.yaml';

  /// The variable that names the login shell over everything else.
  static const shellVariable = 'RUDDR_SHELL';

  /// The variable Serverpod reads the API's port from.
  static const portVariable = 'SERVERPOD_API_SERVER_PORT';

  /// The line the login shell prints its PATH on, after anything its
  /// profile prints.
  static const _pathMark = 'ruddr-path:';

  /// Finds this machine for a server run with [environment] from
  /// [serverFolder], [installed] or a development run, on [os], this
  /// machine's when it isn't given. The port is the first free of
  /// [ports]; the system's own folders are under [root], and the user's
  /// shell is [systemShell]'s, the system's when it isn't given; the login
  /// shell has [shellWait] to answer. Each gap is logged once to [log].
  ///
  /// Throws [MachineException] when no port is free.
  static Future<ThisMachine> find({
    required Map<String, String> environment,
    required bool installed,
    required String serverFolder,
    MachineOs? os,
    List<int> ports = serverPorts,
    String root = '',
    Future<String?> Function()? systemShell,
    Duration shellWait = const Duration(seconds: 10),
    void Function(String message)? log,
  }) async {
    final on = os ?? (Platform.isMacOS ? MachineOs.macOS : MachineOs.linux);
    final home = _set(environment['HOME']);
    final dataFolder = installed
        ? installedDataFolder(environment, macOS: on == MachineOs.macOS) ??
              serverFolder
        : serverFolder;
    final missing = <MachineGap>[];
    final settings = _Settings.read(
      '$dataFolder/$settingsName',
      home: home,
      missing: missing,
      log: log,
    );

    final int? port;
    if (_set(environment[portVariable]) != null) {
      port = null;
    } else if (settings.port case final named?) {
      port = named;
    } else {
      port =
          await firstFree(ports) ??
          (throw MachineException(
            'ports ${ports.first} to ${ports.last} are all taken: name a free '
            'one as `port:` in $dataFolder/$settingsName',
          ));
    }

    final shell =
        _set(environment[shellVariable]) ??
        settings.shell ??
        await (systemShell ?? () => systemShellOf(on))() ??
        _set(environment['SHELL']);
    final shellPath = shell == null
        ? const <String>[]
        : await _shellPath(shell, environment, shellWait, missing);
    if (shell == null) {
      missing.add(
        MachineGap(
          what: 'shell',
          words:
              'Your login shell isn\'t known, so tools are looked for in the '
              'usual places alone: name it as `shell:` in $settingsName.',
        ),
      );
    }

    final folders = <String>{
      ...shellPath,
      ...usualPlaces(on, home: home, root: root),
      ..._pathOf(environment['PATH']),
    };
    final tools = <Tool, String>{};
    for (final tool in Tool.values) {
      final variable = [tool.variable, ...tool.also].firstWhere(
        (variable) => _set(environment[variable]) != null,
        orElse: () => '',
      );
      final (source, named) = variable.isEmpty
          ? (settingsName, settings.tools[tool])
          : (variable, environment[variable]);
      if (named != null) {
        if (isRunnable(named)) {
          tools[tool] = named;
        } else {
          missing.add(
            MachineGap(
              what: tool.name,
              words:
                  '${tool.off}: $source names $named for ${tool.name}, which '
                  'isn\'t a program here.',
            ),
          );
        }
        continue;
      }
      final found = search(
        tool,
        folders,
        apps: on == MachineOs.macOS
            ? ['$root/Applications', if (home != null) '$home/Applications']
            : const [],
      );
      if (found != null) {
        tools[tool] = found;
      } else {
        missing.add(
          MachineGap(
            what: tool.name,
            words:
                '${tool.off}: there\'s no ${tool.label} on your login shell\'s '
                'PATH or in the usual places. Install it, or name it in '
                '$settingsName.',
          ),
        );
      }
    }

    for (final gap in missing) {
      log?.call(gap.words);
    }
    log?.call(
      'its data in $dataFolder, '
      '${port == null ? '$portVariable\'s port' : 'port $port'}, '
      'your shell ${shell ?? 'unknown'}; '
      '${[for (final MapEntry(:key, :value) in tools.entries) '${key.name} $value'].join(', ')}',
    );
    return ThisMachine(
      os: on,
      home: home,
      dataFolder: dataFolder,
      port: port,
      shell: shell,
      tools: tools,
      missing: missing,
      claudeHome:
          _set(environment['CLAUDE_CONFIG_DIR']) ??
          (home == null ? null : '$home/.claude'),
      codexHome:
          _set(environment['CODEX_HOME']) ??
          (home == null ? null : '$home/.codex'),
      host: Platform.localHostname,
      system: vmOf(on, root: root) == null ? systemOf(on, root: root) : null,
      vm: vmOf(on, root: root),
    );
  }

  /// The VM a machine on [os] runs in, its system's own files under
  /// [root]: "WSL" for a Linux whose kernel is Microsoft's, as WSL's is;
  /// null for any other.
  static String? vmOf(MachineOs os, {String root = ''}) {
    if (os != MachineOs.linux) return null;
    try {
      final version = File('$root/proc/version').readAsStringSync();
      return version.toLowerCase().contains('microsoft') ? 'WSL' : null;
    } on FileSystemException {
      return null;
    }
  }

  /// A machine's system on [os], by name and version, its system's own
  /// files under [root]: a Linux's `os-release` `NAME` and `VERSION_ID`,
  /// such as "Ubuntu 24.04"; macOS's major version, "macOS 27"; null where
  /// they can't be read.
  static String? systemOf(MachineOs os, {String root = ''}) {
    switch (os) {
      case MachineOs.macOS:
        final String plist;
        try {
          plist = File(
            '$root/System/Library/CoreServices/SystemVersion.plist',
          ).readAsStringSync();
        } on FileSystemException {
          return null;
        }
        final version = RegExp(
          r'<key>ProductVersion</key>\s*<string>(\d+)',
        ).firstMatch(plist);
        return version == null ? null : 'macOS ${version.group(1)}';
      case MachineOs.linux:
        for (final file in [
          '$root/etc/os-release',
          '$root/usr/lib/os-release',
        ]) {
          final List<String> lines;
          try {
            lines = File(file).readAsLinesSync();
          } on FileSystemException {
            continue;
          }
          String? value(String key) {
            for (final line in lines) {
              if (!line.startsWith('$key=')) continue;
              final raw = line.substring(key.length + 1).trim();
              final unquoted =
                  raw.length >= 2 &&
                      (raw.startsWith('"') && raw.endsWith('"') ||
                          raw.startsWith("'") && raw.endsWith("'"))
                  ? raw.substring(1, raw.length - 1)
                  : raw;
              return unquoted.isEmpty ? null : unquoted;
            }
            return null;
          }

          final name = value('NAME');
          if (name == null) return null;
          final version = value('VERSION_ID');
          return version == null ? name : '$name $version';
        }
        return null;
    }
  }

  /// The first of [ports] that 127.0.0.1 can bind now, where the server
  /// binds; null when none can.
  static Future<int?> firstFree(List<int> ports) async {
    for (final port in ports) {
      try {
        final socket = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          port,
        );
        await socket.close();
        return port;
      } on SocketException {
        continue;
      }
    }
    return null;
  }

  /// The folders a program is usually in on [os], after the login shell's
  /// PATH: `~/.local/bin` under [home]; Homebrew's on macOS, Linuxbrew's
  /// and snap's on Linux; then the system's own. The system's are under
  /// [root].
  static List<String> usualPlaces(
    MachineOs os, {
    String? home,
    String root = '',
  }) => [
    if (home != null) '$home/.local/bin',
    ...switch (os) {
      MachineOs.macOS => ['$root/opt/homebrew/bin', '$root/usr/local/bin'],
      MachineOs.linux => [
        '$root/home/linuxbrew/.linuxbrew/bin',
        if (home != null) '$home/.linuxbrew/bin',
        '$root/snap/bin',
        '$root/usr/local/bin',
      ],
    },
    '$root/usr/bin',
    '$root/bin',
  ];

  /// [tool] as a full path: in the first of [folders], in their order, that
  /// holds one of its programs, the first of them there, so a folder that
  /// comes first wins whichever of them it holds; else its program in an
  /// app in one of [apps], the Applications folders; null for none.
  static String? search(
    Tool tool,
    Iterable<String> folders, {
    Iterable<String> apps = const [],
  }) {
    for (final folder in folders) {
      for (final program in tool.programs ?? [tool.name]) {
        if (isRunnable('$folder/$program')) return '$folder/$program';
      }
    }
    for (final folder in apps) {
      for (final app in tool.apps) {
        if (isRunnable('$folder/$app')) return '$folder/$app';
      }
    }
    return null;
  }

  /// The user's login shell as [os] has it: `getent passwd`'s on Linux,
  /// `dscl`'s `UserShell` on macOS; null when it can't tell.
  static Future<String?> systemShellOf(MachineOs os) async {
    const wait = Duration(seconds: 5);
    try {
      final id = await runWithin('id', ['-un'], timeout: wait);
      final user = id?.code == 0 ? id!.out.trim() : '';
      if (user.isEmpty) return null;
      final read = switch (os) {
        MachineOs.linux => await runWithin('getent', [
          'passwd',
          user,
        ], timeout: wait),
        MachineOs.macOS => await runWithin('dscl', [
          '.',
          '-read',
          '/Users/$user',
          'UserShell',
        ], timeout: wait),
      };
      if (read == null || read.code != 0) return null;
      return switch (os) {
        MachineOs.linux => shellInPasswd(read.out),
        MachineOs.macOS => shellInDscl(read.out),
      };
    } on ProcessException {
      return null;
    }
  }

  /// The shell in a `passwd` entry, as `getent passwd` prints it: its
  /// seventh field; null for none.
  static String? shellInPasswd(String entry) {
    final fields = entry.trim().split('\n').first.split(':');
    return fields.length < 7 ? null : _set(fields[6].trim());
  }

  /// The shell in what `dscl . -read /Users/<user> UserShell` prints,
  /// `UserShell: /bin/zsh`; null for none.
  static String? shellInDscl(String output) {
    for (final line in output.split('\n')) {
      if (line.startsWith('UserShell:')) {
        return _set(line.substring('UserShell:'.length).trim());
      }
    }
    return null;
  }

  /// The PATH [shell] has as an interactive login shell, with
  /// [environment], given [wait] to answer: the folders after the mark on
  /// the last line that starts with it, so that what its profile prints
  /// doesn't count. One that doesn't answer gives none, and is [missing].
  static Future<List<String>> _shellPath(
    String shell,
    Map<String, String> environment,
    Duration wait,
    List<MachineGap> missing,
  ) async {
    void gap(String why) => missing.add(
      MachineGap(
        what: 'shell',
        words:
            'Your login shell, $shell, $why, so tools are looked for in the '
            'usual places alone.',
      ),
    );
    final ProgramRun? ran;
    try {
      ran = await runWithin(
        shell,
        ['-lic', 'printf \'%s\\n\' "$_pathMark\$PATH"'],
        timeout: wait,
        environment: environment,
        includeParentEnvironment: false,
      );
    } on ProcessException catch (error) {
      gap('didn\'t start (${error.message})');
      return const [];
    }
    if (ran == null) {
      gap('didn\'t answer within ${wait.inSeconds} s');
      return const [];
    }
    final marked = ran.out
        .split('\n')
        .lastWhere((line) => line.startsWith(_pathMark), orElse: () => '');
    if (marked.isEmpty) {
      gap('gave no PATH${ran.code == 0 ? '' : ' (it exited ${ran.code})'}');
      return const [];
    }
    return _pathOf(marked.substring(_pathMark.length));
  }

  /// The absolute folders of a PATH; an empty or relative one names none.
  static List<String> _pathOf(String? path) => [
    for (final folder in (path ?? '').split(':'))
      if (folder.startsWith('/')) folder,
  ];

  /// [value], or null when it's unset or empty.
  static String? _set(String? value) =>
      value == null || value.isEmpty ? null : value;
}

/// What the settings file names; nothing when there's none.
final class _Settings {
  const _Settings({this.port, this.shell, this.tools = const {}});

  final int? port;
  final String? shell;
  final Map<Tool, String> tools;

  /// The settings file at [path], its paths' `~/` read as [home]. A file
  /// that can't be read counts for nothing, and is [missing]; what it names
  /// that isn't a setting is logged.
  static _Settings read(
    String path, {
    required String? home,
    required List<MachineGap> missing,
    void Function(String message)? log,
  }) {
    final file = File(path);
    if (!file.existsSync()) return const _Settings();
    void unread(String why) => missing.add(
      MachineGap(
        what: 'settings',
        words: '$path can\'t be read ($why), so nothing in it counts.',
      ),
    );
    final Object? yaml;
    try {
      yaml = loadYaml(file.readAsStringSync());
    } on FileSystemException catch (error) {
      unread(error.osError?.message ?? error.message);
      return const _Settings();
    } on YamlException catch (error) {
      unread(error.message);
      return const _Settings();
    }
    if (yaml == null) return const _Settings();
    if (yaml is! Map) {
      unread('it holds no settings by name');
      return const _Settings();
    }
    String? pathOf(Object? value) => switch (value) {
      final String text when text.startsWith('~/') && home != null =>
        '$home${text.substring(1)}',
      final String text when text.isNotEmpty => text,
      _ => null,
    };
    int? port;
    String? shell;
    final tools = <Tool, String>{};
    for (final MapEntry(:key, :value) in yaml.entries) {
      switch ((key, value)) {
        case ('port', final int number) when number > 0 && number < 65536:
          port = number;
        case ('shell', _) when pathOf(value) != null:
          shell = pathOf(value);
        case ('tools', final Map named):
          for (final MapEntry(:key, :value) in named.entries) {
            final tool = Tool.values.where((tool) => tool.name == key);
            if (tool.isEmpty) {
              log?.call('$path: `tools: $key` is no tool Ruddr runs');
            } else if (pathOf(value) case final named?) {
              tools[tool.single] = named;
            } else {
              log?.call('$path: `tools: $key` names no path');
            }
          }
        default:
          log?.call('$path: `$key: $value` isn\'t a setting Ruddr reads');
      }
    }
    return _Settings(port: port, shell: shell, tools: tools);
  }
}
