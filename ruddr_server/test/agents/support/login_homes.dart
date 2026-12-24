import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../support/executables.dart' show writeExecutable;

/// The full path of the shell [name], as `command -v` finds it on this
/// machine; null where it isn't installed.
String? installedShell(String name) {
  final found = Process.runSync('/bin/sh', ['-c', 'command -v $name']);
  final path = (found.stdout as String).trim();
  return found.exitCode == 0 && path.startsWith('/') ? path : null;
}

/// What a fake agent saw as a launch ran it ([LoginHome.run]): the lines
/// its shell's profile printed, its arguments, the variables it names, the
/// full paths `ruddr`, `hc` and `xdg-open` resolve to by their names, and
/// its PATH.
typedef Launched = ({
  List<String> profile,
  List<String> args,
  Map<String, String> variables,
  Map<String, String> found,
  String path,
});

/// A scratch home for a login shell of bash's, zsh's or fish's form, by
/// its name, and the programs around it, removed after the group that made
/// it (mechanics only):
///
/// - its profile prints `profile: login` as a login shell reads it, and
///   `profile: interactive` as an interactive one does, then puts [bin] at
///   PATH's front, in the shell's own words, and defines the aliases it's
///   given, as an interactive shell reads them;
/// - [bin] holds `claude`, a fake agent that prints what it sees, and the
///   programs of the profile's own it's given, each [own];
/// - [cli] and [givenHc] are a CLI and another hc, each in a folder of its
///   own, off every PATH, for a launch to give by their full paths.
final class LoginHome {
  LoginHome._(this.root, this.shell, {required this.agentOnPath});

  /// Makes one for the login shell at [shell], whose [bin] holds the
  /// programs [onPath] beside claude, unless [agentOnPath] is false, which
  /// puts claude in a folder of its own off every PATH, as an installer
  /// may; whose profile defines [aliases], each name for what it runs, and
  /// exports [exports], each variable as its value, after the rest; and
  /// whose agent prints the variables [variables] beside Ruddr's.
  static Future<LoginHome> create(
    String shell, {
    required List<String> onPath,
    Map<String, String> aliases = const {},
    Map<String, String> exports = const {},
    List<String> variables = const [],
    bool agentOnPath = true,
  }) async {
    final root = (await Directory.systemTemp.createTemp(
      'login-home.',
    )).resolveSymbolicLinksSync();
    addTearDown(() => Directory(root).delete(recursive: true));
    final home = LoginHome._(root, shell, agentOnPath: agentOnPath);
    await Directory(home.bin).create(recursive: true);
    await _write(home.agent, _agent([...ruddrVariables, ...variables]));
    for (final stub in [...onPath.map(home.own), home.cli, home.givenHc]) {
      await _write(stub, '#!/bin/sh\n');
    }
    final name = shell.split('/').last;
    final (profile, interactive) = switch (name) {
      'fish' => ('${home.home}/.config/fish/config.fish', null),
      'zsh' => ('${home.home}/.zprofile', '${home.home}/.zshrc'),
      _ => ('${home.home}/.bash_profile', null),
    };
    await File(profile).create(recursive: true);
    final aliasLines = [
      for (final MapEntry(key: alias, value: runs) in aliases.entries)
        name == 'fish' ? "alias $alias '$runs'\n" : "alias $alias='$runs'\n",
      for (final MapEntry(key: variable, value: value) in exports.entries)
        name == 'fish'
            ? "set -gx $variable '$value'\n"
            : "export $variable='$value'\n",
    ].join();
    await File(profile).writeAsString(switch (name) {
      'fish' =>
        "status is-login; and printf '%s\\n' 'profile: login'\n"
            "status is-interactive; and printf '%s\\n' 'profile: interactive'\n"
            'set -gx PATH ${home.bin} \$PATH\n'
            '$aliasLines',
      'zsh' =>
        "printf '%s\\n' 'profile: login'\n"
            'export PATH=${home.bin}:\$PATH\n',
      _ =>
        "printf '%s\\n' 'profile: login'\n"
            "case \$- in *i*) printf '%s\\n' 'profile: interactive' ;; esac\n"
            'export PATH=${home.bin}:\$PATH\n'
            '$aliasLines',
    });
    if (interactive != null) {
      await File(interactive).writeAsString(
        "printf '%s\\n' 'profile: interactive'\n"
        '$aliasLines',
      );
    }
    return home;
  }

  /// Ruddr's variables a launch gives, which the agent prints.
  static const ruddrVariables = ['RUDDR_SERVER', 'RUDDR_CLI', 'RUDDR_HC'];

  /// The scratch root.
  final String root;

  /// The login shell's full path.
  final String shell;

  /// The home.
  String get home => '$root/home';

  /// The folder the profile puts at PATH's front.
  String get bin => '$home/bin';

  /// Whether the fake agent is in [bin], on the profile's PATH, or off
  /// every PATH ([create]).
  final bool agentOnPath;

  /// The fake agent, `claude`, in [bin], or in `installed` off every PATH
  /// ([agentOnPath]).
  String get agent => agentOnPath ? '$bin/claude' : '$root/installed/claude';

  /// The profile's own [program], in [bin].
  String own(String program) => '$bin/$program';

  /// A CLI off every PATH.
  String get cli => '$root/cli/ruddr';

  /// An hc off every PATH, beside the profile's.
  String get givenHc => '$root/hc/hc';

  /// The environment a terminal starts with, as hc's core starts its
  /// programs: this home, and the system's PATH alone.
  Map<String, String> get bare => {
    'HOME': home,
    'PATH': '/usr/bin:/bin',
    'TERM': 'dumb',
    'XDG_CONFIG_HOME': '$home/.config',
  };

  /// Runs [argv] with [environment] over [bare], and nothing else, in a
  /// session of its own, as hc runs a terminal's program: what its agent
  /// saw.
  Future<Launched> run(
    List<String> argv,
    Map<String, String> environment,
  ) async {
    final process = await Process.start(
      argv.first,
      argv.skip(1).toList(),
      environment: {...bare, ...environment},
      includeParentEnvironment: false,
      workingDirectory: home,
      mode: ProcessStartMode.detachedWithStdio,
    );
    unawaited(process.stdin.close());
    final errors = process.stderr.drain<void>();
    final lines = await process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .toList();
    await errors;
    String? seen(String key) => [
      for (final line in lines)
        if (line.startsWith('agent $key=')) line.substring(key.length + 7),
    ].lastOrNull;
    return (
      profile: [
        for (final line in lines)
          if (line.startsWith('profile: ')) line,
      ],
      args: [
        for (final line in lines)
          if (line.startsWith('agent arg='))
            line.substring('agent arg='.length),
      ],
      variables: {
        for (final line in lines)
          if (line.startsWith('agent env ') && line.contains('='))
            line.substring('agent env '.length).split('=').first: line
                .substring(line.indexOf('=') + 1),
      },
      found: {
        for (final program in ['ruddr', 'hc', 'xdg-open'])
          program: seen('found $program') ?? '',
      },
      path: seen('PATH') ?? '',
    );
  }

  /// The fake agent: it prints each argument, each of [variables], where
  /// `ruddr`, `hc` and `xdg-open` are found, and its PATH, a line each.
  static String _agent(List<String> variables) => [
    '#!/bin/sh',
    r'''for a in "$@"; do printf 'agent arg=%s\n' "$a"; done''',
    for (final variable in variables)
      'printf \'agent env %s=%s\\n\' $variable "\${$variable:-}"',
    r'''printf 'agent found ruddr=%s\n' "$(command -v ruddr)"''',
    r'''printf 'agent found hc=%s\n' "$(command -v hc)"''',
    r'''printf 'agent found xdg-open=%s\n' "$(command -v xdg-open)"''',
    r'''printf 'agent PATH=%s\n' "$PATH"''',
    '',
  ].join('\n');

  static Future<void> _write(String path, String text) async {
    writeExecutable(path, text);
  }
}
