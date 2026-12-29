import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/shell/goal_box.dart' show LoopAim, aimedWords;
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';
import '../support/shortcuts.dart';
import 'box_lists_test.dart' show typeOn;
import 'mention_picker_test.dart' show press;
import 'on_its_way_test.dart' show Unwritten, yoursIn;

// The box's ◎ (A368; goals.md, *The box's ◎ sets one*; design page 96,
// rules 1 and 2): it offers what the chat's agent has, its chip stands in
// its place, and Send types the agent's own `/goal` or `/loop`.

/// The words of each item the open menu lists, in order.
List<String> menuItems(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    item.label,
];

/// How opaque the chip of [label] is drawn now, as it fades in.
double chipOpacity(WidgetTester tester, String label) => tester
    .widget<FadeTransition>(
      find
          .ancestor(of: aimChip(label), matching: find.byType(FadeTransition))
          .first,
    )
    .opacity
    .value;

/// Opens Search on the desktop on [backend].
Future<void> openSearch(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await deliver(tester);
  await showChat(tester, ChatState.search.id);
}

/// Clicks [finder] with the mouse and lets what it opens come.
Future<void> click(WidgetTester tester, Finder finder) async {
  await tester.tap(finder, kind: PointerDeviceKind.mouse);
  await opens(tester);
}

/// Claude as a server would describe it with a goal it keeps, and no loop.
final goalsAlone = Agents([
  AgentDescriptor(
    kind: AgentKind.claude,
    name: 'Claude',
    program: 'Claude Code',
    mark: FakeAgents.claude.mark,
    can: {AgentCan.goals},
  ),
  FakeAgents.codex,
]);

void main() {
  group('Given Search at rest, whose agent, Claude, keeps goals and loops,', () {
    testWidgets("when the box's ◎ is clicked, "
        'then its menu offers Set a goal, '
        'then Run on a loop.', (tester) async {
      await openSearch(tester, searchWith(const []));

      await click(tester, goalButton);

      expect(menuItems(tester), ['Set a goal', 'Run on a loop']);
    });

    testWidgets("when Set a goal is picked from the box's ◎, "
        "then the chip Goal stands in the ◎'s place.", (tester) async {
      await openSearch(tester, searchWith(const []));

      await click(tester, goalButton);
      await click(tester, find.text('Set a goal'));

      expect(
        (aimChip('Goal').evaluate().length, goalButton.evaluate().length),
        (1, 0),
      );
    });

    testWidgets("when Set a goal is picked from the box's ◎, "
        'then the chip fades in, partly drawn halfway through its change, '
        'and whole once it settles.', (tester) async {
      await openSearch(tester, searchWith(const []));
      await click(tester, goalButton);

      await tester.tap(find.text('Set a goal'), kind: PointerDeviceKind.mouse);
      await tester.pump();
      await tester.pump(midMotion);
      final halfway = chipOpacity(tester, 'Goal');
      await settle(tester);
      final settled = chipOpacity(tester, 'Goal');

      expect([halfway > 0 && halfway < 1, settled], [true, 1.0]);
    });

    testWidgets("when Set a goal is picked from the box's ◎, "
        'and the words "Capture B in dark" are sent, '
        'then Claude is sent "/goal Capture B in dark".', (tester) async {
      final backend = searchWith(const []);
      await openSearch(tester, backend);

      await click(tester, goalButton);
      await click(tester, find.text('Set a goal'));
      await sendFromComposer(tester, 'Capture B in dark');
      await settle(tester);

      expect(backend.sent, [(ChatState.search.id, '/goal Capture B in dark')]);
    });

    testWidgets("when Set a goal is picked from the box's ◎, "
        'and the words "Capture B in dark" are sent, '
        'then the ◎ stands again in place of the chip.', (tester) async {
      await openSearch(tester, searchWith(const []));

      await click(tester, goalButton);
      await click(tester, find.text('Set a goal'));
      await sendFromComposer(tester, 'Capture B in dark');
      await settle(tester);

      expect(
        (goalButton.evaluate().length, aimChip('Goal').evaluate().length),
        (1, 0),
      );
    });

    testWidgets("when Run on a loop is picked from the box's ◎, "
        'then its menu lists every minute, every 5, 15 and 30 minutes, every hour, '
        'and When it sees fit.', (tester) async {
      await openSearch(tester, searchWith(const []));

      await click(tester, goalButton);
      await click(tester, find.text('Run on a loop'));

      expect(menuItems(tester), [
        'Every minute',
        'Every 5 minutes',
        'Every 15 minutes',
        'Every 30 minutes',
        'Every hour',
        'When it sees fit',
      ]);
    });

    testWidgets('when Run on a loop, '
        "then Every 5 minutes, is picked from the box's ◎, "
        'then the chip reads Every 5 minutes.', (tester) async {
      await openSearch(tester, searchWith(const []));

      await click(tester, goalButton);
      await click(tester, find.text('Run on a loop'));
      await click(tester, find.text('Every 5 minutes'));

      expect(aimChip('Every 5 minutes'), findsOne);
    });

    testWidgets('when Run on a loop, '
        "then Every 5 minutes, is picked from the box's ◎, "
        'and the words "Check the build" are sent, '
        'then Claude is sent "/loop 5m Check the build".', (tester) async {
      final backend = searchWith(const []);
      await openSearch(tester, backend);

      await click(tester, goalButton);
      await click(tester, find.text('Run on a loop'));
      await click(tester, find.text('Every 5 minutes'));
      await sendFromComposer(tester, 'Check the build');
      await settle(tester);

      expect(backend.sent, [(ChatState.search.id, '/loop 5m Check the build')]);
    });

    testWidgets('when Run on a loop, '
        "then Every hour, is picked from the box's ◎, "
        'and the words "Check the build" are sent, '
        'then Claude is sent "/loop 1h Check the build".', (tester) async {
      final backend = searchWith(const []);
      await openSearch(tester, backend);

      await click(tester, goalButton);
      await click(tester, find.text('Run on a loop'));
      await click(tester, find.text('Every hour'));
      await sendFromComposer(tester, 'Check the build');
      await settle(tester);

      expect(backend.sent, [(ChatState.search.id, '/loop 1h Check the build')]);
    });

    testWidgets('when Run on a loop, '
        "then When it sees fit, is picked from the box's ◎, "
        'and the words "Watch the deploy" are sent, '
        'then Claude is sent "/loop Watch the deploy", with no interval.', (
      tester,
    ) async {
      final backend = searchWith(const []);
      await openSearch(tester, backend);

      await click(tester, goalButton);
      await click(tester, find.text('Run on a loop'));
      await click(tester, find.text('When it sees fit'));
      await sendFromComposer(tester, 'Watch the deploy');
      await settle(tester);

      expect(backend.sent, [(ChatState.search.id, '/loop Watch the deploy')]);
    });

    testWidgets(
      "when Set a goal is picked from the box's ◎, its chip's ✕ clicked, "
      'and the words "Capture B in dark" sent, '
      'then Claude is sent "Capture B in dark" as a message.',
      (tester) async {
        final backend = searchWith(const []);
        await openSearch(tester, backend);

        await click(tester, goalButton);
        await click(tester, find.text('Set a goal'));
        await click(tester, backToMessage);
        await sendFromComposer(tester, 'Capture B in dark');
        await settle(tester);

        expect(backend.sent, [(ChatState.search.id, 'Capture B in dark')]);
      },
    );

    testWidgets("when a loop of Every 5 minutes is set from the box's ◎, "
        'and its chip clicked, '
        'then the menu lists its intervals again, Every 5 minutes checked.', (
      tester,
    ) async {
      await openSearch(tester, searchWith(const []));
      await click(tester, goalButton);
      await click(tester, find.text('Run on a loop'));
      await click(tester, find.text('Every 5 minutes'));

      await click(tester, find.text('Every 5 minutes'));

      expect(
        [
          for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
            if (item.chosen) item.label,
        ],
        ['Every 5 minutes'],
      );
    });
  });

  testWidgets(
    "Given Search at rest, whose agent, Claude, keeps goals and loops, and whose transcript writes nothing of what it's sent, "
    "when Set a goal is picked from the box's ◎ and the words \"Capture B in dark\" are sent, "
    'then they stand on their way as yours, the words alone, under "Goal" and their time.',
    (tester) async {
      await openSearch(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      await click(tester, goalButton);
      await click(tester, find.text('Set a goal'));
      await sendFromComposer(tester, 'Capture B in dark');
      await settle(tester);

      expect(
        [
          yoursIn(tester, ChatState.search.id).last,
          timeLineOf(tester, 'Capture B in dark'),
        ],
        [('Capture B in dark', false), matches(RegExp(r'^Goal · \d\d:\d\d$'))],
      );
    },
  );

  testWidgets(
    "Given Search at rest, whose agent, Claude, keeps goals and loops, and whose transcript writes nothing of what it's sent, "
    "when a loop of Every 5 minutes is set from the box's ◎ and the words \"Check the nightly build\" are sent, "
    'then they stand on their way as yours, the words alone, under "Every 5 minutes" and their time.',
    (tester) async {
      await openSearch(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      await click(tester, goalButton);
      await click(tester, find.text('Run on a loop'));
      await click(tester, find.text('Every 5 minutes'));
      await sendFromComposer(tester, 'Check the nightly build');
      await settle(tester);

      expect(
        [
          yoursIn(tester, ChatState.search.id).last,
          timeLineOf(tester, 'Check the nightly build'),
        ],
        [
          ('Check the nightly build', false),
          matches(RegExp(r'^Every 5 minutes · \d\d:\d\d$')),
        ],
      );
    },
  );

  testWidgets(
    "Given Search at rest, whose agent, Claude, keeps goals and loops, "
    "when Set a goal is picked from the box's ◎ and the words \"Capture B in dark\" are sent, and Claude writes them back as the goal set, "
    'then the thread holds them once, as yours that went in, in the place of the ones on their way.',
    (tester) async {
      await openSearch(tester, searchWith(const []));

      await click(tester, goalButton);
      await click(tester, find.text('Set a goal'));
      await sendFromComposer(tester, 'Capture B in dark');
      await settle(tester);

      expect(
        [
          for (final (words, notSent) in yoursIn(tester, ChatState.search.id))
            if (words == 'Capture B in dark') (words, notSent),
        ],
        [('Capture B in dark', null)],
      );
    },
  );

  testWidgets(
    "Given Ruddr's coordinator, whose agent, Claude, keeps goals and lists the skill test, "
    r"when Set a goal is picked from its box's ◎, the test chip picked in Use $te, to pin written after it, and the words sent, "
    r'then Claude is sent /goal Use $test to pin, the test chip where $test stands in them.',
    (tester) async {
      final backend = ShortcutsPage.backend();
      await showCoordinator(tester, backend);
      await click(tester, goalButton);
      await click(tester, find.text('Set a goal'));
      await typeInComposer(tester, r'Use $te');
      await press(tester, LogicalKeyboardKey.enter);
      await typeOn(tester, 'to pin');

      await ctrlEnter(tester);
      await settle(tester);

      expect(
        [backend.sent.last.$2, ...backend.chipsSent.last.$2],
        [
          r'/goal Use $test to pin',
          const MessageChip(
            kind: ChipKind.skill,
            start: 10,
            end: 15,
            value: 'test',
          ),
        ],
      );
    },
  );

  test(
    r'Given the words "  Use $test to pin", two spaces before them, the test chip at 6 to 11, '
    'when they are aimed as a loop every 5 minutes, '
    r'then they read /loop 5m Use $test to pin, the test chip at 13 to 18, where $test stands.',
    () {
      final aimed = aimedWords(
        const LoopAim(300),
        r'  Use $test to pin',
        const [
          MessageChip(kind: ChipKind.skill, start: 6, end: 11, value: 'test'),
        ],
      );

      expect(
        [aimed.text, ...aimed.chips],
        [
          r'/loop 5m Use $test to pin',
          const MessageChip(
            kind: ChipKind.skill,
            start: 13,
            end: 18,
            value: 'test',
          ),
        ],
      );
    },
  );

  testWidgets(
    'Given Search at rest, whose agent is Codex, which keeps neither a goal nor a loop on this account, '
    'when Search opens, '
    'then its box shows no ◎.',
    (tester) async {
      await openSearch(
        tester,
        searchWith(
          const [],
          chats: [
            for (final chat in ChatState.atRest)
              chat.id == ChatState.search.id ? searchOnCodex : chat,
          ],
        ),
      );

      expect(goalButton, findsNothing);
    },
  );

  testWidgets(
    'Given Search open at rest, whose agent is Codex, which keeps no goal on this account, '
    'when its account lists its models anew and Codex keeps one, '
    'then its box shows its ◎.',
    (tester) async {
      final backend = searchWith(
        const [],
        chats: [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.search.id ? searchOnCodex : chat,
        ],
      );
      await openSearch(tester, backend);

      backend.describe(codexKeepingGoals);
      await settle(tester);

      expect(goalButton, findsOneWidget);
    },
  );

  testWidgets(
    'Given Search open at rest, whose agent is Codex, which keeps a goal on this account, '
    'when its account lists its models anew and Codex keeps none, '
    "then its box's ◎ goes.",
    (tester) async {
      final backend = searchWith(
        const [],
        chats: [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.search.id ? searchOnCodex : chat,
        ],
      )..describe(codexKeepingGoals);
      await openSearch(tester, backend);

      backend.describe(FakeAgents.all);
      await settle(tester);

      expect(goalButton, findsNothing);
    },
  );

  testWidgets(
    'Given Search at rest on Second, whose agent is Codex, which keeps a goal on Second and none on Main, '
    'when Search opens, '
    'then its box shows its ◎.',
    (tester) async {
      await openSearch(
        tester,
        searchWith(
          const [],
          chats: [
            for (final chat in ChatState.atRest)
              chat.id == ChatState.search.id
                  ? searchOnCodex.copyWith(subscription: 'Second')
                  : chat,
          ],
        )..describe(codexKeepingGoalsOn(const {'Second'})),
      );

      expect(goalButton, findsOneWidget);
    },
  );

  testWidgets(
    'Given Search open at rest on Main, whose agent is Codex, which keeps a goal on Main and none on Second, '
    'when Search moves to Second, '
    "then its box's ◎ goes.",
    (tester) async {
      List<Chat> on(String account) => [
        for (final chat in ChatState.atRest)
          chat.id == ChatState.search.id
              ? searchOnCodex.copyWith(subscription: account)
              : chat,
      ];
      final backend = searchWith(const [], chats: on('Main'))
        ..describe(codexKeepingGoalsOn(const {'Main'}));
      await openSearch(tester, backend);

      backend.chats = on('Second');
      await settle(tester);

      expect(goalButton, findsNothing);
    },
  );

  testWidgets('Given Search at rest, whose agent keeps a goal and no loop, '
      "when the box's ◎ is clicked, "
      'then its menu offers Set a goal alone.', (tester) async {
    await openSearch(
      tester,
      FakeBackend(
        chats: ChatState.atRest,
        projects: Projects.all,
        described: goalsAlone,
      ),
    );

    await click(tester, goalButton);

    expect(menuItems(tester), ['Set a goal']);
  });

  testWidgets(
    'Given Search at rest on the phone, whose agent, Claude, keeps goals and loops, '
    "when the box's ◎ is tapped, "
    'then its sheet offers Set a goal, then Run on a loop.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: searchWith(const []));
      await deliver(tester);
      await showChat(tester, ChatState.search.id);

      await tester.tap(goalButton);
      await opens(tester);

      expect(menuItems(tester), ['Set a goal', 'Run on a loop']);
    },
  );

  testWidgets('Given Search at rest on the phone, '
      "when Set a goal is picked from the box's ◎, and the words \"Capture B in dark\" are sent, "
      'then Claude is sent "/goal Capture B in dark".', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = searchWith(const []);
    await pumpApp(tester, backend: backend);
    await deliver(tester);
    await showChat(tester, ChatState.search.id);

    await tester.tap(goalButton);
    await opens(tester);
    await tester.tap(find.text('Set a goal'));
    await opens(tester);
    await sendFromComposer(tester, 'Capture B in dark');
    await settle(tester);

    expect(backend.sent, [(ChatState.search.id, '/goal Capture B in dark')]);
  });
}
