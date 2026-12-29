import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/agent_card_test.dart'
    show chooseAgent, openAgents, pickRole, ringOf, rowsOf;
import '../shell/next_agent_alone_test.dart' show marksOf;
import '../shell/next_agent_test.dart'
    show agentRowOf, agentsOf, closeCard, footOf, switchLineOf, takeOverWith;
import '../support/app.dart';
import '../support/handover_fixtures.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart' show grokPickerDefault;
import 'agent_sheet_test.dart' show openSheet;
import 'compaction_test.dart' show openOnPhone;

// A running chat moved to another agent from its card on the phone (A458;
// design page 112; other-agents.md, *A chat moves to another agent*): the
// phone's sheet is the desktop's card, by the thumb's sizes, with the same
// words and states.

/// Opens Design pages on the phone at the page's time on [backend], and
/// taps the app bar's avatar, which raises its card's sheet.
Future<void> openDesignPagesSheet(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await openOnPhone(
    tester,
    backend,
    now: HandoverPage.now,
    row: 'Design pages · kestrel',
  );
  await openSheet(tester);
}

void main() {
  group(
    "Given Design pages on Claude and Grok's list naming 4.7 256k as its default without an effort,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.claude,
            version: '2.1.356',
            runsOn: const RunsOn('Opus', 'high'),
          ),
          agents: HandoverPage.takingOver(FakeAgents.withGrok),
          codexOwn: null,
          models: [
            ...HandoverPage.noDefaults.where(
              (lists) => lists.agent != FakeAgents.grok.kind,
            ),
            grokPickerDefault(model: '4.7 256k', id: 'grok-4.7[context=256k]'),
          ],
        );
      });

      testWidgets('when you pick Grok to take over on its phone sheet, '
          'then it marks 4.7 256k with no effort marked.', (tester) async {
        await openDesignPagesSheet(tester, backend);

        await takeOverWith(tester, 'Grok');

        expect(marksOf(tester), '4.7 256k / -');
      });
    },
  );
  group(
    "Given Design pages on the phone at rest, kestrel's coordinator on Claude Code 2.1.356 running Opus · high, on a server whose Claude and Codex take a chat over, Codex's own sol · high,",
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
          codexOwn: const RunsOn('sol', 'high'),
        ),
      );

      testWidgets(
        "when the app bar's avatar is tapped, "
        'then its Agent row reads Claude 2.1.356 with a chevron, and no lock.',
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: HandoverPage.now,
            row: 'Design pages · kestrel',
          );

          await openSheet(tester);

          expect(agentRowOf(tester), 'Claude 2.1.356 ▾');
        },
      );

      testWidgets("when the app bar's avatar and its Agent row are tapped, "
          'then the agents installed rise, Claude checked, then Codex.', (
        tester,
      ) async {
        await openDesignPagesSheet(tester, backend);

        await openAgents(tester);

        expect(agentsOf(tester), 'Claude ✓, Codex');
      });

      testWidgets(
        'when Codex is picked on its sheet, '
        "then within motion.md's limit its rows turn to Codex's, sol and high marked.",
        (tester) async {
          await openDesignPagesSheet(tester, backend);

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

      testWidgets(
        'when Codex is picked on its sheet, '
        "then its foot says Codex takes this chat over with your next message, and Claude's session stays, as the desktop's does.",
        (tester) async {
          await openDesignPagesSheet(tester, backend);

          await takeOverWith(tester, 'Codex');

          expect(
            footOf(tester),
            'Codex takes this chat over with your next message. '
            "Claude's session stays, for when you go back.",
          );
        },
      );

      testWidgets('when Codex and then Claude are picked on its sheet, '
          'then no agent waits on its row, as on the desktop.', (tester) async {
        await openDesignPagesSheet(tester, backend);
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

      testWidgets('when Codex is picked on its sheet and the sheet closed, '
          'then its avatar wears the ring.', (tester) async {
        await openDesignPagesSheet(tester, backend);
        await takeOverWith(tester, 'Codex');

        await closeCard(tester);

        expect(ringOf(tester), 1);
      });

      testWidgets(
        'when Codex is picked on its sheet and a message is sent, '
        "then a line says Switched from Claude to Codex, Codex as code, · sol, high, as the desktop's does.",
        (tester) async {
          await openDesignPagesSheet(tester, backend);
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
    },
  );

  group(
    "Given Design pages on the phone at rest, kestrel's coordinator on Claude running Opus · high, your roles coordinator on Claude and reviewer on Codex, which names no model, on a server whose Claude and Codex take a chat over, Codex's own sol · high,",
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

      testWidgets('when Reviewer is picked in its Role row, '
          'then its Agent row reads Codex.', (tester) async {
        await openDesignPagesSheet(tester, backend);

        await pickRole(tester, 'Reviewer');

        expect(agentRowOf(tester), 'Codex ▾');
      });
    },
  );

  group(
    "Given Design pages on the phone at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose agents take no chat over, as before S650,",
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

      testWidgets("when the app bar's avatar and its Agent row are tapped, "
          'then no agents rise, its row locked.', (tester) async {
        await openDesignPagesSheet(tester, backend);

        await openAgents(tester);

        expect(
          (
            row: agentRowOf(tester),
            menu: find.widgetWithText(MenuItem, 'Codex').evaluate().length,
          ),
          (row: 'Claude 2.1.356 🔒', menu: 0),
        );
      });
    },
  );
}
