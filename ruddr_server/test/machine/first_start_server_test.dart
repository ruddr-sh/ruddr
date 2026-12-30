@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../support/executables.dart' show writeExecutable;
import 'support/installed_server.dart';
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
        folder = await dataFolderIn(world);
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
        late InstalledServer server;
        late String output;

        setUpAll(() async {
          server = await InstalledServer.start(world, folder);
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
            final claimed = await server
                .client(key: server.hereKey)
                .pairing
                .claimWithKeys(DevicePlatform.linux, null);
            await server.client(key: claimed.token).machine.lookForAgents();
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
      final folder = await dataFolderIn(world);
      await File('${world.home}/.profile').writeAsString('exit 1\n');

      final server = await InstalledServer.start(world, folder);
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
