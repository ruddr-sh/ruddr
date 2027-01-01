import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart'
    show chatModelsProvider;
import 'package:ruddr_flutter/src/shell/left_kept.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart'
    show chatThreadItemsProvider, threadProvider;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/thread_fixtures.dart' show Threaded;
import 'opens_where_left_test.dart'
    show
        inThreadOf,
        leaveForSevenChats,
        openFromRow,
        releaseNotes,
        repliesOf,
        scrollUpTo,
        topOf,
        turnsOf;
import 'scrollbar_test.dart' show mapOf;

// The window keeps what it holds of the chats you left within a bound, the
// one left longest ago going first; one let go is read again where you left
// it, as it opens (A653).

void main() {
  group(
    'Given Release notes, twenty of your questions and their replies read ten items to a page, '
    'and left scrolled up to "Question 3:" for eight other chats, '
    'and room for the last one left alone,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            ChatState.search,
            releaseNotes,
            ChatState.retryFix,
            ChatState.designPages,
            ChatState.observacoes,
            ChatState.contagens,
            ChatState.triage,
            ChatState.cadernos,
            ChatState.home,
          ],
          threads: {
            releaseNotes.id: turnsOf(20),
            ChatState.search.id: repliesOf(3),
          },
          pageSize: 10,
        )..chatMaps[releaseNotes.id] = mapOf(turnsOf(20), pageSize: 10),
      );

      /// Brings about the Given, and says where "Question 3:" stood.
      Future<double> leftAtQuestion3(WidgetTester tester) async {
        await pumpApp(
          tester,
          backend: backend,
          overrides: [leftKeptProvider.overrideWithValue(LeftKept(within: 1))],
        );
        await openFromRow(tester, releaseNotes);
        await scrollUpTo(tester, releaseNotes, 'Question 3:');
        final stood = topOf(tester, releaseNotes, 'Question 3:');
        await leaveForSevenChats(tester);
        await showChat(tester, ChatState.home.id);
        backend.pagesAsked.clear();
        return stood;
      }

      testWidgets('when its row is clicked again, '
          'then "Question 3:" stands where it stood.', (tester) async {
        final stood = await leftAtQuestion3(tester);

        await openFromRow(tester, releaseNotes);

        expect(topOf(tester, releaseNotes, 'Question 3:'), closeTo(stood, 1));
      });

      testWidgets('when its row is clicked again, '
          'then its history is read there again.', (tester) async {
        await leftAtQuestion3(tester);

        await openFromRow(tester, releaseNotes);

        expect(backend.pagesAsked[releaseNotes.id], isNotEmpty);
      });
    },
  );

  testWidgets('Given Release notes, left at its foot for eight other chats, '
      'and room for the last one left alone, '
      'when its row is clicked again, '
      'then "Reply 20:" shows in its first frame.', (tester) async {
    final backend = FakeBackend(
      chats: [
        ChatState.search,
        releaseNotes,
        ChatState.retryFix,
        ChatState.designPages,
        ChatState.observacoes,
        ChatState.contagens,
        ChatState.triage,
        ChatState.cadernos,
        ChatState.home,
      ],
      threads: {
        releaseNotes.id: turnsOf(20),
        ChatState.search.id: repliesOf(3),
      },
      pageSize: 10,
    );
    await pumpApp(
      tester,
      backend: backend,
      overrides: [leftKeptProvider.overrideWithValue(LeftKept(within: 1))],
    );
    await openFromRow(tester, releaseNotes);
    await leaveForSevenChats(tester);
    await showChat(tester, ChatState.home.id);

    openChat(tester, releaseNotes.id);
    await tester.pump();

    expect(inThreadOf(releaseNotes, 'Reply 20:'), findsOne);
  });

  test('Given Release notes, left once a page of its history was read, '
      "and the thread A context with no window of Design pages open, "
      'and room for the last one left alone, '
      'when you leave the thread, '
      "then what was kept of Release notes' pages is let go of.", () async {
    final backend = FakeBackend(
      chats: [Threaded.chat, releaseNotes],
      projects: Projects.all,
      threads: {Threaded.chat.id: Threaded.items, releaseNotes.id: turnsOf(20)},
      chatThreads: {Threaded.chat.id: Threaded.threads},
      threadItems: Threaded.threadItems,
      pageSize: 10,
    );
    final container = ProviderContainer.test(
      overrides: [
        backendProvider.overrideWithValue(backend),
        leftKeptProvider.overrideWithValue(LeftKept(within: 1)),
      ],
    );
    final models = container.read(chatModelsProvider.notifier);
    container
      ..listen(chatModelsProvider, (_, _) {})
      ..listen(threadProvider(Threaded.chat.id), (_, _) {});
    final thread = container.listen(
      chatThreadItemsProvider((Threaded.chat.id, Threaded.context.id)),
      (_, _) {},
    );
    final notes = container.listen(threadProvider(releaseNotes.id), (_, _) {});
    await pumpEventQueue();
    await container.read(threadProvider(releaseNotes.id).notifier).loadOlder();
    notes.close();
    await pumpEventQueue();
    final kept = models.leftOf(releaseNotes.id)?.page != null;

    thread.close();
    await pumpEventQueue();

    expect(
      (before: kept, after: models.leftOf(releaseNotes.id)?.page != null),
      (before: true, after: false),
    );
  });
}
