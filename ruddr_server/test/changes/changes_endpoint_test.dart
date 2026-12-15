import 'dart:io';

import 'package:ruddr_server/src/changes/baked_changes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import '../support/sessions.dart';

/// The server knows its build and its own changes (S90; the changelog,
/// design/changelog/index.html): `changes.list` reads what its install
/// baked into its bundle, `config/changes.json`, the commit it installed
/// and the entries of `changelog.d` that landed with the server or the
/// client. Nothing is fetched; a bundle built without git, or one whose
/// baked file can't be read, answers with its build empty and no changes.
void main() {
  withServerpod('The server\'s build and changes', (sessionBuilder, endpoints) {
    /// [changes] as (file, unit, type, text, commit, at).
    List<(String, String, String, String, String?, DateTime?)> read(
      List<ServerChange> changes,
    ) => [
      for (final change in changes)
        (
          change.file,
          change.unit,
          change.type,
          change.text,
          change.commit,
          change.at,
        ),
    ];

    group(
      'Given a bundle baked at commit 68e26d5, its number 812, with S88\'s fix landed there at 2026-11-12 19:25:52 UTC and S89\'s feature at 19:18:03,',
      () {
        late List<String> logged;

        setUpAll(() async {
          final path = '${(await scratchFolder()).path}/changes.json';
          await File(path).writeAsString('''
{"build": "68e26d5374e6f40842629b1f3e6bda8689ad6a65", "buildNumber": 812, "changes": [
  {
    "file": "20261112192552-S88.md",
    "unit": "S88",
    "type": "fix",
    "text": "Reads a message another session sends mid-turn as that session's, not yours.",
    "commit": "68e26d5374e6f40842629b1f3e6bda8689ad6a65",
    "at": "2026-11-12T19:25:52.000Z",
    "only": null
  },
  {
    "file": "20261112191803-S89.md",
    "unit": "S89",
    "type": "feat",
    "text": "Orders the chat list by when a chat last had something for you.",
    "commit": "8b21813892ebd19c4a7b609005e80ffdc992c10b",
    "at": "2026-11-12T19:18:03.000Z",
    "only": null
  }
]}
''');
          logged = [];
          RuddrServices.changes = BakedChanges(path: path, log: logged.add);
          addTearDown(() => RuddrServices.changes = null);
        });

        group('when the app asks for the server\'s changes,', () {
          late ServerChanges changes;

          setUpAll(() async {
            changes = await endpoints.changes.list(asOwner(sessionBuilder));
          });

          test('then it answers with the build, commit 68e26d5.', () {
            expect(changes.build, '68e26d5374e6f40842629b1f3e6bda8689ad6a65');
          });

          test('then it answers with the build\'s number, 812.', () {
            expect(changes.buildNumber, 812);
          });

          test(
            'then it answers with S88\'s fix, then S89\'s feature, each with its commit and time.',
            () {
              expect(read(changes.changes), [
                (
                  '20261112192552-S88.md',
                  'S88',
                  'fix',
                  'Reads a message another session sends mid-turn as that session\'s, not yours.',
                  '68e26d5374e6f40842629b1f3e6bda8689ad6a65',
                  DateTime.utc(2026, 11, 12, 19, 25, 52),
                ),
                (
                  '20261112191803-S89.md',
                  'S89',
                  'feat',
                  'Orders the chat list by when a chat last had something for you.',
                  '8b21813892ebd19c4a7b609005e80ffdc992c10b',
                  DateTime.utc(2026, 11, 12, 19, 18, 3),
                ),
              ]);
            },
          );

          test('then nothing is logged.', () {
            expect(logged, isEmpty);
          });
        });
      },
    );

    group(
      'Given a bundle baked at commit 68e26d5 with S90\'s entry not committed yet,',
      () {
        setUpAll(() async {
          final path = '${(await scratchFolder()).path}/changes.json';
          await File(path).writeAsString(
            '{"build": "68e26d5374e6f40842629b1f3e6bda8689ad6a65", '
            '"changes": [{"file": "20261112210000-S90.md", "unit": "S90", '
            '"type": "feat", "text": "Tells its build and its changes.", '
            '"commit": null, "at": null, "only": null}]}\n',
          );
          RuddrServices.changes = BakedChanges(path: path);
          addTearDown(() => RuddrServices.changes = null);
        });

        test(
          'when the app asks for the server\'s changes, '
          'then S90\'s entry comes with no commit and no time.',
          () async {
            final changes = await endpoints.changes.list(
              asOwner(sessionBuilder),
            );

            expect(read(changes.changes), [
              (
                '20261112210000-S90.md',
                'S90',
                'feat',
                'Tells its build and its changes.',
                null,
                null,
              ),
            ]);
          },
        );
      },
    );

    group(
      'Given a bundle baked at commit 68e26d5 before its number was baked,',
      () {
        setUpAll(() async {
          final path = '${(await scratchFolder()).path}/changes.json';
          await File(path).writeAsString(
            '{"build": "68e26d5374e6f40842629b1f3e6bda8689ad6a65", '
            '"changes": []}\n',
          );
          RuddrServices.changes = BakedChanges(path: path);
          addTearDown(() => RuddrServices.changes = null);
        });

        test(
          'when the app asks for the server\'s changes, '
          'then it answers with its build and no number.',
          () async {
            final changes = await endpoints.changes.list(
              asOwner(sessionBuilder),
            );

            expect(
              (changes.build, changes.buildNumber),
              (
                '68e26d5374e6f40842629b1f3e6bda8689ad6a65',
                null,
              ),
            );
          },
        );
      },
    );

    group('Given a bundle built without git, which baked no file,', () {
      late List<String> logged;

      setUpAll(() async {
        final path = '${(await scratchFolder()).path}/changes.json';
        logged = [];
        RuddrServices.changes = BakedChanges(path: path, log: logged.add);
        addTearDown(() => RuddrServices.changes = null);
      });

      group('when the app asks for the server\'s changes,', () {
        late ServerChanges changes;

        setUpAll(() async {
          changes = await endpoints.changes.list(asOwner(sessionBuilder));
        });

        test('then it answers with its build empty and no changes.', () {
          expect((changes.build, changes.changes.isEmpty), ('', true));
        });

        test('then nothing is logged, as a development run has none.', () {
          expect(logged, isEmpty);
        });
      });
    });

    group('Given a bundle whose baked file is cut short,', () {
      late String path;
      late List<String> logged;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/changes.json';
        await File(path).writeAsString(
          '{"build": "68e26d5374e6f40842629b1f3e6bda8689ad6a65", '
          '"changes": [{"file": "20261112191803-S89.md", "unit"',
        );
        logged = [];
        RuddrServices.changes = BakedChanges(path: path, log: logged.add);
        addTearDown(() => RuddrServices.changes = null);
      });

      group('when the app asks for the server\'s changes,', () {
        late ServerChanges changes;

        setUpAll(() async {
          changes = await endpoints.changes.list(asOwner(sessionBuilder));
        });

        test('then it answers with its build empty and no changes.', () {
          expect((changes.build, changes.changes.isEmpty), ('', true));
        });

        test('then the log says it couldn\'t read the file.', () {
          expect(logged, [startsWith('could not read $path: ')]);
        });
      });
    });

    group('Given a bundle whose baked file holds an entry with no text,', () {
      late String path;
      late List<String> logged;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/changes.json';
        await File(path).writeAsString(
          '{"build": "68e26d5374e6f40842629b1f3e6bda8689ad6a65", '
          '"changes": [{"file": "20261112191803-S89.md", "unit": "S89", '
          '"type": "feat", "commit": null, "at": null}]}\n',
        );
        logged = [];
        RuddrServices.changes = BakedChanges(path: path, log: logged.add);
        addTearDown(() => RuddrServices.changes = null);
      });

      group('when the app asks for the server\'s changes,', () {
        late ServerChanges changes;

        setUpAll(() async {
          changes = await endpoints.changes.list(asOwner(sessionBuilder));
        });

        test('then it answers with its build empty and no changes.', () {
          expect((changes.build, changes.changes.isEmpty), ('', true));
        });

        test('then the log says it couldn\'t read the file.', () {
          expect(logged, [startsWith('could not read $path: ')]);
        });
      });
    });
  });
}
