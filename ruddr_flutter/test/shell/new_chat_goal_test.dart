import 'package:clock/clock.dart' show Clock;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/goal_box.dart' show boxAimsProvider;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart' show rightClick;
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/motion.dart';
import '../support/pause_all.dart' show opens;
import '../support/phone.dart';
import 'agent_card_test.dart' show chooseAgent;
import 'goal_box_test.dart' show click, menuItems;
import 'new_chat_draft_test.dart'
    show draftRow, reopenDraft, showChatIn, startOnSearch;
import 'new_chat_runs_on_test.dart' show openNewChat;

// A new chat's box has its ◎ before its first message (A375; goals.md,
// *The box's ◎ sets one*, goals/p1 A): for the agent its first message
// starts, which takes the goal or the loop it sets as that message, as a
// chat's agent takes it from its box, and once it has started its strip
// and its thread's first line come as a running chat's do.

/// Every chat at rest, each agent as the server describes Claude, Codex
/// and Grok, on the window's clock, the drawing's day; each new agent
/// takes what its first message's `/goal` or `/loop` sets, as Claude and
/// Grok did in A375's probe, and the server reads it so (mechanics): a goal
/// Claude holds unchecked, taking Clear, and one Grok works toward, taking
/// Pause, and Codex Clear too (S534's probe); a loop at its minutes, its next
/// firing not yet told. The server's agents are [described] when given.
class FirstGoalsTaken extends FakeBackend {
  FirstGoalsTaken._(Clock clock, Agents? described)
    : _now = clock,
      super(
        chats: ChatState.atRest,
        described: described ?? FakeAgents.withGrok,
        clock: clock,
      );

  factory FirstGoalsTaken({Agents? described}) =>
      FirstGoalsTaken._(drawingClock(), described);

  final Clock _now;

  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    final chat = await super.launch(
      kind: kind,
      folder: folder,
      task: task,
      seed: seed,
      role: role,
      model: model,
      effort: effort,
      images: images,
      name: name,
      chips: chips,
      sendId: sendId,
    );
    if (RegExp(r'^/goal (.+)$').firstMatch(task) case final goal?) {
      setGoal(
        chat,
        goal: kind == AgentKind.claude
            ? ChatGoal(
                objective: goal[1]!,
                state: GoalState.unchecked,
                actions: const [GoalAction.clear],
              )
            : ChatGoal(
                objective: goal[1]!,
                state: GoalState.working,
                actions: [
                  GoalAction.pause,
                  if (kind == AgentKind.codex) GoalAction.clear,
                ],
              ),
      );
    }
    if (RegExp(r'^/loop (\d+)m (.+)$').firstMatch(task) case final loop?) {
      setGoal(
        chat,
        loop: ChatLoop(
          prompt: loop[2]!,
          since: _now.now(),
          everySeconds: int.parse(loop[1]!) * 60,
        ),
      );
    }
    return chat;
  }
}

/// The machine whose Codex has Main and Second, its new chats starting on
/// [name].
Machine codexStartingOn(String name) => Machine(
  subscriptions: [
    Subscription(
      vendor: AgentKind.codex,
      name: 'Main',
      startsNew: name == 'Main',
    ),
    Subscription(
      vendor: AgentKind.codex,
      name: 'Second',
      id: 2,
      startsNew: name == 'Second',
    ),
  ],
);

/// The agent [backend] started, and the first message it started with.
(AgentKind, String) startedWith(FakeBackend backend) {
  final (kind, _, task, _, _) = backend.launched.single;
  return (kind, task);
}

/// Starts the app on the phone on [backend], opens a new chat with +, and
/// lets it come.
Future<void> openNewChatOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, seeds: () => 'as56');
  await chooseNewChat(tester);
  await settle(tester);
}

/// Clicks the box's ◎, then Set a goal, on the desktop.
Future<void> clickSetAGoal(WidgetTester tester) async {
  await click(tester, goalButton);
  await click(tester, find.text('Set a goal'));
}

/// Clicks the box's ◎, then Run on a loop and [interval], on the desktop.
Future<void> clickALoop(WidgetTester tester, String interval) async {
  await click(tester, goalButton);
  await click(tester, find.text('Run on a loop'));
  await click(tester, find.text(interval));
}

/// Taps the box's ◎, then Set a goal, on the phone.
Future<void> tapSetAGoal(WidgetTester tester) async {
  await tester.tap(goalButton);
  await opens(tester);
  await tester.tap(find.text('Set a goal'));
  await opens(tester);
}

/// Taps the box's ◎, then Run on a loop and [interval], on the phone.
Future<void> tapALoop(WidgetTester tester, String interval) async {
  await tester.tap(goalButton);
  await opens(tester);
  await tester.tap(find.text('Run on a loop'));
  await opens(tester);
  await tester.tap(find.text(interval));
  await opens(tester);
}

/// Sends [words] from the box and lets the new chat start and open.
Future<void> sendFirst(WidgetTester tester, String words) async {
  await sendFromComposer(tester, words);
  await settle(tester);
}

/// The strip on the box's head, and the time line over the first message
/// of [words] in the thread.
List<String?> cameUpAs(WidgetTester tester, String words) => [
  stripSays(tester),
  timeLineOf(tester, words),
];

void main() {
  group('Given a new chat opened from Search on the desktop, on Claude,', () {
    late FirstGoalsTaken backend;

    setUp(() => backend = FirstGoalsTaken());

    testWidgets("when its box's ◎ is clicked, "
        'then its menu offers Set a goal, then Run on a loop (goals/p1 A).', (
      tester,
    ) async {
      await openNewChat(tester, backend);

      await click(tester, goalButton);

      expect(menuItems(tester), ['Set a goal', 'Run on a loop']);
    });

    testWidgets(
      "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
      'then Claude starts with "/goal Capture B in dark" as its first message (goals/p1 A).',
      (tester) async {
        await openNewChat(tester, backend);

        await clickSetAGoal(tester);
        await sendFirst(tester, 'Capture B in dark');

        expect(startedWith(backend), (
          AgentKind.claude,
          '/goal Capture B in dark',
        ));
      },
    );

    testWidgets(
      "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
      'then it comes up as its goal, its strip reading the goal and Set, with Clear, '
      'and its words under "Goal" and their time (goals/p1 A).',
      (tester) async {
        await openNewChat(tester, backend);

        await clickSetAGoal(tester);
        await sendFirst(tester, 'Capture B in dark');

        expect(cameUpAs(tester, 'Capture B in dark'), [
          'Capture B in dark · Set Clear',
          matches(RegExp(r'^Goal · \d\d:\d\d$')),
        ]);
      },
    );

    testWidgets(
      "when a loop of Every 5 minutes is set from its box's ◎ and the words \"Check the nightly build\" are sent, "
      'then Claude starts with "/loop 5m Check the nightly build" as its first message (goals/p1 A).',
      (tester) async {
        await openNewChat(tester, backend);

        await clickALoop(tester, 'Every 5 minutes');
        await sendFirst(tester, 'Check the nightly build');

        expect(startedWith(backend), (
          AgentKind.claude,
          '/loop 5m Check the nightly build',
        ));
      },
    );

    testWidgets(
      "when a loop of Every 5 minutes is set from its box's ◎ and the words \"Check the nightly build\" are sent, "
      'then it comes up as its loop, its strip reading Every 5 minutes, with Stop, '
      'and its words under "Every 5 minutes" and their time (goals/p1 A).',
      (tester) async {
        await openNewChat(tester, backend);

        await clickALoop(tester, 'Every 5 minutes');
        await sendFirst(tester, 'Check the nightly build');

        expect(cameUpAs(tester, 'Check the nightly build'), [
          'Check the nightly build · Every 5 minutes Stop',
          matches(RegExp(r'^Every 5 minutes · \d\d:\d\d$')),
        ]);
      },
    );

    testWidgets(
      'when "/goal Capture B in dark" is typed and sent as its first message, '
      'then it comes up as its goal, its strip reading the goal and Set, with Clear, '
      'and its words under "Goal" and their time (goals/p1 A).',
      (tester) async {
        await openNewChat(tester, backend);

        await sendFirst(tester, '/goal Capture B in dark');

        expect(cameUpAs(tester, 'Capture B in dark'), [
          'Capture B in dark · Set Clear',
          matches(RegExp(r'^Goal · \d\d:\d\d$')),
        ]);
      },
    );

    testWidgets(
      "when Set a goal is picked from its box's ◎, Codex is chosen for it, and the words \"Capture B in dark\" are sent, "
      'then Codex starts with "Capture B in dark" alone, Codex keeping no goal on this account (goals/p1 A).',
      (tester) async {
        await openNewChat(tester, backend);

        await clickSetAGoal(tester);
        await chooseAgent(tester, 'Codex');
        await sendFirst(tester, 'Capture B in dark');

        expect(startedWith(backend), (AgentKind.codex, 'Capture B in dark'));
      },
    );

    testWidgets(
      'when Codex is chosen for it, Codex keeping no goal on this account, '
      'then its box shows no ◎ (goals/p1 A).',
      (tester) async {
        await openNewChat(tester, backend);

        await chooseAgent(tester, 'Codex');

        expect(goalButton, findsNothing);
      },
    );
  });

  group('Given a new chat opened from Search on the desktop, Grok chosen for it,', () {
    late FirstGoalsTaken backend;

    setUp(() => backend = FirstGoalsTaken());

    Future<void> openOnGrok(WidgetTester tester) async {
      await openNewChat(tester, backend);
      await chooseAgent(tester, 'Grok');
    }

    testWidgets("when its box's ◎ is clicked, "
        'then its menu offers Set a goal, then Run on a loop (goals/p1 A).', (
      tester,
    ) async {
      await openOnGrok(tester);

      await click(tester, goalButton);

      expect(menuItems(tester), ['Set a goal', 'Run on a loop']);
    });

    testWidgets(
      "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
      'then Grok starts with "/goal Capture B in dark" as its first message (goals/p1 A).',
      (tester) async {
        await openOnGrok(tester);

        await clickSetAGoal(tester);
        await sendFirst(tester, 'Capture B in dark');

        expect(startedWith(backend), (
          FakeAgents.grok.kind,
          '/goal Capture B in dark',
        ));
      },
    );

    testWidgets(
      "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
      'then it comes up as its goal, its strip reading the goal and Working, with Pause, '
      'and its words under "Goal" and their time (goals/p1 A).',
      (tester) async {
        await openOnGrok(tester);

        await clickSetAGoal(tester);
        await sendFirst(tester, 'Capture B in dark');

        expect(cameUpAs(tester, 'Capture B in dark'), [
          'Capture B in dark · Working Pause',
          matches(RegExp(r'^Goal · \d\d:\d\d$')),
        ]);
      },
    );

    testWidgets(
      "when a loop of Every 5 minutes is set from its box's ◎ and the words \"Check the nightly build\" are sent, "
      'then Grok starts with "/loop 5m Check the nightly build" as its first message (goals/p1 A).',
      (tester) async {
        await openOnGrok(tester);

        await clickALoop(tester, 'Every 5 minutes');
        await sendFirst(tester, 'Check the nightly build');

        expect(startedWith(backend), (
          FakeAgents.grok.kind,
          '/loop 5m Check the nightly build',
        ));
      },
    );

    testWidgets(
      "when a loop of Every 5 minutes is set from its box's ◎ and the words \"Check the nightly build\" are sent, "
      'then it comes up as its loop, its strip reading Every 5 minutes, with Stop, '
      'and its words under "Every 5 minutes" and their time (goals/p1 A).',
      (tester) async {
        await openOnGrok(tester);

        await clickALoop(tester, 'Every 5 minutes');
        await sendFirst(tester, 'Check the nightly build');

        expect(cameUpAs(tester, 'Check the nightly build'), [
          'Check the nightly build · Every 5 minutes Stop',
          matches(RegExp(r'^Every 5 minutes · \d\d:\d\d$')),
        ]);
      },
    );
  });

  group(
    'Given a new chat opened from Search on the desktop, Codex chosen for it, which keeps a goal on this account,',
    () {
      late FirstGoalsTaken backend;

      setUp(() => backend = FirstGoalsTaken(described: codexKeepingGoals));

      testWidgets(
        "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
        'then Codex starts with "/goal Capture B in dark" as its first message.',
        (tester) async {
          await openNewChat(tester, backend);
          await chooseAgent(tester, 'Codex');

          await clickSetAGoal(tester);
          await sendFirst(tester, 'Capture B in dark');

          expect(startedWith(backend), (
            AgentKind.codex,
            '/goal Capture B in dark',
          ));
        },
      );

      testWidgets(
        "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
        'then it comes up as its goal, its strip reading the goal and Working, with Pause and Clear, '
        'and its words under "Goal" and their time.',
        (tester) async {
          await openNewChat(tester, backend);
          await chooseAgent(tester, 'Codex');

          await clickSetAGoal(tester);
          await sendFirst(tester, 'Capture B in dark');

          expect(cameUpAs(tester, 'Capture B in dark'), [
            'Capture B in dark · Working Pause Clear',
            matches(RegExp(r'^Goal · \d\d:\d\d$')),
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given Codex, which keeps a goal on Second and none on Main, its new chats starting on Second, '
    'when Codex is chosen for a new chat, '
    'then its box shows its ◎.',
    (tester) async {
      final backend = FirstGoalsTaken(
        described: codexKeepingGoalsOn(const {'Second'}),
      )..machine = codexStartingOn('Second');
      await openNewChat(tester, backend);

      await chooseAgent(tester, 'Codex');

      expect(goalButton, findsOneWidget);
    },
  );

  testWidgets(
    'Given Codex, which keeps a goal on Main and none on Second, its new chats starting on Second, '
    'when Codex is chosen for a new chat, '
    'then its box shows no ◎.',
    (tester) async {
      final backend = FirstGoalsTaken(
        described: codexKeepingGoalsOn(const {'Main'}),
      )..machine = codexStartingOn('Second');
      await openNewChat(tester, backend);

      await chooseAgent(tester, 'Codex');

      expect(goalButton, findsNothing);
    },
  );

  group(
    'Given a new chat on the phone, Codex chosen for it, which keeps a goal on this account,',
    () {
      late FirstGoalsTaken backend;

      setUp(() => backend = FirstGoalsTaken(described: codexKeepingGoals));

      testWidgets(
        "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
        'then Codex starts with "/goal Capture B in dark" as its first message.',
        (tester) async {
          await openNewChatOnPhone(tester, backend);
          await chooseAgent(tester, 'Codex');
          await settle(tester);

          await tapSetAGoal(tester);
          await sendFirst(tester, 'Capture B in dark');

          expect(startedWith(backend), (
            AgentKind.codex,
            '/goal Capture B in dark',
          ));
        },
      );

      testWidgets(
        "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
        'then it comes up as its goal, its strip reading the goal and Working, with Pause and Clear, '
        'and its words under "Goal" and their time.',
        (tester) async {
          await openNewChatOnPhone(tester, backend);
          await chooseAgent(tester, 'Codex');
          await settle(tester);

          await tapSetAGoal(tester);
          await sendFirst(tester, 'Capture B in dark');

          expect(cameUpAs(tester, 'Capture B in dark'), [
            'Capture B in dark · Working Pause Clear',
            matches(RegExp(r'^Goal · \d\d:\d\d$')),
          ]);
        },
      );
    },
  );

  group('Given a new chat on the phone, on Claude,', () {
    late FirstGoalsTaken backend;

    setUp(() => backend = FirstGoalsTaken());

    testWidgets("when its box's ◎ is tapped, "
        'then its sheet offers Set a goal, then Run on a loop (goals/p1 A).', (
      tester,
    ) async {
      await openNewChatOnPhone(tester, backend);

      await tester.tap(goalButton);
      await opens(tester);

      expect(menuItems(tester), ['Set a goal', 'Run on a loop']);
    });

    testWidgets(
      "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
      'then Claude starts with "/goal Capture B in dark" as its first message (goals/p1 A).',
      (tester) async {
        await openNewChatOnPhone(tester, backend);

        await tapSetAGoal(tester);
        await sendFirst(tester, 'Capture B in dark');

        expect(startedWith(backend), (
          AgentKind.claude,
          '/goal Capture B in dark',
        ));
      },
    );

    testWidgets(
      "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
      'then it comes up as its goal, its strip reading the goal and Set, with Clear, '
      'and its words under "Goal" and their time (goals/p1 A).',
      (tester) async {
        await openNewChatOnPhone(tester, backend);

        await tapSetAGoal(tester);
        await sendFirst(tester, 'Capture B in dark');

        expect(cameUpAs(tester, 'Capture B in dark'), [
          'Capture B in dark · Set Clear',
          matches(RegExp(r'^Goal · \d\d:\d\d$')),
        ]);
      },
    );

    testWidgets(
      "when a loop of Every 5 minutes is set from its box's ◎ and the words \"Check the nightly build\" are sent, "
      'then Claude starts with "/loop 5m Check the nightly build" as its first message (goals/p1 A).',
      (tester) async {
        await openNewChatOnPhone(tester, backend);

        await tapALoop(tester, 'Every 5 minutes');
        await sendFirst(tester, 'Check the nightly build');

        expect(startedWith(backend), (
          AgentKind.claude,
          '/loop 5m Check the nightly build',
        ));
      },
    );

    testWidgets(
      "when a loop of Every 5 minutes is set from its box's ◎ and the words \"Check the nightly build\" are sent, "
      'then it comes up as its loop, its strip reading Every 5 minutes, with Stop, '
      'and its words under "Every 5 minutes" and their time (goals/p1 A).',
      (tester) async {
        await openNewChatOnPhone(tester, backend);

        await tapALoop(tester, 'Every 5 minutes');
        await sendFirst(tester, 'Check the nightly build');

        expect(cameUpAs(tester, 'Check the nightly build'), [
          'Check the nightly build · Every 5 minutes Stop',
          matches(RegExp(r'^Every 5 minutes · \d\d:\d\d$')),
        ]);
      },
    );

    testWidgets(
      'when Codex is chosen for it, Codex keeping no goal on this account, '
      'then its box shows no ◎ (goals/p1 A).',
      (tester) async {
        await openNewChatOnPhone(tester, backend);

        await chooseAgent(tester, 'Codex');
        await settle(tester);

        expect(goalButton, findsNothing);
      },
    );
  });

  group('Given a new chat on the phone, Grok chosen for it,', () {
    late FirstGoalsTaken backend;

    setUp(() => backend = FirstGoalsTaken());

    Future<void> openOnGrok(WidgetTester tester) async {
      await openNewChatOnPhone(tester, backend);
      await chooseAgent(tester, 'Grok');
      await settle(tester);
    }

    testWidgets("when its box's ◎ is tapped, "
        'then its sheet offers Set a goal, then Run on a loop (goals/p1 A).', (
      tester,
    ) async {
      await openOnGrok(tester);

      await tester.tap(goalButton);
      await opens(tester);

      expect(menuItems(tester), ['Set a goal', 'Run on a loop']);
    });

    testWidgets(
      "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
      'then Grok starts with "/goal Capture B in dark" as its first message (goals/p1 A).',
      (tester) async {
        await openOnGrok(tester);

        await tapSetAGoal(tester);
        await sendFirst(tester, 'Capture B in dark');

        expect(startedWith(backend), (
          FakeAgents.grok.kind,
          '/goal Capture B in dark',
        ));
      },
    );

    testWidgets(
      "when Set a goal is picked from its box's ◎ and the words \"Capture B in dark\" are sent, "
      'then it comes up as its goal, its strip reading the goal and Working, with Pause, '
      'and its words under "Goal" and their time (goals/p1 A).',
      (tester) async {
        await openOnGrok(tester);

        await tapSetAGoal(tester);
        await sendFirst(tester, 'Capture B in dark');

        expect(cameUpAs(tester, 'Capture B in dark'), [
          'Capture B in dark · Working Pause',
          matches(RegExp(r'^Goal · \d\d:\d\d$')),
        ]);
      },
    );

    testWidgets(
      "when a loop of Every 5 minutes is set from its box's ◎ and the words \"Check the nightly build\" are sent, "
      'then Grok starts with "/loop 5m Check the nightly build" as its first message (goals/p1 A).',
      (tester) async {
        await openOnGrok(tester);

        await tapALoop(tester, 'Every 5 minutes');
        await sendFirst(tester, 'Check the nightly build');

        expect(startedWith(backend), (
          FakeAgents.grok.kind,
          '/loop 5m Check the nightly build',
        ));
      },
    );

    testWidgets(
      "when a loop of Every 5 minutes is set from its box's ◎ and the words \"Check the nightly build\" are sent, "
      'then it comes up as its loop, its strip reading Every 5 minutes, with Stop, '
      'and its words under "Every 5 minutes" and their time (goals/p1 A).',
      (tester) async {
        await openOnGrok(tester);

        await tapALoop(tester, 'Every 5 minutes');
        await sendFirst(tester, 'Check the nightly build');

        expect(cameUpAs(tester, 'Check the nightly build'), [
          'Check the nightly build · Every 5 minutes Stop',
          matches(RegExp(r'^Every 5 minutes · \d\d:\d\d$')),
        ]);
      },
    );
  });

  testWidgets(
    'Given a new chat left with "Capture B in dark" for Search, Set a goal picked from its box\'s ◎, opened again from its row, '
    "when its row's menu is asked with a right click and Discard the draft chosen, "
    "then its box shows the ◎ again, the Goal chip gone with its words.",
    (tester) async {
      await startOnSearch(tester, backend: FirstGoalsTaken());
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await clickSetAGoal(tester);
      await writeInComposer(tester, 'Capture B in dark');
      await showChatIn(tester, ChatState.search.id);
      await reopenDraft(tester, 'Capture B in dark');

      await rightClick(tester, draftRow('Capture B in dark'));
      await tester.pump(motionLimit);
      await tester.tap(find.widgetWithText(MenuItem, 'Discard the draft'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (goalButton.evaluate().length, aimChip('Goal').evaluate().length),
        (1, 0),
      );
    },
  );

  testWidgets(
    "Given a new chat opened from Search, Set a goal picked from its box's ◎, nothing written in it, "
    'when you leave it for Search, '
    'then no box keeps what its ◎ set, the new chat gone with it.',
    (tester) async {
      await startOnSearch(tester, backend: FirstGoalsTaken());
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await clickSetAGoal(tester);

      await showChatIn(tester, ChatState.search.id);

      expect(containerOf(tester).read(boxAimsProvider), isEmpty);
    },
  );
}
