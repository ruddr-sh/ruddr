import 'dart:async';

import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/thread_pages.dart';
import '../support/threads.dart';

/// Your messages to Search, `Message 1` to `Message 60`, a minute apart: a
/// newest page of 40 and one before it.
final _messages = [
  for (var n = 1; n <= 60; n++)
    YourMessage(
      id: 'm$n',
      at: DateTime(2026, 11, 6, 13, n),
      text: 'Message $n',
    ),
];

/// Search's pages, of 40 messages each, those before its newest failing
/// as [olderFails] says.
FailingPages _searchFailing({int olderFails = 0}) => FailingPages(
  chats: ChatState.atRest,
  threads: {ChatState.search.id: _messages},
  pageSize: 40,
  chat: ChatState.search.id,
  olderFails: olderFails,
);

/// A context with no window's latest reply on its newest page.
const _latestReply = 'The same: 212k beside Send, and its sheet says it.';

/// Finds [text] in A context with no window's card.
Finder _inContext(String text) => find.descendant(
  of: cardOf(Threaded.context),
  matching: find.text(text, findRichText: true),
);

/// The seconds A context's card says it waits before it tries again, while
/// it says so.
int? _secondsToTry(WidgetTester tester) {
  for (final text in tester.widgetList<RichText>(
    find.descendant(
      of: cardOf(Threaded.context),
      matching: find.byType(RichText),
    ),
  )) {
    final said = RegExp(
      r'trying again in (\d+) s',
    ).firstMatch(text.text.toPlainText());
    if (said != null) return int.parse(said[1]!);
  }
  return null;
}

/// Opens A context with no window from its line in Design pages, on
/// [backend], and gives back what its first read threw, if it did.
Future<Object?> _openContext(
  WidgetTester tester,
  ThreadedBackend backend,
) async {
  await startThreaded(tester, backend);
  await tester.tap(lineOf(Threaded.context));
  await tester.pump();
  await tester.pump(motionLimit);
  await deliver(tester);
  return tester.takeException();
}

/// The open chat's thread, as it scrolls.
ScrollPosition _positionOf(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

/// The ids of what Search's thread holds, the oldest first.
List<String> _searchHolds(WidgetTester tester) => [
  for (final item in ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(threadProvider(ChatState.search.id)).items)
    item.id,
];

/// Scrolls the open chat's thread to its top, and lets what that reads in.
Future<void> _scrollToTop(WidgetTester tester) async {
  final position = _positionOf(tester);
  position.jumpTo(position.maxScrollExtent);
  await deliver(tester);
}

void main() {
  group(
    'Given A context with no window opened in Design pages, its newest page failing once and waiting to be asked for again,',
    () {
      testWidgets('when half a second passes, '
          'then the thread shows none of its replies.', (tester) async {
        final backend = ThreadedBackend()..newestFails[Threaded.context.id] = 1;
        final failed = await _openContext(tester, backend);

        await tester.pump(const Duration(milliseconds: 500));
        await deliver(tester);

        expect(
          (
            failed: failed is TimeoutException,
            latest: _inContext(_latestReply).evaluate().length,
          ),
          (failed: true, latest: 0),
        );
      });

      testWidgets("when the chat's stream drops and comes back, "
          'then the thread shows its latest reply at once.', (tester) async {
        final backend = ThreadedBackend()..newestFails[Threaded.context.id] = 1;
        final failed = await _openContext(tester, backend);

        await backend.dropModels();
        await deliver(tester);

        expect(
          (
            failed: failed is TimeoutException,
            latest: _inContext(_latestReply).evaluate().length,
          ),
          (failed: true, latest: 1),
        );
      });

      testWidgets('when a reply comes in the thread, '
          'then the thread shows its latest reply before it at once.', (
        tester,
      ) async {
        final backend = ThreadedBackend()..newestFails[Threaded.context.id] = 1;
        final failed = await _openContext(tester, backend);

        backend.writeToThread(Threaded.context.id, [Threaded.laterReply]);
        await deliver(tester);

        expect(
          (
            failed: failed is TimeoutException,
            latest: _inContext(_latestReply).evaluate().length,
          ),
          (failed: true, latest: 1),
        );
      });
    },
  );

  testWidgets(
    'Given A context with no window opened in Design pages, its newest page failing each time, '
    'when you close the panel and a minute passes, '
    'then its newest page is asked for no more.',
    (tester) async {
      final backend = ThreadedBackend()
        ..newestFails[Threaded.context.id] = 1000;
      final failed = await _openContext(tester, backend);

      await tester.tap(iconNamed('Close the panel'));
      await tester.pump();
      await tester.pump(motionLimit);
      final asked = backend.newestAsked[Threaded.context.id];
      await tester.pump(const Duration(minutes: 1));

      expect(
        (
          failed: failed is TimeoutException,
          asked: backend.newestAsked[Threaded.context.id],
        ),
        (failed: true, asked: asked),
      );
    },
  );

  testWidgets(
    'Given A context with no window opened in Design pages, its newest page failing twice before it answers, '
    'when a moment passes, '
    'then its agent\'s face stands working at the top of its card over "Reading the history…", saying no time to try again.',
    (tester) async {
      final backend = ThreadedBackend()..newestFails[Threaded.context.id] = 2;
      await _openContext(tester, backend);

      await tester.pump(const Duration(milliseconds: 1200));

      final face = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.byType(OnItsWayFace),
      );
      expect(
        (
          says: find
              .descendant(of: face, matching: find.text('Reading the history…'))
              .evaluate()
              .length,
          working: tester
              .widget<ChatAvatar>(
                find.descendant(of: face, matching: find.byType(ChatAvatar)),
              )
              .moving,
          seconds: _secondsToTry(tester),
        ),
        (says: 1, working: true, seconds: null),
      );
    },
  );

  group('Given Search open at its newest page, the page before it failing '
      'once,', () {
    testWidgets('when you scroll to its top and stay there for 1 s, '
        'then the thread holds the page before it.', (tester) async {
      final backend = _searchFailing(olderFails: 1);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await _scrollToTop(tester);
      await tester.pump(const Duration(seconds: 1));
      await deliver(tester);

      expect(_searchHolds(tester).first, 'm1');
    });

    testWidgets('when you scroll to its top and frames pass within 1 s, '
        'then the page before it was asked for once.', (tester) async {
      final backend = _searchFailing(olderFails: 1);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await _scrollToTop(tester);
      await tester.pump(motionLimit);
      await deliver(tester);

      expect(backend.olderAsked, 1);
    });

    testWidgets('when you scroll to its top, back to its foot, and 1 s passes, '
        'then the page before it was asked for once.', (tester) async {
      final backend = _searchFailing(olderFails: 1);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await _scrollToTop(tester);
      _positionOf(tester).jumpTo(0);
      await deliver(tester);
      await tester.pump(const Duration(seconds: 1));
      await deliver(tester);

      expect(backend.olderAsked, 1);
    });
  });
}
