import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import '../languages/languages.dart';
import '../whole_file.dart';
import 'folder_paths.dart';
import 'login_shell.dart';
import 'programs.dart';

/// The kind of machine the server runs on, for its data folder and the
/// usual places its tools are in.
enum MachineOs { linux, macOS }

/// A program the server runs, or that runs its agents (S137), and what
/// turns off without it: hc, each agent's own command, as the registry
/// lists them (AgentProgram.command), then the others.
final class Tool {
  const Tool._(
    this.name, {
    required this.label,
    required this.off,
    this.about,
    this.programs,
    this.apps = const [],
    this.also = const [],
    this.agent,
  });

  /// [program]'s own command, without which its agents can't start.
  Tool._of(AgentProgram program)
    : this._(
        program.command,
        label: program.command,
        about: '${program.name}\'s own command',
        off: '${program.name} agents can\'t start',
        agent: program.kind,
      );

  static const hc = Tool._(
    'hc',
    label: 'hc',
    about:
        'the program that keeps your agents running, each in a terminal of '
        'its own',
    off: 'Agents can\'t start',
  );
  static const git = Tool._(
    'git',
    label: 'git',
    about: 'the program that keeps your code and its history',
    off: 'Projects, reviews, worktrees and lands can\'t read a repository',
  );
  static const gh = Tool._(
    'gh',
    label: 'gh',
    about: 'GitHub\'s own command',
    off: 'Reviews of pull requests can\'t read GitHub',
  );
  static const orca = Tool._(
    'orca',
    label: 'orca',
    off: 'Bring in lists no Orca worktrees',
  );
  static const chromium = Tool._(
    'chromium',
    label: 'Chromium or Chrome',
    about: 'a browser, which Ruddr takes your pages\' pictures with',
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
  );
  static const dart = Tool._(
    'dart',
    label: 'dart',
    about: 'the Dart language\'s own command',
    off: 'A review\'s Dart goes without its symbols, definitions and hovers',
  );
  static const openssl = Tool._(
    'openssl',
    label: 'openssl',
    about: 'the program that makes keys and certificates',
    off:
        'Ruddr can\'t make the certificate a phone on your Wi-Fi reaches it by',
  );

  /// Every tool, in the order the machine looks for them and tells what it
  /// couldn't find: hc, then each agent's command, then the others.
  static final List<Tool> values = [
    hc,
    for (final program in agentPrograms) Tool._of(program),
    git,
    gh,
    orca,
    chromium,
    dart,
    openssl,
  ];

  /// [program]'s own command, as a tool.
  static Tool of(AgentProgram program) =>
      values.singleWhere((tool) => tool.agent == program.kind);

  /// The tool named [name], as `settings.yaml`'s `tools:` and a gap name
  /// it.
  static Tool named(String name) =>
      values.singleWhere((tool) => tool.name == name);

  /// Its name, as its variable, `settings.yaml` and a gap name it.
  final String name;

  /// Its name in words.
  final String label;

  /// What turns off without it, in words.
  final String off;

  /// What it is, in words, for somebody asked whether to install it (S953);
  /// null for one nobody is asked about.
  final String? about;

  /// The programs it may be, by name, the first first; null for its own
  /// [name] alone.
  final List<String>? programs;

  /// The program inside an app in macOS's Applications that it may be.
  final List<String> apps;

  /// The variables besides its own ([variable]) that name it, as
  /// Chromium's `CHROME_PATH`.
  final List<String> also;

  /// The agent it's the command of; null for a tool of the server's own.
  final AgentKind? agent;

  /// The variable that names its path over everything else: `RUDDR_` and
  /// its name, as `RUDDR_DART`, which the service's unit sets (S116).
  String get variable => 'RUDDR_${name.toUpperCase()}';

  @override
  String toString() => 'Tool.$name';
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
/// no part looks up its folder, a port or a [Tool] on its own. What every
/// system has, as `chmod` or `tar`, a part runs by its name.
///
/// - **Its data folder:** an installed server's ([installed]) is the
///   system's ([installedDataFolder]): XDG's on Linux, Application Support
///   on macOS. A development run's is the server's own folder.
/// - **Its settings file:** `settings.yaml` there, never needed, holds
///   overrides alone: the `port`, the `shell`, the `cli`, `tools`, each
///   tool's path by its name, `~/` for the home, and `languages`. A
///   variable still wins over it.
/// - **The port:** `SERVERPOD_API_SERVER_PORT`'s, as Serverpod reads it,
///   else the settings', else the first free of [serverPorts], the one its
///   port's file names first, where it served last, so a restart keeps the
///   address each agent's launch was given (S267).
/// - **The proxy's port** (S375; SPEC §14): `RUDDR_PROXY_PORT`'s, else the
///   settings' `proxyPort`, else [installedProxyPort] for an installed
///   server. A development run's has none unless one of those names it,
///   as the installed server's holds that port. Port 0 binds a free one,
///   as a test's does.
/// - **The Wi-Fi listener's port** (S448; SPEC §14): `RUDDR_WIFI_PORT`'s,
///   else the settings' `wifiPort`, else [installedWifiPort] for an
///   installed server, as the proxy's.
/// - **The login shell:** `RUDDR_SHELL`, else the settings', else the
///   user's own as the system has it (`getent` on Linux, `dscl` on macOS),
///   else `SHELL`. Every launch goes through it ([loginShell]).
/// - **The agents' CLI** (S267): `RUDDR_CLI`, else the settings' `cli`,
///   else `~/.local/bin/ruddr`, where the install puts it on every system;
///   each launch is given its full path (LaunchPaths).
/// - **Each [Tool]:** its variable, else the settings', else found as a
///   full path: on the login shell's PATH, as an interactive login shell
///   has it, as the agents' launches run it; then in the system's usual
///   places ([usualPlaces]); then on the server's own PATH; then, on macOS,
///   as an app in Applications.
/// - **Its languages** (S149; review/p2 A): Dart's server by the dart
///   found, and each of the other usual servers ([Languages.usual]) found
///   as a tool is, `~/go/bin` and `~/.cargo/bin` looked in too; one not
///   found is left out, quietly. The settings file's `languages` adds any
///   other by its id, its files' `extensions` and its `command`, or gives
///   one of those its own, a `command` found as a tool's is when it names
///   a program alone. Each server starts with the PATH they were looked
///   for on.
/// - **What your programs run with** (S303): your login shell's PATH
///   ([toolEnvironment]), which the server's git runs with for a land and
///   a review, so what it runs for you, as a land's commit's hooks, runs
///   as in your terminal.
///
/// What it couldn't find is [missing], each with what it turns off, logged
/// once and in what the app reads of the machine.
final class ThisMachine {
  const ThisMachine({
    required this.os,
    required this.home,
    required this.dataFolder,
    required this.port,
    this.proxyPort,
    this.wifiPort,
    required this.shell,
    required this.tools,
    required this.missing,
    required this.homes,
    this.cli,
    this.languages = Languages.none,
    this.host,
    this.name,
    this.awake = AwakePick.working,
    this.system,
    this.vm,
    this.diskName,
    this.paths = FolderPaths.exact,
    this.loginPath,
    this.profile = const {},
    this.cloud = defaultCloud,
  });

  final MachineOs os;

  /// The user's home, `HOME`; null without one.
  final String? home;

  /// Where the server keeps its database and everything it keeps.
  final String dataFolder;

  /// The settings file, in [dataFolder].
  String get settingsFile => '$dataFolder/$settingsName';

  /// The API's port; null when `SERVERPOD_API_SERVER_PORT` names it,
  /// which Serverpod reads itself, or for the installer's check, which
  /// serves nothing and asks for none (S139).
  final int? port;

  /// The port of the proxy a phone's localhost links go through (S375;
  /// LocalProxy), on 127.0.0.1; 0 for a free one; null for none.
  final int? proxyPort;

  /// The port of the listener a phone on your Wi-Fi reaches the server
  /// through (S448; WifiListener), on 127.0.0.1, and outside WSL on your
  /// network itself while it's let in (S573); 0 for a free one; null for
  /// none.
  final int? wifiPort;

  /// The login shell, a full path; null for none known.
  final String? shell;

  /// The form every launch takes of the login shell ([shell]).
  LoginShell get loginShell => LoginShell.of(shell);

  /// The agents' CLI, its full path; null when it wasn't found.
  final String? cli;

  /// Each tool found, by its full path.
  final Map<Tool, String> tools;

  /// The PATH your login shell gives, as an interactive login shell has
  /// it, as `PATH` writes it; null when it couldn't be read.
  final String? loginPath;

  /// When each file of your login shell's profile had last changed as
  /// [loginPath] was read ([profileTimes]), which tells that it may have
  /// changed since (S864).
  final Map<String, DateTime?> profile;

  /// What a program the server runs for you starts with over the server's
  /// own environment (S303): your login shell's PATH ([loginPath]) alone,
  /// as your terminal's git has it, so the server's git finds what yours
  /// does, as a commit's hook of yours finds a program in `~/.cargo/bin`,
  /// and nothing the profile leaves out; the server's own PATH when it
  /// couldn't be read.
  Map<String, String> get toolEnvironment => {'PATH': ?loginPath};

  /// What wasn't found, each with what it turns off, in words.
  final List<MachineGap> missing;

  /// Where each agent keeps its settings and sessions, as it finds the
  /// folder itself (S180; AgentProgram.homeIn): Claude's
  /// `CLAUDE_CONFIG_DIR`, else `~/.claude`; Codex's `CODEX_HOME`, else
  /// `~/.codex`. An agent with none, as without a home, isn't in it.
  final Map<AgentKind, String> homes;

  /// The machine's name, as the network knows it (S143; machine.md, Its
  /// head).
  final String? host;

  /// The name you gave it, as a phone calls this PC (S448; phone.md, On
  /// your own Wi-Fi): the settings' `name`, which `machine.rename` writes;
  /// null for none, as the phone calls it by its [host].
  final String? name;

  /// When it's kept awake, as you picked (S892; machine.md, Awake while your
  /// agents work): the settings' `awake`, which `machine.setAwakePick` writes.
  final AwakePick awake;

  /// Its system, by name and version, such as "Ubuntu 24.04" or "macOS
  /// 27" ([systemOf]); null inside a VM, whose host's the machine's loop
  /// reads, as Windows' is, or for one not known.
  final String? system;

  /// The VM it runs in ([vmOf]): "WSL" inside Windows; null on a machine
  /// of its own.
  final String? vm;

  /// Its main disk's name, as its system names it ([diskNameOf]; S271):
  /// the Mac's volume, Linux's `/`; null for none known. Inside Windows,
  /// the disk the machine bar shows is C:, the loop's.
  final String? diskName;

  /// The languages a review's and Files' code is read in, each by its
  /// server found here (S149).
  final Languages languages;

  /// How a folder another program names compares with the server's own
  /// (S271): macOS's `/private` read as the folders it links, and names
  /// in lower case on a disk that tells no case apart, as the home's
  /// disk, else the data folder's, says.
  final FolderPaths paths;

  /// The address of Ruddr's cloud (S418; payments.md, Signing in and the
  /// plan), which the machine signs in to and asks what its account holds,
  /// with its trailing `/`: [defaultCloud] unless [cloudVariable] or the
  /// settings file's `cloud:` names another.
  final String cloud;

  /// The name the app's process runs by here ([appNameOf]).
  String get appName => appNameOf(os);

  /// [tool]'s full path; null when it wasn't found.
  String? operator [](Tool tool) => tools[tool];

  /// The full path of [program]'s own command ([AgentProgram.command]),
  /// found as every tool is ([Tool.of]); null when it wasn't found.
  String? commandOf(AgentProgram program) => tools[Tool.of(program)];

  /// The settings file's name.
  static const settingsName = 'settings.yaml';

  /// The settings file's key for when the computer is kept awake (S892), one
  /// of [AwakePick]'s names; none for where it starts, while agents work.
  static const awakeSetting = 'awake';

  /// Writes [value] as the settings file at [path]'s [key], or takes the
  /// key out for none (S448): the rest as it stands, its comments too, in
  /// a file made for it when there's none. Whole or not at all.
  ///
  /// Throws [MachineException] when it can't: a file whose settings can't
  /// be read by name, or that can't be written.
  static Future<void> writeSetting(
    String path,
    String key,
    Object? value,
  ) async {
    final file = File(path);
    try {
      final editor = YamlEditor(
        await file.exists() ? await file.readAsString() : '',
      );
      switch (editor.parseAt([])) {
        case final YamlMap settings when value == null:
          if (settings.containsKey(key)) editor.remove([key]);
        case YamlMap():
          editor.update([key], value);
        case YamlScalar(value: null) when value != null:
          editor.update([], {key: value});
        case YamlScalar(value: null):
          return;
        default:
          throw MachineException('$path holds no settings by name');
      }
      await writeFileWhole(
        path,
        '$editor',
        makesFolder: false,
        part: '${file.parent.path}/.$settingsName.part',
      );
    } on FileSystemException catch (error) {
      throw MachineException(
        '$path can\'t be written: '
        '${error.osError?.message ?? error.message}',
      );
    } on YamlException catch (error) {
      throw MachineException('$path can\'t be read: ${error.message}');
    }
  }

  /// The variable that names the login shell over everything else.
  static const shellVariable = 'RUDDR_SHELL';

  /// The variable that names the agents' CLI over everything else.
  static const cliVariable = 'RUDDR_CLI';

  /// Where the install puts the agents' CLI, in the home.
  static const cliInHome = '.local/bin/ruddr';

  /// What turns off without the agents' CLI.
  static const cliOff = 'Agents can\'t call Ruddr';

  /// The variable that names Ruddr's cloud's address over everything else
  /// (S418).
  static const cloudVariable = 'RUDDR_CLOUD';

  /// Ruddr's cloud's address, unless one is named ([cloud]).
  static const defaultCloud = 'https://api.ruddr.sh/';

  /// The variable Serverpod reads the API's port from.
  static const portVariable = 'SERVERPOD_API_SERVER_PORT';

  /// The variable that names the proxy's port over everything else (S375).
  static const proxyPortVariable = 'RUDDR_PROXY_PORT';

  /// The proxy's port on an installed server (S375; SPEC §14): the one
  /// after the API's three, which Tailscale forwards on the tailnet as raw
  /// TCP once you set it.
  static const installedProxyPort = 8743;

  /// The variable that names the Wi-Fi listener's port over everything
  /// else (S448).
  static const wifiPortVariable = 'RUDDR_WIFI_PORT';

  /// The Wi-Fi listener's port on an installed server (S448; SPEC §14),
  /// which Ruddr's Windows app forwards your Wi-Fi's 8744 to, and a Mac or
  /// a Linux PC answers your network on (S573).
  static const installedWifiPort = 8744;

  /// The ports an installed server takes beside its API's
  /// ([serverPorts]), each by the variable that names another.
  static const installedPorts = {
    proxyPortVariable: installedProxyPort,
    wifiPortVariable: installedWifiPort,
  };

  /// The line the login shell prints its PATH on, after anything its
  /// profile prints.
  static const _pathMark = 'ruddr-path:';

  /// Finds this machine for a server run with [environment] from
  /// [serverFolder], [installed] or a development run, on [os], this
  /// machine's when it isn't given. The port is the first of [ports] that
  /// [isFree] finds free, none when they're empty, as for the installer's
  /// check (S139); [isFree] is [canBind], 127.0.0.1's, unless a test names
  /// which are taken (S313). The system's own folders are under [root],
  /// and the user's shell is [systemShell]'s, the system's when it isn't
  /// given; the login shell has [shellWait] to answer. Each gap is logged
  /// once to [log].
  ///
  /// Throws [MachineException] when no port is free.
  static Future<ThisMachine> find({
    required Map<String, String> environment,
    required bool installed,
    required String serverFolder,
    MachineOs? os,
    List<int> ports = serverPorts,
    Future<bool> Function(int port) isFree = canBind,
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
    } else if (ports.isEmpty) {
      port = null;
    } else {
      // The one it served on last first, while it's free (S267): each
      // agent's launch names the server's address, which a restart then
      // keeps.
      final last = portIn(dataFolder);
      port =
          await firstFree([
            if (last != null && ports.contains(last)) last,
            for (final each in ports)
              if (each != last) each,
          ], isFree: isFree) ??
          (throw MachineException(
            'ports ${ports.first} to ${ports.last} are all taken: name a free '
            'one as `port:` in $dataFolder/$settingsName',
          ));
    }

    final proxyPort =
        _portOf(environment[proxyPortVariable]) ??
        settings.proxyPort ??
        (installed ? installedPorts[proxyPortVariable] : null);
    final wifiPort =
        _portOf(environment[wifiPortVariable]) ??
        settings.wifiPort ??
        (installed ? installedPorts[wifiPortVariable] : null);

    final shell =
        _set(environment[shellVariable]) ??
        settings.shell ??
        await (systemShell ?? () => systemShellOf(on))() ??
        _set(environment['SHELL']);
    // Read first, so one changed meanwhile is told as changed since.
    final profile = await _timesOf(
      LoginShell.of(shell).profileIn(environment, home: home, root: root),
    );
    final shellPath = shell == null
        ? const <String>[]
        : await _shellPath(shell, environment, shellWait, missing, log);
    if (shell == null) {
      missing.add(
        MachineGap(
          what: 'shell',
          words:
              'Ruddr couldn\'t tell which shell you use, so it may miss some '
              'programs. Name it as `shell:` in $settingsName.',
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
      switch (_lookFor(
        tool,
        environment: environment,
        settings: settings,
        folders: folders,
        os: on,
        home: home,
        root: root,
      )) {
        case (final path?, _):
          tools[tool] = path;
        case (_, final gap?):
          missing.add(gap);
        case _:
      }
    }

    final cli = _cliOf(environment, settings.cli, home, missing);

    final cloud =
        _cloudOf(environment[cloudVariable], cloudVariable, log) ??
        _cloudOf(settings.cloud, settingsName, log) ??
        defaultCloud;

    final languages = _languagesOf(
      dart: tools[Tool.dart],
      folders: {
        ...folders,
        ...languagePlaces(home: home),
      },
      named: settings.languages,
      settings: '$dataFolder/$settingsName',
      missing: missing,
      log: log,
    );

    for (final gap in missing) {
      log?.call(gap.words);
    }
    log?.call(
      'its data in $dataFolder, '
      '${port == null ? '$portVariable\'s port' : 'port $port'}, '
      'your shell ${shell ?? 'unknown'}, the CLI ${cli ?? 'missing'}, '
      'Ruddr\'s cloud at $cloud; '
      '${[for (final MapEntry(:key, :value) in tools.entries) '${key.name} $value'].join(', ')}; '
      'languages ${[for (final language in languages.all) '${language.id} ${language.command.first}'].join(', ')}',
    );
    return ThisMachine(
      os: on,
      home: home,
      dataFolder: dataFolder,
      port: port,
      proxyPort: proxyPort,
      wifiPort: wifiPort,
      shell: shell,
      cli: cli,
      tools: tools,
      missing: missing,
      homes: agentHomesIn(environment, home),
      languages: languages,
      loginPath: shellPath.isEmpty ? null : shellPath.join(':'),
      profile: profile,
      cloud: cloud,
      host: Platform.localHostname,
      name: settings.name,
      awake: settings.awake ?? AwakePick.working,
      system: vmOf(on, root: root) == null ? systemOf(on, root: root) : null,
      vm: vmOf(on, root: root),
      diskName: diskNameOf(on, root: root),
      paths: FolderPaths.here(
        home ?? dataFolder,
        macOS: on == MachineOs.macOS,
      ),
    );
  }

  /// [tool] looked for again, as [find] looks for it at the server's
  /// start (S580; startup.md, The first minutes), once an installer may
  /// have put it somewhere new: its variable's path, else the settings',
  /// else on the PATH your login shell gives now, read anew as [find]
  /// reads it, as an installer may have changed your profile; then in the
  /// usual places, on the server's own PATH, and, on macOS, as an app in
  /// Applications. [environment] is the server's, as [find] was given it,
  /// and the system's own folders are under [root]. Its full path; null
  /// while it isn't there, or isn't a program where it's named.
  Future<String?> findAgain(
    Tool tool, {
    required Map<String, String> environment,
    Duration shellWait = const Duration(seconds: 10),
    String root = '',
  }) async {
    final looked = await lookAgain(
      [tool],
      shellPath: await readShellPath(environment, wait: shellWait) ?? const [],
      environment: environment,
      root: root,
    );
    return looked[tool]!.$1;
  }

  /// The folders on the PATH your login shell gives now, read anew as [find]
  /// reads it, given [wait] to answer; null for no login shell known, or one
  /// that didn't answer.
  Future<List<String>?> readShellPath(
    Map<String, String> environment, {
    Duration wait = const Duration(seconds: 10),
  }) async {
    final shell = this.shell;
    if (shell == null) return null;
    final unread = <MachineGap>[];
    final path = await _shellPath(shell, environment, wait, unread, null);
    return unread.isEmpty ? path : null;
  }

  /// Where each of [tools] is now, as [find] looks for it, with [shellPath]
  /// your login shell's: its full path, or its gap. It asks for their files
  /// alone, in the background, and starts no program (S864).
  Future<Map<Tool, (String?, MachineGap?)>> lookAgain(
    Iterable<Tool> tools, {
    required List<String> shellPath,
    required Map<String, String> environment,
    String root = '',
  }) async {
    final settings = _Settings.read(
      settingsFile,
      home: home,
      missing: [],
    );
    final folders = {
      ...shellPath,
      ...usualPlaces(os, home: home, root: root),
      ..._pathOf(environment['PATH']),
    };
    final asked = <String>{};
    Map<Tool, (String?, MachineGap?)> look(bool Function(String path) runs) => {
      for (final tool in tools)
        tool: _lookFor(
          tool,
          environment: environment,
          settings: settings,
          folders: folders,
          os: os,
          home: home,
          root: root,
          runs: runs,
        ),
    };
    // Every path it would ask for, then where those that run put each.
    look((path) {
      asked.add(path);
      return false;
    });
    return look((await runnableOf(asked)).contains);
  }

  /// When each file your login shell's profile is read from last changed, by
  /// its path, null for one that isn't there (LoginShell.profileIn): what
  /// tells that its PATH may have, as an installer adds a line there, with
  /// no shell started (S864). [environment] is the server's, and the
  /// system's own folders are under [root].
  Future<Map<String, DateTime?>> profileTimes(
    Map<String, String> environment, {
    String root = '',
  }) => _timesOf(loginShell.profileIn(environment, home: home, root: root));

  /// When each of [files] last changed, by its path; null for one that isn't
  /// there.
  static Future<Map<String, DateTime?>> _timesOf(List<String> files) async {
    final stats = await Future.wait([
      for (final file in files) FileStat.stat(file),
    ]);
    return {
      for (final (at, file) in files.indexed)
        file: stats[at].type == FileSystemEntityType.notFound
            ? null
            : stats[at].modified,
    };
  }

  /// Where [tool] is, as [find] and [findAgain] look for it: its variable's
  /// path, else the settings', else the first of [folders] that holds it,
  /// then, on macOS, an app in Applications. Its full path, or the gap its
  /// absence is, by what it turns off and the agent it's the program of.
  /// [runs] says whether a path is a program ([isRunnable]).
  static (String?, MachineGap?) _lookFor(
    Tool tool, {
    required Map<String, String> environment,
    required _Settings settings,
    required Set<String> folders,
    required MachineOs os,
    required String? home,
    required String root,
    bool Function(String path) runs = isRunnable,
  }) {
    final variable = [tool.variable, ...tool.also].firstWhere(
      (variable) => _set(environment[variable]) != null,
      orElse: () => '',
    );
    final (source, named) = variable.isEmpty
        ? (settingsName, settings.tools[tool])
        : (variable, environment[variable]);
    if (named != null) {
      if (runs(named)) return (named, null);
      return (
        null,
        MachineGap(
          what: tool.name,
          words:
              '${tool.off}: there is no program at $named, which $source gives '
              'for ${tool.label}.',
          agent: tool.agent,
        ),
      );
    }
    final found = search(
      tool,
      folders,
      apps: os == MachineOs.macOS
          ? ['$root/Applications', if (home != null) '$home/Applications']
          : const [],
      runs: runs,
    );
    if (found != null) return (found, null);
    return (
      null,
      MachineGap(
        what: tool.name,
        words:
            '${tool.off}: ${tool.label} isn\'t installed. Install it, or give '
            'its place in $settingsName.',
        agent: tool.agent,
      ),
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

  /// The name the app's process runs by on [os], as its build names its
  /// program (ruddr_flutter): `ruddr` on Linux, its `BINARY_NAME`; `Ruddr`
  /// on macOS, its `PRODUCT_NAME`, the program in `Ruddr.app`.
  static String appNameOf(MachineOs os) => switch (os) {
    MachineOs.linux => 'ruddr',
    MachineOs.macOS => 'Ruddr',
  };

  /// The main disk's name on [os], its system's own files under [root]:
  /// on macOS, the volume Finder names, the one of `/Volumes` that links
  /// to `/`, such as "Macintosh HD"; on Linux, `/`. Null where none can be
  /// told.
  static String? diskNameOf(MachineOs os, {String root = ''}) {
    switch (os) {
      case MachineOs.linux:
        return '/';
      case MachineOs.macOS:
        try {
          for (final entry in Directory(
            '$root/Volumes',
          ).listSync(followLinks: false)) {
            if (entry is Link && entry.targetSync() == '/') {
              return entry.path.substring(entry.path.lastIndexOf('/') + 1);
            }
          }
        } on FileSystemException {
          return null;
        }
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

  /// The first of [ports] that [isFree] finds free; null when none is.
  static Future<int?> firstFree(
    List<int> ports, {
    required Future<bool> Function(int port) isFree,
  }) async {
    for (final port in ports) {
      if (await isFree(port)) return port;
    }
    return null;
  }

  /// Whether 127.0.0.1 can bind [port] now, where the server binds.
  static Future<bool> canBind(int port) async {
    try {
      final socket = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        port,
      );
      await socket.close();
      return true;
    } on SocketException {
      return false;
    }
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

  /// The folders a language server is usually put in besides a tool's
  /// ([usualPlaces]), under [home]: Go's `go install` puts gopls in
  /// `~/go/bin`, rustup rust-analyzer in `~/.cargo/bin`.
  static List<String> languagePlaces({String? home}) => [
    if (home != null) ...['$home/go/bin', '$home/.cargo/bin'],
  ];

  /// The languages a machine reads (S149): Dart's server run by [dart],
  /// the dart found, and each other of [Languages.usual] whose program is
  /// in [folders], by its full path, then [named], the settings file's,
  /// each in place of the one of its id, or before them all for an id of
  /// none. Every server starts with [folders] as its PATH, beside the
  /// variables its language names, as Serverpod's `CI` (L395). A command
  /// [named] that's no program here is [missing], and leaves its language
  /// out, kept as unserved by its extensions ([Languages.unserved]), so a
  /// file of it lacks every part of its code (S198); an entry that names
  /// too little is logged to [log], by the path of the [settings] file.
  static Languages _languagesOf({
    required String? dart,
    required Set<String> folders,
    required List<_NamedLanguage> named,
    required String settings,
    required List<MachineGap> missing,
    void Function(String message)? log,
  }) {
    final environment = {'PATH': folders.join(':')};
    final found = <String, Language>{};
    for (final language in Languages.usual.all) {
      final program = language.id == Languages.dart.id
          ? dart
          : programIn([language.command.first], folders);
      if (program == null) continue;
      found[language.id] = language.copyWith(
        command: [program, ...language.command.skip(1)],
        environment: {...language.environment, ...environment},
      );
    }
    final added = <Language>[];
    // Those named whose programs aren't here, by their extensions, so a
    // file of theirs lacks every part of its code (S198).
    final unserved = <Language>[];
    for (final each in named) {
      final usual = [
        for (final language in Languages.usual.all)
          if (language.id == each.id) language,
      ];
      var command = found[each.id]?.command;
      if (each.command case [final program, ...final rest]) {
        final full = program.contains('/')
            ? (isRunnable(program) ? program : null)
            : programIn([program], folders);
        if (full == null) {
          found.remove(each.id);
          if (each.extensions ?? usual.firstOrNull?.extensions
              case final extensions?) {
            unserved.add(
              Language(id: each.id, extensions: extensions, command: [program]),
            );
          }
          missing.add(
            MachineGap(
              what: 'languages',
              words:
                  'Files and reviews read ${each.id} with no definitions or '
                  'hovers: $settingsName names $program for its server, '
                  'which isn\'t a program here.',
            ),
          );
          continue;
        }
        command = [full, ...rest];
      }
      final extensions =
          each.extensions ?? (usual.isEmpty ? null : usual.first.extensions);
      if (command == null || extensions == null) {
        log?.call(
          '$settings: `languages: ${each.id}` names '
          '${command == null ? 'no command, and no server of it was found' : 'no extensions'}',
        );
        continue;
      }
      final base = usual.isEmpty
          ? Language(id: each.id, extensions: extensions, command: command)
          : usual.first;
      final language = base.copyWith(
        extensions: extensions,
        command: command,
        environment: {...base.environment, ...environment},
      );
      if (usual.isEmpty) {
        added.add(language);
      } else {
        found[each.id] = language;
      }
    }
    return Languages([...added, ...found.values], unserved: unserved);
  }

  /// [tool] as a full path, as [programIn] finds one of its programs, its
  /// apps in [apps]; null for none.
  static String? search(
    Tool tool,
    Iterable<String> folders, {
    Iterable<String> apps = const [],
    bool Function(String path) runs = isRunnable,
  }) => programIn(
    tool.programs ?? [tool.name],
    folders,
    apps: apps,
    inApps: tool.apps,
    runs: runs,
  );

  /// One of [programs], by name, as a full path, a tool's or a language
  /// server's (S149): in the first of [folders], in their order, that holds
  /// one of them, the first of them there, so a folder that comes first
  /// wins whichever of them it holds; else one of [inApps], a program in
  /// an app, in one of [apps], the Applications folders; null for none.
  /// [runs] says whether a path is a program.
  static String? programIn(
    Iterable<String> programs,
    Iterable<String> folders, {
    Iterable<String> apps = const [],
    Iterable<String> inApps = const [],
    bool Function(String path) runs = isRunnable,
  }) {
    for (final folder in folders) {
      for (final program in programs) {
        if (runs('$folder/$program')) return '$folder/$program';
      }
    }
    for (final folder in apps) {
      for (final app in inApps) {
        if (runs('$folder/$app')) return '$folder/$app';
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
    void Function(String message)? log,
  ) async {
    void gap(String why) {
      log?.call('your login shell, $shell, $why');
      missing.add(
        MachineGap(
          what: 'shell',
          words:
              'Ruddr couldn\'t read your shell\'s settings, so it may miss some '
              'programs.',
        ),
      );
    }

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

  /// The agents' CLI, as [environment]'s variable names it, else
  /// [named], the settings', else where the install puts it in [home]; a
  /// path named that isn't a program, or none there, is [missing].
  static String? _cliOf(
    Map<String, String> environment,
    String? named,
    String? home,
    List<MachineGap> missing,
  ) {
    void gap(String why) =>
        missing.add(MachineGap(what: 'cli', words: '$cliOff: $why.'));
    final variable = _set(environment[cliVariable]);
    final (source, path) = variable != null
        ? (cliVariable, variable)
        : (settingsName, named);
    if (path != null) {
      if (isRunnable(path)) return path;
      gap('$source names $path for it, which isn\'t a program here');
      return null;
    }
    final installed = home == null ? null : '$home/$cliInHome';
    if (installed != null && isRunnable(installed)) return installed;
    gap(
      'there\'s none at ~/$cliInHome, where the install puts it. Install '
      'Ruddr again, or name it as `cli:` in $settingsName',
    );
    return null;
  }

  /// The absolute folders of a PATH; an empty or relative one names none.
  static List<String> _pathOf(String? path) => [
    for (final folder in (path ?? '').split(':'))
      if (folder.startsWith('/')) folder,
  ];

  /// [value], or null when it's unset or empty.
  static String? _set(String? value) =>
      value == null || value.isEmpty ? null : value;

  /// The port [value] names, 0 for a free one; null for none, or what
  /// isn't a port.
  static int? _portOf(String? value) => switch (int.tryParse(value ?? '')) {
    final port? when port >= 0 && port < 65536 => port,
    _ => null,
  };

  /// The cloud's address [value] names, from [source], with its trailing
  /// `/`: an http or https address with a host. Null for none, and for
  /// one that isn't such an address, which is logged.
  static String? _cloudOf(
    String? value,
    String source,
    void Function(String message)? log,
  ) {
    if (value == null || value.isEmpty) return null;
    final address = Uri.tryParse(value);
    if (address == null ||
        !const {'http', 'https'}.contains(address.scheme) ||
        address.host.isEmpty) {
      log?.call(
        '$source names $value for Ruddr\'s cloud, which isn\'t an http or '
        'https address',
      );
      return null;
    }
    return address.path.endsWith('/') ? value : '$value/';
  }
}

/// The picks of when it's kept awake that the settings file may name.
final _awakePicks = {
  for (final pick in AwakePick.values)
    if (pick != AwakePick.unknown) pick.name,
};

/// What the settings file names; nothing when there's none.
final class _Settings {
  const _Settings({
    this.port,
    this.proxyPort,
    this.wifiPort,
    this.shell,
    this.cli,
    this.cloud,
    this.name,
    this.awake,
    this.tools = const {},
    this.languages = const [],
  });

  final int? port;
  final int? proxyPort;
  final int? wifiPort;
  final String? shell;
  final String? cli;
  final String? cloud;
  final String? name;
  final AwakePick? awake;
  final Map<Tool, String> tools;
  final List<_NamedLanguage> languages;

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
    void unread(String why, {String words = 'can\'t be read'}) {
      log?.call('$path can\'t be read ($why)');
      missing.add(
        MachineGap(
          what: 'settings',
          words: '${ThisMachine.settingsName} $words, so Ruddr ignores it.',
        ),
      );
    }

    final Object? yaml;
    try {
      yaml = loadYaml(file.readAsStringSync());
    } on FileSystemException catch (error) {
      unread(error.osError?.message ?? error.message);
      return const _Settings();
    } on YamlException catch (error) {
      final line = switch (error.span) {
        final span? => ' on line ${span.start.line + 1}',
        null => '',
      };
      unread('${error.message}$line', words: 'has a mistake$line');
      return const _Settings();
    }
    if (yaml == null) return const _Settings();
    if (yaml is! Map) {
      unread('it holds no settings by name', words: 'names no settings');
      return const _Settings();
    }
    String? pathOf(Object? value) => switch (value) {
      final String text when text.startsWith('~/') && home != null =>
        '$home${text.substring(1)}',
      final String text when text.isNotEmpty => text,
      _ => null,
    };
    int? port;
    int? proxyPort;
    int? wifiPort;
    String? shell;
    String? cli;
    String? cloud;
    String? name;
    AwakePick? awake;
    final tools = <Tool, String>{};
    final languages = <_NamedLanguage>[];
    for (final MapEntry(:key, :value) in yaml.entries) {
      switch ((key, value)) {
        case ('port', final int number) when number > 0 && number < 65536:
          port = number;
        case ('proxyPort', final int number) when number >= 0 && number < 65536:
          proxyPort = number;
        case ('wifiPort', final int number) when number >= 0 && number < 65536:
          wifiPort = number;
        case ('shell', _) when pathOf(value) != null:
          shell = pathOf(value);
        case ('cli', _) when pathOf(value) != null:
          cli = pathOf(value);
        case ('cloud', final String address):
          cloud = address;
        case ('name', final String named) when named.trim().isNotEmpty:
          name = named.trim();
        case (ThisMachine.awakeSetting, final String picked)
            when _awakePicks.contains(picked):
          awake = AwakePick.values.byName(picked);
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
        case ('languages', final Map named):
          for (final MapEntry(:key, :value) in named.entries) {
            if (_NamedLanguage.of(
                  '$key',
                  value,
                  pathOf: pathOf,
                  log: (why) => log?.call('$path: `languages: $key` $why'),
                )
                case final language?) {
              languages.add(language);
            }
          }
        default:
          log?.call('$path: `$key: $value` isn\'t a setting Ruddr reads');
      }
    }
    return _Settings(
      port: port,
      proxyPort: proxyPort,
      wifiPort: wifiPort,
      shell: shell,
      cli: cli,
      cloud: cloud,
      name: name,
      awake: awake,
      tools: tools,
      languages: languages,
    );
  }
}

/// A language the settings file's `languages` names (S149), by its [id]:
/// its files' [extensions], each with its `.`, and its server's
/// [command], each null when it names none.
final class _NamedLanguage {
  const _NamedLanguage(this.id, {this.extensions, this.command});

  final String id;
  final List<String>? extensions;
  final List<String>? command;

  /// The language [entry] names for [id]: its `extensions`, a list or one,
  /// and its `command`, a list, or a line split at its spaces, its program's
  /// `~/` read by [pathOf]. Null for one that names neither, or isn't a
  /// map, said to [log] with what else it names.
  static _NamedLanguage? of(
    String id,
    Object? entry, {
    required String? Function(Object? value) pathOf,
    required void Function(String why) log,
  }) {
    if (entry is! Map) {
      log('names no extensions or command');
      return null;
    }
    List<String>? words(Object? value) => switch (value) {
      final String line => [
        for (final word in line.trim().split(RegExp(r'\s+')))
          if (word.isNotEmpty) word,
      ],
      final List list when list.every((word) => word is String) => [
        for (final word in list) '$word',
      ],
      _ => null,
    };
    List<String>? extensions;
    List<String>? command;
    for (final MapEntry(:key, :value) in entry.entries) {
      switch (key) {
        case 'extensions':
          extensions = [
            for (final each in value is String ? [value] : words(value) ?? [])
              if (each.isNotEmpty) each.startsWith('.') ? each : '.$each',
          ];
          if (extensions.isEmpty) {
            log('names no extensions');
            extensions = null;
          }
        case 'command':
          command = words(value);
          if (command case [final program, ...final rest]) {
            command = [pathOf(program) ?? program, ...rest];
          } else {
            log('names no command');
            command = null;
          }
        default:
          log('`$key` isn\'t a language\'s setting');
      }
    }
    if (extensions == null && command == null) return null;
    return _NamedLanguage(id, extensions: extensions, command: command);
  }
}
