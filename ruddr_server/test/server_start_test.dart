@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:test/test.dart';

import 'hc/support/waits.dart';
import 'support/server_process.dart';
import 'support/tools_here.dart';
import 'reviews/support/review_repos.dart';
import 'support/executables.dart' show copyExecutable, writeExecutable;
import 'support/scratch_files.dart' show newScratch, textAt, writeFiles;
import 'team/support/team_support.dart';

void main() {
  group(
    'Given the development server on a port it bound itself, with a fresh database,',
    () {
      late StartedServer server;
      late List<InternetAddress> otherAddresses;

      setUpAll(() async {
        otherAddresses = [
          InternetAddress.loopbackIPv6,
          ...await nonLoopbackAddresses(),
        ];
        server = await StartedServer.start();
        addTearDown(server.stop);
      });

      test(
        'when /readyz is called on 127.0.0.1, '
        'then it answers 200.',
        () async {
          final status = await getStatus(
            Uri.http('127.0.0.1:${server.port}', '/readyz'),
          );

          expect(status, HttpStatus.ok, reason: server.output);
        },
      );

      group('when it has served long enough to say where,', () {
        late String written;

        setUpAll(() async {
          final file = File('${server.folder}/port');
          await until(() => file.existsSync());
          written = file.readAsStringSync();
        });

        test(
          'then the port it serves on is written in its folder, for the agents\' CLI.',
          () {
            expect(written, '${server.port}\n');
          },
        );
      });

      group(
        'when inspecting its listeners and connecting outside 127.0.0.1,',
        () {
          late List<String> listeners;
          late List<InternetAddress> accepted;

          setUpAll(() async {
            listeners = await server.listeningAddresses();
            accepted = await acceptingAddresses(otherAddresses, server.port);
          });

          test('then its only listener is on 127.0.0.1.', () {
            expect(listeners, ['127.0.0.1:${server.port}']);
          });

          test('then no other address accepts the connection.', () {
            expect(accepted, isEmpty);
          });
        },
      );
    },
  );

  group(
    'Given a host whose PATH and whose HOME\'s profile hold its own codex, installed at 0.169.0 as its ~/.codex/packages/standalone/current, which its update moves onto 0.177.3, '
    'and the development server run from that host with a stand-in codex first on its own PATH, at 0.169.0, which writes down what it is asked and installs 0.177.3 when asked to update,',
    () {
      late String asked;
      late String standIn;
      late String current;
      late String? installedBefore;
      late Map<String, String> host;

      setUpAll(() async {
        final scratch = await newScratch('stand-in-codex');
        final releases = '$scratch/host/.codex/packages/standalone/releases';
        current = '$scratch/host/.codex/packages/standalone/current';
        await Directory('$releases/0.169.0').create(recursive: true);
        await Directory('$releases/0.177.3').create(recursive: true);
        await Link(current).create('$releases/0.169.0');
        writeExecutable(
          '$scratch/host/bin/codex',
          '#!/bin/sh\n'
              'case \$1 in\n'
              '  --version) echo "codex-cli \$(basename "\$(readlink \'$current\')")" ;;\n'
              '  update) ln -sfn \'$releases/0.177.3\' \'$current\' ;;\n'
              'esac\n',
        );
        await File(
          '$scratch/host/.profile',
        ).writeAsString('PATH="\$HOME/bin:\$PATH"\n');
        host = {
          ...Platform.environment,
          'HOME': '$scratch/host',
          'PATH': '$scratch/host/bin:/usr/bin:/bin',
        };
        installedBefore = _linkAsItStands(current);
        asked = '$scratch/asked';
        final version = '$scratch/version';
        await File(version).writeAsString('codex-cli 0.169.0\n');
        standIn = writeExecutable(
          '$scratch/codex',
          '#!/bin/sh\n'
              'echo "\$*" >> \'$asked\'\n'
              'case \$1 in\n'
              '  --version) cat \'$version\' ;;\n'
              '  update) echo \'codex-cli 0.177.3\' > \'$version\' ;;\n'
              'esac\n',
        ).path;
      });

      group(
        'when it starts, and reads its codex\'s version after updating it,',
        () {
          late List<String> lines;
          late String? installedAfter;

          setUpAll(() async {
            final server = await StartedServer.start(
              carrying: host,
              programs: {'codex': standIn},
            );
            addTearDown(server.stop);
            await server.untilSaid('versions: codex 0.177.3 is installed');
            // Nothing written down where it was never asked.
            lines = const LineSplitter().convert(textAt(asked) ?? '');
            installedAfter = _linkAsItStands(current);
          });

          test('then the stand-in codex was asked to update.', () {
            expect(lines, contains('update'));
          });

          test(
            'then the host\'s ~/.codex/packages/standalone/current still names 0.169.0, untouched.',
            () {
              expect(
                [Link(current).targetSync().split('/').last, installedAfter],
                ['0.169.0', installedBefore],
              );
            },
          );
        },
      );
    },
    testOn: 'linux',
  );

  group(
    'Given API, insights and web servers each on a port it bound itself, with a fresh database,',
    () {
      late StartedServer server;
      late List<int> ports;
      late List<InternetAddress> otherAddresses;

      setUpAll(() async {
        otherAddresses = [
          InternetAddress.loopbackIPv6,
          ...await nonLoopbackAddresses(),
        ];
        // Port 0: each server binds one of the system's choosing.
        server = await StartedServer.start(
          entrypoint: 'test/fixtures/with_all_servers.dart',
          listeners: 3,
          extraConfiguration: '''
insightsServer:
  port: 0
  publicHost: localhost
  publicPort: 8741
  publicScheme: http
webServer:
  port: 0
  publicHost: localhost
  publicPort: 8742
  publicScheme: http
''',
        );
        addTearDown(server.stop);
        ports = server.ports;
      });

      group(
        'when checking all three servers\' health and listening addresses,',
        () {
          late List<int> statuses;
          late List<String> listeners;
          late List<InternetAddress> accepted;

          setUpAll(() async {
            statuses = [
              for (final port in ports)
                await getStatus(Uri.http('127.0.0.1:$port', '/readyz')),
            ];
            listeners = await server.listeningAddresses();
            accepted = [
              for (final port in ports)
                ...await acceptingAddresses(otherAddresses, port),
            ];
          });

          test('then every server answers 200 on 127.0.0.1.', () {
            expect(statuses, [HttpStatus.ok, HttpStatus.ok, HttpStatus.ok]);
          });

          test('then all three listeners bind only 127.0.0.1.', () {
            expect(
              listeners,
              unorderedEquals([for (final port in ports) '127.0.0.1:$port']),
            );
          });

          test('then no other address accepts a connection to any server.', () {
            expect(accepted, isEmpty);
          });
        },
      );
    },
  );

  group(
    'Given a repository whose README.md holds Sled, and the server started with a PATH holding no programs, its git named by RUDDR_GIT, with a project of the repository,',
    () {
      late StartedServer server;
      late String repository;
      late int project;

      setUpAll(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'docs: Name the sled',
          branch: 'main',
          at: '2026-11-20T08:00:00Z',
          files: {'README.md': 'Sled\n'},
        );
        server = await StartedServer.start(
          entrypoint: 'test/fixtures/with_a_project.dart',
          environment: {
            'PROJECT_FOLDER': repository,
            'RUDDR_GIT': toolHere(Tool.git)!,
            'RUDDR_SHELL': '/bin/sh',
            'PATH': '/no-programs-here',
          },
        );
        addTearDown(server.stop);
        final written = File('${server.folder}/project');
        await until(() => written.existsSync());
        project = int.parse(await written.readAsString());
      });

      test(
        'when Files reads README.md through the server, '
        'then its text is Sled, read with the git the server found.',
        () async {
          final client = Client('http://127.0.0.1:${server.port}/')
            ..authKeyProvider = PairedKey(await server.appToken);
          addTearDown(client.close);

          final file = await client.files.file(
            project,
            repository,
            'README.md',
          );

          expect(file.text, 'Sled\n', reason: server.output);
        },
      );
    },
  );
  group(
    'Given the development server, and the app watching its machine, its first reading come,',
    () {
      late StartedServer server;
      late List<MachineEvent> events;
      late Completer<void> ended;
      var stopped = false;

      setUpAll(() async {
        server = await StartedServer.start();
        addTearDown(() async {
          if (!stopped) await server.stop();
        });
        final client = Client('http://127.0.0.1:${server.port}/')
          ..authKeyProvider = PairedKey(await server.appToken);
        addTearDown(client.close);
        events = [];
        ended = Completer();
        void end([Object? _]) {
          if (!ended.isCompleted) ended.complete();
        }

        final watching = client.machine.watch().listen(
          events.add,
          onError: end,
          onDone: end,
        );
        addTearDown(watching.cancel);
        await until(() => events.isNotEmpty, what: 'the first reading');
      });

      group('when the server is stopped, as an install stops it,', () {
        setUpAll(() async {
          stopped = true;
          await server.stop();
          await untilDone(ended.future, 'the watch to end');
        });

        test(
          'then the last the watch heard, before it ended, is that the server is restarting.',
          () {
            expect(events.last.kind, MachineEventKind.restarting);
          },
        );
      });
    },
  );
}

/// The server's real entry point in its own process, run from a scratch
/// server directory that copies the configuration and links migrations, so
/// its relative SQLite file is fresh and lands in the scratch directory. It
/// runs the executable compiled once from the sources ([compiledServer]),
/// and binds ports of the system's choosing: [ports] are the ones it bound,
/// read from its own sockets, so no other process can answer for it.
class StartedServer {
  StartedServer._(
    this.ports,
    this._process,
    this._directory,
    this._output,
    this._executable,
    this._environment,
    this._listeners,
    this._reading,
  );

  /// The ports this server listens on, lowest first.
  final List<int> ports;
  final Process _process;
  final Directory _directory;
  final StringBuffer _output;
  final String _executable;
  final Map<String, String> _environment;
  final int _listeners;
  final List<StreamSubscription<String>> _reading;

  /// The API's port, for a server that serves the API only, its proxy for
  /// localhost links (S375) and its Wi-Fi listener (S448) aside.
  int get port =>
      ports.where((each) => each != proxyPort && each != wifiPort).single;

  /// The port its Wi-Fi listener said it listens on ([wifiPortSaid]).
  int? get wifiPort => wifiPortSaid(output);

  /// The port its proxy for localhost links said it listens on
  /// ([proxyPortSaid]).
  int? get proxyPort => proxyPortSaid(output);

  /// The scratch folder it runs from, its data folder as a development run.
  String get folder => _directory.path;

  /// The scratch HOME it runs with, whose `.claude` and `.codex` it reads
  /// the agents' sessions from (§8.5).
  String get home => '${_directory.path}/home';

  /// Where it keeps the chats' images (S72), your notes' with them (S84):
  /// its directory's `images`, a folder for each chat.
  String get images => '${_directory.path}/images';

  /// What the server printed so far, for failure messages.
  String get output => _output.toString();

  /// The files it has open now, by their paths, as the system tells them: none
  /// once it's gone.
  List<String> get opened {
    String? pathOf(Link file) {
      try {
        return file.targetSync();
      } on FileSystemException {
        // Closed meanwhile.
        return null;
      }
    }

    try {
      return [
        for (final file in Directory(
          '/proc/${_process.pid}/fd',
        ).listSync(followLinks: false))
          if (file is Link) ?pathOf(file),
      ];
    } on FileSystemException {
      return const [];
    }
  }

  /// Whether it has a file open now whose path ends with [path].
  bool hasOpen(String path) => opened.any((file) => file.endsWith(path));

  /// Waits until what it printed holds [line].
  Future<void> untilSaid(String line) => until(
    () => output.contains(line),
    what: 'the server to say "$line"',
  );

  /// Starts [entrypoint]'s server, which listens on [listeners] ports once
  /// it serves, in a test's environment ([serverEnvironment]): with the
  /// test's variables it carries, [carrying], this test's own unless named,
  /// and in the scratch hc session [hcSession] names, if any; [environment]
  /// adds to it, or replaces a variable of it, such as `HC_SOCKET`. [hooks]
  /// are scripts its hooks folder holds, by name: copies of the paths
  /// given, to run. [programs] are the stand-ins its PATH finds first, by
  /// name: copies of the paths given, in its folder's `bin`, which the
  /// Linux tests alone run (AGENTS.md). [agents] are the agents' own programs
  /// that are here, by name, such as `claude`, each a stand-in that does
  /// nothing: an agent that isn't here can't be launched (S864), and a fake
  /// core runs none. [files] are in its folder, its
  /// data folder, before it starts, each a text by its path there, as a
  /// sign-in it keeps (S479). [executable] runs in place of [entrypoint]'s
  /// build, such as a bundle's server (S479).
  static Future<StartedServer> start({
    String entrypoint = 'bin/main.dart',
    int listeners = 1,
    String extraConfiguration = '',
    Map<String, String>? carrying,
    Map<String, String>? hcSession,
    Map<String, String> environment = const {},
    Map<String, String> hooks = const {},
    Map<String, String> programs = const {},
    Set<String> agents = const {},
    Map<String, String> files = const {},
    String? executable,
  }) async {
    final package = Directory.current.path;
    executable ??= await compiledServer(target: entrypoint);
    final directory = await Directory.systemTemp.createTemp('ruddr_server.');
    Process? process;
    try {
      await Directory('${directory.path}/config').create();
      final configuration = await File(
        '$package/config/development.yaml',
      ).readAsString();
      await File('${directory.path}/config/development.yaml').writeAsString(
        '$configuration\n$extraConfiguration',
      );
      await Link('${directory.path}/migrations').create('$package/migrations');
      if (hooks.isNotEmpty) {
        await Directory('${directory.path}/hooks').create();
        for (final MapEntry(key: name, value: source) in hooks.entries) {
          copyExecutable(source, '${directory.path}/hooks/$name');
        }
      }
      for (final MapEntry(key: name, value: source) in programs.entries) {
        copyExecutable(source, '${directory.path}/bin/$name');
      }
      for (final name in agents) {
        writeExecutable('${directory.path}/bin/$name', '#!/bin/sh\n');
      }
      await writeFiles(directory.path, files);

      final runsWith = {
        ...serverEnvironment(
          directory.path,
          carrying: carrying,
          hcSession: hcSession,
        ),
        ...environment,
      };
      process = await Process.start(
        executable,
        ['--mode', 'development', '--apply-migrations'],
        workingDirectory: directory.path,
        environment: runsWith,
        includeParentEnvironment: false,
      );
      return await _listening(
        process,
        directory,
        executable,
        runsWith,
        listeners,
      );
    } catch (_) {
      if (process != null) await _stopProcess(process);
      await directory.delete(recursive: true);
      rethrow;
    }
  }

  /// [process], started from [executable] in [directory] with
  /// [environment], once it listens on [listeners] ports.
  static Future<StartedServer> _listening(
    Process process,
    Directory directory,
    String executable,
    Map<String, String> environment,
    int listeners,
  ) async {
    final output = StringBuffer();
    final reading = [
      for (final said in [process.stdout, process.stderr])
        said.transform(systemEncoding.decoder).listen(output.write),
    ];
    final ports = await untilListening(
      process,
      output: output.toString,
      count: listeners,
    );
    return StartedServer._(
      ports,
      process,
      directory,
      output,
      executable,
      environment,
      listeners,
      reading,
    );
  }

  /// Reads no more of what it prints from now on, as a log whose reader is
  /// stuck: it ends up with its words waiting.
  void leavesItsLogUnread() {
    for (final each in _reading) {
      each.pause();
    }
  }

  /// What its process ended with, once it ends by itself.
  Future<int> get ended =>
      untilDone(_process.exitCode, 'the server to end by itself');

  /// Asks this server to end, as an install does, by its pid: what it ended
  /// with, or null where it still runs after [within], killed then.
  Future<int?> endsWithin(Duration within) async {
    _process.kill(ProcessSignal.sigterm);
    final ended = await _process.exitCode
        .then<int?>((code) => code)
        .timeout(within, onTimeout: () => null);
    if (ended == null) await kill();
    return ended;
  }

  /// This server's process stopped, by its pid, its folder kept, for a
  /// test to read or clear what it left before it starts again
  /// ([restarted]).
  Future<void> stopProcess() => _stopProcess(_process);

  /// This server stopped, by its pid, and started again in its folder with
  /// its environment, as the service's restart does: its database, its
  /// data folder and its settings as it left them. The one returned stops
  /// and removes the folder; this one is stopped already.
  Future<StartedServer> restarted() async {
    await _stopProcess(_process);
    Process? process;
    try {
      process = await Process.start(
        _executable,
        ['--mode', 'development', '--apply-migrations'],
        workingDirectory: _directory.path,
        environment: _environment,
        includeParentEnvironment: false,
      );
      return await _listening(
        process,
        _directory,
        _executable,
        _environment,
        _listeners,
      );
    } catch (_) {
      if (process != null) await _stopProcess(process);
      await _directory.delete(recursive: true);
      rethrow;
    }
  }

  /// Reads only this child process's listening sockets. The server runs on WSL,
  /// so /proc gives the actual bindings even if a firewall rejects connections.
  Future<List<String>> listeningAddresses() async => [
    for (final listener in await listenersOf(_process.pid))
      '${listener.address.address}:${listener.port}',
  ];

  Future<String>? _appToken;

  /// The token of the app paired with it as yours is after the update
  /// (S269): the open claim, taken at the first ask, for each call a test
  /// makes in your voice, as the app.
  Future<String> get appToken => _appToken ??= () async {
    final client = Client('http://127.0.0.1:$port/');
    try {
      return (await client.pairing.claimWithKeys(
        DevicePlatform.windows,
        null,
      )).token;
    } finally {
      client.close();
    }
  }();

  /// This server's process killed with SIGKILL, by its pid, as the OOM
  /// killer ends one: none of its stop runs. Its folder stays, for [stop].
  Future<void> kill() async {
    _process.kill(ProcessSignal.sigkill);
    await untilDone(_process.exitCode, 'the server to end, killed');
  }

  /// Stops the process this server started, by its pid, then removes its
  /// scratch directory.
  Future<void> stop() async {
    await _stopProcess(_process);
    // Gone already when a restart of it ([restarted]) stopped first.
    if (await _directory.exists()) await _directory.delete(recursive: true);
  }

  static Future<void> _stopProcess(Process process) async {
    process.kill(ProcessSignal.sigterm);
    final stopped = await process.exitCode
        .then((_) => true)
        .timeout(const Duration(seconds: 30), onTimeout: () => false);
    if (!stopped) {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
    }
  }
}

Future<int> getStatus(Uri uri) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(uri)).close();
    await response.drain<void>();
    return response.statusCode;
  } finally {
    client.close(force: true);
  }
}

/// The machine's IPv4 and global IPv6 addresses, without the loopback.
Future<List<InternetAddress>> nonLoopbackAddresses() async => [
  for (final interface in await NetworkInterface.list())
    for (final address in interface.addresses)
      if (!address.isLinkLocal) address,
];

/// Those of [addresses] that accept a TCP connection on [port].
Future<List<InternetAddress>> acceptingAddresses(
  List<InternetAddress> addresses,
  int port,
) async {
  final accepting = <InternetAddress>[];
  for (final address in addresses) {
    try {
      final socket = await Socket.connect(
        address,
        port,
        timeout: const Duration(seconds: 2),
      );
      socket.destroy();
      accepting.add(address);
    } on SocketException {
      // Refused, unreachable or timed out: not accepting.
    }
  }
  return accepting;
}

/// The link at [path] as it stands: its inode, its time and its target, as
/// `stat` has the link itself, which an update that moves it changes.
String? _linkAsItStands(String path) {
  final stat = Process.runSync('stat', ['--format', '%i %y %N', path]);
  return stat.exitCode == 0 ? '${stat.stdout}' : null;
}
