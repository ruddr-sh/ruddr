import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../support/file_watchers.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// A file a screen has open is told again as it's written, whatever writes it
/// (A625), by its text's hash.
void main() {
  withServerpod('Files\' open file', (sessionBuilder, _) {
    /// lib/sled.sled, line by line: as it opens, and as its agent writes it.
    const sled = 'fn brake {\n  return 1\n}\n';
    const wrote = '// The sled\n$sled';
    const wroteNext = '// The sled, waxed\n$sled';

    /// The hash of [text].
    String hashOf(String text) => sha256.convert(utf8.encode(text)).toString();

    /// app, a repository on main holding [files], in a chat's project in a
    /// world whose Files reads what it can't watch every [unwatchedEvery].
    Future<({FilesWorld world, String app, int projectId})> appHolding(
      Map<String, String> files, {
      Duration unwatchedEvery = const Duration(seconds: 10),
    }) async {
      final world = await FilesWorld.start(
        sessionBuilder,
        unwatchedEvery: unwatchedEvery,
      );
      final app = await gitRepository();
      await commitChanges(
        app,
        'chore: Lay the sled out',
        branch: 'main',
        at: '2026-11-20T08:00:00Z',
        files: files,
      );
      final projectId = world.projectOf(await world.chatIn(app));
      return (world: world, app: app, projectId: projectId);
    }

    /// Opens [path] of [on]'s app on a screen, which leaves it once [left] or
    /// at the test's end: each text it's told of, by its hash, the first
    /// waited for.
    Future<({List<String?> told, Future<void> Function() leaves})> screenOn(
      ({FilesWorld world, String app, int projectId}) on,
      String path,
    ) async {
      final told = <String?>[];
      final screen = (await on.world.files.watchFile(
        on.projectId,
        on.app,
        path,
      )).listen((event) => told.add(event.hash));
      addTearDown(screen.cancel);
      await until(() => told.isNotEmpty, what: 'the text it opens with');
      return (told: told, leaves: screen.cancel);
    }

    group('Given app\'s lib/sled.sled open on a screen,', () {
      late ({FilesWorld world, String app, int projectId}) on;
      late File file;
      late ({List<String?> told, Future<void> Function() leaves}) screen;

      setUp(() async {
        on = await appHolding({'lib/sled.sled': sled});
        file = File('${on.app}/lib/sled.sled');
        screen = await screenOn(on, 'lib/sled.sled');
      });

      test(
        'when its agent writes it, '
        'then the screen is told its text of now, after the one it opened with.',
        () async {
          await file.writeAsString(wrote);
          await until(
            () => screen.told.length > 1,
            what: 'a telling of the write',
          );

          expect(screen.told, [hashOf(sled), hashOf(wrote)]);
        },
      );

      test('when it\'s written ten times in a row, '
          'then the screen is told once, of the last.', () async {
        for (var time = 1; time <= 9; time++) {
          file.writeAsStringSync('// Wax $time\n$sled');
        }
        file.writeAsStringSync(wrote);
        await until(
          () => screen.told.length > 1,
          what: 'a telling of the write',
        );
        await file.writeAsString(wroteNext);
        await until(
          () => screen.told.contains(hashOf(wroteNext)),
          what: 'a telling of the write',
        );

        expect(screen.told, [hashOf(sled), hashOf(wrote), hashOf(wroteNext)]);
      });

      test(
        'when it\'s written on and on until the screen was told of it six more times, '
        'then those took over twice what six tellings as close as can be take.',
        () async {
          final telling = Stopwatch()..start();
          for (var wax = 1; screen.told.length <= 6; wax++) {
            await file.writeAsString('// Wax $wax\n$sled');
          }

          // As close as can be is one gathering apart.
          expect(
            telling.elapsed,
            greaterThan(FilesService.settling * 12),
          );
        },
      );

      test('when it\'s written with the text it holds, then with another, '
          'then the screen is told of the other alone.', () async {
        await file.writeAsString(sled);
        await file.writeAsString(wrote);
        await until(
          () => screen.told.contains(hashOf(wrote)),
          what: 'a telling of the write',
        );

        expect(screen.told, [hashOf(sled), hashOf(wrote)]);
      });

      test('when another file takes its place, as an editor saves one, '
          'then the screen is told its text of now.', () async {
        final beside = File('${on.app}/lib/sled.sled.tmp');
        await beside.writeAsString(wrote);
        await beside.rename(file.path);
        await until(
          () => screen.told.length > 1,
          what: 'a telling of the write',
        );

        expect(screen.told, [hashOf(sled), hashOf(wrote)]);
      });

      test(
        'when its agent deletes it, and writes it again once its tree lacks it, '
        'then the screen is told the text it came back with.',
        () async {
          final trees = <FilesTreeEvent>[];
          final tree = (await on.world.files.watchTree(
            on.projectId,
            on.app,
          )).listen(trees.add);
          addTearDown(tree.cancel);
          await file.delete();
          await until(
            () =>
                trees.isNotEmpty &&
                !trees.last.entries!.any(
                  (each) => each.path == 'lib/sled.sled',
                ),
            what: 'a tree without it',
          );

          await file.create(recursive: true);
          await file.writeAsString(wrote);
          await until(
            () => screen.told.contains(hashOf(wrote)),
            what: 'a telling of the write',
          );

          expect(screen.told.last, hashOf(wrote));
        },
      );

      test('when a second screen opens it and leaves, and its agent writes it, '
          'then the first is told, and the second no more.', () async {
        final second = await screenOn(on, 'lib/sled.sled');
        await second.leaves();
        await file.writeAsString(wrote);
        await until(
          () => screen.told.length > 1,
          what: 'a telling of the write',
        );

        expect(screen.told, [hashOf(sled), hashOf(wrote)]);
        expect(second.told, [hashOf(sled)]);
      });

      test(
        'when the screen leaves, its agent writes it, and a screen opens it again, '
        'then that one is told its text of now, first.',
        () async {
          await screen.leaves();
          await file.writeAsString(wrote);

          final again = await screenOn(on, 'lib/sled.sled');

          expect(again.told, [hashOf(wrote)]);
        },
      );
    });

    test('Given .ruddr/report.md, which app\'s git ignores, open on a screen, '
        'when its agent writes it, '
        'then the screen is told its text of now.', () async {
      final on = await appHolding({'.gitignore': '.ruddr/\n'});
      final report = File('${on.app}/.ruddr/report.md');
      await report.create(recursive: true);
      await report.writeAsString('# Waxed\n');
      final screen = await screenOn(on, '.ruddr/report.md');

      await report.writeAsString('# Waxed twice\n');
      await until(() => screen.told.length > 1, what: 'a telling of the write');

      expect(screen.told, [hashOf('# Waxed\n'), hashOf('# Waxed twice\n')]);
    });

    test(
      'Given .ruddr/report.md, which app\'s git ignores, open on a screen, '
      'when that screen leaves as another opens it, at each moment of its leaving, and its agent writes it, '
      'then the other is told its text of now each time.',
      () async {
        final on = await appHolding({'.gitignore': '.ruddr/\n'});
        final report = File('${on.app}/.ruddr/report.md');
        await report.create(recursive: true);
        await report.writeAsString('# Waxed\n');
        var open = await screenOn(on, '.ruddr/report.md');
        final told = <String?>[];
        final wrote = <String?>[];

        for (var moment = 0; moment < 12; moment++) {
          final next = await on.world.files.watchFile(
            on.projectId,
            on.app,
            '.ruddr/report.md',
          );
          final here = <String?>[];
          final left = open.leaves();
          for (var turn = 0; turn < moment; turn++) {
            await Future<void>.value();
          }
          final screen = next.listen((event) => here.add(event.hash));
          addTearDown(screen.cancel);
          await left;
          await until(() => here.isNotEmpty, what: 'the text it opens with');
          await report.writeAsString('# Waxed at $moment\n');
          await until(
            () => here.length > 1,
            what: 'a telling of the write, opened $moment turns after',
          );
          told.add(here.last);
          wrote.add(hashOf('# Waxed at $moment\n'));
          open = (told: here, leaves: screen.cancel);
        }

        expect(told, wrote);
      },
    );

    test(
      'Given no file watcher left on the machine, Files reading what it can\'t watch every 50 ms, and app\'s lib/sled.sled open on a screen, '
      'when its agent writes it, '
      'then the screen is told its text of now.',
      () async {
        FileWatchers.allTaken();
        final on = await appHolding({
          'lib/sled.sled': sled,
        }, unwatchedEvery: const Duration(milliseconds: 50));
        final screen = await screenOn(on, 'lib/sled.sled');

        await File('${on.app}/lib/sled.sled').writeAsString(wrote);
        await until(
          () => screen.told.length > 1,
          what: 'a telling of the write',
        );

        expect(screen.told, [hashOf(sled), hashOf(wrote)]);
      },
    );

    test('Given app without lib/gone.sled, '
        'when a screen opens it, '
        'then it\'s refused, as its read is.', () async {
      final on = await appHolding({'lib/sled.sled': sled});

      final refused = await on.world.files
          .watchFile(on.projectId, on.app, 'lib/gone.sled')
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        refused,
        isA<AgentException>().having(
          (error) => error.kind,
          'kind',
          AgentErrorKind.invalid,
        ),
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
