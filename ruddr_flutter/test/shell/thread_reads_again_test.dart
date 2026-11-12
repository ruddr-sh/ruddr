import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/thread_pages.dart';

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

/// Search's pages, of 40 messages each, failing as [newestFails] and
/// [olderFails] say.
FailingPages _searchFailing({int newestFails = 0, int olderFails = 0}) =>
    FailingPages(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: _messages},
      pageSize: 40,
      chat: ChatState.search.id,
      newestFails: newestFails,
      olderFails: olderFails,
    );

/// Finds [text] in the open chat's thread.
Finder _inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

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
    'Given Search open, its newest page failing twice before it answers,',
    () {
      testWidgets('when 1 s and then 1 s more pass, '
          'then its thread still shows none of its messages.', (tester) async {
        final backend = _searchFailing(newestFails: 2);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        // The first failure of the run is reported.
        tester.takeException();

        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        await deliver(tester);

        expect(_inThread('Message 60'), findsNothing);
      });

      testWidgets('when 1 s and then 2 s more pass, '
          'then its thread shows its latest message.', (tester) async {
        final backend = _searchFailing(newestFails: 2);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        tester.takeException();

        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 2));
        await deliver(tester);

        expect(_inThread('Message 60'), findsOneWidget);
      });

      testWidgets('when its thread came in and you scroll to its top, '
          'then the thread holds the page before it.', (tester) async {
        final backend = _searchFailing(newestFails: 2);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        tester.takeException();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 2));
        await deliver(tester);

        await _scrollToTop(tester);

        expect(_searchHolds(tester).first, 'm1');
      });
    },
  );

  group('Given Search open, its newest page failing once and waiting to be '
      'asked for again,', () {
    testWidgets('when its stream reconnects, '
        'then its thread shows its latest message at once.', (tester) async {
      final backend = _searchFailing(newestFails: 1);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      tester.takeException();

      backend.tell(ChatState.search.id, const ThreadChange(reread: true));
      await deliver(tester);

      expect(_inThread('Message 60'), findsOneWidget);
    });

    testWidgets('when its stream brings a message, '
        'then its thread shows its latest message at once.', (tester) async {
      final backend = _searchFailing(newestFails: 1);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      tester.takeException();

      backend.tell(
        ChatState.search.id,
        ThreadChange(
          items: [
            AgentMessage(
              id: 'reply',
              at: DateTime(2026, 11, 6, 14, 1),
              text: 'Back up.',
            ),
          ],
        ),
      );
      await deliver(tester);

      expect(_inThread('Message 60'), findsOneWidget);
    });
  });

  testWidgets('Given Search open, its newest page failing each time, '
      'when you open Design pages and a minute passes, '
      'then Search\'s newest page is asked for no more.', (tester) async {
    final backend = _searchFailing(newestFails: 1000);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    tester.takeException();

    await showChat(tester, ChatState.designPages.id);
    final asked = backend.newestAsked;
    await tester.pump(const Duration(minutes: 1));

    expect(backend.newestAsked, asked);
  });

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
