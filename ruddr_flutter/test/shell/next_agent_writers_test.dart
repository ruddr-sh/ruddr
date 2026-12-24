import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart' show ShortcutChipView;

import '../support/app.dart';
import '../support/goals.dart' show goalButton;
import '../support/handover_fixtures.dart';
import '../support/mentions.dart' show namesListed;
import '../support/motion.dart';
import '../support/shortcuts.dart' show ShortcutsPage, typeInComposer;
import 'agent_card_test.dart' show openCard;
import 'feedback_test.dart' show inAnswerSheet, openSendFeedback;
import 'next_agent_test.dart' show closeCard, openDesignPages, takeOverWith;

// What stands above a move's line is the agent's that wrote it (A458;
// other-agents.md, *A chat moves to another agent*: "Claude wrote what's
// above it, and Codex what's below"): its lines name that agent, Send
// feedback credits it its answer, and your messages there keep the chips
// its lists read in them. From the pick on, the box lists the next
// agent's (the coordinator on A458, round 1).

/// Has the agent named [name] take the open chat over: picked on its card,
/// the card closed, then [message] sent from its box, each answer let come.
Future<void> moveTo(
  WidgetTester tester,
  String name, {
  required String message,
}) async {
  await openCard(tester);
  await takeOverWith(tester, name);
  await closeCard(tester);
  await sendFromComposer(tester, message);
  await deliver(tester);
  await settle(tester);
}

/// What each of the thread's lines says, in its order.
List<String> linesOf(WidgetTester tester) => [
  for (final line in tester.widgetList<InfoLineRow>(find.byType(InfoLineRow)))
    line.what,
];

/// Design pages on Claude Code 2.1.356 running Opus · high on Main, on a
/// server whose Claude and Codex take a chat over, Codex's own sol · high,
/// its thread holding [above] after its own.
FakeBackend designPagesHolding(List<ThreadItem> above) => HandoverPage.backend(
  HandoverPage.designPagesOn(
    AgentKind.claude,
    version: '2.1.356',
    runsOn: const RunsOn('Opus', 'high'),
    subscription: 'Main',
  ),
  agents: HandoverPage.takingOver(FakeAgents.all),
  subscriptions: [HandoverPage.main, HandoverPage.secondOut],
  codexOwn: const RunsOn('sol', 'high'),
)..write(HandoverPage.chat, above);

void main() {
  testWidgets(
    "Given Design pages open at rest on Claude running Opus · high on Main, where Claude's usage limit ran out on Main at 14:00, on a server whose Claude and Codex take a chat over, on the desktop, "
    'when Codex takes it over with "Go on.", '
    "then the limit's line still says Claude's usage limit ran out on Main.",
    (tester) async {
      await openDesignPages(
        tester,
        designPagesHolding([
          SubscriptionChange(
            id: 'limit:1',
            at: DateTime(2026, 12, 23, 14),
            ranOut: true,
            subscription: 'Main',
            window: UsageWindowKind.fiveHours,
          ),
        ]),
      );

      await moveTo(tester, 'Codex', message: 'Go on.');

      expect(linesOf(tester).where((line) => line.contains('usage limit')), [
        "Claude's usage limit ran out on Main",
      ]);
    },
  );

  testWidgets(
    'Given Design pages open at rest on Claude running Opus · high on Main, where Claude was at capacity from 14:05 to 14:10, on a server whose Claude and Codex take a chat over, on the desktop, '
    'when Codex takes it over with "Go on.", '
    "then the capacity's line still says Claude was at capacity from 14:05 to 14:10.",
    (tester) async {
      await openDesignPages(
        tester,
        designPagesHolding([
          LostConnection(
            id: 'lost:1',
            at: DateTime(2026, 12, 23, 14, 5),
            cause: InterruptionCause.capacity,
            since: DateTime(2026, 12, 23, 14, 5),
            backAt: DateTime(2026, 12, 23, 14, 10),
            endedFor: LostConnectionEnd.back,
          ),
        ]),
      );

      await moveTo(tester, 'Codex', message: 'Go on.');

      expect(linesOf(tester).where((line) => line.contains('capacity')), [
        'Claude was at capacity from 14:05 to 14:10',
      ]);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude running Opus · high, Claude's answer \"The note is in the review.\" at 14:14 its last, on a server whose Claude and Codex take a chat over, on the desktop, "
    'when Codex takes it over with "Go on." and Send feedback is clicked in the R\'s menu, '
    "then the quote's head names Claude, with no model.",
    (tester) async {
      await openDesignPages(
        tester,
        designPagesHolding([
          AgentMessage(
            id: 'answer:1',
            at: DateTime(2026, 12, 23, 14, 14),
            text: 'The note is in the review.',
          ),
        ]),
      );

      await moveTo(tester, 'Codex', message: 'Go on.');
      await openSendFeedback(tester);

      expect(inAnswerSheet(find.text('Claude · 14:14')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude, which keeps goals and loops, its box's ◎ beside its clip, on a server whose Claude and Codex take a chat over, Codex keeping neither, on the desktop, "
    'when Codex is picked on its card and the card closed, '
    "then its box's ◎ goes, as Codex has neither to offer.",
    (tester) async {
      await openDesignPages(tester, designPagesHolding(const []));
      final before = goalButton.evaluate().length;

      await openCard(tester);
      await takeOverWith(tester, 'Codex');
      await closeCard(tester);

      expect(
        (before: before, after: goalButton.evaluate().length),
        (before: 1, after: 0),
      );
    },
  );

  group(
    'Given Design pages open at rest on Claude running Opus · high, your message "Use /test to pin it." sent to it, Claude listing your test as a skill and Codex its own, on a server whose Claude and Codex take a chat over, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            designPagesHolding([
                YourMessage(
                  id: 'yours:1',
                  at: DateTime(2026, 12, 23, 14),
                  text: 'Use /test to pin it.',
                ),
              ])
              ..shortcuts = {HandoverPage.chat: ShortcutsPage.claudeLists}
              ..shortcutsFor = {
                AgentKind.claude: ShortcutsPage.claudeLists,
                AgentKind.codex: ShortcutsPage.codexLists,
              };
      });

      testWidgets(
        'when Codex takes it over with "Go on.", and its lists are Codex\'s, '
        'then your message above the line still draws test as a chip.',
        (tester) async {
          await openDesignPages(tester, backend);

          await moveTo(tester, 'Codex', message: 'Go on.');
          backend.shortcuts = {HandoverPage.chat: ShortcutsPage.codexLists};
          await settle(tester);

          expect(find.byType(ShortcutChipView).evaluate().length, 1);
        },
      );

      testWidgets(
        r'when Codex is picked on its card, the card closed, and "Use $" written in its box, '
        "then the box lists Codex's skills.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await closeCard(tester);

          await typeInComposer(tester, r'Use $');

          expect(namesListed(tester), [
            'review-agent',
            'skill-creator',
            'test',
          ]);
        },
      );

      testWidgets(
        r'when Codex and then Claude are picked on its card, the card closed, and "Use $" written in its box, '
        "then the box lists Claude's skills again.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await takeOverWith(tester, 'Claude');
          await closeCard(tester);

          await typeInComposer(tester, r'Use $');

          expect(namesListed(tester), [
            'simplify',
            'test',
            'dart-test-coverage-review',
            'design-qa-coordinator',
          ]);
        },
      );
    },
  );
}
