import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/files_world.dart';

/// `#` outside the project (S230; shortcuts.md, `#`: "A path that starts
/// with `~/` or `/` lists that folder on the machine instead"): Files
/// lists that folder, its folders first, every file in it, each path as
/// the folder was written.
void main() {
  withServerpod('A folder on the machine', (sessionBuilder, _) {
    group(
      'Given the server\'s home holding Codes/serverpod, with its folder tools, and its files CONTRIBUTING.md and .env,',
      () {
        late FilesWorld world;
        late String home;

        setUpAll(() async {
          home = (await scratchFolder()).path;
          final folder = '$home/Codes/serverpod';
          await Directory('$folder/tools').create(recursive: true);
          await File('$folder/CONTRIBUTING.md').writeAsString('# Contribute');
          await File('$folder/.env').writeAsString('');
          world = await FilesWorld.start(sessionBuilder, home: home);
        });

        group('when Files lists ~/Codes/serverpod/,', () {
          late List<FilesEntry> listed;

          setUpAll(() async {
            listed = await world.files.machineFolder('~/Codes/serverpod/');
          });

          test(
            'then it gives the folder tools, then .env and CONTRIBUTING.md, each from ~/.',
            () {
              expect(
                [for (final entry in listed) (entry.path, entry.folder)],
                [
                  ('~/Codes/serverpod/tools', true),
                  ('~/Codes/serverpod/.env', false),
                  ('~/Codes/serverpod/CONTRIBUTING.md', false),
                ],
              );
            },
          );

          test(
            'then each entry\'s whole path is in the server\'s home, ~ expanded.',
            () {
              expect(
                [for (final entry in listed) entry.full],
                [
                  '$home/Codes/serverpod/tools',
                  '$home/Codes/serverpod/.env',
                  '$home/Codes/serverpod/CONTRIBUTING.md',
                ],
              );
            },
          );
        });

        group('when Files lists the same folder by its whole path,', () {
          late List<FilesEntry> listed;

          setUpAll(() async {
            listed = await world.files.machineFolder('$home/Codes/serverpod');
          });

          test('then each entry\'s path is whole too.', () {
            expect(
              [for (final entry in listed) entry.path],
              [
                '$home/Codes/serverpod/tools',
                '$home/Codes/serverpod/.env',
                '$home/Codes/serverpod/CONTRIBUTING.md',
              ],
            );
          });

          test('then each entry\'s whole path is its path.', () {
            expect(
              [for (final entry in listed) entry.full],
              [
                '$home/Codes/serverpod/tools',
                '$home/Codes/serverpod/.env',
                '$home/Codes/serverpod/CONTRIBUTING.md',
              ],
            );
          });
        });

        test(
          'when Files lists ~, the home alone, '
          'then it gives Codes, from ~/, its whole path in the server\'s home.',
          () async {
            final listed = await world.files.machineFolder('~');

            expect(
              [for (final entry in listed) (entry.path, entry.full)],
              [('~/Codes', '$home/Codes')],
            );
          },
        );

        test(
          'when Files is asked for Codes/serverpod/, a path from neither ~/ nor /, '
          'then it refuses it as invalid.',
          () async {
            await expectLater(
              world.files.machineFolder('Codes/serverpod/'),
              throwsA(
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.invalid,
                ),
              ),
            );
          },
        );
      },
    );
  });
}
