import 'dart:io';

import 'package:ruddr_server/src/antigravity/antigravity_titles.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../contract/support/kit.dart';

/// How Antigravity's titles follow its home (L337): by its annotations
/// folder's watch alone once it's there, a file read again only on its
/// event; looked for on a timer only while it isn't watched, as before
/// agy titles its first conversation. The file is L337's probe's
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

  /// [home]'s titles on [clock]'s timers, closed after the test.
  AntigravityTitles titlesIn(String home, FakeClock clock) {
    final titles = AntigravityTitles(home, timer: clock.timer);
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
}
