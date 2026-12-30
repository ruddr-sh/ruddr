import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:test/test.dart';

import '../../../ruddr_client/test/support/free_ports.dart';
import '../../../ruddr_client/test/support/server_ports.dart';
import '../hc/support/waits.dart';

/// The LaunchAgent that runs the server on macOS (S277; platform.md, What
/// every machine needs: "a LaunchAgent on macOS, and a log file where
/// there's no journal"), as `tool/launch_agent.sh` writes its plist: what
/// it holds, from scratch homes; and, on a Mac, the server built from this
/// checkout, loaded under a scratch label in your launchd domain, in a
/// scratch home, on a scratch port, and booted out after: `dart test -P
/// service`. It never loads `sh.ruddr.server`, nor reaches your data
/// folder, your log or port 8740.
void main() {
  test(
    'Given a home at /Users/me & co, its data folder in Application Support, and no XDG_STATE_HOME or RUDDR_DART, '
    'when the LaunchAgent\'s plist is written, '
    'then it runs the server there as sh.ruddr.server from your login, again after it fails, in its data folder, unlimited as an app, its output and errors in its log.',
    () {
      final written = Process.runSync(
        'tool/launch_agent.sh',
        ['/Users/me & co/Library/Application Support/Ruddr'],
        environment: {'HOME': '/Users/me & co', 'PATH': '/usr/bin:/bin'},
        includeParentEnvironment: false,
      );

      expect(
        [written.exitCode, written.stdout, written.stderr],
        [
          0,
          '<?xml version="1.0" encoding="UTF-8"?>\n'
              '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
              '<!-- Written by Ruddr\'s install.sh. -->\n'
              '<plist version="1.0">\n'
              '<dict>\n'
              '\t<key>Label</key>\n'
              '\t<string>sh.ruddr.server</string>\n'
              '\t<key>ProgramArguments</key>\n'
              '\t<array>\n'
              '\t\t<string>/Users/me &amp; co/Library/Application Support/Ruddr/bundle/bin/main</string>\n'
              '\t\t<string>--mode</string>\n'
              '\t\t<string>production</string>\n'
              '\t\t<string>--apply-migrations</string>\n'
              '\t</array>\n'
              '\t<key>WorkingDirectory</key>\n'
              '\t<string>/Users/me &amp; co/Library/Application Support/Ruddr</string>\n'
              '\t<key>EnvironmentVariables</key>\n'
              '\t<dict>\n'
              '\t\t<key>HOME</key>\n'
              '\t\t<string>/Users/me &amp; co</string>\n'
              '\t\t<key>RUDDR_LOG</key>\n'
              '\t\t<string>/Users/me &amp; co/Library/Logs/Ruddr/server.log</string>\n'
              '\t</dict>\n'
              '\t<key>RunAtLoad</key>\n'
              '\t<true/>\n'
              '\t<key>KeepAlive</key>\n'
              '\t<dict>\n'
              '\t\t<key>SuccessfulExit</key>\n'
              '\t\t<false/>\n'
              '\t</dict>\n'
              '\t<key>ExitTimeOut</key>\n'
              '\t<integer>10</integer>\n'
              '\t<key>ProcessType</key>\n'
              '\t<string>Interactive</string>\n'
              '\t<key>StandardOutPath</key>\n'
              '\t<string>/Users/me &amp; co/Library/Logs/Ruddr/server.log</string>\n'
              '\t<key>StandardErrorPath</key>\n'
              '\t<string>/Users/me &amp; co/Library/Logs/Ruddr/server.log</string>\n'
              '</dict>\n'
              '</plist>\n',
          '',
        ],
      );
    },
  );

  test(
    'Given a home at /Users/me, XDG_STATE_HOME /Users/me/state and RUDDR_DART /opt/dart/bin/dart set, '
    'when the LaunchAgent\'s plist is written for the label sh.ruddr.test, '
    'then its label is that one, and its environment names the state folder and the Dart beside the home and the log.',
    () {
      final written = Process.runSync(
        'tool/launch_agent.sh',
        ['/Users/me/Library/Application Support/Ruddr', 'sh.ruddr.test'],
        environment: {
          'HOME': '/Users/me',
          'PATH': '/usr/bin:/bin',
          'XDG_STATE_HOME': '/Users/me/state',
          'RUDDR_DART': '/opt/dart/bin/dart',
        },
        includeParentEnvironment: false,
      );
      final plist = written.stdout as String;

      expect(
        [
          written.exitCode,
          plist.substring(
            plist.indexOf('\t<key>Label</key>'),
            plist.indexOf('\t<key>ProgramArguments</key>'),
          ),
          plist.substring(
            plist.indexOf('\t<key>EnvironmentVariables</key>'),
            plist.indexOf('\t<key>RunAtLoad</key>'),
          ),
        ],
        [
          0,
          '\t<key>Label</key>\n'
              '\t<string>sh.ruddr.test</string>\n',
          '\t<key>EnvironmentVariables</key>\n'
              '\t<dict>\n'
              '\t\t<key>HOME</key>\n'
              '\t\t<string>/Users/me</string>\n'
              '\t\t<key>RUDDR_LOG</key>\n'
              '\t\t<string>/Users/me/Library/Logs/Ruddr/server.log</string>\n'
              '\t\t<key>XDG_STATE_HOME</key>\n'
              '\t\t<string>/Users/me/state</string>\n'
              '\t\t<key>RUDDR_DART</key>\n'
              '\t\t<string>/opt/dart/bin/dart</string>\n'
              '\t</dict>\n',
        ],
      );
    },
  );

  test(
    'Given a data folder whose name holds a tab, '
    'when the LaunchAgent\'s plist is written, '
    'then it prints none, saying a plist can\'t hold it.',
    () {
      final written = Process.runSync(
        'tool/launch_agent.sh',
        ['/Users/me/Ruddr\tdata'],
        environment: {'HOME': '/Users/me', 'PATH': '/usr/bin:/bin'},
        includeParentEnvironment: false,
      );

      expect(
        [written.exitCode, written.stdout, written.stderr],
        [
          1,
          '',
          'launch_agent.sh: the data folder holds a control character, which '
              'a plist can\'t hold; nothing printed.\n',
        ],
      );
    },
  );

  group(
    'Given a Mac, and a scratch home whose data folder holds the server built from this checkout, with a scratch port, no hc and a login shell that reads no system profile in its settings, its log already holding 20 MB, and its LaunchAgent\'s plist written under a scratch label,',
    () {
      late _Build build;

      setUpAll(() async {
        // Built once; each when installs it into a scratch home of its own,
        // as each changes its log, its database and launchd's state.
        build = await _Build.make();
      });

      group('when the LaunchAgent is loaded into your launchd domain,', () {
        late _ScratchAgent agent;
        late int? answers;
        late String log;
        late int older;

        setUpAll(() async {
          agent = await build.install();
          addTearDown(agent.bootOut);
          await agent.load();
          answers = agent.serverPid();
          log = File(agent.log).readAsStringSync();
          older = File('${agent.log}.1').lengthSync();
        });

        test('then the server answers on its port.', () {
          expect(answers, isNotNull);
        });

        test(
          'then its log is a new one, which starts saying it rolled, and the older one holds the 20 MB the log held.',
          () {
            expect(
              [log.split('\n').first, older],
              [
                'log: rolled at 20 MB: the one before is ${agent.log}.1',
                20 * 1024 * 1024,
              ],
            );
          },
        );
      });

      group('when its server is killed, as a crash ends it,', () {
        late int first;
        late int? again;

        setUpAll(() async {
          final agent = await build.install();
          addTearDown(agent.bootOut);
          await agent.load();
          first = agent.serverPid()!;
          Process.killPid(first, ProcessSignal.sigkill);
          await until(() {
            final now = agent.serverPid();
            return now != null && now != first;
          }, what: 'the server to answer again');
          again = agent.serverPid();
        });

        test(
          'then launchd starts it again: another process answers on its port.',
          () {
            expect(again, allOf(isNotNull, isNot(first)));
          },
        );
      });

      group('when it is booted out,', () {
        late int server;
        late bool known;

        setUpAll(() async {
          final agent = await build.install();
          addTearDown(agent.bootOut);
          await agent.load();
          server = agent.serverPid()!;
          await agent.bootOut();
          await until(() => !_runs(server), what: 'the server to end');
          known = agent.loaded;
        });

        test(
          'then the server ends, and launchd knows its label no more.',
          () {
            expect([_runs(server), known], [false, false]);
          },
        );
      });
    },
    testOn: 'mac-os',
    tags: ['service'],
    timeout: const Timeout(Duration(minutes: 15)),
  );
}

/// The server built from this checkout, as the bundle holds it, which
/// [install] installs into scratch homes.
final class _Build {
  _Build._(this.folder);

  /// Its folder, which holds the bundle.
  final String folder;

  /// Builds the server, removed after the tests that made it.
  static Future<_Build> make() async {
    final folder = (await Directory('/tmp').createTemp('s277b.')).path;
    addTearDown(() => Directory(folder).delete(recursive: true));
    await _run(Platform.resolvedExecutable, [
      'build',
      'cli',
      '--target',
      'bin/main.dart',
      '--output',
      folder,
    ]);
    return _Build._(folder);
  }

  /// Installs the server into a scratch home's data folder, as an install
  /// lays it out, its settings naming a free port for each of its own
  /// ([serverPortSettings]) and an hc that isn't
  /// there, so it starts no core of its own, and zsh as its login shell,
  /// whose `.zshenv` in the scratch home turns the system's profiles off:
  /// `/etc/zprofile`'s path_helper would put `/etc/paths.d`'s Homebrew on
  /// its PATH, and the server would run the host's Codex updater (S437); its
  /// log already holding 20 MB; and writes its plist with
  /// `tool/launch_agent.sh`, under a scratch label. The home is removed
  /// after the tests that made it.
  Future<_ScratchAgent> install() async {
    final root = (await Directory('/tmp').createTemp('s277.')).path;
    addTearDown(() => Directory(root).delete(recursive: true));
    final [port] = await freePorts(1);
    final agent = _ScratchAgent._(
      root,
      'sh.ruddr.test.${Random().nextInt(1 << 32).toRadixString(16)}',
      port,
    );
    final data = agent.dataFolder;
    await Directory(data).create(recursive: true);
    for (final folder in ['$folder/bundle', 'migrations', 'hooks']) {
      await _run('/bin/cp', ['-Rp', folder, '$data/']);
    }
    await Directory('$data/config').create();
    for (final file in ['production.yaml', 'models.yaml']) {
      await File('config/$file').copy('$data/config/$file');
    }
    await File(
      '$data/settings.yaml',
    ).writeAsString(
      '${serverPortSettings(api: port)}'
      'shell: /bin/zsh\ntools:\n  hc: $root/no-hc\n',
    );
    await File('${agent.home}/.zshenv').writeAsString('unsetopt GLOBAL_RCS\n');
    await Directory(File(agent.log).parent.path).create(recursive: true);
    await File(agent.log).writeAsBytes(Uint8List(20 * 1024 * 1024));
    final written = await Process.run(
      'tool/launch_agent.sh',
      [data, agent.label],
      environment: {'HOME': agent.home, 'PATH': '/usr/bin:/bin'},
      includeParentEnvironment: false,
    );
    if (written.exitCode != 0) {
      throw StateError('the plist wasn\'t written: ${written.stderr}');
    }
    await File(agent.plist).writeAsString(written.stdout as String);
    return agent;
  }
}

/// The server installed into a scratch home, and its LaunchAgent under a
/// scratch label, which [load] loads into your launchd domain and [bootOut]
/// boots out.
final class _ScratchAgent {
  _ScratchAgent._(this.root, this.label, this.port);

  /// Its folder: the home and the plist are in it.
  final String root;

  /// Its scratch label, never `sh.ruddr.server`.
  final String label;

  /// The port its settings name.
  final int port;

  String get home => '$root/h';

  String get dataFolder => '$home/Library/Application Support/Ruddr';

  String get log => '$home/Library/Logs/Ruddr/server.log';

  String get plist => '$root/$label.plist';

  /// Your launchd domain: your login's, where one runs, else your user's,
  /// as over SSH.
  static final String domain = () {
    final user = Process.runSync('/usr/bin/id', ['-u']).stdout.toString();
    final gui = 'gui/${user.trim()}';
    return Process.runSync('/bin/launchctl', ['print', gui]).exitCode == 0
        ? gui
        : 'user/${user.trim()}';
  }();

  /// Loads it into [domain], and waits until its server answers.
  Future<void> load() async {
    await _run('/bin/launchctl', ['bootstrap', domain, plist]);
    await until(
      () => serverPid() != null,
      what: 'the server to answer on port $port',
    );
  }

  /// Boots it out of [domain], if it's in it, and waits until launchd knows
  /// its label no more: launchd lets go of it after its server ends, and
  /// loading it before then fails.
  Future<void> bootOut() async {
    if (!loaded) return;
    await Process.run('/bin/launchctl', ['bootout', '$domain/$label']);
    await until(() => !loaded, what: 'launchd to let go of $label');
  }

  /// Whether launchd knows its label.
  bool get loaded =>
      Process.runSync('/bin/launchctl', [
        'print',
        '$domain/$label',
      ]).exitCode ==
      0;

  /// The pid of the process launchd runs for it, when it answers `/readyz`
  /// on [port]; else null.
  int? serverPid() {
    final readyz = Process.runSync('/usr/bin/curl', [
      '-s',
      '-o',
      '/dev/null',
      '-w',
      '%{http_code}',
      '--max-time',
      '1',
      'http://127.0.0.1:$port/readyz',
    ]);
    if ('${readyz.stdout}' != '200') return null;
    final printed = Process.runSync('/bin/launchctl', [
      'print',
      '$domain/$label',
    ]).stdout.toString();
    return int.tryParse(
      RegExp(r'^\s*pid = (\d+)$', multiLine: true).firstMatch(printed)?[1] ??
          '',
    );
  }
}

/// Whether process [pid] still runs.
bool _runs(int pid) =>
    Process.runSync('/bin/kill', ['-0', '$pid']).exitCode == 0;

/// Runs [program] in this package's folder; throws, with what it said,
/// when it fails.
Future<void> _run(String program, List<String> arguments) async {
  final run = await Process.run(program, arguments);
  if (run.exitCode != 0) {
    throw StateError(
      '$program ${arguments.join(' ')} failed: ${run.stdout}${run.stderr}',
    );
  }
}
