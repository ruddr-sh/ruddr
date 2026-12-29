import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/clock.dart' show clockProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/named_files.dart';

// Which of the words in sight the app asks the server about, and when
// (A529; S741): a text's once, in as few calls as they take, one at a time.

const chat = ChatId(1);
const otherChat = ChatId(2);
final morning = DateTime(2026, 11, 6, 9);
final noon = DateTime(2026, 11, 6, 12);

/// lib/tide.dart of harbor.
const tide = NamedFile([
  (
    project: ProjectId(1),
    worktree: '/home/you/code/harbor',
    path: 'lib/tide.dart',
  ),
]);

/// [words] that [chat] said at [at].
NamingWords said(String words, {ChatId chat = chat, DateTime? at}) =>
    (chat: chat, at: at ?? morning, words: words);

void main() {
  group('Given a server that knows tide.dart in two chats,', () {
    late FakeBackend backend;
    late ProviderContainer app;
    late DateTime now;

    /// Draws [words], as a message in sight does, until the subscription
    /// closes.
    ProviderSubscription<NamedFile?> draw(NamingWords words) =>
        app.listen(namedFileProvider(words), (_, _) {});

    setUp(() {
      backend = FakeBackend();
      backend.filesNamedIn
        ..[chat] = const {'tide.dart': tide}
        ..[otherChat] = const {'tide.dart': tide};
      now = noon;
      app = ProviderContainer.test(
        overrides: [
          backendProvider.overrideWithValue(backend),
          clockProvider.overrideWithValue(Clock(() => now)),
        ],
      );
    });

    test('when two messages of a chat come into sight together, '
        'then one call asks for both, each its own words.', () async {
      draw(said('tide.dart'));
      draw(said('ref.read'));
      draw(said('tide.dart', at: noon));
      await pumpEventQueue();

      expect(backend.filesNamedAsked.single.$2, [
        ['tide.dart', 'ref.read'],
        ['tide.dart'],
      ]);
    });

    test('when messages of two chats come into sight together, '
        'then each chat has a call of its own.', () async {
      draw(said('tide.dart'));
      draw(said('tide.dart', chat: otherChat));
      await pumpEventQueue();

      expect(
        [for (final (chat, _) in backend.filesNamedAsked) chat],
        [chat, otherChat],
      );
    });

    test('when words are told of, leave sight and come back, '
        'then they stand named at once, and nothing is asked again.', () async {
      final first = draw(said('tide.dart'));
      await pumpEventQueue();
      first.close();
      await pumpEventQueue();

      final again = draw(said('tide.dart'));

      expect(again.read(), tide);
      expect(backend.filesNamedAsked, hasLength(1));
    });

    test(
      'when words that named none leave sight and come back two minutes later, '
      'then they are asked for again, as their file may be there by then.',
      () async {
        final before = draw(said('soon.dart'));
        await pumpEventQueue();
        before.close();
        await pumpEventQueue();
        now = now.add(const Duration(minutes: 2));

        draw(said('soon.dart'));
        await pumpEventQueue();

        expect(backend.filesNamedAsked, hasLength(2));
      },
    );

    test('when 41 messages come into sight together, '
        'then the 41st waits for a second call.', () async {
      for (var minute = 0; minute < 41; minute++) {
        draw(said('tide.dart', at: morning.add(Duration(minutes: minute))));
      }
      await pumpEventQueue();

      expect(
        [for (final (_, texts) in backend.filesNamedAsked) texts.length],
        [40, 1],
      );
    });

    test('when a message of 201 names comes into sight, '
        'then the 201st waits for a second call.', () async {
      for (var name = 0; name < 201; name++) {
        draw(said('tide_$name.dart'));
      }
      await pumpEventQueue();

      expect(
        [for (final (_, texts) in backend.filesNamedAsked) texts.single.length],
        [200, 1],
      );
    });

    test('when messages scroll by while a call is on its way, '
        'then the next asks for those still in sight alone.', () async {
      final answers = Completer<void>();
      backend.filesNamedAfter = answers.future;
      draw(said('tide.dart'));
      await pumpEventQueue();
      final passing = draw(said('passing.dart', at: noon));
      draw(said('staying.dart', at: noon));
      passing.close();
      await pumpEventQueue();

      answers.complete();
      await pumpEventQueue();

      expect(backend.filesNamedAsked.last.$2, [
        ['staying.dart'],
      ]);
    });

    test('when a call fails and the server is heard again after a drop, '
        'then its words are asked for again and named.', () async {
      backend.filesNamedFailure = Exception('the connection dropped');
      final drawn = draw(said('tide.dart'));
      await pumpEventQueue();
      final failed = drawn.read();

      backend.filesNamedFailure = null;
      _dropAndHear(backend);
      await pumpEventQueue();

      expect(
        (failed: failed, after: drawn.read()),
        (failed: null, after: tide),
      );
    });

    test("when one message's call fails, "
        "then another message's words are still named.", () async {
      backend.filesNamedFailure = Exception('it failed');
      draw(said('broken.dart'));
      await pumpEventQueue();
      backend.filesNamedFailure = null;

      final drawn = draw(said('tide.dart', at: noon));
      await pumpEventQueue();

      expect(drawn.read(), tide);
    });
  });

  group("Given a server from before it could tell what words name,", () {
    late FakeBackend backend;
    late ProviderContainer app;

    setUp(() {
      backend = FakeBackend()..namesFiles = false;
      backend.filesNamedIn[chat] = const {'tide.dart': tide};
      app = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
    });

    test('when message after message comes into sight, '
        'then it is asked once, and none is named.', () async {
      final first = app.listen(namedFileProvider(said('tide.dart')), (_, _) {});
      await pumpEventQueue();
      final second = app.listen(
        namedFileProvider(said('tide.dart', at: noon)),
        (_, _) {},
      );
      await pumpEventQueue();

      expect(
        (
          asked: backend.filesNamedAsked.length,
          first: first.read(),
          second: second.read(),
        ),
        (asked: 1, first: null, second: null),
      );
    });

    test('when it comes back updated, '
        'then the words in sight are named.', () async {
      final drawn = app.listen(namedFileProvider(said('tide.dart')), (_, _) {});
      await pumpEventQueue();

      backend.namesFiles = true;
      _dropAndHear(backend);
      await pumpEventQueue();

      expect(drawn.read(), tide);
    });
  });
}

/// A stream of [backend]'s dropping, and hearing the server again.
void _dropAndHear(FakeBackend backend) => backend.reach
  ..waits('a stream', after: Duration.zero, again: false, now: () {})
  ..answered('a stream');
