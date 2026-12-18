import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart'
    show Subscription, UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart' show InfoLineRow;
import 'package:ruddr_flutter/src/shell/live_line.dart' show LiveLine;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/limits_fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/picker_fixtures.dart';
import '../phone/agent_sheet_test.dart' show openSheet;
import '../phone/compaction_test.dart' show openOnPhone;
import 'agent_card_test.dart' show openCard;
import 'limit_wait_test.dart' show heldBy, inPanel, withChat;
import 'subscription_switch_test.dart' show onLine, rowLine;
import 'team_test.dart' show withMember;
import '../support/keys.dart' show findTip;

// A chat's subscription on its agent's card (S221, A166; the limits page's
// `#pin`; subscriptions.md, *Pin a subscription*): a fourth row, with two
// subscriptions or more, marks where it runs; a pick moves it at its next
// rest, saying first that its first turn there rereads its context; one
// with no week left takes no pick; the pin holds it where it runs through
// every limit, and its lines say who pinned or picked, and when. A limit's
// wait stays in the thread as its line, and Interrupted's head for a wait
// to move names where the week ran out. The page's lines were drawn at
// 11:12 on Friday, 27 November 2026.

/// Starts the app at the page's time on [backend], and opens [chat].
Future<void> openOn(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) async {
  await pumpApp(tester, backend: backend, clock: drawingClock(LimitsPin.now));
  await showChat(tester, chat);
}

/// The open card's Subscription row.
final subscriptionRow = find.byType(SubscriptionRow);

/// The tabs of the open card's Subscription row.
Tabs<String?> subscriptionTabs(WidgetTester tester) =>
    tester.widget<Tabs<String?>>(
      find.descendant(
        of: subscriptionRow,
        matching: find.byType(Tabs<String?>),
      ),
    );

/// The tab of the open card's Subscription row that reads [name].
Finder subscriptionTab(String name) =>
    find.descendant(of: subscriptionRow, matching: find.text(name));

/// The pin of the open card's Subscription row.
Finder get pinButton => find.descendant(
  of: subscriptionRow,
  matching: find.byType(IconButtonGhost),
);

/// Whether the open card's pin is on.
bool pinOn(WidgetTester tester) => tester.widget<IconButtonGhost>(pinButton).on;

/// What the open card's foot says.
String footOf(WidgetTester tester) =>
    tester.widget<RunsOnFoot>(find.byType(RunsOnFoot)).text.toPlainText();

/// Clicks [finder] in the open card, and lets the server's answer and its
/// row come.
Future<void> clickInCard(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// Each line of the open chat's thread, from its top down: its words, and
/// what follows them.
List<(String, String?)> threadLines(WidgetTester tester) {
  final lines = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(InfoLineRow),
  );
  final placed = [
    for (final element in lines.evaluate())
      (
        tester
            .getTopLeft(find.byElementPredicate((each) => each == element))
            .dy,
        element.widget as InfoLineRow,
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, line) in placed) (line.what, line.detail?.text)];
}

/// A usage limit holding a chat on Second, which ran out of [window], for
/// Second's [waitsWindow], until [until].
Interruption heldOnSecond({
  required UsageWindowKind window,
  required UsageWindowKind waitsWindow,
  required DateTime until,
}) => Interruption(
  cause: InterruptionCause.usageLimit,
  since: DateTime(2026, 11, 27, 10, 40),
  nextTryAt: until.add(const Duration(minutes: 5)),
  window: window,
  waitsFor: LimitWait.itsReset,
  waitsOn: 'Second',
  waitsUntil: until,
  waitsWindow: waitsWindow,
);

void main() {
  group(
    'Given Design pages on Second, Main with no week left until Mon 11:00 and Second with room, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = LimitsPin.backend(
          LimitsPin.designPagesOn('Second'),
          subscriptions: [LimitsPin.mainOut, LimitsPin.second],
        ),
      );

      testWidgets('when its card opens, '
          'then its Subscription row lists Main and Second, Second marked.', (
        tester,
      ) async {
        await openOn(tester, backend, PickerPage.designPages.id);

        await openCard(tester);

        expect(subscriptionTabs(tester).values, ['Main', 'Second']);
        expect(subscriptionTabs(tester).chosen, 'Second');
      });

      testWidgets(
        'when its card opens, '
        'then its foot says it runs on Second, and Main has no week left until Mon 11:00.',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);

          await openCard(tester);

          expect(
            footOf(tester),
            'It runs on Second. Main has no week left until Mon 11:00.',
          );
        },
      );

      testWidgets('when its card opens, '
          "then Main's tab says it has no week left, and resets Mon 11:00.", (
        tester,
      ) async {
        await openOn(tester, backend, PickerPage.designPages.id);

        await openCard(tester);

        expect(
          find.descendant(
            of: subscriptionRow,
            matching: findTip('No week left · resets Mon 11:00'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Main is clicked on its card, '
          'then no move is asked, and Second stays marked.', (tester) async {
        await openOn(tester, backend, PickerPage.designPages.id);
        await openCard(tester);

        await clickInCard(tester, subscriptionTab('Main'));

        expect(backend.subscriptionPicks, isEmpty);
        expect(subscriptionTabs(tester).chosen, 'Second');
      });
    },
  );

  testWidgets(
    'Given Design pages on Main, Second out of its 5 hours until 13:00 with its week left, on the desktop, '
    'when Second is clicked on its card, '
    'then a move to Second is asked.',
    (tester) async {
      final backend = LimitsPin.backend(
        LimitsPin.designPagesOn('Main'),
        subscriptions: [
          LimitsPin.main,
          Subscription(
            vendor: AgentKind.claude,
            name: 'Second',
            id: 2,
            outUntil: DateTime(2026, 11, 27, 13),
          ),
        ],
      );
      await openOn(tester, backend, PickerPage.designPages.id);
      await openCard(tester);

      await clickInCard(tester, subscriptionTab('Second'));

      expect(backend.subscriptionPicks, [
        (PickerPage.designPages.id, 'Second'),
      ]);
    },
  );

  testWidgets(
    'Given Design pages pinned to Second, Main with no week left until Mon 11:00, on the phone, '
    "when the app bar's avatar is tapped, "
    'then its sheet says it is pinned to Second, and Main has no week left until Mon 11:00.',
    (tester) async {
      await openOnPhone(
        tester,
        LimitsPin.backend(
          LimitsPin.designPagesOn(
            'Second',
          ).copyWith(pinnedAt: DateTime(2026, 11, 27, 11, 10)),
          subscriptions: [LimitsPin.mainOut, LimitsPin.second],
        ),
        now: LimitsPin.now,
        row: 'Design pages · kestrel',
      );

      await openSheet(tester);

      expect(
        footOf(tester),
        "Pinned to Second: each of Second's limits waits for its reset. "
        'Main has no week left until Mon 11:00.',
      );
    },
  );

  testWidgets(
    'Given Design pages paused, pinned to Main, Main with no week left until Mon 11:00 and Second with room, on the phone, '
    'when Second is tapped on its sheet, '
    'then its sheet says it moves to Second at its resume, rereading its context once, and Main has no week left until Mon 11:00.',
    (tester) async {
      await openOnPhone(
        tester,
        LimitsPin.backend(
          LimitsPin.designPagesOn('Main').copyWith(
            pausedAt: DateTime(2026, 11, 27, 10),
            pinnedAt: DateTime(2026, 11, 27, 9),
          ),
          subscriptions: [LimitsPin.mainOut, LimitsPin.second],
        ),
        now: LimitsPin.now,
        row: 'Design pages · kestrel',
      );
      await openSheet(tester);

      await clickInCard(tester, subscriptionTab('Second'));

      expect(
        footOf(tester),
        'It moves to Second at its resume, and its first turn there rereads '
        'its context once. Main has no week left until Mon 11:00.',
      );
    },
  );

  testWidgets(
    'Given Design pages on Main, the only subscription, its card open on the desktop, '
    'when Second is added, '
    'then its Subscription row opens in place, from none of its height to all of it.',
    (tester) async {
      final backend = LimitsPin.backend(
        LimitsPin.designPagesOn('Main'),
        subscriptions: [LimitsPin.main],
      );
      await openOn(tester, backend, PickerPage.designPages.id);
      await openCard(tester);

      backend.machine = backend.machine.copyWith(
        subscriptions: [LimitsPin.main, LimitsPin.second],
      );
      await tester.pump();
      final drawn = await eachFrame(
        tester,
        motionLimit,
        () => drawnShareOf(tester, subscriptionRow),
      );

      expect(
        (
          drawn.first < 1 / 2,
          drawn.any((share) => share > 0 && share < 1),
          drawn.last,
        ),
        (true, true, 1.0),
      );
    },
  );

  testWidgets(
    'Given Design pages on a turn as its machine tells it while hc says it is done, on Second, Main picked for it at its next rest, '
    'when its chat opens, '
    'then its live line stands, saying nothing of switching session.',
    (tester) async {
      final backend = LimitsPin.backend(
        LimitsPin.designPagesOn('Second').copyWith(
          subscriptionPick: 'Main',
          state: AgentState.idle,
          word: 'done',
          machineAtWork: true,
        ),
        subscriptions: [LimitsPin.main, LimitsPin.second],
      );

      await openOn(tester, backend, PickerPage.designPages.id);

      expect(
        [
          find.byType(LiveLine),
          onLine('Switching session to Main subscription…'),
          rowLine('Switching session to Main subscription…'),
        ].map((finder) => finder.evaluate().length),
        [1, 0, 0],
      );
    },
  );

  group(
    'Given Design pages at work on Second, Main and Second with room, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = LimitsPin.backend(
          PickerPage.working.copyWith(subscription: 'Second'),
          subscriptions: [LimitsPin.main, LimitsPin.second],
        ),
      );

      testWidgets(
        'when Main is clicked on its card, '
        'then its foot says it moves to Main at its next rest, and its first turn there rereads its context once.',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);
          await openCard(tester);

          await clickInCard(tester, subscriptionTab('Main'));

          expect(
            footOf(tester),
            'It moves to Main at its next rest, and its first turn there '
            'rereads its context once.',
          );
        },
      );

      testWidgets('when Main is clicked on its card, '
          'then its card marks Main.', (tester) async {
        await openOn(tester, backend, PickerPage.designPages.id);
        await openCard(tester);

        await clickInCard(tester, subscriptionTab('Main'));

        expect(subscriptionTabs(tester).chosen, 'Main');
      });

      testWidgets(
        'when Main is clicked on its card, '
        'then its thread says it moves to Main subscription at its next rest, by you at 11:12.',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);
          await openCard(tester);

          await clickInCard(tester, subscriptionTab('Main'));

          expect(
            threadLines(tester),
            contains((
              'Moves to Main subscription at its next rest',
              '· by you, 11:12',
            )),
          );
        },
      );
    },
  );

  group(
    'Given Design pages at work on Second, Opus · max, Main picked for it at its next rest, Main and Second with room, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = LimitsPin.backend(
          PickerPage.working.copyWith(
            subscription: 'Second',
            subscriptionPick: 'Main',
          ),
          subscriptions: [LimitsPin.main, LimitsPin.second],
        ),
      );

      /// Ends Design pages' turn, as the server does: its agent at rest,
      /// and its relaunch there moving it to Main.
      void restsAndMoves() {
        backend.chats = [
          for (final chat in backend.chats)
            chat.id == PickerPage.designPages.id
                ? chat.copyWith(state: AgentState.idle, word: 'idle')
                : chat,
        ];
        backend.applySubscriptionPick(PickerPage.designPages.id);
      }

      testWidgets(
        'when its turn ends and it moves there, '
        'then its card marks Main, with no move waiting, its foot saying when a pick counts (other-agents/p9 C).',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);

          restsAndMoves();
          await deliver(tester);
          await openCard(tester);

          expect(subscriptionTabs(tester).chosen, 'Main');
          expect(
            footOf(tester),
            'From its next turn, and becomes your Claude default. '
            'Other chats keep theirs.',
          );
        },
      );

      testWidgets(
        'when its turn ends and it moves there, '
        'then its thread says it switched session to Main subscription, on Opus, max.',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);

          restsAndMoves();
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            threadLines(tester),
            contains(('Switched session to Main subscription', '· Opus, max')),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages at rest on Second, Main picked for it, its relaunch there under way, '
    'when its chat opens, '
    'then its live line and its row say it switches session to Main subscription.',
    (tester) async {
      final backend = LimitsPin.backend(
        LimitsPin.designPagesOn('Second').copyWith(subscriptionPick: 'Main'),
        subscriptions: [LimitsPin.main, LimitsPin.second],
      );

      await openOn(tester, backend, PickerPage.designPages.id);

      expect(
        [
          onLine('Switching session to Main subscription…'),
          rowLine('Switching session to Main subscription…'),
        ].map((finder) => finder.evaluate().length),
        [1, 1],
      );
    },
  );

  group(
    'Given Design pages on Second, unpinned, Main and Second with room, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = LimitsPin.backend(
          LimitsPin.designPagesOn('Second'),
          subscriptions: [LimitsPin.main, LimitsPin.second],
        ),
      );

      testWidgets(
        'when its pin is clicked on its card, '
        "then its pin is on, and its foot says each of Second's limits waits for its reset.",
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);
          await openCard(tester);

          await clickInCard(tester, pinButton);

          expect(pinOn(tester), isTrue);
          expect(
            footOf(tester),
            "Pinned to Second: each of Second's limits waits for its reset.",
          );
        },
      );

      testWidgets(
        'when its pin is clicked on its card, '
        'then its thread says it was pinned to Second subscription, by you at 11:12.',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);
          await openCard(tester);

          await clickInCard(tester, pinButton);

          expect(
            threadLines(tester),
            contains(('Pinned to Second subscription', '· by you, 11:12')),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages on Second, unpinned, Main and Second with room, on the desktop, '
    "when its pin is clicked on its card and a usage limit holds it afterwards for Second's 5 hours until 16:00, "
    "then its pin stays on, and its row says it waits for Second's 5 hours.",
    (tester) async {
      final backend = LimitsPin.backend(
        LimitsPin.designPagesOn('Second'),
        subscriptions: [LimitsPin.main, LimitsPin.second],
      );
      await openOn(tester, backend, PickerPage.designPages.id);
      await openCard(tester);

      await clickInCard(tester, pinButton);
      backend.endsShort(
        PickerPage.designPages.id,
        heldOnSecond(
          window: UsageWindowKind.fiveHours,
          waitsWindow: UsageWindowKind.fiveHours,
          until: DateTime(2026, 11, 27, 16),
        ),
      );
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(
        (
          pinOn(tester),
          rowLine("Waits for Second's 5 hours").evaluate().length,
        ),
        (true, 1),
      );
    },
  );

  group(
    'Given Design pages pinned to Second at 11:10, Main and Second with room, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = LimitsPin.backend(
          LimitsPin.designPagesOn(
            'Second',
          ).copyWith(pinnedAt: DateTime(2026, 11, 27, 11, 10)),
          subscriptions: [LimitsPin.main, LimitsPin.second],
        ),
      );

      testWidgets(
        'when its pin is clicked on its card, '
        'then its pin is off, and its foot says when a pick counts (other-agents/p9 C).',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);
          await openCard(tester);

          await clickInCard(tester, pinButton);

          expect(pinOn(tester), isFalse);
          expect(
            footOf(tester),
            'From its next turn, and becomes your Claude default. '
            'Other chats keep theirs.',
          );
        },
      );

      testWidgets(
        'when its pin is clicked on its card, '
        'then its thread says it was unpinned from Second subscription, by you at 11:12.',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);
          await openCard(tester);

          await clickInCard(tester, pinButton);

          expect(
            threadLines(tester),
            contains(('Unpinned from Second subscription', '· by you, 11:12')),
          );
        },
      );
    },
  );

  group(
    "Given Design pages pinned to Second, a usage limit holding it there for Second's week, which ran out with its 5 hours, until Mon 11:00, hc's word for it error,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = LimitsPin.backend(
          heldBy(
            LimitsPin.designPagesOn(
              'Second',
            ).copyWith(pinnedAt: DateTime(2026, 11, 27, 9)),
            heldOnSecond(
              window: UsageWindowKind.fiveHours,
              waitsWindow: UsageWindowKind.week,
              until: LimitsPin.mainBack,
            ),
            word: 'error',
          ),
          subscriptions: [LimitsPin.main, LimitsPin.second],
        ),
      );

      testWidgets('when its pin is clicked on its card, '
          'then the server is asked to unpin it, and its pin is off.', (
        tester,
      ) async {
        await openOn(tester, backend, PickerPage.designPages.id);
        await openCard(tester);

        await clickInCard(tester, pinButton);

        expect(
          [backend.pins, pinOn(tester)],
          [
            [(PickerPage.designPages.id, false)],
            false,
          ],
        );
      });

      testWidgets('when its chat opens, '
          "then its row says it waits for Second's week, going on Mon 11:00.", (
        tester,
      ) async {
        await openOn(tester, backend, PickerPage.designPages.id);

        expect(
          [
            rowLine("Waits for Second's week"),
            rowLine('goes on Mon 11:00'),
          ].map((finder) => finder.evaluate().length),
          [1, 1],
        );
      });

      testWidgets(
        'when its card opens, '
        "then its pin is on, and its foot says each of Second's limits waits for its reset.",
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);

          await openCard(tester);

          expect(pinOn(tester), isTrue);
          expect(
            footOf(tester),
            "Pinned to Second: each of Second's limits waits for its reset.",
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages pinned to Second, a usage limit holding it there for Second's 5 hours until 16:00, "
    'when its chat opens, '
    "then its row says it waits for Second's 5 hours, going on 16:00.",
    (tester) async {
      final backend = LimitsPin.backend(
        heldBy(
          LimitsPin.designPagesOn(
            'Second',
          ).copyWith(pinnedAt: DateTime(2026, 11, 27, 9)),
          heldOnSecond(
            window: UsageWindowKind.fiveHours,
            waitsWindow: UsageWindowKind.fiveHours,
            until: DateTime(2026, 11, 27, 16),
          ),
          word: 'error',
        ),
        subscriptions: [LimitsPin.main, LimitsPin.second],
      );

      await openOn(tester, backend, PickerPage.designPages.id);

      expect(
        [
          rowLine("Waits for Second's 5 hours"),
          rowLine('goes on 16:00'),
        ].map((finder) => finder.evaluate().length),
        [1, 1],
      );
    },
  );

  testWidgets(
    "Given Design pages on Main, held to move to Second as its 5 hours reset at 11:00, its thread: Main's week ran out at 06:07, then its wait for Second's 5 hours to move there, "
    'when it switches to Second at 11:00, its switch coming as it goes on, '
    "then its wait's line stands between the limit's and the switch's, saying it waits for Second's 5 hours to move there, going on at 11:00.",
    (tester) async {
      final backend = LimitsPin.backend(
        heldBy(
          LimitsPin.designPagesOn('Main'),
          Interruption(
            cause: InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 6, 7),
            nextTryAt: DateTime(2026, 11, 27, 11, 5),
            window: UsageWindowKind.week,
            waitsFor: LimitWait.moveAt,
            waitsOn: 'Second',
            waitsUntil: DateTime(2026, 11, 27, 11),
            waitsWindow: UsageWindowKind.fiveHours,
          ),
          word: 'error',
        ),
        subscriptions: [LimitsPin.mainOut, LimitsPin.second],
        thread: [
          ...PickerPage.thread,
          SubscriptionChange(
            id: 'limit:1',
            at: DateTime(2026, 11, 27, 6, 7),
            ranOut: true,
            subscription: 'Main',
            window: UsageWindowKind.week,
            resetsAt: LimitsPin.mainBack,
          ),
          SubscriptionChange(
            id: 'switch:2',
            at: DateTime(2026, 11, 27, 6, 7),
            ranOut: false,
            subscription: 'Second',
            window: UsageWindowKind.fiveHours,
            waitsFor: LimitWait.moveAt,
            goesOnAt: DateTime(2026, 11, 27, 11),
          ),
        ],
      );
      await openOn(tester, backend, PickerPage.designPages.id);

      backend.write(PickerPage.designPages.id, [
        SubscriptionChange(
          id: 'switch:3',
          at: DateTime(2026, 11, 27, 11),
          ranOut: false,
          subscription: 'Second',
          runsOn: const RunsOn('Opus', 'max'),
        ),
      ]);
      backend.chats = withChat(
        backend.chats,
        LimitsPin.designPagesOn('Second').copyWith(interruption: null),
      );
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(threadLines(tester), [
        (
          "Claude's usage limit ran out on Main",
          '· its week · resets Mon 11:00',
        ),
        ("Waits for Second's 5 hours to move there", '· goes on at 11:00'),
        ('Switched session to Second subscription', '· Opus, max'),
      ]);
    },
  );

  testWidgets(
    "Given Search and Design pages on Main, whose week ran out, each held to move to Second as its 5 hours reset at 16:00, "
    "when the bar's count is clicked, "
    "then Interrupted's head says Claude's week ran out on Main.",
    (tester) async {
      Interruption movesToSecond() => Interruption(
        cause: InterruptionCause.usageLimit,
        since: DateTime(2026, 11, 6, 14, 20),
        nextTryAt: DateTime(2026, 11, 6, 16, 5),
        window: UsageWindowKind.week,
        waitsFor: LimitWait.moveAt,
        waitsOn: 'Second',
        waitsUntil: DateTime(2026, 11, 6, 16),
        waitsWindow: UsageWindowKind.fiveHours,
      );
      setDesktopDrawingSize(tester);
      final backend = FakeBackend(
        chats: withChat(
          withChat(
            ChatState.atRest,
            heldBy(
              ChatState.search.copyWith(subscription: 'Main'),
              movesToSecond(),
              word: 'error',
            ),
          ),
          heldBy(
            ChatState.designPages.copyWith(subscription: 'Main'),
            movesToSecond(),
            word: 'error',
          ),
        ),
        projects: Projects.all,
      );
      await pumpApp(tester, backend: backend);
      await deliver(tester);

      await tester.tap(
        barSays('2 interrupted · next try 16:00'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);

      expect(inPanel("Claude's week ran out on Main"), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's prototyper at rest on Second, on Opus · max, Main and Second with room, "
    "when its chat opens and its pin is clicked on its card, "
    'then the server is asked to pin the prototyper where it runs.',
    (tester) async {
      final prototyper = TeamState.prototyper.copyWith(
        state: AgentState.idle,
        word: 'idle',
        runsOn: const RunsOn('Opus', 'max'),
        subscription: 'Second',
      );
      final backend = FakeBackend(
        chats: withMember(TeamState.atRest, prototyper),
        projects: Projects.all,
        machine: LimitsPin.backend(
          prototyper,
          subscriptions: [LimitsPin.main, LimitsPin.second],
        ).machine,
        clock: drawingClock(LimitsPin.now),
      );
      await openOn(tester, backend, prototyper.id);
      await openCard(tester);

      await clickInCard(tester, pinButton);

      expect(backend.pins, [(prototyper.id, true)]);
    },
  );

  testWidgets('Given Design pages on Main, the only subscription, '
      'when its card opens, '
      'then it shows no Subscription row.', (tester) async {
    final backend = LimitsPin.backend(
      LimitsPin.designPagesOn('Main'),
      subscriptions: [LimitsPin.main],
    );
    await openOn(tester, backend, PickerPage.designPages.id);

    await openCard(tester);

    expect(subscriptionRow, findsNothing);
  });

  testWidgets(
    'Given Design pages on Codex, which takes no subscription, Main and Second listed for Claude, '
    'when its card opens, '
    'then it shows no Subscription row.',
    (tester) async {
      final codex = Chat(
        id: PickerPage.designPages.id,
        name: PickerPage.designPages.name,
        project: PickerPage.designPages.project,
        projectId: PickerPage.designPages.projectId,
        palette: PickerPage.designPages.palette,
        folder: PickerPage.designPages.folder,
        agentId: 't3',
        word: 'idle',
        kind: AgentKind.codex,
        runsOn: const RunsOn('terra', 'high'),
        seed: 'aa53',
      );
      final backend = LimitsPin.backend(
        codex,
        subscriptions: [LimitsPin.main, LimitsPin.second],
      );
      await openOn(tester, backend, PickerPage.designPages.id);

      await openCard(tester);

      expect(subscriptionRow, findsNothing);
    },
  );
}
