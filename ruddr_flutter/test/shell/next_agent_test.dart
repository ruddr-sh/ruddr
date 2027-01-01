import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show Subscription;
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatList;
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/handover_fixtures.dart';
import '../support/motion.dart';
import 'agent_card_test.dart'
    show
        agentAvatar,
        agentValue,
        chooseAgent,
        inCard,
        openAgents,
        openCard,
        pickRole,
        ringOf,
        rowsOf,
        tabOf;
import 'compaction_test.dart' show restOn;

// A running chat moved to another agent from its card (A458; design page
// 112, `#chat`; other-agents.md, *A chat moves to another agent*): its
// Agent row offers the agents that take a chat over, another picked turns
// its rows to that agent's and waits, starting nothing, for your next
// message, which moves the chat under a line that parts what each agent
// wrote. A server that can't move a chat keeps the row locked.

/// Opens Design pages at the page's time on [backend], on the desktop.
Future<void> openDesignPages(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(HandoverPage.now),
  );
  await showChat(tester, HandoverPage.chat);
}

/// Picks the agent named [name] on the open card's Agent row, and lets the
/// server's answer and its row come.
Future<void> takeOverWith(WidgetTester tester, String name) async {
  await chooseAgent(tester, name);
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// Closes the open card with Escape, and waits for it to fold away.
Future<void> closeCard(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// What the open card's Agent row reads, or [row]'s, of one of the cards that
/// stand open: its words, then ▾ for a chevron and 🔒 for a lock.
String agentRowOf(WidgetTester tester, {Finder? row}) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: row ?? agentValue, matching: find.byType(Text)),
  ))
    ?text.data,
  for (final glyph in tester.widgetList<Glyph>(
    find.descendant(of: row ?? agentValue, matching: find.byType(Glyph)),
  ))
    if (glyph.data == Glyphs.chevronDown)
      '▾'
    else if (glyph.data == Glyphs.lock)
      '🔒',
].join(' ');

/// What the open card's Subscription row offers, each one's name, ✓
/// after the one marked; none without the row.
String subscriptionsOf(WidgetTester tester) => [
  for (final tabs in tester.widgetList<Tabs<String?>>(
    find.descendant(
      of: find.byType(SubscriptionRow),
      matching: find.byType(Tabs<String?>),
    ),
  ))
    for (final name in tabs.values) name == tabs.chosen ? '$name ✓' : '$name',
].join(', ');

/// What the open card's foot says.
String footOf(WidgetTester tester) => tester
    .widget<RunsOnFoot>(inCard(find.byType(RunsOnFoot)))
    .text!
    .toPlainText();

/// What the agents dropped down from the open card's Agent row list: each
/// one's name, ✓ after the one checked.
String agentsOf(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(
      of: find.ancestor(
        of: find.widgetWithText(MenuItem, 'Claude'),
        matching: find.byType(MenuPanel),
      ),
      matching: find.byType(MenuItem),
    ),
  ))
    item.chosen ? '${item.label} ✓' : item.label,
].join(', ');

/// The thread's line of a move, as it reads: its words, its code and its
/// detail.
String switchLineOf(WidgetTester tester) => switch (tester.widget<InfoLineRow>(
  find.byWidgetPredicate(
    (widget) => widget is InfoLineRow && widget.glyph == Glyphs.swap,
  ),
)) {
  final line => '${line.what} [${line.code}] ${line.detail?.text}',
};

void main() {
  group(
    "Given Design pages open at rest, kestrel's coordinator on Claude Code 2.1.356 running Opus · high on Main, Claude's Second with no week left until Sun 01:00, on a server whose Claude and Codex take a chat over, Codex's own sol · high, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.claude,
            version: '2.1.356',
            runsOn: const RunsOn('Opus', 'high'),
            subscription: 'Main',
          ),
          agents: HandoverPage.takingOver(FakeAgents.all),
          subscriptions: [HandoverPage.main, HandoverPage.secondOut],
          codexOwn: const RunsOn('sol', 'high'),
        ),
      );

      testWidgets(
        'when its avatar is clicked, '
        'then its Agent row reads Claude 2.1.356 with a chevron, and no lock.',
        (tester) async {
          await openDesignPages(tester, backend);

          await openCard(tester);

          expect(agentRowOf(tester), 'Claude 2.1.356 ▾');
        },
      );

      testWidgets('when its avatar is clicked and its Agent row is clicked, '
          'then the agents installed drop down, Claude checked, then Codex.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await openAgents(tester);

        expect(agentsOf(tester), 'Claude ✓, Codex');
      });

      testWidgets(
        'when Codex is picked on its card, '
        "then within motion.md's limit its rows turn to Codex's, sol and high marked.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await chooseAgent(tester, 'Codex');
          await deliver(tester);
          final moved = await settle(tester);

          expect(
            (
              within: moved <= motionLimit,
              rows: [
                for (final row in rowsOf(tester))
                  '${row.values.join(' ')}: ${row.chosen}',
              ].join(' / '),
            ),
            (
              within: true,
              rows: 'luna terra sol astra: sol / low medium high xhigh: high',
            ),
          );
        },
      );

      testWidgets('when Codex is picked on its card, '
          'then its Agent row reads Codex, with no version.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');

        expect(agentRowOf(tester), 'Codex ▾');
      });

      testWidgets('when Codex is picked on its card, '
          'then its Subscription row folds away, as Codex takes none.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');
        await settle(tester);

        expect(inCard(find.text('Subscription')), findsNothing);
      });

      testWidgets(
        'when Codex is picked on its card, '
        "then its foot says Codex takes this chat over with your next message, and Claude's session stays.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await takeOverWith(tester, 'Codex');

          expect(
            footOf(tester),
            'Codex takes this chat over with your next message. '
            "Claude's session stays, for when you go back.",
          );
        },
      );

      testWidgets(
        'when Codex is picked on its card, '
        'then the server is asked for Codex alone, in its role, coordinator, to fill in what it runs on.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await takeOverWith(tester, 'Codex');

          expect(
            backend.agentPicks.map((pick) => '${pick.$2}').join(', '),
            '${NextAgent(AgentKind.codex, runsOn: null, role: 'coordinator')}',
          );
        },
      );

      testWidgets(
        "when Codex is picked on its card while the server hasn't answered, "
        'then its Agent row reads Codex at once, and its Model row marks no model.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          backend.agentPickHeld = Completer();
          addTearDown(() => backend.agentPickHeld!.complete());

          await chooseAgent(tester, 'Codex');

          expect(
            (
              agent: agentRowOf(tester),
              rows: [
                for (final row in rowsOf(tester))
                  '${row.values.join(' ')}: ${row.chosen}',
              ].join(' / '),
            ),
            (
              agent: 'Codex ▾',
              rows: 'luna terra sol astra: null / low medium high xhigh: null',
            ),
          );
        },
      );

      testWidgets(
        "when Codex is picked on its card while the server hasn't answered, Claude picked again, and the server answers, "
        "then the server hears Claude's pick only after it answered Codex's, so that Claude's stands.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          final held = backend.agentPickHeld = Completer();
          addTearDown(() => held.isCompleted ? null : held.complete());

          await chooseAgent(tester, 'Codex');
          await chooseAgent(tester, 'Claude');
          final sentWhileHeld = backend.agentPicks
              .map((pick) => pick.$2.kind.name)
              .join(', ');
          held.complete();
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            (
              whileHeld: sentWhileHeld,
              heard: backend.agentPicks
                  .map((pick) => pick.$2.kind.name)
                  .join(', '),
              agent: agentRowOf(tester),
            ),
            (
              whileHeld: 'codex',
              heard: 'codex, claude',
              agent: 'Claude 2.1.356 ▾',
            ),
          );
        },
      );

      testWidgets(
        'when Codex is picked on its card, a message sent, and Claude picked again, '
        'then its rows are Claude\'s as it left them, Opus and high, on Main.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await closeCard(tester);
          await sendFromComposer(tester, 'Look at it once more.');
          await deliver(tester);
          await settle(tester);
          await openCard(tester);

          await takeOverWith(tester, 'Claude');
          await settle(tester);

          expect(
            (
              rows: [
                for (final row in rowsOf(tester))
                  '${row.values.join(' ')}: ${row.chosen}',
              ].join(' / '),
              subscriptions: subscriptionsOf(tester),
            ),
            (
              rows:
                  'Haiku Sonnet Opus Fable: Opus / low medium high xhigh max: high',
              subscriptions: 'Main ✓, Second',
            ),
          );
        },
      );

      testWidgets('when Codex is picked on its card, '
          'then its chat stays on Claude, nothing started.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');

        expect(
          backend.chats
              .where((chat) => chat.id == HandoverPage.chat)
              .single
              .kind,
          AgentKind.claude,
        );
      });

      testWidgets('when Codex and then astra are picked on its card, '
          'then the server is asked last for Codex on astra · high.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await takeOverWith(tester, 'Codex');

        await tester.tap(tabOf('astra'));
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          '${backend.agentPicks.last.$2}',
          '${NextAgent(AgentKind.codex, runsOn: const RunsOn('astra', 'high'), role: 'coordinator')}',
        );
      });

      testWidgets(
        'when Codex and then Claude are picked on its card, '
        "then its rows are Claude's again, Opus and high marked, its Subscription row on Main, and its foot its own.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');

          await takeOverWith(tester, 'Claude');
          await settle(tester);

          expect(
            (
              rows: [
                for (final row in rowsOf(tester))
                  '${row.values.join(' ')}: ${row.chosen}',
              ].join(' / '),
              subscriptions: subscriptionsOf(tester),
              foot: footOf(tester),
            ),
            (
              rows:
                  'Haiku Sonnet Opus Fable: Opus / low medium high xhigh max: high',
              subscriptions: 'Main ✓, Second',
              foot: 'It runs on Main. Second has no week left until Sun 01:00.',
            ),
          );
        },
      );

      testWidgets('when Codex and then Claude are picked on its card, '
          'then no agent waits on its row.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await takeOverWith(tester, 'Codex');

        await takeOverWith(tester, 'Claude');

        expect(
          backend.chats
              .where((chat) => chat.id == HandoverPage.chat)
              .single
              .nextAgent,
          isNull,
        );
      });

      testWidgets(
        'when Codex is picked on its card, the card closed and the pointer rests on its avatar, '
        'then its tip says Codex · sol, high with your next message.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await closeCard(tester);

          await restOn(tester, agentAvatar);

          expect(
            find.text('Codex · sol, high with your next message'),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Codex is picked on its card and the card closed, '
          'then its avatar wears the ring.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await takeOverWith(tester, 'Codex');

        await closeCard(tester);

        expect(ringOf(tester), 1);
      });

      testWidgets(
        'when Codex is picked on its card and a message is sent, '
        'then a line says Switched from Claude to Codex, Codex as code, · sol, high.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await closeCard(tester);

          await sendFromComposer(tester, 'Look at it once more.');
          await deliver(tester);
          await settle(tester);

          expect(
            switchLineOf(tester),
            'Switched from Claude to Codex [Codex] · sol, high',
          );
        },
      );

      testWidgets('when Codex is picked on its card and a message is sent, '
          'then the line stands above your message.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await takeOverWith(tester, 'Codex');
        await closeCard(tester);

        await sendFromComposer(tester, 'Look at it once more.');
        await deliver(tester);
        await settle(tester);

        expect(
          tester
                  .getRect(
                    find.byWidgetPredicate(
                      (widget) =>
                          widget is InfoLineRow && widget.glyph == Glyphs.swap,
                    ),
                  )
                  .bottom <=
              tester.getRect(find.text('Look at it once more.')).top,
          true,
        );
      });

      testWidgets(
        'when Codex is picked on its card, a message sent and the pointer rests on its avatar, '
        'then its tip says coordinator · Codex · sol · high, and its avatar wears no ring.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await closeCard(tester);
          await sendFromComposer(tester, 'Look at it once more.');
          await deliver(tester);
          await settle(tester);

          await restOn(tester, agentAvatar);

          expect(
            (
              tip: find
                  .text('coordinator · Codex · sol · high')
                  .evaluate()
                  .length,
              ring: ringOf(tester),
            ),
            (tip: 1, ring: 0.0),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open at rest, kestrel's coordinator on Claude running Opus · high, your roles coordinator on Claude and reviewer on Codex, which names no model, on a server whose Claude and Codex take a chat over, Codex's own sol · high, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.claude,
            version: '2.1.356',
            runsOn: const RunsOn('Opus', 'high'),
          ),
          agents: HandoverPage.takingOver(FakeAgents.all),
          roles: const [
            Role(name: 'coordinator', agent: AgentKind.claude),
            Role(name: 'reviewer', agent: AgentKind.codex),
          ],
          codexOwn: const RunsOn('sol', 'high'),
        ),
      );

      testWidgets(
        'when Reviewer is picked in its Role row, '
        "then its Agent row reads Codex, its rows Codex's own, sol and high marked.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await pickRole(tester, 'Reviewer');

          expect(
            (
              agent: agentRowOf(tester),
              rows: [
                for (final row in rowsOf(tester))
                  '${row.values.join(' ')}: ${row.chosen}',
              ].join(' / '),
            ),
            (
              agent: 'Codex ▾',
              rows: 'luna terra sol astra: sol / low medium high xhigh: high',
            ),
          );
        },
      );

      testWidgets(
        'when Reviewer is picked in its Role row, '
        'then the server is asked for Codex alone as reviewer, and gives Claude no role.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await pickRole(tester, 'Reviewer');

          expect(
            (
              picks: backend.agentPicks.map((pick) => '${pick.$2}').join(', '),
              roles: backend.rolesGiven.length,
            ),
            (
              picks:
                  '${NextAgent(AgentKind.codex, runsOn: null, role: 'reviewer')}',
              roles: 0,
            ),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open at rest on Codex 0.130.0 running terra · high, kestrel's coordinator, your coordinator role on Claude's Opus · max, Claude's Main and Second, its new chats starting on Second, on a server whose Claude and Codex take a chat over, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.codex,
            version: '0.130.0',
            runsOn: const RunsOn('terra', 'high'),
          ),
          agents: HandoverPage.takingOver(FakeAgents.all),
          subscriptions: [
            HandoverPage.main,
            const Subscription(
              vendor: AgentKind.claude,
              name: 'Second',
              id: 2,
              startsNew: true,
            ),
          ],
          roles: const [
            Role(
              name: 'coordinator',
              agent: AgentKind.claude,
              model: 'Opus',
              effort: 'max',
            ),
          ],
          codexOwn: const RunsOn('terra', 'high'),
        ),
      );

      testWidgets(
        'when Claude is picked on its card, '
        "then its rows turn to its role's Opus and max, and its Subscription row marks Second, with no pin.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await takeOverWith(tester, 'Claude');
          await settle(tester);

          expect(
            (
              rows: [
                for (final row in rowsOf(tester))
                  '${row.values.join(' ')}: ${row.chosen}',
              ].join(' / '),
              subscriptions: subscriptionsOf(tester),
              pins: inCard(
                find.byWidgetPredicate(
                  (widget) =>
                      widget is IconButtonGhost && widget.glyph == Glyphs.pinTo,
                ),
              ).evaluate().length,
            ),
            (
              rows:
                  'Haiku Sonnet Opus Fable: Opus / low medium high xhigh max: max',
              subscriptions: 'Main, Second ✓',
              pins: 0,
            ),
          );
        },
      );

      testWidgets('when Claude and then Main are picked on its card, '
          'then the server is asked last for Claude on Main.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await takeOverWith(tester, 'Claude');

        await tester.tap(tabOf('Main'));
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          '${backend.agentPicks.last.$2}',
          '${NextAgent(AgentKind.claude, runsOn: const RunsOn('Opus', 'max'), role: 'coordinator', subscription: 'Main')}',
        );
      });
    },
  );

  group(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose registry lists Claude alone, taking a chat over, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.claude,
            version: '2.1.356',
            runsOn: const RunsOn('Opus', 'high'),
          ),
          agents: HandoverPage.takingOver(const Agents([FakeAgents.claude])),
          codexOwn: const RunsOn('sol', 'high'),
        ),
      );

      testWidgets(
        'when its avatar is clicked, '
        'then its Agent row reads Claude 2.1.356, with no chevron and no lock.',
        (tester) async {
          await openDesignPages(tester, backend);

          await openCard(tester);

          expect(agentRowOf(tester), 'Claude 2.1.356');
        },
      );

      testWidgets('when its avatar is clicked and its Agent row is clicked, '
          'then nothing drops down.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await openAgents(tester);

        expect(find.widgetWithText(MenuItem, 'Claude'), findsNothing);
      });
    },
  );

  group(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose agents take no chat over, as before S650, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.claude,
            version: '2.1.356',
            runsOn: const RunsOn('Opus', 'high'),
          ),
          agents: FakeAgents.all,
          codexOwn: const RunsOn('sol', 'high'),
        ),
      );

      testWidgets('when its avatar is clicked, '
          'then its Agent row reads Claude 2.1.356, locked.', (tester) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(agentRowOf(tester), 'Claude 2.1.356 🔒');
      });

      testWidgets('when its avatar is clicked and its Agent row is clicked, '
          'then no agents drop down.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await openAgents(tester);

        expect(find.widgetWithText(MenuItem, 'Codex'), findsNothing);
      });
    },
  );

  group(
    "Given Design pages open at rest, kestrel's coordinator on Claude running Opus · high, your roles coordinator and writer on Claude and reviewer on Codex, on a server whose Claude and Codex take a chat over, Codex's own sol · high, Codex picked on its card, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.claude,
            version: '2.1.356',
            runsOn: const RunsOn('Opus', 'high'),
          ),
          agents: HandoverPage.takingOver(FakeAgents.all),
          roles: const [
            Role(name: 'coordinator', agent: AgentKind.claude),
            Role(name: 'writer', agent: AgentKind.claude),
            Role(name: 'reviewer', agent: AgentKind.codex),
          ],
          codexOwn: const RunsOn('sol', 'high'),
        ),
      );

      testWidgets(
        'when Writer is picked in its Role row, '
        'then the server is asked last for Claude alone, taking Codex back, and given writer as its role.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');

          await pickRole(tester, 'Writer');

          expect(
            (
              last: '${backend.agentPicks.last.$2}',
              roles: [
                for (final (_, role) in backend.rolesGiven) role,
              ].join(', '),
            ),
            (
              last:
                  '${NextAgent(AgentKind.claude, runsOn: null, role: 'coordinator')}',
              roles: 'writer',
            ),
          );
        },
      );

      testWidgets(
        'when No role is picked in its Role row, '
        'then the server is asked last for Codex on sol · high in no role, and gives no role.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');

          await pickRole(tester, 'No role');

          expect(
            (
              last: '${backend.agentPicks.last.$2}',
              roles: backend.rolesGiven.length,
            ),
            (last: 'NextAgent(codex, sol · high, no role, null)', roles: 0),
          );
        },
      );

      testWidgets(
        'when the card is closed and the pointer rests on its avatar in the chat list, '
        'then its tip says Codex · sol, high with your next message.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await closeCard(tester);

          await restOn(
            tester,
            find.descendant(
              of: find.byType(ChatList),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is ChatAvatar && widget.chat.id == HandoverPage.chat,
              ),
            ),
          );

          expect(
            find.text('Codex · sol, high with your next message'),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude Code 2.1.356 running Opus · high, on a server whose Claude and Codex take a chat over but that refuses this move with \"This server can't move this chat\", on the desktop, "
    'when Codex is picked on its card, '
    'then its Agent row reads Claude 2.1.356 again, with its rows Opus and high, and the refusal is reported.',
    (tester) async {
      final backend = HandoverPage.backend(
        HandoverPage.designPagesOn(
          AgentKind.claude,
          version: '2.1.356',
          runsOn: const RunsOn('Opus', 'high'),
        ),
        agents: HandoverPage.takingOver(FakeAgents.all),
        codexOwn: const RunsOn('sol', 'high'),
      )..agentPickRefusals.add("This server can't move this chat");
      await openDesignPages(tester, backend);
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      final refusal = tester.takeException();

      expect(
        (
          agent: agentRowOf(tester),
          rows: [for (final row in rowsOf(tester)) '${row.chosen}'].join(' / '),
          refusal: refusal is Refused ? refusal.reason : '$refusal',
        ),
        (
          agent: 'Claude 2.1.356 ▾',
          rows: 'Opus / high',
          refusal: "This server can't move this chat",
        ),
      );
    },
  );
}
