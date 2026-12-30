@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/local_server.dart' show portIn;
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/server_process.dart';
import 'support/stand_in_installs.dart';

/// A first install's first start (S952), as S947 saw it on fresh systems: the
/// compiled server in production mode, its data folder as install.sh makes it,
/// on a computer with no hc and one agent. What it keeps is closed to every
/// other account, it makes nothing for an agent that isn't there, and its log
/// says nothing false: what isn't installed, and no more of it.
void main() {
  group(
    'Given a computer with Antigravity alone, and Ruddr put in its data folder, open to all, with the folder "grok" of its own and no team.yaml yet,',
    () {
      late InstallWorld world;
      late String folder;

      setUpAll(() async {
        world = await InstallWorld.make();
        folder = await _dataFolderIn(world);
        await Directory('$folder/grok').create();
        await Process.run('chmod', ['755', world.home, folder]);
        await File(
          '${world.home}/.profile',
        ).writeAsString('PATH="\$HOME/.local/bin:\$PATH"\n');
        writeExecutable(
          '${world.home}/.local/bin/agy',
          '#!/bin/sh\necho 1.5.15\n',
        );
      });

      group('when its server starts,', () {
        late _Installed server;
        late String output;

        setUpAll(() async {
          server = await _Installed.start(world, folder);
          await server.untilSaid('versions: agy 1.5.15 is installed');
          output = server.output;
        });

        test('then its data folder is yours alone.', () {
          expect(_modeOf(folder), '700');
        });

        test(
          'then the folder where agents in no project work is yours alone.',
          () {
            expect(_modeOf('${world.home}/.ruddr'), '700');
          },
        );

        test('then nothing is made for Codex in your home.', () {
          expect(Directory('${world.home}/.codex').existsSync(), isFalse);
        });

        test(
          'then its log tells of no draft it couldn\'t keep, no team settings missing, and nothing of Codex or Grok but that they aren\'t installed.',
          () {
            expect(
              output
                  .split('\n')
                  .where((line) => !line.contains('isn\'t installed'))
                  .where(_saysOfNothing.hasMatch),
              isEmpty,
            );
          },
        );

        group('and you install Codex, and the app has the server look,', () {
          setUpAll(() async {
            writeExecutable(
              '${world.home}/.local/bin/codex',
              '#!/bin/sh\n'
                  'case "\$1" in --version) echo "codex-cli 0.169.0" ;; '
                  '*) exit 1 ;; esac\n',
            );
            await server.looksForAgents();
            await server.untilSaid('versions: codex 0.169.0 is installed');
          });

          test(
            'then nothing is made for it in your home until a chat of it starts.',
            () {
              expect(Directory('${world.home}/.codex').existsSync(), isFalse);
            },
          );
        });
      });
    },
  );

  test(
    'Given a computer with no agent, and a login shell that ends before it gives its PATH, '
    'when Ruddr\'s server starts there first, '
    'then nothing is made for Codex in your home.',
    () async {
      final world = await InstallWorld.make();
      final folder = await _dataFolderIn(world);
      await File('${world.home}/.profile').writeAsString('exit 1\n');

      final server = await _Installed.start(world, folder);
      await server.untilSaid('localhost links reach this machine');

      expect(
        (
          pathRead: !server.output.contains('gave no PATH'),
          codex: Directory('${world.home}/.codex').existsSync(),
        ),
        (pathRead: false, codex: false),
      );
    },
  );
}

/// What a first start's log said of what isn't there (S947).
final _saysOfNothing = RegExp(
  'could not keep a draft|no team settings|codex|'
  r'no version from|update failed|grok: ',
);

/// Who may do what with what's at [path], as `chmod` writes it.
String _modeOf(String path) =>
    (FileStat.statSync(path).mode & 0x1ff).toRadixString(8);

/// The compiled server, run in production mode as the installed one is, in a
/// world's home.
final class _Installed {
  _Installed._(this._folder, this._process, this._output);

  final String _folder;
  final Process _process;
  final StringBuffer _output;

  /// What it printed so far.
  String get output => '$_output';

  /// Starts it on [folder], [world]'s data folder, on ports of its own, with
  /// no core to reach. It's stopped as the test or group ends.
  static Future<_Installed> start(InstallWorld world, String folder) async {
    final process = await Process.start(
      await compiledServer(),
      ['--mode', 'production', '--apply-migrations'],
      workingDirectory: folder,
      environment: {
        ...serverEnvironment(world.root, carrying: const {}, installed: true),
        ...world.environment,
      },
      includeParentEnvironment: false,
    );
    final output = StringBuffer();
    final done = Future.wait([
      process.stdout.transform(systemEncoding.decoder).forEach(output.write),
      process.stderr.transform(systemEncoding.decoder).forEach(output.write),
    ]);
    addTearDown(() async {
      process.kill(ProcessSignal.sigkill);
      await untilDone(done, 'the server to end, killed');
    });
    return _Installed._(folder, process, output);
  }

  /// Waits until it printed [line].
  Future<void> untilSaid(String line) async {
    var ended = false;
    unawaited(_process.exitCode.then((_) => ended = true));
    await until(
      () => ended || output.contains(line),
      what: 'the server to say "$line"',
    );
    if (!output.contains(line)) throw StateError('It ended:\n$output');
  }

  /// Has your app, paired with it, ask it to look for agents.
  Future<void> looksForAgents() async {
    final address = 'http://127.0.0.1:${portIn(_folder)}/';
    final app = Client(address);
    addTearDown(app.close);
    final paired = await app.pairing.claimWithKeys(DevicePlatform.linux, null);
    app.authKeyProvider = PairedKey(paired.token);
    await app.machine.lookForAgents();
  }
}

/// Puts what an installed server's data folder holds before its first start in
/// [world]'s home, but its scripts and roles; the folder.
Future<String> _dataFolderIn(InstallWorld world) async {
  final folder = '${world.home}/.local/share/ruddr';
  await Directory('$folder/config').create(recursive: true);
  await File(
    'config/production.yaml',
  ).copy('$folder/config/production.yaml');
  await Link(
    '$folder/migrations',
  ).create('${Directory.current.path}/migrations');
  return folder;
}
