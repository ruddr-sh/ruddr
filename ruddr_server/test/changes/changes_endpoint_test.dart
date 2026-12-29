import 'dart:io';

import 'package:ruddr_server/src/changes/baked_changes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/looks.dart';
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

    /// What the server tells an app that holds [held], asked until it
    /// isn't that any more.
    Future<ServerChanges> toldAnew(ServerChanges held) async {
      late ServerChanges told;
      await until(() async {
        told = await endpoints.changes.list(
          asOwner(sessionBuilder),
          held: held.mark,
        );
        return told.asHeld != true;
      }, what: 'the changes of the new install');
      return told;
    }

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
          _serve(path, log: logged.add);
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
          _serve(path);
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
          _serve(path);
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

    // The mark (A461; S643): the app gives back the one its list came
    // with, and the server alone says whether that list still stands.

    /// S88's fix at commit 68e26d5, as an install bakes it.
    const installed =
        '{"build": "68e26d5374e6f40842629b1f3e6bda8689ad6a65", '
        '"buildNumber": 812, "changes": [{"file": "20261112192552-S88.md", '
        '"unit": "S88", "type": "fix", "text": "Reads a message once.", '
        '"commit": "68e26d5374e6f40842629b1f3e6bda8689ad6a65", '
        '"at": "2026-11-12T19:25:52.000Z", "only": null, '
        '"version": "1.1.0-14"}]}\n';

    group(
      'Given a server just started on an install at commit 68e26d5, version 1.1.0-14, with S88\'s fix,',
      () {
        late String path;

        setUp(() async {
          path = '${(await scratchFolder()).path}/changes.json';
          await File(path).writeAsString(installed);
          _serve(path);
        });

        test(
          'when a phone and a PC ask for its changes at once, '
          'then both have S88\'s fix, and the file was read once.',
          () async {
            final looks = Looks();

            final both = await looks.during(
              () => Future.wait([
                endpoints.changes.list(asOwner(sessionBuilder)),
                endpoints.changes.list(asOwner(sessionBuilder)),
              ]),
            );

            expect(
              [for (final told in both) told.changes.single.unit],
              ['S88', 'S88'],
            );
            expect(looks.files.where((file) => file == path), hasLength(1));
          },
        );
      },
    );

    group(
      'Given an app that holds what a server installed at commit 68e26d5, version 1.1.0-14, told it, S88\'s fix, by the mark it came with,',
      () {
        late File baked;
        late ServerChanges held;

        setUp(() async {
          baked = File('${(await scratchFolder()).path}/config/changes.json');
          await baked.create(recursive: true);
          await baked.writeAsString(installed);
          _serve(baked.path);
          held = await endpoints.changes.list(asOwner(sessionBuilder));
        });

        test(
          'when it asks again with nothing installed between, '
          'then the server says the list stands, and sends its build, its version and its mark alone.',
          () async {
            final again = await endpoints.changes.list(
              asOwner(sessionBuilder),
              held: held.mark,
            );

            expect(
              [again.asHeld, again.changes, again.mark],
              [true, isEmpty, held.mark],
            );
            expect(
              (again.build, again.buildNumber, again.version),
              ('68e26d5374e6f40842629b1f3e6bda8689ad6a65', 812, '1.1.0-14'),
            );
          },
        );

        test(
          'when it asks again with nothing installed between, '
          'then no file is looked at.',
          () async {
            final looks = Looks();

            await looks.during(
              () => endpoints.changes.list(
                asOwner(sessionBuilder),
                held: held.mark,
              ),
            );

            expect(looks.paths, isEmpty);
          },
        );

        test(
          'when it asks again after an install that brought S89\'s feature at commit 8b21813, '
          'then the list comes whole, S89\'s feature with S88\'s fix, with a mark of its own.',
          () async {
            await _install(
              over: baked,
              '{"build": "8b21813892ebd19c4a7b609005e80ffdc992c10b", '
              '"buildNumber": 813, "changes": ['
              '{"file": "20261112194003-S89.md", "unit": "S89", '
              '"type": "feat", "text": "Orders the chat list.", '
              '"commit": "8b21813892ebd19c4a7b609005e80ffdc992c10b", '
              '"at": "2026-11-12T19:40:03.000Z", "only": null, '
              '"version": "1.1.0-15"}, '
              '{"file": "20261112192552-S88.md", "unit": "S88", '
              '"type": "fix", "text": "Reads a message once.", '
              '"commit": "68e26d5374e6f40842629b1f3e6bda8689ad6a65", '
              '"at": "2026-11-12T19:25:52.000Z", "only": null, '
              '"version": "1.1.0-14"}]}\n',
            );
            final again = await toldAnew(held);

            expect(
              [again.asHeld, ...again.changes.map((change) => change.unit)],
              [false, 'S89', 'S88'],
            );
            expect(again.mark, isNot(held.mark));
          },
        );

        test(
          'when it asks again of the server started anew, on the same install, '
          'then the list comes whole, as no older mark is known.',
          () async {
            _serve(baked.path);

            final again = await endpoints.changes.list(
              asOwner(sessionBuilder),
              held: held.mark,
            );

            expect(
              [again.asHeld, ...again.changes.map((change) => change.unit)],
              [false, 'S88'],
            );
          },
        );

        test(
          'when an app from before the mark asks, naming none, '
          'then the list comes whole.',
          () async {
            final again = await endpoints.changes.list(asOwner(sessionBuilder));

            expect(
              [again.asHeld, ...again.changes.map((change) => change.unit)],
              [false, 'S88'],
            );
          },
        );
      },
    );

    group(
      'Given an app that holds what a store\'s build told it, the release 1.1.0 with its one line, by the mark it came with,',
      () {
        late File baked;
        late ServerChanges held;

        setUp(() async {
          baked = File('${(await scratchFolder()).path}/config/changes.json');
          await baked.create(recursive: true);
          await baked.writeAsString(
            '{"build": "68e26d5374e6f40842629b1f3e6bda8689ad6a65", '
            '"buildNumber": 2431, "changes": [{"file": "1.1.0", '
            '"unit": "", "type": "feat", "text": "Answer on your phone.", '
            '"commit": null, "at": "2026-12-20T09:00:00.000Z", "only": null, '
            '"version": "1.1.0", "release": "line"}]}\n',
          );
          _serve(baked.path);
          held = await endpoints.changes.list(asOwner(sessionBuilder));
        });

        test(
          'when it asks again with no release between, '
          'then the server says the list stands, and sends its version and none of its lines.',
          () async {
            final again = await endpoints.changes.list(
              asOwner(sessionBuilder),
              held: held.mark,
            );

            expect(
              [again.asHeld, again.version, again.changes],
              [true, '1.1.0', isEmpty],
            );
          },
        );

        test(
          'when it asks again after the release 1.2.0 went in, '
          'then its line comes, with 1.1.0\'s.',
          () async {
            await _install(
              over: baked,
              '{"build": "8b21813892ebd19c4a7b609005e80ffdc992c10b", '
              '"buildNumber": 2502, "changes": ['
              '{"file": "1.2.0", "unit": "", "type": "feat", '
              '"text": "Give an agent a goal.", "commit": null, '
              '"at": "2026-12-22T09:00:00.000Z", "only": null, '
              '"version": "1.2.0", "release": "line"}, '
              '{"file": "1.1.0", "unit": "", "type": "feat", '
              '"text": "Answer on your phone.", "commit": null, '
              '"at": "2026-12-20T09:00:00.000Z", "only": null, '
              '"version": "1.1.0", "release": "line"}]}\n',
            );
            final again = await toldAnew(held);

            expect(
              [again.asHeld, ...again.changes.map((change) => change.version)],
              [false, '1.2.0', '1.1.0'],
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
        _serve(path, log: logged.add);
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
        _serve(path, log: logged.add);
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
        _serve(path, log: logged.add);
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

/// Has the server tell what its install baked at [path], until the test, or
/// the tests that share it, end.
void _serve(String path, {void Function(String message)? log}) {
  final changes = RuddrServices.changes = BakedChanges(path: path, log: log);
  addTearDown(() async {
    RuddrServices.changes = null;
    await changes.close();
  });
}

/// Installs a build whose baked changes are [text] in place of the one that
/// baked [over], as install.sh does: its config folder staged beside the
/// one there, then swapped in whole.
Future<void> _install(String text, {required File over}) async {
  final config = over.parent;
  final staged = Directory('${config.path}.new');
  await staged.create();
  await File('${staged.path}/changes.json').writeAsString(text);
  await config.rename('${config.path}.old');
  await staged.rename(config.path);
}
