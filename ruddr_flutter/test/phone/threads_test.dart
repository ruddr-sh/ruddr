import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/phone/threads_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/margin.dart'
    show ThreadCardBody, ThreadsFilter, ThreadsFilterTabs;
import 'package:ruddr_flutter/src/widgets/avatar.dart' show Avatar;

import '../shell/chat_threads_test.dart' show headingOf, longReply;
import '../shell/one_card_test.dart' show latestDotShown, latestIn, latestShown;
import '../shell/thread_long_test.dart'
    show scrollToFootOf, theThreads, underHeadOf;
import '../shell/thread_new_to_you_test.dart'
    show holding, itsReply, markedNew, neverRead, yourQuestion;
import '../shell/threads_list_test.dart' show replyIn;
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A chat's threads on the phone (design page 11, *Phone*, lane B;
// threads.md, *The phone*): a screen over the chat from its app bar's
// Threads, under the margin's filter at its head, Open, Resolved and All,
// with no Settled group (L269), Answered at its line until a tap opens it
// whole in its card;
// Back folds it, then goes up to the chat. A chat with no thread yet has
// no Threads, and New thread in its ⋮ opens the screen on the box alone
// (L162).

/// Presses the system's Back, as the phone's gesture does, and lets what
/// it moves end.
Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

/// The tab [label] of the Threads screen's filter at its head.
Finder filterTab(String label) => find.descendant(
  of: find.byType(ThreadsFilterTabs),
  matching: find.text(label),
);

/// The threads whose cards the Threads screen shows, by their ids.
List<ChatThreadId> shownIds(WidgetTester tester) => [
  for (final card in tester.widgetList<ThreadCard>(find.byType(ThreadCard)))
    card.thread.id,
];

void main() {
  readsSemantics();

  testWidgets(
    'Given a thread you started from a message of its agent\'s, answered since and never read, on the phone, '
    'when its line is tapped, '
    'then the answer alone is marked new, never the message it started from.',
    (tester) async {
      await startThreadedPhone(
        tester,
        holding(
          neverRead(
            from: Threaded.answerContext,
            messages: [yourQuestion, itsReply],
            unread: true,
          ),
        ),
      );

      await tapThenSettle(tester, lineOf(Threaded.pause));

      expect(markedNew(tester), [itsReply.id]);
    },
  );

  group('Given Design pages with no thread yet, on the phone,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: [Threaded.chat],
        projects: Projects.all,
        threads: {Threaded.chat.id: Threaded.items},
      );
    });

    testWidgets('when the chat shows, '
        'then no Threads stands under its app bar.', (tester) async {
      await startThreadedPhone(tester, backend);

      expect(doorTo(PanelKind.threads), findsNothing);
    });

    testWidgets('when New thread is chosen in its ⋮, '
        'then the Threads screen shows its box alone, the cursor in it.', (
      tester,
    ) async {
      await startThreadedPhone(tester, backend);

      await chooseInChatMenu(tester, 'New thread');

      expect(
        (
          screen: find.byType(ThreadsScreen).evaluate().length,
          cards: find.byType(ThreadCard).evaluate().length,
          focused: tester
              .widget<EditableText>(
                find
                    .descendant(
                      of: newThreadBox,
                      matching: find.byType(EditableText),
                    )
                    .last,
              )
              .focusNode
              .hasFocus,
        ),
        (screen: 1, cards: 0, focused: true),
      );
    });
  });

  group('Given Design pages with its threads, on the phone,', () {
    late FakeBackend backend;

    setUp(() {
      backend = Threaded.backend();
    });

    testWidgets('when its Threads is tapped in the app bar, '
        'then the Threads screen shows A context with no window open.', (
      tester,
    ) async {
      await startThreadedPhone(tester, backend);

      await goThrough(tester, PanelKind.threads);
      await settle(tester);

      expect(
        (
          screen: find.byType(ThreadsScreen).evaluate().length,
          look: lookOf(tester, Threaded.context),
        ),
        (screen: 1, look: ThreadCardLook.open),
      );
    });

    testWidgets(
      'when its Threads and A context with no window are tapped, its reply read, '
      'then its card stands under Waiting on you while the screen shows it.',
      (tester) async {
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);

        await tapThenSettle(tester, cardOf(Threaded.context));

        expect(
          (
            read: backend.threadsRead.single,
            group: groupOf(tester, Threaded.context),
          ),
          (read: Threaded.context.id, group: 'Waiting on you'),
        );
      },
    );

    testWidgets(
      'when its Threads and A context with no window are tapped, Back twice and its Threads again, '
      'then its card stands under Answered.',
      (tester) async {
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await tapThenSettle(tester, cardOf(Threaded.context));

        await pressBack(tester);
        await pressBack(tester);
        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        expect(groupOf(tester, Threaded.context), 'Answered');
      },
    );

    testWidgets(
      'when its Threads is tapped in the app bar, '
      "then each answered thread's card says its last words on a second line, its agent's after its face and yours alone (L742).",
      (tester) async {
        await startThreadedPhone(tester, backend);

        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        int inCard(ChatThread thread, Finder finder) => find
            .descendant(of: cardOf(thread), matching: finder)
            .evaluate()
            .length;
        expect(
          (
            done: inCard(
              Threaded.done,
              find.textContaining(
                "Today's panel keeps Done",
                findRichText: true,
              ),
            ),
            agent: inCard(Threaded.done, find.byType(Avatar)),
            pause: inCard(
              Threaded.pause,
              find.text('Good, take it as it is.', findRichText: true),
            ),
            yours: inCard(Threaded.pause, find.byType(Avatar)),
          ),
          (done: 1, agent: 1, pause: 1, yours: 0),
        );
      },
    );

    testWidgets('when its Threads and Pause beside the name are tapped, '
        'then its card shows whole.', (tester) async {
      await startThreadedPhone(tester, backend);
      await goThrough(tester, PanelKind.threads);

      await tapThenSettle(tester, cardOf(Threaded.pause));

      expect(lookOf(tester, Threaded.pause), ThreadCardLook.whole);
    });

    testWidgets('when its Threads, Pause beside the name and Back are tapped, '
        'then the card folds back to its line, the screen staying.', (
      tester,
    ) async {
      await startThreadedPhone(tester, backend);
      await goThrough(tester, PanelKind.threads);
      await tapThenSettle(tester, cardOf(Threaded.pause));

      await pressBack(tester);

      expect(
        (
          shows: panelOf(tester).threadShows,
          screen: find.byType(ThreadsScreen).evaluate().length,
        ),
        (shows: const ThreadList(), screen: 1),
      );
    });

    testWidgets('when its Threads is tapped and Back, '
        'then the chat shows again, its threads put away.', (tester) async {
      await startThreadedPhone(tester, backend);
      await goThrough(tester, PanelKind.threads);

      await pressBack(tester);

      expect(
        (
          threads: panelOf(tester).threadsShown,
          screen: find.byType(ThreadsScreen).evaluate().length,
        ),
        (threads: null, screen: 0),
      );
    });
  });

  group(
    'Given Design pages with A context with no window waiting on you, Pause beside the name and Done until Clear all answered, and four threads resolved, on the phone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Threaded.backend();
      });

      testWidgets(
        'when its Threads is tapped in the app bar, '
        'then Open, Resolved and All stand at its head, Open chosen, with no Settled group and no resolved thread.',
        (tester) async {
          await startThreadedPhone(tester, backend);

          await goThrough(tester, PanelKind.threads);
          await settle(tester);

          expect(
            (
              tabs: ['Open', 'Resolved', 'All']
                  .where((label) => filterTab(label).evaluate().length == 1)
                  .join(' · '),
              chosen: tester
                  .widget<ThreadsFilterTabs>(find.byType(ThreadsFilterTabs))
                  .chosen,
              settled: headingOf('Settled').evaluate().length,
              resolved: shownIds(tester)
                  .where(Threaded.resolved.map((thread) => thread.id).contains)
                  .length,
            ),
            (
              tabs: 'Open · Resolved · All',
              chosen: ThreadsFilter.open,
              settled: 0,
              resolved: 0,
            ),
          );
        },
      );

      testWidgets('when its Threads is tapped and its Resolved, '
          'then its cards are the four resolved threads alone.', (
        tester,
      ) async {
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);

        await tapThenSettle(tester, filterTab('Resolved'));

        expect(
          shownIds(tester),
          unorderedEquals([for (final thread in Threaded.resolved) thread.id]),
        );
      });

      testWidgets(
        'when its Threads is tapped and its All, '
        'then every thread stands in its group, A context with no window under Waiting on you and the others under Answered.',
        (tester) async {
          // Tall enough for all of them to be in sight at once.
          await startThreadedPhone(
            tester,
            backend,
            size: Size(phoneDrawing.width, 2 * phoneDrawing.height),
          );
          await goThrough(tester, PanelKind.threads);

          await tapThenSettle(tester, filterTab('All'));

          expect(
            {
              for (final thread in Threaded.threads)
                thread.topic: groupOf(tester, thread),
            },
            {
              for (final thread in Threaded.threads)
                thread.topic: thread == Threaded.context
                    ? 'Waiting on you'
                    : 'Answered',
            },
          );
        },
      );
    },
  );

  testWidgets('Given Design pages on the phone, its Threads shown under Open, '
      'when its agent resolves A context with no window, '
      'then its card leaves the list.', (tester) async {
    final backend = Threaded.backend();
    await startThreadedPhone(tester, backend);
    await goThrough(tester, PanelKind.threads);
    await settle(tester);

    backend.tellThread(Threaded.contextResolved);
    await settle(tester);

    expect(cardOf(Threaded.context), findsNothing);
  });

  testWidgets(
    'Given Design pages on the phone, its Threads shown under Resolved, '
    'when its agent resolves A context with no window, '
    'then its card shows among the resolved threads.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreadedPhone(tester, backend);
      await goThrough(tester, PanelKind.threads);
      await tapThenSettle(tester, filterTab('Resolved'));

      backend.tellThread(Threaded.contextResolved);
      await settle(tester);

      expect(
        shownIds(tester),
        unorderedEquals([
          for (final thread in Threaded.resolved) thread.id,
          Threaded.context.id,
        ]),
      );
    },
  );

  testWidgets('Given A context with no window open on the phone, '
      'when its agent resolves it, '
      'then its box says that writing there reopens it (L732).', (
    tester,
  ) async {
    final backend = Threaded.backend();
    await startThreadedPhone(tester, backend);
    await goThrough(tester, PanelKind.threads);
    await tapThenSettle(tester, cardOf(Threaded.context));
    await tapThenSettle(tester, iconNamed('Open in the panel'));

    backend.tellThread(Threaded.contextResolved);
    await settle(tester);

    expect(find.text('Write to reopen it'), findsOneWidget);
  });

  group(
    'Given A context with no window open on the phone, its last message a 40-line reply of yours,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [longReply]);
      });

      testWidgets(
        'when its Threads is tapped in the app bar, '
        'then its card stands whole as the screen scrolls, nothing overflowing.',
        (tester) async {
          await startThreadedPhone(tester, backend);

          await goThrough(tester, PanelKind.threads);
          await settle(tester);

          expect(
            (
              overflow: tester.takeException(),
              boxInside:
                  tester
                      .getRect(
                        find.descendant(
                          of: cardOf(Threaded.context),
                          matching: find.byType(ThreadBox),
                        ),
                      )
                      .bottom <=
                  tester.getRect(cardOf(Threaded.context)).bottom,
            ),
            (overflow: null, boxInside: true),
          );
        },
      );

      testWidgets('when its Threads is tapped in the app bar, '
          'then its messages start one gap under its head.', (tester) async {
        await startThreadedPhone(tester, backend);

        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        expect(
          underHeadOf(tester, Threaded.context),
          moreOrLessEquals(ThreadCardBody.gap * PhoneShell.zoom),
        );
      });
    },
  );

  group(
    'Given you in A context with no window on the phone, open whole in its Threads, its last message a 40-line reply of yours, the list at its top,',
    () {
      Future<FakeBackend> open(WidgetTester tester) async {
        final backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [longReply]);
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await tapThenSettle(tester, headOfCard(Threaded.context));
        threadsScroll(tester).jumpTo(0);
        await settle(tester);
        return backend;
      }

      testWidgets('when its agent answers, '
          "then the server doesn't hear you read it (L748).", (tester) async {
        final backend = await open(tester);
        final read = backend.threadsRead.length;

        await replyIn(tester, backend, Threaded.context, 'It says so too.');
        await settle(tester);

        expect(backend.threadsRead.skip(read), isEmpty);
      });

      testWidgets('when its agent answers, and the list is scrolled to it, '
          'then the server hears you read it (L748).', (tester) async {
        final backend = await open(tester);
        final read = backend.threadsRead.length;

        await replyIn(tester, backend, Threaded.context, 'It says so too.');
        await settle(tester);
        await scrollToFootOf(tester, Threaded.context);

        expect(backend.threadsRead.skip(read), [Threaded.context.id]);
      });

      testWidgets('when its agent answers, '
          'then To the latest shows over the list, with its dot (L748).', (
        tester,
      ) async {
        final backend = await open(tester);

        await replyIn(tester, backend, Threaded.context, 'It says so too.');
        await settle(tester);

        expect(
          (
            shown: latestShown(tester, theThreads),
            dot: latestDotShown(tester, theThreads),
          ),
          (shown: 1, dot: 1),
        );
      });

      testWidgets('when its agent answers, and To the latest is tapped, '
          'then the server hears you read it, and the button is gone (L748).', (
        tester,
      ) async {
        final backend = await open(tester);
        final read = backend.threadsRead.length;

        await replyIn(tester, backend, Threaded.context, 'It says so too.');
        await settle(tester);
        await tester.tap(latestIn(theThreads));
        await settle(tester);

        expect(
          (
            read: backend.threadsRead.length - read,
            shown: latestShown(tester, theThreads),
          ),
          (read: 1, shown: 0),
        );
      });
    },
  );

  group(
    "Given Pause beside the name's line at the foot of what shows of the phone's Threads, a 40-line answer in it you haven't seen,",
    () {
      Future<void> open(WidgetTester tester) async {
        final backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [longReply]);
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await replyIn(tester, backend, Threaded.pause, longReply.text);
        final scroll = threadsScroll(tester);
        scroll.jumpTo(scroll.maxScrollExtent);
        await settle(tester);
        await scrollToFootOf(tester, Threaded.pause);
      }

      testWidgets('when it is tapped, and Open in the panel in its head, '
          'then the thread shows on its own screen (L748).', (tester) async {
        await open(tester);

        await tapThenSettle(tester, cardOf(Threaded.pause));
        await tapThenSettle(tester, iconNamed('Open in the panel'));

        expect(
          tester
              .widgetList<ThreadWhole>(find.byType(ThreadWhole))
              .map((whole) => whole.thread.id),
          [Threaded.pause.id],
        );
      });

      testWidgets(
        'when it is tapped, and the list scrolled until its head stands at the top, '
        'then To the latest shows with its dot (L748).',
        (tester) async {
          await open(tester);

          await tapThenSettle(tester, cardOf(Threaded.pause));
          await tester.ensureVisible(headOfCard(Threaded.pause));
          await settle(tester);

          expect(
            (
              shown: latestShown(tester, theThreads),
              dot: latestDotShown(tester, theThreads),
            ),
            (shown: 1, dot: 1),
          );
        },
      );
    },
  );
}
