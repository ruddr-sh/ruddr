import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// A session's file, sought by its id where its agent keeps it (S1040): the
/// agent's folders are gone through once for every session sought in them, and
/// a session in none of them is so till one of them changes.
void main() {
  /// Session [number], by its id.
  String sessionOf(int number) =>
      '00000000-1040-4000-8000-${'$number'.padLeft(12, '0')}';

  /// Codex's rollout of session [number] under [home], begun on 30 December, on
  /// [day].
  String rolloutOf(String home, int number, {String day = '30'}) =>
      '$home/sessions/2026/12/$day/'
      'rollout-2026-12-${day}T19-00-00-${sessionOf(number)}.jsonl';

  /// An empty file at [path], its folders made (mechanics only).
  Future<void> fileAt(String path) => File(path).create(recursive: true);

  /// The folder of [path], last changed a minute ago, as one that stood a while
  /// (mechanics only).
  Future<void> stoodSince(String path) async {
    final changed = await Process.run('touch', ['-d', '-1 minute', path]);
    if (changed.exitCode != 0) throw StateError('touch: ${changed.stderr}');
  }

  group(
    'Given 28 Codex sessions with no file among a folder\'s 3,600 rollouts,',
    () {
      late String home;
      late OutsideSessions outside;
      late int looks;

      setUpAll(() async {
        home = (await scratchFolder()).path;
        for (var number = 0; number < 3600; number++) {
          await fileAt(rolloutOf(home, number));
        }
        looks = 0;
        outside = OutsideSessions(
          homes: {AgentKind.codex: home},
          readAside: <R>(read) async {
            looks++;
            return await read();
          },
        );
      });

      group('when they\'re all sought at once,', () {
        late List<String?> found;

        setUpAll(() async {
          found = await Future.wait([
            for (var number = 5000; number < 5028; number++)
              outside.fileOf(
                AgentKind.codex,
                sessionOf(number),
                told: rolloutOf(home, number),
              ),
          ]);
        });

        test('then none of them is found.', () {
          expect(found, List.filled(28, null));
        });

        test('then the folder is gone through once.', () {
          expect(looks, 1);
        });
      });
    },
  );

  group(
    'Given a Codex session in none of its folders, sought once, '
    'and those folders as they were for a minute,',
    () {
      late String home;
      late ReadsAside aside;
      late OutsideSessions outside;

      setUp(() async {
        home = (await scratchFolder()).path;
        await fileAt(rolloutOf(home, 1));
        for (final folder in [
          '$home/sessions/2026/12/30',
          '$home/sessions/2026/12',
          '$home/sessions/2026',
          '$home/sessions',
        ]) {
          await stoodSince(folder);
        }
        aside = ReadsAside(most: 1);
        addTearDown(aside.close);
        outside = OutsideSessions(
          homes: {AgentKind.codex: home},
          readAside: aside.run,
        );
        final before = await outside.fileOf(
          AgentKind.codex,
          sessionOf(2),
          told: rolloutOf(home, 2),
        );
        if (before != null) throw StateError('found at $before');
      });

      test(
        'when its file comes in a folder that stood, and it\'s sought again, '
        'then it\'s found there.',
        () async {
          await fileAt(rolloutOf(home, 2));
          final found = await outside.fileOf(
            AgentKind.codex,
            sessionOf(2),
            told: '$home/gone.jsonl',
          );

          expect(found, rolloutOf(home, 2));
        },
      );

      test(
        'when its file comes in a folder made for it, and it\'s sought again, '
        'then it\'s found there.',
        () async {
          await fileAt(rolloutOf(home, 2, day: '31'));
          final found = await outside.fileOf(
            AgentKind.codex,
            sessionOf(2),
            told: '$home/gone.jsonl',
          );

          expect(found, rolloutOf(home, 2, day: '31'));
        },
      );

      test(
        'when the folder of another goes, and that one is sought, '
        'then it\'s found nowhere.',
        () async {
          await Directory('$home/sessions/2026/12/30').delete(recursive: true);
          final found = await outside.fileOf(
            AgentKind.codex,
            sessionOf(1),
            told: '$home/gone.jsonl',
          );

          expect(found, isNull);
        },
      );
    },
  );

  group(
    'Given a look through Claude\'s folders under way, which went past the folder "work",',
    () {
      late String home;
      late OutsideSessions outside;
      late Completer<void> goesOn;
      late Future<String?> first;

      setUp(() async {
        home = (await scratchFolder()).path;
        await Directory('$home/projects/work').create(recursive: true);
        goesOn = Completer();
        final looked = Completer<void>();
        outside = OutsideSessions(
          homes: {AgentKind.claude: home},
          readAside: <R>(read) async {
            final told = await read();
            if (!looked.isCompleted) looked.complete();
            await untilDone(goesOn.future, 'the test to let the look end');
            return told;
          },
        );
        first = outside.fileOf(
          AgentKind.claude,
          sessionOf(1),
          told: '$home/projects/other/${sessionOf(1)}.jsonl',
        );
        await untilDone(looked.future, 'the look to be over');
      });

      test(
        'when a session\'s file comes there, and it\'s sought before the look ends, '
        'then it\'s found, by the next look.',
        () async {
          final file = '$home/projects/work/${sessionOf(2)}.jsonl';
          await fileAt(file);
          final found = outside.fileOf(
            AgentKind.claude,
            sessionOf(2),
            told: '$home/projects/other/${sessionOf(2)}.jsonl',
          );
          goesOn.complete();

          expect([await first, await found], [null, file]);
        },
      );
    },
  );
}
