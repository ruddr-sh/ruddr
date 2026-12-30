import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart' show ChatThread;
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/pc_presence.dart';
import 'package:ruddr_flutter/src/shell/roles_view.dart' show rolesViewProvider;
import 'package:ruddr_flutter/src/shell/system_notifications.dart';

import '../phone/push_in_front_test.dart' show toasts;
import '../support/app.dart' show FakeFrame, deliver, railBringIn, showChat;
import '../support/calls.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show threadsScroll;
import 'chat_threads_test.dart' show longReply;

// What you read is a thread, never a chat (A674): a call is seen where its
// chat's conversation stands in the window, or its own thread's card is open.
// Whatever has the window in the conversation's place, a turn that ends there
// calls: its toast shows in front, and its notification stays as you come
// forward on it.

/// Design pages' turn, which finished in its conversation.
final finished = Call(
  id: 49,
  item: CallItem(CallType.finished, PagesPage.chat.id),
  at: CallsPage.at,
  showAs: CallShow.toast,
  chatName: PagesPage.chat.name,
  avatarSeed: 'design',
  title: 'The page is up.',
);

/// The answer in A context with no window, a side thread of Design pages.
final answered = Call(
  id: 50,
  item: CallItem(
    CallType.finished,
    PagesPage.chat.id,
    thread: Threaded.context.id,
  ),
  at: CallsPage.at,
  showAs: CallShow.toast,
  chatName: PagesPage.chat.name,
  avatarSeed: 'design',
  title: 'The same: 212k beside Send.',
);

/// Design pages' reply to your note on P9, a question on its page.
final reply = DecisionEntry(
  kind: DecisionEntryKind.reply,
  at: CallsPage.at,
  id: 'n2',
  pin: 'q',
  text: 'It closes back to where you were.',
);

/// That reply's call.
final replied = Call(
  id: 51,
  item: CallItem(CallType.reply, PagesPage.chat.id, decision: PagesPage.p9.id),
  at: CallsPage.at,
  showAs: CallShow.toast,
  chatName: PagesPage.chat.name,
  avatarSeed: 'design',
  title: 'It closes back to where you were.',
);

void main() {
  late FakeBackend backend;
  late FakeFrame frame;
  late FakeNotifications notifications;

  setUp(() {
    backend = PagesPage.backend(
      chatThreads: {PagesPage.chat.id: Threaded.threads},
      threadItems: Threaded.threadItems,
    );
    notifications = FakeNotifications();
  });

  /// Starts on Design pages, whose chat has pages, decisions and threads, in
  /// front or behind another app, as [front] says.
  Future<void> start(WidgetTester tester, {required bool front}) {
    frame = FakeFrame(focused: front);
    return startWithPage(
      tester,
      backend,
      FakePageWeb(),
      frame: frame,
      overrides: [
        systemNotificationsProvider.overrideWithValue(notifications),
        pcPresenceProvider.overrideWithValue(null),
      ],
    );
  }

  SidePanelNotifier panel(WidgetTester tester) =>
      containerOf(tester).read(sidePanelProvider.notifier);

  /// Gives what the panel holds the whole window.
  Future<void> expand(WidgetTester tester) async {
    panel(tester).expand();
    await letPageSettle(tester);
  }

  /// Gives side thread [thread]'s card, open in Threads, the whole window.
  Future<void> openWhole(WidgetTester tester, ChatThread thread) async {
    panel(tester).openThread(PagesPage.chat.id, thread.id);
    await letPageSettle(tester);
    await expand(tester);
  }

  /// Makes [call] as the server does to an app behind.
  Future<void> callBehind(WidgetTester tester, Call call) =>
      deliverCall(tester, backend, shownAs(call, CallShow.notification));

  Future<void> comeForward(WidgetTester tester) async {
    frame.focused.value = true;
    await settle(tester);
  }

  group('Given Design pages left for Search, whose chat has the window,', () {
    Future<void> leaveForSearch(WidgetTester tester) async {
      await showChat(tester, PagesPage.chat.id);
      await showChat(tester, ChatState.search.id);
    }

    testWidgets("when Design pages' turn finishes, "
        'then its toast shows over Search (A674).', (tester) async {
      await start(tester, front: true);
      await leaveForSearch(tester);

      await deliverCall(tester, backend, finished);

      expect(toasts(), 1);
    });

    testWidgets(
      "when Design pages' turn finishes behind another app, and you come forward on Search, "
      'then its notification stays (A674).',
      (tester) async {
        await start(tester, front: false);
        await leaveForSearch(tester);
        await callBehind(tester, finished);

        await comeForward(tester);

        expect(notifications.removed, isEmpty);
      },
    );
  });

  testWidgets(
    "Given Design pages' Threads beside it, A context with no window's card open, left for Search, "
    'when that thread is answered, '
    'then its toast shows over Search (A741).',
    (tester) async {
      await start(tester, front: true);
      panel(tester).openThread(PagesPage.chat.id, Threaded.context.id);
      await letPageSettle(tester);
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      await deliverCall(tester, backend, answered);

      expect(toasts(), 1);
    },
  );

  testWidgets(
    'Given Bring in in the place of Design pages, which had the window, '
    "when Design pages' turn finishes, "
    'then its toast shows over Bring in (A741).',
    (tester) async {
      await start(tester, front: true);
      await tester.tap(railBringIn);
      await waitOutMotion(tester);

      await deliverCall(tester, backend, finished);

      expect(toasts(), 1);
    },
  );

  testWidgets(
    'Given Roles and teams in the place of Design pages, which had the window, '
    "when Design pages' turn finishes, "
    'then its toast shows over Roles and teams (A741).',
    (tester) async {
      await start(tester, front: true);
      containerOf(tester).read(rolesViewProvider.notifier).openAt(null);
      await waitOutMotion(tester);

      await deliverCall(tester, backend, finished);

      expect(toasts(), 1);
    },
  );

  testWidgets(
    "Given Design pages' conversation in the window, folded away, "
    'when its turn finishes, '
    "then its notification shows, and the server doesn't hear that you have it (A741).",
    (tester) async {
      await start(tester, front: true);
      frame.focused.value = false;
      await settle(tester);

      await callBehind(tester, finished);

      expect(
        (
          notifications: notifications.shown.map((call) => call.id).join(', '),
          shown: backend.places.last.shown.join(', '),
        ),
        (notifications: '${finished.id}', shown: ''),
      );
    },
  );

  group("Given Design pages' Pages given the whole window,", () {
    testWidgets('when its turn finishes, '
        'then its toast shows over them (A674).', (tester) async {
      await start(tester, front: true);
      await goThrough(tester, PanelKind.pages);
      await expand(tester);

      await deliverCall(tester, backend, finished);

      expect(toasts(), 1);
    });

    testWidgets(
      'when its turn finishes behind another app, and you come forward on them, '
      'then its notification stays (A674).',
      (tester) async {
        await start(tester, front: false);
        await goThrough(tester, PanelKind.pages);
        await expand(tester);
        await callBehind(tester, finished);

        await comeForward(tester);

        expect(notifications.removed, isEmpty);
      },
    );
  });

  group("Given Design pages' Decisions given the whole window,", () {
    testWidgets('when its turn finishes, '
        'then its toast shows over them (A674).', (tester) async {
      await start(tester, front: true);
      await goThrough(tester, PanelKind.decisions);
      await expand(tester);

      await deliverCall(tester, backend, finished);

      expect(toasts(), 1);
    });

    testWidgets(
      'when its turn finishes behind another app, and you come forward on them, '
      'then its notification stays (A674).',
      (tester) async {
        await start(tester, front: false);
        await goThrough(tester, PanelKind.decisions);
        await expand(tester);
        await callBehind(tester, finished);

        await comeForward(tester);

        expect(notifications.removed, isEmpty);
      },
    );
  });

  group("Given a page of Design pages, its margin open, given the window,", () {
    Future<void> openMargin(WidgetTester tester) async {
      await openPageExpanded(tester);
      panel(tester).openPageThreads();
      await letPageSettle(tester);
    }

    testWidgets("when its chat's turn finishes, "
        'then its toast shows over the page (A674).', (tester) async {
      await start(tester, front: true);
      await openMargin(tester);

      await deliverCall(tester, backend, finished);

      expect(toasts(), 1);
    });

    testWidgets(
      "when its chat's turn finishes behind another app, and you come forward on the page, "
      'then its notification stays (A674).',
      (tester) async {
        await start(tester, front: false);
        await openMargin(tester);
        await callBehind(tester, finished);

        await comeForward(tester);

        expect(notifications.removed, isEmpty);
      },
    );
  });

  group(
    "Given Design pages' Threads given the whole window, A context with no window's card open,",
    () {
      testWidgets('when the turn in its conversation finishes, '
          'then its toast shows over them (A674).', (tester) async {
        await start(tester, front: true);
        await openWhole(tester, Threaded.context);

        await deliverCall(tester, backend, finished);

        expect(toasts(), 1);
      });

      testWidgets(
        'when the turn in its conversation finishes behind another app, and you come forward on them, '
        'then its notification stays (A674).',
        (tester) async {
          await start(tester, front: false);
          await openWhole(tester, Threaded.context);
          await callBehind(tester, finished);

          await comeForward(tester);

          expect(notifications.removed, isEmpty);
        },
      );

      testWidgets('when that thread is answered, '
          'then no toast shows, and the server hears you have it (A674).', (
        tester,
      ) async {
        await start(tester, front: true);
        await openWhole(tester, Threaded.context);

        await deliverCall(tester, backend, answered);

        expect(
          (toasts: toasts(), shown: backend.places.last.shown.join(', ')),
          (toasts: 0, shown: '${answered.id}'),
        );
      });

      testWidgets(
        'when that thread is answered behind another app, and you come forward on it, '
        'then its notification is taken down (A674).',
        (tester) async {
          await start(tester, front: false);
          await openWhole(tester, Threaded.context);
          await callBehind(tester, answered);

          await comeForward(tester);

          expect(
            [for (final call in notifications.removed) call.id],
            [answered.id],
          );
        },
      );
    },
  );

  group(
    "Given Design pages' Threads given the whole window, Pause beside the name's card open,",
    () {
      testWidgets('when another thread of its is answered, '
          'then its toast shows over them (A674).', (tester) async {
        await start(tester, front: true);
        await openWhole(tester, Threaded.pause);

        await deliverCall(tester, backend, answered);

        expect(toasts(), 1);
      });

      testWidgets(
        'when another thread of its is answered behind another app, and you come forward on them, '
        'then its notification stays (A674).',
        (tester) async {
          await start(tester, front: false);
          await openWhole(tester, Threaded.pause);
          await callBehind(tester, answered);

          await comeForward(tester);

          expect(notifications.removed, isEmpty);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' Threads given the whole window, the cards of A context with no window and Pause beside the name open, you in Pause's, "
    'when A context with no window is answered, '
    'then its toast shows over them, as only the card you are in is read (A674).',
    (tester) async {
      await start(tester, front: true);
      panel(tester).openThread(PagesPage.chat.id, Threaded.context.id);
      await letPageSettle(tester);
      await openWhole(tester, Threaded.pause);

      await deliverCall(tester, backend, answered);

      expect(toasts(), 1);
    },
  );

  group(
    "Given Design pages' Threads given the whole window, you in A context with no window, its last message a 40-line reply of yours, and answered under what shows of it, its call come,",
    () {
      Future<void> answeredUnder(WidgetTester tester) async {
        backend.writeToThread(Threaded.context.id, [longReply]);
        await start(tester, front: true);
        await openWhole(tester, Threaded.context);
        threadsScroll(tester).jumpTo(0);
        await settle(tester);
        backend
          ..tellThread(Threaded.contextReplied)
          ..writeToThread(Threaded.context.id, [Threaded.laterReply]);
        await deliverCall(tester, backend, answered);
        await settle(tester);
      }

      testWidgets('when nothing else comes, '
          "then the server doesn't hear you have it (A674).", (tester) async {
        await answeredUnder(tester);

        expect(backend.places.last.shown, isEmpty);
      });

      testWidgets('when the list is scrolled to the answer, '
          'then no toast shows, and the server hears you have it (A674).', (
        tester,
      ) async {
        await answeredUnder(tester);

        threadsScroll(tester).jumpTo(threadsScroll(tester).maxScrollExtent);
        await settle(tester);

        expect(
          (toasts: toasts(), shown: backend.places.last.shown.join(', ')),
          (toasts: 0, shown: '${answered.id}'),
        );
      });
    },
  );

  group(
    "Given a page of Design pages given the window, open on its question P9, whose words and a new reply's are on their way,",
    () {
      late Completer<void> comes;

      setUp(() {
        // Its row says its question, so that nothing reads P9 itself, as its
        // page's card in the chat would for a row with none.
        backend = PagesPage.backend(
          questions: [PagesPage.p9.copyWith(question: PagesPage.p9Question)],
        );
      });

      /// Opens P9 as the server has [reply] on it, which the app hears of by
      /// P9's row alone until [comes].
      Future<void> openP9(WidgetTester tester) async {
        // Made in the test, whose frames hear of it as it completes.
        comes = Completer<void>();
        await start(tester, front: true);
        backend
          ..decisionViewHeld = comes.future
          ..tellView(
            PagesPage.p9.id,
            PagesPage.p9View.copyWith(
              thread: [...PagesPage.p9View.thread, reply],
            ),
          )
          ..decisions = [
            for (final row in backend.decisions)
              row.id == PagesPage.p9.id ? row.copyWith(replyUnseen: true) : row,
          ];
        await openPageExpanded(
          tester,
          shows: PageQuestionShows(PagesPage.p9.id),
        );
      }

      testWidgets("when the reply's call comes, "
          "then the server doesn't hear you have it (A674).", (tester) async {
        await openP9(tester);

        await deliverCall(tester, backend, replied);

        expect(backend.places.last.shown, isEmpty);
      });

      testWidgets("when the reply's call comes, and then their words, "
          'then no toast shows, and the server hears you have it (A674).', (
        tester,
      ) async {
        await openP9(tester);
        await deliverCall(tester, backend, replied);

        comes.complete();
        await letPageSettle(tester);

        expect(
          (toasts: toasts(), shown: backend.places.last.shown.join(', ')),
          (toasts: 0, shown: '${replied.id}'),
        );
      });
    },
  );

  group(
    "Given Design pages' conversation in the window, and its turn's call come with its row, ahead of the reply they tell of,",
    () {
      final reply = AgentMessage(
        id: 'up',
        at: CallsPage.at.add(const Duration(minutes: 1)),
        text: 'The page is up.',
      );

      Future<void> callsAhead(WidgetTester tester) async {
        await start(tester, front: true);
        backend.chats = [
          for (final chat in backend.chats)
            chat.id == PagesPage.chat.id ? chat.copyWith(line: reply) : chat,
        ];
        await deliverCall(tester, backend, finished);
      }

      testWidgets('when nothing else comes, '
          "then the server doesn't hear you have it (A674).", (tester) async {
        await callsAhead(tester);

        expect(backend.places.last.shown, isEmpty);
      });

      testWidgets('when the reply comes, '
          'then no toast shows, and the server hears you have it (A674).', (
        tester,
      ) async {
        await callsAhead(tester);

        backend.write(PagesPage.chat.id, [reply]);
        await deliver(tester);

        expect(
          (toasts: toasts(), shown: backend.places.last.shown.join(', ')),
          (toasts: 0, shown: '${finished.id}'),
        );
      });
    },
  );

  testWidgets(
    "Given Design pages' conversation beside its Threads, Pause beside the name's card open, "
    'when another thread of its is answered, '
    'then no toast shows, as you read the chat.',
    (tester) async {
      await start(tester, front: true);
      panel(tester).openThread(PagesPage.chat.id, Threaded.pause.id);
      await letPageSettle(tester);

      await deliverCall(tester, backend, answered);

      expect(
        (toasts: toasts(), shown: backend.places.last.shown.join(', ')),
        (toasts: 0, shown: '${answered.id}'),
      );
    },
  );
}
