import 'dart:io';

import 'package:ruddr_server/src/antigravity/antigravity_titles.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../support/file_watchers.dart';

/// How Antigravity's titles follow its home (L337): by its annotations
/// folder's watch alone once it's there, a file read again only on its
/// event; looked for on a timer only while it isn't watched, as before
/// agy titles its first conversation, or as no file watcher is left on the
/// machine (S601). The files are L337's probe's
/// (test/contract/kits/README.md).
void main() {
  /// This file's own conversation.
  const conversation = 'a1b2c3d4-0000-4337-8337-000000000338';

  /// A scratch home of agy's, gone after the test.
  Future<String> agyHome() async {
    final home = await Directory('/dev/shm').createTemp('agy-home.');
    addTearDown(() => home.delete(recursive: true));
    return home.path;
  }

  /// Writes the probe's annotation [recording] in [home] as
  /// [conversation]'s, as agy writes its titles, its folder made if new.
  Future<void> annotate(String home, String recording) async {
    final file = File('$home/annotations/$conversation.pbtxt');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(
      await File(Kit.named('antigravity').path(recording)).readAsBytes(),
    );
  }

  /// [home]'s titles on [clock]'s timers, logging to [log] when given,
  /// closed after the test.
  AntigravityTitles titlesIn(
    String home,
    FakeClock clock, {
    List<String>? log,
  }) {
    final titles = AntigravityTitles(home, timer: clock.timer, log: log?.add);
    addTearDown(titles.close);
    return titles;
  }

  test(
    'Given agy\'s home whose annotations folder titles the conversation "Command To Reply Blue", '
    'when its titles are read, '
    'then they give "Command To Reply Blue", no timer waiting to read them again.',
    () async {
      final home = await agyHome();
      await annotate(home, 'annotations/generated.pbtxt');
      final clock = FakeClock(DateTime.utc(2026, 12, 4, 22));

      final titles = titlesIn(home, clock);
      await titles.read;

      expect(
        (titles.of(conversation), clock.waiting.length),
        (
          'Command To Reply Blue',
          0,
        ),
      );
    },
  );

  group('Given agy\'s home with no annotations folder yet, its titles read,', () {
    late String home;
    late FakeClock clock;
    late AntigravityTitles titles;

    setUp(() async {
      home = await agyHome();
      clock = FakeClock(DateTime.utc(2026, 12, 4, 22));
      titles = titlesIn(home, clock);
      await titles.read;
    });

    test(
      'when agy titles the conversation "Command To Reply Blue" in a new annotations folder and the titles look again, '
      'then they give "Command To Reply Blue", no timer waiting to look again.',
      () async {
        await annotate(home, 'annotations/generated.pbtxt');
        final told = titles.titled.first;
        clock.moveTo(clock.now().add(titles.lookAgain));
        await told;

        expect(
          (titles.of(conversation), clock.waiting.length),
          (
            'Command To Reply Blue',
            0,
          ),
        );
      },
    );
  });

  group(
    'Given no file watcher left on the machine, and agy\'s home whose annotations folder titles the conversation "Command To Reply Blue", its titles read,',
    () {
      late FileWatchers watchers;
      late String home;
      late FakeClock clock;
      late List<String> log;
      late AntigravityTitles titles;

      setUp(() async {
        watchers = FileWatchers.allTaken();
        home = await agyHome();
        await annotate(home, 'annotations/generated.pbtxt');
        clock = FakeClock(DateTime.utc(2026, 12, 4, 22));
        log = [];
        titles = titlesIn(home, clock, log: log);
        await titles.read;
        await until(
          () => clock.waiting.length == 1,
          what: 'a timer to look at the folder again',
        );
      });

      test(
        'when agy renames the conversation to "Harbour notes" and the titles look again, '
        'then they give "Harbour notes".',
        () async {
          await annotate(home, 'annotations/renamed.pbtxt');
          final told = titles.titled.first;
          clock.moveTo(clock.now().add(titles.lookAgain));
          await untilDone(told, 'the conversation titled anew');

          expect(titles.of(conversation), 'Harbour notes');
        },
      );

      test(
        'when the titles look again twice, '
        'then they said once that the folder can\'t be watched.',
        () async {
          for (var look = 0; look < 2; look++) {
            clock.moveTo(clock.now().add(titles.lookAgain));
            await until(
              () => clock.waiting.length == 1,
              what: 'a timer to look at the folder again',
            );
          }

          expect(log, [contains(FileWatchers.noneLeft)]);
        },
      );

      test(
        'when a watcher comes free, the titles look again, and agy renames the conversation to "Harbour notes", '
        'then they give "Harbour notes", no timer waiting to look again.',
        () async {
          watchers.free();
          clock.moveTo(clock.now().add(titles.lookAgain));
          await annotate(home, 'annotations/renamed.pbtxt');
          await until(
            () => titles.of(conversation) == 'Harbour notes',
            what: 'the conversation titled anew',
          );

          expect(
            (titles.of(conversation), clock.waiting.length),
            (
              'Harbour notes',
              0,
            ),
          );
        },
      );
    },
  );
}
