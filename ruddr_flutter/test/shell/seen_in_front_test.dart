import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, Offset;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart'
    show pageEntryOf, reviewPageViewOf;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart' show IssueGlance;
import 'package:ruddr_flutter/src/model/state.dart' show StateView;
import 'package:ruddr_flutter/src/model/work.dart' show WorkWaits;
import 'package:ruddr_flutter/src/shell/calls.dart' show presenceRead;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/pc_presence.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart' show StatePanel;
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/widgets/primary_key.dart'
    show primaryIsCommand;

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show showDecision;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart' show moveAppTo;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'decision_history_test.dart' show p8AtV2, p8V3;
import 'issue_view_test.dart' show withComments;
import 'mac_calls_test.dart' show OnMac, onAMac, startOnMac;
import 'review_agent_notes_test.dart' show onLines42To43;
import 'warm_chat_test.dart' show previewOf, searchOverDesignPages;

// What's marked read is what you were there to read (A450): a chat, a
// decision, a page, a review or a thread is read only while you're in
// front, by the calls' own answer (SPEC §24, *Where it goes*): the window
// focused, input in the last 5 minutes, the session unlocked; on the
// phone, while the app shows. While you aren't, the server hears nothing
// read, so the call that went to your phone stays there, and what came is
// read as you come back, within a read of the PC's presence.

/// A desktop of each kind Ruddr runs on: what's read asks one answer on
/// all three.
final onEachDesktop = TargetPlatformVariant.desktop();

/// How long without input the PC stands in these tests: past the 5 minutes
/// after which you count as away.
const sixMinutes = Duration(minutes: 6);

/// The desktop's presence, [presence], and its notifications, as these
/// tests stand them in.
List<Override> atThePc(FakePresence presence) => [
  pcPresenceProvider.overrideWithValue(presence),
  systemNotificationsProvider.overrideWithValue(FakeNotifications()),
];

/// Lets the desktop's presence be read once more, as the window reads it
/// every [presenceRead] while it has the focus, and what that turns reach
/// the window.
Future<void> readPresence(WidgetTester tester) async {
  await tester.pump(presenceRead);
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// Search's agent replies in its decision, and the reply's call reaches the
/// desktop.
Future<void> searchReplies(WidgetTester tester, FakeBackend backend) async {
  backend.replyToDecision(DecisionsPage.search.id, emptyStateReply);
  await deliverCall(tester, backend, CallsPage.searchReply);
  await tester.pump(motionLimit);
}

/// The words of Search's agent's reply in its decision.
const emptyStateReply = 'The empty state is in.';

/// Starts on a desktop with Search's decision open in the side panel, its
/// window focused, you at the PC as [presence] says.
Future<void> showSearchDecision(
  WidgetTester tester,
  FakeBackend backend, {
  required FakeFrame frame,
  required FakePresence presence,
}) => showDecision(
  tester,
  backend,
  DecisionsPage.search.id,
  frame: frame,
  overrides: atThePc(presence),
);

/// The reviewer's probe of A405's third round, a Mac idle or locked with
/// Ruddr in front: the app on a Mac, Search's decision open.
typedef OnMacAway = ({OnMac app, FakePresence presence});

Future<OnMacAway> startOnMacWithSearchDecision(WidgetTester tester) async {
  final presence = FakePresence();
  final app = await startOnMac(
    tester,
    front: true,
    allowed: true,
    presence: presence,
  );
  openDecision(tester, DecisionsPage.search.id);
  await tester.pump();
  await tester.pump(motionLimit);
  return (app: app, presence: presence);
}

/// Whether the server heard Search's decision's reply read.
bool searchReplyRead(FakeBackend backend) =>
    backend.seen.contains((DecisionsPage.search.id, null));

/// Whether the server heard Design pages' decisions page's reply seen.
bool pageReplySeen(FakeBackend backend) =>
    backend.pagesSeen.contains((PagesPage.id, null));

/// Design pages' agent replies on its decisions page, which marks a reply
/// you haven't seen on its row, and lets it reach the window.
Future<void> pageReplies(WidgetTester tester, FakeBackend backend) async {
  backend.agentPages = [PagesPage.page.copyWith(replyUnseen: true)];
  await letPageSettle(tester);
}

/// A context with no window's agent replies in it, in Design pages: its
/// row says so, then its words come.
Future<void> contextReplies(WidgetTester tester, FakeBackend backend) async {
  backend.tellThread(Threaded.contextReplied);
  await deliver(tester);
  backend.writeToThread(Threaded.context.id, [Threaded.laterReply]);
  await deliver(tester);
  await settle(tester);
}

/// Harbor's #3410 with [count] comments, your place at the [seen]th.
IssueGlance issueSeenTo(int seen, {required int count}) {
  final issue = withComments(count);
  return issue.seenTo(issue.comments[seen - 1]);
}

/// Tells the window [issue], harbor's, as GitHub now has it, and lets what
/// comes in stand.
Future<void> issueComes(
  WidgetTester tester,
  FakeBackend backend,
  IssueGlance issue,
) async {
  backend.tellIssue(MadeUp.harbor.id, issue);
  await deliver(tester);
  await waitOutMotion(tester);
}

/// Sync v2's state with no Batch uploads in it yet, as [StatePage.coming]
/// has it, new to you.
final beforeBatchUploads = StatePage.coming.copyWith(
  blocks: [
    for (final block in StatePage.coming.blocks)
      if (block.id != StatePage.batches.id) block,
  ],
);

/// Tells the window [state], Sync v2's, and lets what comes in stand.
Future<void> syncV2Comes(
  WidgetTester tester,
  FakeBackend backend,
  StateView state,
) async {
  backend.tellState(StatePage.syncV2.id, state);
  await deliver(tester);
  await letMotionEnd(tester);
}

/// Rests the mouse on the row of the state's item titled [title].
Future<void> restOn(WidgetTester tester, String title) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(blockRow(title)));
  await letMotionEnd(tester);
}

/// The items of a state the server heard you read, in order.
List<String> itemsRead(FakeBackend backend) => [
  for (final (_, item, _) in backend.statesRead) item,
];

/// The window's key for the platform's primary key, Ctrl or ⌘ on a Mac.
LogicalKeyboardKey get primaryKey => primaryIsCommand
    ? LogicalKeyboardKey.metaLeft
    : LogicalKeyboardKey.controlLeft;

/// Whether the server last heard [chat] shown, as chats.seen says it.
bool? lastToldShown(FakeBackend backend, ChatId chat) =>
    backend.seens.where((each) => each.chat == chat).lastOrNull?.shows;

void main() {
  testWidgets(
    'Given a Mac idle for 6 minutes, Ruddr in front with a decision open, '
    'when its agent replies, '
    'then the reply is not read.',
    (tester) async {
      final (:app, :presence) = await startOnMacWithSearchDecision(tester);
      presence.idle = sixMinutes;
      await readPresence(tester);
      app.backend.seen.clear();

      await searchReplies(tester, app.backend);

      expect(app.backend.seen, isEmpty);
    },
    variant: onAMac,
  );

  testWidgets('Given a locked Mac, Ruddr in front with a decision open, '
      'when its agent replies, '
      'then the reply is not read.', (tester) async {
    final (:app, :presence) = await startOnMacWithSearchDecision(tester);
    presence.locked = true;
    await readPresence(tester);
    app.backend.seen.clear();

    await searchReplies(tester, app.backend);

    expect(app.backend.seen, isEmpty);
  }, variant: onAMac);

  group("Given Search's decision open in the side panel, Ruddr's window focused,", () {
    late FakeBackend backend;
    late FakeFrame frame;
    late FakePresence presence;

    setUp(() {
      backend = callsBackend();
      frame = FakeFrame();
      presence = FakePresence();
    });

    testWidgets(
      'and the PC idle for 6 minutes, '
      'when its agent replies, '
      "then the server hears nothing read, so the reply's call stays on your phone.",
      (tester) async {
        await showSearchDecision(
          tester,
          backend,
          frame: frame,
          presence: presence,
        );
        presence.idle = sixMinutes;
        await readPresence(tester);

        await searchReplies(tester, backend);

        expect(searchReplyRead(backend), isFalse);
      },
      variant: onEachDesktop,
    );

    testWidgets(
      'and the PC locked, '
      'when its agent replies, '
      "then the server hears nothing read, so the reply's call stays on your phone.",
      (tester) async {
        await showSearchDecision(
          tester,
          backend,
          frame: frame,
          presence: presence,
        );
        presence.locked = true;
        await readPresence(tester);

        await searchReplies(tester, backend);

        expect(searchReplyRead(backend), isFalse);
      },
      variant: onEachDesktop,
    );

    testWidgets(
      'and another app in front, '
      'when its agent replies, '
      "then the server hears nothing read, so the reply's call stays on your phone.",
      (tester) async {
        await showSearchDecision(
          tester,
          backend,
          frame: frame,
          presence: presence,
        );
        frame.focused.value = false;
        await deliver(tester);

        await searchReplies(tester, backend);

        expect(searchReplyRead(backend), isFalse);
      },
      variant: onEachDesktop,
    );

    testWidgets(
      "and its agent's reply come while the PC was idle for 6 minutes, "
      'when you come back with a key, '
      "then by the PC's next read the server hears the reply read, so your phone takes its call down.",
      (tester) async {
        await showSearchDecision(
          tester,
          backend,
          frame: frame,
          presence: presence,
        );
        presence.idle = sixMinutes;
        await readPresence(tester);
        await searchReplies(tester, backend);

        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        presence.idle = Duration.zero;
        await readPresence(tester);

        expect(searchReplyRead(backend), isTrue);
      },
      variant: onEachDesktop,
    );

    testWidgets(
      "and its agent's reply come while the PC was idle for 6 minutes, "
      'when you come back with the pointer, '
      "then by the PC's next read the server hears the reply read, so your phone takes its call down.",
      (tester) async {
        await showSearchDecision(
          tester,
          backend,
          frame: frame,
          presence: presence,
        );
        presence.idle = sixMinutes;
        await readPresence(tester);
        await searchReplies(tester, backend);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);

        await mouse.addPointer(location: const Offset(400, 300));
        await mouse.moveTo(const Offset(420, 320));
        presence.idle = Duration.zero;
        await readPresence(tester);

        expect(searchReplyRead(backend), isTrue);
      },
      variant: onEachDesktop,
    );

    testWidgets(
      "and its agent's reply come while the PC was locked, "
      'when you unlock it, '
      "then by the PC's next read the server hears the reply read, so your phone takes its call down.",
      (tester) async {
        await showSearchDecision(
          tester,
          backend,
          frame: frame,
          presence: presence,
        );
        presence.locked = true;
        await readPresence(tester);
        await searchReplies(tester, backend);

        presence.locked = false;
        await readPresence(tester);

        expect(searchReplyRead(backend), isTrue);
      },
      variant: onEachDesktop,
    );

    testWidgets(
      "and its agent's reply come while another app was in front, "
      "when Ruddr's window takes the focus, "
      'then the server hears the reply read at once, so your phone takes its call down.',
      (tester) async {
        await showSearchDecision(
          tester,
          backend,
          frame: frame,
          presence: presence,
        );
        frame.focused.value = false;
        await deliver(tester);
        await searchReplies(tester, backend);

        frame.focused.value = true;
        await deliver(tester);

        expect(searchReplyRead(backend), isTrue);
      },
      variant: onEachDesktop,
    );

    testWidgets(
      "and its agent's reply come while the PC was idle for 6 minutes, "
      'when you come back with a key, '
      'then the reply stands where it stood, nothing moving for its read.',
      (tester) async {
        await showSearchDecision(
          tester,
          backend,
          frame: frame,
          presence: presence,
        );
        presence.idle = sixMinutes;
        await readPresence(tester);
        await searchReplies(tester, backend);
        final away = tester.getRect(find.textContaining(emptyStateReply));

        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        presence.idle = Duration.zero;
        await readPresence(tester);

        expect(
          (
            read: searchReplyRead(backend),
            rect: tester.getRect(find.textContaining(emptyStateReply)),
          ),
          (read: true, rect: away),
        );
      },
      variant: onEachDesktop,
    );
  });

  group(
    'Given P8 open in the side panel at v2, the newest you had seen, Ruddr focused, the PC idle for 6 minutes,',
    () {
      late FakeBackend backend;
      late FakePresence presence;

      setUp(() {
        backend = DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(p8AtV2),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        );
        presence = FakePresence();
      });

      Future<void> showP8Away(WidgetTester tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          frame: FakeFrame(),
          overrides: atThePc(presence),
        );
        presence.idle = sixMinutes;
        await readPresence(tester);
      }

      Future<void> patchV3(WidgetTester tester) async {
        backend.patch(DecisionsPage.p8.id, p8V3());
        await deliver(tester);
        await deliver(tester);
        await settle(tester);
      }

      testWidgets('when its agent patches B as v3, '
          'then the server hears nothing of v3 seen.', (tester) async {
        await showP8Away(tester);

        await patchV3(tester);

        expect(backend.seen, isNot(contains((DecisionsPage.p8.id, 3))));
      }, variant: onEachDesktop);

      testWidgets('and its agent has patched B as v3 meanwhile, '
          'when you come back with a key, '
          "then by the PC's next read the server hears v3 seen.", (
        tester,
      ) async {
        await showP8Away(tester);
        await patchV3(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        presence.idle = Duration.zero;
        await readPresence(tester);

        expect(backend.seen, contains((DecisionsPage.p8.id, 3)));
      }, variant: onEachDesktop);
    },
  );

  group(
    "Given Design pages' decisions page open beside its chat, Ruddr's window focused,",
    () {
      late FakeBackend backend;
      late FakeFrame frame;
      late FakePresence presence;

      setUp(() {
        backend = PagesPage.backend();
        frame = FakeFrame();
        presence = FakePresence();
      });

      Future<void> showPage(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          frame: frame,
          overrides: atThePc(presence),
        );
        await openPageIn(tester);
        backend.pagesSeen.clear();
      }

      testWidgets('and the PC idle for 6 minutes, '
          'when its agent replies on the page, '
          'then the server hears nothing of the page seen.', (tester) async {
        await showPage(tester);
        presence.idle = sixMinutes;
        await readPresence(tester);

        await pageReplies(tester, backend);

        expect(pageReplySeen(backend), isFalse);
      }, variant: onEachDesktop);

      testWidgets('and the PC locked, '
          'when its agent replies on the page, '
          'then the server hears nothing of the page seen.', (tester) async {
        await showPage(tester);
        presence.locked = true;
        await readPresence(tester);

        await pageReplies(tester, backend);

        expect(pageReplySeen(backend), isFalse);
      }, variant: onEachDesktop);

      testWidgets('and another app in front, '
          'when its agent replies on the page, '
          'then the server hears nothing of the page seen.', (tester) async {
        await showPage(tester);
        frame.focused.value = false;
        await deliver(tester);

        await pageReplies(tester, backend);

        expect(pageReplySeen(backend), isFalse);
      }, variant: onEachDesktop);

      testWidgets(
        "and its agent's reply come while the PC was idle for 6 minutes, "
        'when you come back with a key, '
        "then by the PC's next read the server hears the page's reply seen.",
        (tester) async {
          await showPage(tester);
          presence.idle = sixMinutes;
          await readPresence(tester);
          await pageReplies(tester, backend);

          await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
          presence.idle = Duration.zero;
          await readPresence(tester);

          expect(pageReplySeen(backend), isTrue);
        },
        variant: onEachDesktop,
      );

      testWidgets("and its agent's reply come while another app was in front, "
          "when Ruddr's window takes the focus, "
          "then the server hears the page's reply seen.", (tester) async {
        await showPage(tester);
        frame.focused.value = false;
        await deliver(tester);
        await pageReplies(tester, backend);

        frame.focused.value = true;
        await letPageSettle(tester);

        expect(pageReplySeen(backend), isTrue);
      }, variant: onEachDesktop);
    },
  );

  group(
    "Given Design pages' decisions page open beside its chat, seen at v1, Ruddr's window focused, the PC idle for 6 minutes,",
    () {
      late FakeBackend backend;
      late FakePresence presence;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
        );
        presence = FakePresence();
      });

      Future<void> showPageAway(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          // Its v2 renders as its v1 does: it changes nothing you can see.
          FakePageWeb(
            rendered: {
              ...PagesPage.rendered,
              (PagesPage.id, 2, PagesPage.file): PagesPage.v1Rendered,
            },
          ),
          frame: FakeFrame(),
          overrides: atThePc(presence),
        );
        await openPageIn(tester);
        presence.idle = sixMinutes;
        await readPresence(tester);
      }

      Future<void> publishV2(WidgetTester tester) async {
        backend.publishPage(PagesPage.id, PagesPage.v2);
        await letPageSettle(tester);
      }

      testWidgets(
        'when its agent publishes v2, which changes nothing you can see, '
        'then the server hears nothing of v2 seen.',
        (tester) async {
          await showPageAway(tester);

          await publishV2(tester);

          expect(backend.pagesSeen, isNot(contains((PagesPage.id, 2))));
        },
        variant: onEachDesktop,
      );

      testWidgets(
        'and its agent has published v2 meanwhile, which changes nothing you can see, '
        'when you come back with a key, '
        "then by the PC's next read the server hears v2 seen.",
        (tester) async {
          await showPageAway(tester);
          await publishV2(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
          presence.idle = Duration.zero;
          await readPresence(tester);
          await letPageSettle(tester);

          expect(backend.pagesSeen, contains((PagesPage.id, 2)));
        },
        variant: onEachDesktop,
      );
    },
  );

  group(
    "Given the review docked beside its chat, its notes going at once, Ruddr's window focused, the PC idle for 6 minutes,",
    () {
      late FakeBackend backend;
      late FakePresence presence;

      setUp(() {
        backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(notes: PageNotes.atOnce),
          view: reviewPageViewOf(ReviewPage.id, const []),
        );
        presence = FakePresence();
      });

      Future<void> showReviewAway(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          frame: FakeFrame(),
          overrides: atThePc(presence),
        );
        await openReviewDocked(tester);
        presence.idle = sixMinutes;
        await readPresence(tester);
      }

      Future<void> noteLines42To43(WidgetTester tester) async {
        backend.openAgentNote(ReviewPage.id, pageEntryOf(onLines42To43())!);
        await letPageSettle(tester);
      }

      testWidgets("when its agent notes the picker's lines 42 to 43, "
          'then the server hears nothing of its note read.', (tester) async {
        await showReviewAway(tester);

        await noteLines42To43(tester);

        expect(backend.pageReads, isEmpty);
      }, variant: onEachDesktop);

      testWidgets(
        "and its agent's note on the picker's lines 42 to 43 come meanwhile, "
        'when you come back with a key, '
        "then by the PC's next read the server hears its note read.",
        (tester) async {
          await showReviewAway(tester);
          await noteLines42To43(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
          presence.idle = Duration.zero;
          await readPresence(tester);
          await letPageSettle(tester);

          expect(backend.pageReads, [(ReviewPage.id, 'n2')]);
        },
        variant: onEachDesktop,
      );
    },
  );

  group(
    "Given the review docked beside its chat, Ruddr's window focused, the PC idle for 6 minutes,",
    () {
      late FakeBackend backend;
      late FakePresence presence;

      setUp(() {
        backend = ReviewPage.backend();
        presence = FakePresence();
      });

      Future<void> showReviewAway(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          frame: FakeFrame(),
          overrides: atThePc(presence),
        );
        await openReviewDocked(tester);
        presence.idle = sixMinutes;
        await readPresence(tester);
      }

      /// Its agent asks you to check its work since [since], as its row
      /// tells it.
      Future<void> askSince(WidgetTester tester, DateTime since) async {
        backend.agentPages = [
          for (final page in backend.agentPages)
            page.id == ReviewPage.id
                ? page.copyWith(
                    waitsOnYou: () => WorkWaits.ask,
                    waitsOnYouSince: () => since,
                  )
                : page,
        ];
        await letPageSettle(tester);
      }

      WorkWaits? reviewWaits() => backend.agentPages
          .firstWhere((page) => page.id == ReviewPage.id)
          .waitsOnYou;

      testWidgets('when its agent asks you to check its work since 14:10, '
          'then its ask still waits on you.', (tester) async {
        await showReviewAway(tester);

        await askSince(tester, DateTime(2026, 11, 6, 14, 10));

        expect(reviewWaits(), WorkWaits.ask);
      }, variant: onEachDesktop);

      testWidgets(
        'and its agent has asked you to check its work since 14:10 meanwhile, '
        'when you come back with a key, '
        "then by the PC's next read the server hears you opened it, and its ask waits no longer.",
        (tester) async {
          await showReviewAway(tester);
          await askSince(tester, DateTime(2026, 11, 6, 14, 10));

          await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
          presence.idle = Duration.zero;
          await readPresence(tester);
          await letPageSettle(tester);

          expect(reviewWaits(), isNull);
        },
        variant: onEachDesktop,
      );
    },
  );

  group(
    'Given the review docked beside its chat, its agent asking nothing of you, and you in your editor since, in another window,',
    () {
      late FakeBackend backend;
      late FakeFrame frame;

      setUp(() {
        backend = ReviewPage.backend();
        frame = FakeFrame();
      });

      Future<void> showReviewAndLeave(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          frame: frame,
          overrides: atThePc(FakePresence()),
        );
        await openReviewDocked(tester);
        frame.focused.value = false;
        await deliver(tester);
        await letPageSettle(tester);
      }

      testWidgets(
        "when you come back to Ruddr's window, "
        'then the server is told once more that you opened it, for its folders to be looked at (S736).',
        (tester) async {
          await showReviewAndLeave(tester);

          frame.focused.value = true;
          await deliver(tester);
          await letPageSettle(tester);

          expect(backend.openedReviews, [ReviewPage.id, ReviewPage.id]);
        },
        variant: onEachDesktop,
      );

      testWidgets('when you stay there, '
          'then the server is told nothing more.', (tester) async {
        await showReviewAndLeave(tester);

        await letPageSettle(tester);

        expect(backend.openedReviews, [ReviewPage.id]);
      }, variant: onEachDesktop);
    },
  );

  testWidgets(
    'Given the review open on the phone, its agent asking nothing of you, and another app in front since, '
    'when you come back to Ruddr, '
    'then the server is told once more that you opened it, for its folders to be looked at (S736).',
    (tester) async {
      final backend = ReviewPage.backend();
      await openReviewOnPhone(tester, backend);
      await moveAppTo(tester, AppLifecycleState.paused);
      await letPageSettle(tester);

      await moveAppTo(tester, AppLifecycleState.resumed);
      await letPageSettle(tester);

      expect(backend.openedReviews, [ReviewPage.id, ReviewPage.id]);
    },
  );

  group(
    "Given the review never looked at, docked beside its chat with the PC locked, Ruddr's window focused,",
    () {
      late FakeBackend backend;
      late FakePresence presence;

      setUp(() {
        backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(seenHead: null),
          ),
        );
        presence = FakePresence()..locked = true;
      });

      Future<void> openReviewLocked(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          frame: FakeFrame(),
          overrides: atThePc(presence),
        );
        await openReviewDocked(tester);
        await readPresence(tester);
      }

      testWidgets('when it shows, '
          'then the server hears nothing of your first look at its commits.', (
        tester,
      ) async {
        await openReviewLocked(tester);

        expect(backend.reviewsSeen, isEmpty);
      }, variant: onEachDesktop);

      testWidgets(
        'and it showed meanwhile, '
        'when the PC is unlocked, '
        "then by the PC's next read the server hears your first look at its commits.",
        (tester) async {
          await openReviewLocked(tester);

          presence.locked = false;
          await readPresence(tester);
          await letPageSettle(tester);

          expect(backend.reviewsSeen, [ReviewPage.id]);
        },
        variant: onEachDesktop,
      );
    },
  );

  group(
    "Given harbor's #3410 open in the PRs' place, its three comments seen, Ruddr's window focused,",
    () {
      late FakeBackend backend;
      late FakeFrame frame;
      late FakePresence presence;

      setUp(() {
        backend = backendWith([issueSeenTo(3, count: 3)]);
        frame = FakeFrame();
        presence = FakePresence();
      });

      Future<void> showIssue(WidgetTester tester) async {
        await startOnHarbor(
          tester,
          backend,
          frame: frame,
          overrides: atThePc(presence),
        );
        await clickBadge(tester, 3410);
        await clickInPlace(tester);
      }

      testWidgets('and another app in front, '
          'when a fourth comment lands, and then a fifth, '
          'then the server hears nothing of them seen, so they stay new.', (
        tester,
      ) async {
        await showIssue(tester);
        frame.focused.value = false;
        await deliver(tester);

        await issueComes(tester, backend, issueSeenTo(3, count: 4));
        await issueComes(tester, backend, issueSeenTo(3, count: 5));

        expect(backend.issuePlacesSent, isEmpty);
      }, variant: onEachDesktop);

      testWidgets('and the PC locked, '
          'when a fourth comment lands, and then a fifth, '
          'then the server hears nothing of them seen, so they stay new.', (
        tester,
      ) async {
        await showIssue(tester);
        presence.locked = true;
        await readPresence(tester);

        await issueComes(tester, backend, issueSeenTo(3, count: 4));
        await issueComes(tester, backend, issueSeenTo(3, count: 5));

        expect(backend.issuePlacesSent, isEmpty);
      }, variant: onEachDesktop);

      testWidgets('and a fourth comment landed while another app was in front, '
          "when Ruddr's window takes the focus, "
          'then the server hears the fourth seen.', (tester) async {
        await showIssue(tester);
        frame.focused.value = false;
        await deliver(tester);
        await issueComes(tester, backend, issueSeenTo(3, count: 4));

        frame.focused.value = true;
        await deliver(tester);
        await waitOutMotion(tester);

        expect(backend.issuePlacesSent, [
          (MadeUp.harbor.id, 3410, withComments(4).comments.last.id),
        ]);
      }, variant: onEachDesktop);

      testWidgets('and a fourth comment landed while the PC was locked, '
          'when you unlock it, '
          "then by the PC's next read the server hears the fourth seen.", (
        tester,
      ) async {
        await showIssue(tester);
        presence.locked = true;
        await readPresence(tester);
        await issueComes(tester, backend, issueSeenTo(3, count: 4));

        presence.locked = false;
        await readPresence(tester);

        expect(backend.issuePlacesSent, [
          (MadeUp.harbor.id, 3410, withComments(4).comments.last.id),
        ]);
      }, variant: onEachDesktop);
    },
  );

  group(
    "Given Sync v2's state open, the mouse at rest on Crash on an empty table, Ruddr's window focused,",
    () {
      late FakeBackend backend;
      late FakeFrame frame;
      late FakePresence presence;

      setUp(() {
        backend = StatePage.backend(
          chats: StatePage.alone,
          state: beforeBatchUploads,
        );
        frame = FakeFrame();
        presence = FakePresence();
      });

      Future<void> restInState(WidgetTester tester) async {
        await showStatePage(
          tester,
          backend,
          StatePage.syncV2.id,
          frame: frame,
          overrides: atThePc(presence),
        );
        await openState(tester);
        await restOn(tester, 'Crash on an empty table');
      }

      testWidgets('and another app in front, '
          'when Batch uploads comes in under the mouse and stands there a second, '
          'then the server hears nothing of it read.', (tester) async {
        await restInState(tester);
        frame.focused.value = false;
        await deliver(tester);

        await syncV2Comes(tester, backend, StatePage.coming);
        await tester.pump(StatePanel.restFor);

        expect(itemsRead(backend), isEmpty);
      }, variant: onEachDesktop);

      testWidgets('and the PC locked, '
          'when Batch uploads comes in under the mouse and stands there a second, '
          'then the server hears nothing of it read.', (tester) async {
        await restInState(tester);
        presence.locked = true;
        await readPresence(tester);

        await syncV2Comes(tester, backend, StatePage.coming);
        await tester.pump(StatePanel.restFor);

        expect(itemsRead(backend), isEmpty);
      }, variant: onEachDesktop);

      testWidgets('and Batch uploads just come in under the mouse, '
          'when another app comes in front before a second is out, '
          'then the server hears nothing of it read.', (tester) async {
        await restInState(tester);
        await syncV2Comes(tester, backend, StatePage.coming);

        frame.focused.value = false;
        await deliver(tester);
        await tester.pump(StatePanel.restFor);

        expect(itemsRead(backend), isEmpty);
      }, variant: onEachDesktop);

      testWidgets(
        'and Batch uploads come in under the mouse while another app was in front, '
        "when Ruddr's window takes the focus, the mouse at rest there a second more, "
        'then the server hears it read.',
        (tester) async {
          await restInState(tester);
          frame.focused.value = false;
          await deliver(tester);
          await syncV2Comes(tester, backend, StatePage.coming);
          await tester.pump(StatePanel.restFor);
          backend.statesRead.clear();

          frame.focused.value = true;
          await deliver(tester);
          await tester.pump(StatePanel.restFor);

          expect(itemsRead(backend), [StatePage.batches.id]);
        },
        variant: onEachDesktop,
      );

      testWidgets(
        'and Batch uploads come in under the mouse while the PC was locked, '
        'when you unlock it, the mouse at rest there a second more, '
        "then by the PC's next read the server hears it read.",
        (tester) async {
          await restInState(tester);
          presence.locked = true;
          await readPresence(tester);
          await syncV2Comes(tester, backend, StatePage.coming);
          await tester.pump(StatePanel.restFor);
          backend.statesRead.clear();

          presence.locked = false;
          await readPresence(tester);
          await tester.pump(StatePanel.restFor);

          expect(itemsRead(backend), [StatePage.batches.id]);
        },
        variant: onEachDesktop,
      );
    },
  );

  group("Given Search's chat open, Ruddr's window focused,", () {
    late FakeBackend backend;
    late FakeFrame frame;
    late FakePresence presence;

    setUp(() {
      backend = callsBackend();
      frame = FakeFrame();
      presence = FakePresence();
    });

    testWidgets(
      'when the PC has stood idle for 6 minutes, '
      "then the server hears Search's chat no longer shown, so what comes in it stays news.",
      (tester) async {
        await startOnSearch(
          tester,
          backend,
          frame: frame,
          notifications: FakeNotifications(),
          presence: presence,
        );

        presence.idle = sixMinutes;
        await readPresence(tester);

        expect(lastToldShown(backend, ChatState.search.id), isFalse);
      },
      variant: onEachDesktop,
    );

    testWidgets(
      'and the PC idle for 6 minutes, '
      'when you come back with a key, '
      "then by the PC's next read the server hears Search's chat shown again.",
      (tester) async {
        await startOnSearch(
          tester,
          backend,
          frame: frame,
          notifications: FakeNotifications(),
          presence: presence,
        );
        presence.idle = sixMinutes;
        await readPresence(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        presence.idle = Duration.zero;
        await readPresence(tester);

        expect(lastToldShown(backend, ChatState.search.id), isTrue);
      },
      variant: onEachDesktop,
    );
  });

  group(
    "Given Design pages' thread A context with no window open whole in its Threads, read, Ruddr's window focused, the PC idle for 6 minutes,",
    () {
      late FakeBackend backend;
      late FakePresence presence;

      setUp(() {
        backend = Threaded.backend();
        presence = FakePresence();
      });

      Future<void> showThreadAway(WidgetTester tester) async {
        await startThreaded(
          tester,
          backend,
          frame: FakeFrame(),
          overrides: atThePc(presence),
        );
        await tapThenSettle(tester, lineOf(Threaded.context));
        presence.idle = sixMinutes;
        await readPresence(tester);
      }

      testWidgets('when its agent replies in it, '
          'then the server hears nothing more read of it.', (tester) async {
        await showThreadAway(tester);

        await contextReplies(tester, backend);

        expect(backend.threadsRead, [Threaded.context.id]);
      }, variant: onEachDesktop);

      testWidgets("and its agent's reply in it come meanwhile, "
          'when you come back with a key, '
          "then by the PC's next read the server hears you read it again.", (
        tester,
      ) async {
        await showThreadAway(tester);
        await contextReplies(tester, backend);

        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        presence.idle = Duration.zero;
        await readPresence(tester);
        await settle(tester);

        expect(backend.threadsRead, [Threaded.context.id, Threaded.context.id]);
      }, variant: onEachDesktop);
    },
  );

  group(
    "Given Design pages' thread A context with no window given the whole panel, read, Ruddr's window focused, the PC idle for 6 minutes,",
    () {
      late FakeBackend backend;
      late FakePresence presence;

      setUp(() {
        backend = Threaded.backend();
        presence = FakePresence();
      });

      Future<void> showWholeAway(WidgetTester tester) async {
        await startThreaded(
          tester,
          backend,
          frame: FakeFrame(),
          overrides: atThePc(presence),
        );
        await tapThenSettle(tester, lineOf(Threaded.context));
        await tapThenSettle(tester, iconNamed('Open in the panel'));
        presence.idle = sixMinutes;
        await readPresence(tester);
      }

      testWidgets('when its agent replies in it, '
          'then the server hears nothing more read of it.', (tester) async {
        await showWholeAway(tester);

        await contextReplies(tester, backend);

        expect(backend.threadsRead, [Threaded.context.id]);
      }, variant: onEachDesktop);

      testWidgets("and its agent's reply in it come meanwhile, "
          'when you come back with a key, '
          "then by the PC's next read the server hears you read it again.", (
        tester,
      ) async {
        await showWholeAway(tester);
        await contextReplies(tester, backend);

        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        presence.idle = Duration.zero;
        await readPresence(tester);
        await settle(tester);

        expect(backend.threadsRead, [Threaded.context.id, Threaded.context.id]);
      }, variant: onEachDesktop);
    },
  );

  testWidgets(
    "Given Search open beside Design pages, whose decisions page has a reply you haven't seen, the PC idle for 6 minutes, "
    "when you come back holding the primary key over Design pages' row until its preview shows, "
    'then the server hears nothing of Design pages seen, its chat or its page.',
    (tester) async {
      final presence = FakePresence();
      final backend = PagesPage.backend()
        ..decisions = [
          for (final decision in DecisionsPage.decisions)
            if (decision.chat != ChatState.search.id) decision,
        ];
      final mouse = await searchOverDesignPages(
        tester,
        backend,
        FakePageWeb(),
        overrides: atThePc(presence),
      );
      presence.idle = sixMinutes;
      await readPresence(tester);
      backend
        ..agentPages = [PagesPage.page.copyWith(replyUnseen: true)]
        ..pagesSeen.clear()
        ..seens.clear();
      await letPageSettle(tester);

      await tester.sendKeyDownEvent(primaryKey);
      presence.idle = Duration.zero;
      await readPresence(tester);
      await previewOf(tester, mouse, PagesPage.chat.id);
      await tester.sendKeyUpEvent(primaryKey);

      expect(
        (
          page: backend.pagesSeen.join(', '),
          chat: lastToldShown(backend, PagesPage.chat.id),
        ),
        (page: '', chat: null),
      );
    },
    variant: onEachDesktop,
  );

  group('Given the decisions page open on the phone from its card,', () {
    late FakeBackend backend;

    setUp(() => backend = PagesPage.backend());

    Future<void> showOnPhone(WidgetTester tester) async {
      await startPhoneWithPage(tester, backend, FakePageWeb());
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      backend.pagesSeen.clear();
    }

    testWidgets('and the app under the notification shade, '
        'when its agent replies on the page, '
        'then the server hears nothing of the page seen.', (tester) async {
      await showOnPhone(tester);
      await moveAppTo(tester, AppLifecycleState.inactive);
      await deliver(tester);

      await pageReplies(tester, backend);

      expect(pageReplySeen(backend), isFalse);
    });

    testWidgets(
      "and its agent's reply come while the app was under the notification shade, "
      'when the shade goes back up, '
      "then the server hears the page's reply seen.",
      (tester) async {
        await showOnPhone(tester);
        await moveAppTo(tester, AppLifecycleState.inactive);
        await deliver(tester);
        await pageReplies(tester, backend);

        await moveAppTo(tester, AppLifecycleState.resumed);
        await letPageSettle(tester);

        expect(pageReplySeen(backend), isTrue);
      },
    );
  });

  group(
    "Given Design pages' thread A context with no window open on its own screen on the phone, read,",
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      Future<void> showOnItsScreen(WidgetTester tester) async {
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await tapThenSettle(tester, cardOf(Threaded.context));
        await tapThenSettle(tester, iconNamed('Open in the panel'));
      }

      testWidgets('and the app under the notification shade, '
          'when its agent replies in it, '
          'then the server hears nothing more read of it.', (tester) async {
        await showOnItsScreen(tester);
        await moveAppTo(tester, AppLifecycleState.inactive);
        await deliver(tester);

        await contextReplies(tester, backend);

        expect(backend.threadsRead, [Threaded.context.id]);
      });

      testWidgets(
        "and its agent's reply in it come while the app was under the notification shade, "
        'when the shade goes back up, '
        'then the server hears you read it again.',
        (tester) async {
          await showOnItsScreen(tester);
          await moveAppTo(tester, AppLifecycleState.inactive);
          await deliver(tester);
          await contextReplies(tester, backend);

          await moveAppTo(tester, AppLifecycleState.resumed);
          await deliver(tester);
          await settle(tester);

          expect(backend.threadsRead, [
            Threaded.context.id,
            Threaded.context.id,
          ]);
        },
      );
    },
  );

  group("Given P13's screen open on the phone, its v1 seen,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(seenVersion: 1),
        ),
      ),
    );

    testWidgets('and the app under the notification shade, '
        'when its agent replies, '
        'then the server hears nothing of it read.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await moveAppTo(tester, AppLifecycleState.inactive);
      await deliver(tester);

      backend.replyToDecision(PhoneDecisionPage.p13.id, 'Done on the phone.');
      await deliver(tester);
      await settle(tester);

      expect(backend.seen, isEmpty);
    });

    testWidgets(
      "and its agent's reply come while the app was under the notification shade, "
      'when the shade goes back up, '
      'then the server hears the reply read.',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await moveAppTo(tester, AppLifecycleState.inactive);
        await deliver(tester);
        backend.replyToDecision(PhoneDecisionPage.p13.id, 'Done on the phone.');
        await deliver(tester);
        await settle(tester);

        await moveAppTo(tester, AppLifecycleState.resumed);
        await deliver(tester);
        await settle(tester);

        expect(backend.seen, [(PhoneDecisionPage.p13.id, null)]);
      },
    );
  });
}
