import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import '../support/app.dart';
import '../support/handover_fixtures.dart';
import '../support/motion.dart';
import 'agent_card_test.dart' show agentAvatar, openCard, pick, rowsOf, tabOf;
import 'compaction_test.dart' show restOn;
import 'next_agent_test.dart'
    show
        agentRowOf,
        closeCard,
        footOf,
        openDesignPages,
        switchLineOf,
        takeOverWith;

// A model or an effort picked on a chat's card for the agent that takes it
// over (A526; other-agents.md, *A chat moves to another agent*): each goes
// with the other as the card has it, alone where the card has none, and
// shows from the frame you press it; what the pick leaves out the server
// fills in, and what nobody knows stays unmarked, as on a new chat's card.
// A pick the server refuses goes back, and the card's foot says why.

/// What the open card marks: its model / its effort, `-` for none.
String marksOf(WidgetTester tester) =>
    [for (final row in rowsOf(tester)) row.chosen ?? '-'].join(' / ');

/// Design pages at rest on [kind]'s agent running [runsOn], on a server
/// whose four agents take a chat over and which knows no default of any
/// ([HandoverPage.noDefaults]), its coordinator role naming no model or
/// effort.
FakeBackend noDefaultsOn(
  AgentKind kind, {
  required String version,
  required RunsOn runsOn,
}) => HandoverPage.backend(
  HandoverPage.designPagesOn(kind, version: version, runsOn: runsOn),
  agents: HandoverPage.takingOver(FakeAgents.registry),
  roles: const [Role(name: 'coordinator', agent: AgentKind.claude)],
  codexOwn: null,
  models: HandoverPage.noDefaults,
);

/// Sends [words] in the open chat, which moves it to the agent that waits,
/// its card closed, and lets the move come in.
Future<void> moveWith(WidgetTester tester, String words) async {
  await closeCard(tester);
  await sendFromComposer(tester, words);
  await deliver(tester);
  await settle(tester);
}

void main() {
  group(
    "Given Design pages open at rest on the desktop, kestrel's coordinator on Claude running Opus · high, on a server that knows no default of Codex's,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = noDefaultsOn(
          AgentKind.claude,
          version: '2.1.356',
          runsOn: const RunsOn('Opus', 'high'),
        ),
      );

      testWidgets(
        'when Codex is picked on its card, and then sol, which the server has yet to answer, '
        'then sol is marked at once, with no effort.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          final held = backend.agentPickHeld = Completer();
          addTearDown(held.complete);

          await tester.tap(tabOf('sol'));
          await tester.pump();

          expect(marksOf(tester), 'sol / -');
        },
      );

      testWidgets('when Codex is picked on its card, and then sol, '
          'then sol stays marked, with no effort, once the server answers.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');
        await pick(tester, 'sol');

        expect(marksOf(tester), 'sol / -');
      });

      testWidgets('when Codex is picked on its card, and then high, '
          'then high is marked, on no model.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');
        await pick(tester, 'high');

        expect(marksOf(tester), '- / high');
      });

      testWidgets(
        'when Codex is picked on its card, then sol, then high, '
        'then both are marked, and the server is asked last for Codex on sol at high.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await takeOverWith(tester, 'Codex');
          await pick(tester, 'sol');
          await pick(tester, 'high');

          expect(
            (marks: marksOf(tester), asked: '${backend.agentPicks.last.$2}'),
            (
              marks: 'sol / high',
              asked:
                  '${const NextAgent(AgentKind.codex, runsOn: RunsOn('sol', 'high'), role: 'coordinator')}',
            ),
          );
        },
      );

      testWidgets('when Codex is picked on its card, then high, then sol, '
          'then both are marked.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');
        await pick(tester, 'high');
        await pick(tester, 'sol');

        expect(marksOf(tester), 'sol / high');
      });

      testWidgets('when Codex is picked on its card, then sol, then luna, '
          'then luna is marked, still with no effort.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');
        await pick(tester, 'sol');
        await pick(tester, 'luna');

        expect(marksOf(tester), 'luna / -');
      });

      testWidgets(
        'when Codex is picked on its card, then sol, then Claude again, '
        "then its rows are Claude's, Opus and high marked.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await takeOverWith(tester, 'Codex');
          await pick(tester, 'sol');
          await takeOverWith(tester, 'Claude');

          expect(marksOf(tester), 'Opus / high');
        },
      );

      testWidgets(
        'when Codex is picked on its card, then sol, then high, and a message is sent, '
        'then the line says Switched from Claude to Codex · sol, high, and the card marks both for Codex.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await pick(tester, 'sol');
          await pick(tester, 'high');

          await moveWith(tester, 'Look at it once more.');
          await openCard(tester);

          expect(
            (
              line: switchLineOf(tester),
              agent: agentRowOf(tester),
              marks: marksOf(tester),
            ),
            (
              line: 'Switched from Claude to Codex [Codex] · sol, high',
              agent: 'Codex ▾',
              marks: 'sol / high',
            ),
          );
        },
      );

      testWidgets(
        'when Codex is picked on its card, then sol, and a message is sent, '
        'then the line says Switched from Claude to Codex · sol.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await pick(tester, 'sol');

          await moveWith(tester, 'Look at it once more.');

          expect(
            switchLineOf(tester),
            'Switched from Claude to Codex [Codex] · sol',
          );
        },
      );

      testWidgets('when Grok is picked on its card, and then Composer, '
          'then Composer is marked, with no effort.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Grok');
        await pick(tester, 'Composer');

        expect(marksOf(tester), 'Composer / -');
      });

      testWidgets('when Grok is picked on its card, and then low, '
          'then low is marked, on no model.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Grok');
        await pick(tester, 'low');

        expect(marksOf(tester), '- / low');
      });

      testWidgets(
        'when Antigravity is picked on its card, and then Hydrogen, '
        'then Hydrogen is marked, at low, its lowest, as the server fills it in.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await takeOverWith(tester, 'Antigravity');
          await pick(tester, 'Hydrogen');

          expect(marksOf(tester), 'Hydrogen / low');
        },
      );

      testWidgets(
        'when Antigravity is picked on its card, and then high, '
        'then high is marked, on Helium, the first that takes it, as the server fills it in.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await takeOverWith(tester, 'Antigravity');
          await pick(tester, 'high');

          expect(marksOf(tester), 'Helium / high');
        },
      );

      testWidgets(
        'when Codex is picked on its card, and then sol, which the server refuses with "sol isn\'t one of codex\'s models", '
        "then sol is marked no more, and the card's foot says why.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          backend.agentPickRefusals.add("sol isn't one of codex's models");

          await pick(tester, 'sol');
          tester.takeException();

          expect(
            (marks: marksOf(tester), foot: footOf(tester)),
            (marks: '- / -', foot: "sol isn't one of codex's models"),
          );
        },
      );

      testWidgets(
        'when Codex is picked on its card, then sol, which the server refuses, then luna, '
        "then the card's foot says again that Codex takes this chat over.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          backend.agentPickRefusals.add("sol isn't one of codex's models");
          await pick(tester, 'sol');
          tester.takeException();

          await pick(tester, 'luna');

          expect(
            footOf(tester),
            'Codex takes this chat over with your next message. '
            "Claude's session stays, for when you go back.",
          );
        },
      );

      testWidgets(
        'when Codex is picked on its card, then sol, which the server refuses, and the card is closed and opened again, '
        "then the card's foot says again that Codex takes this chat over.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          backend.agentPickRefusals.add("sol isn't one of codex's models");
          await pick(tester, 'sol');
          tester.takeException();

          await closeCard(tester);
          await openCard(tester);

          expect(
            footOf(tester),
            'Codex takes this chat over with your next message. '
            "Claude's session stays, for when you go back.",
          );
        },
      );

      testWidgets(
        'when low is picked for Claude itself, which the server refuses with "Opus takes no low now", '
        "then high is marked again, and the card's foot says why.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          backend.chatActRefusal = const Refused('Opus takes no low now');

          await pick(tester, 'low');
          tester.takeException();

          expect(
            (marks: marksOf(tester), foot: footOf(tester)),
            (marks: 'Opus / high', foot: 'Opus takes no low now'),
          );
        },
      );

      testWidgets(
        'when Codex is picked on its card, then sol, the card closed and the pointer rests on its avatar, '
        'then its tip says Codex · sol with your next message.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await takeOverWith(tester, 'Codex');
          await pick(tester, 'sol');
          await closeCard(tester);

          await restOn(tester, agentAvatar);

          expect(
            find.text('Codex · sol with your next message'),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Design pages open at rest on the desktop on Codex running sol · high, its coordinator role naming no model or effort, on a server that knows no default of Claude's,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = noDefaultsOn(
          AgentKind.codex,
          version: '0.130.0',
          runsOn: const RunsOn('sol', 'high'),
        ),
      );

      testWidgets('when Claude is picked on its card, and then Opus, '
          'then Opus is marked, with no effort.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Claude');
        await pick(tester, 'Opus');

        expect(marksOf(tester), 'Opus / -');
      });

      testWidgets('when Claude is picked on its card, and then max, '
          'then max is marked, on no model.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Claude');
        await pick(tester, 'max');

        expect(marksOf(tester), '- / max');
      });
    },
  );

  testWidgets(
    "Given Design pages on the desktop, which Claude had on Opus at max, and Codex has now, "
    'when Claude and then Haiku are picked on its card, '
    'then it marks Haiku, at max, the effort it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        AgentKind.claude,
        version: '2.1.356',
        runsOn: const RunsOn('Opus', 'max'),
      );
      await openDesignPages(tester, backend);
      await openCard(tester);
      await takeOverWith(tester, 'Codex');
      await moveWith(tester, 'Look at it once more.');
      await openCard(tester);

      await takeOverWith(tester, 'Claude');
      await pick(tester, 'Haiku');

      expect(marksOf(tester), 'Haiku / max');
    },
  );

  testWidgets(
    "Given Design pages on the desktop, which Claude had on Opus at max, and Codex has now, "
    'when Claude and then low are picked on its card, '
    'then it marks low, on Opus, the model it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        AgentKind.claude,
        version: '2.1.356',
        runsOn: const RunsOn('Opus', 'max'),
      );
      await openDesignPages(tester, backend);
      await openCard(tester);
      await takeOverWith(tester, 'Codex');
      await moveWith(tester, 'Look at it once more.');
      await openCard(tester);

      await takeOverWith(tester, 'Claude');
      await pick(tester, 'low');

      expect(marksOf(tester), 'Opus / low');
    },
  );

  testWidgets(
    "Given Design pages on the desktop, which Codex had on sol at xhigh, and Claude has now, "
    'when Codex and then luna are picked on its card, '
    'then it marks luna, at xhigh, the effort it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        AgentKind.codex,
        version: '0.130.0',
        runsOn: const RunsOn('sol', 'xhigh'),
      );
      await openDesignPages(tester, backend);
      await openCard(tester);
      await takeOverWith(tester, 'Claude');
      await moveWith(tester, 'Look at it once more.');
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      await pick(tester, 'luna');

      expect(marksOf(tester), 'luna / xhigh');
    },
  );

  testWidgets(
    "Given Design pages on the desktop, which Codex had on sol at xhigh, and Claude has now, "
    'when Codex and then low are picked on its card, '
    'then it marks low, on sol, the model it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        AgentKind.codex,
        version: '0.130.0',
        runsOn: const RunsOn('sol', 'xhigh'),
      );
      await openDesignPages(tester, backend);
      await openCard(tester);
      await takeOverWith(tester, 'Claude');
      await moveWith(tester, 'Look at it once more.');
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      await pick(tester, 'low');

      expect(marksOf(tester), 'sol / low');
    },
  );

  testWidgets(
    "Given Design pages on the desktop, which Grok had on Composer at high, and Claude has now, "
    'when Grok and then 4.7 256k are picked on its card, '
    'then it marks 4.7 256k, at high, the effort it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        const AgentKind('grok'),
        version: '2.0.21',
        runsOn: const RunsOn('Composer', 'high'),
      );
      await openDesignPages(tester, backend);
      await openCard(tester);
      await takeOverWith(tester, 'Claude');
      await moveWith(tester, 'Look at it once more.');
      await openCard(tester);

      await takeOverWith(tester, 'Grok');
      await pick(tester, '4.7 256k');

      expect(marksOf(tester), '4.7 256k / high');
    },
  );

  testWidgets(
    "Given Design pages on the desktop, which Grok had on Composer at high, and Claude has now, "
    'when Grok and then low are picked on its card, '
    'then it marks low, on Composer, the model it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        const AgentKind('grok'),
        version: '2.0.21',
        runsOn: const RunsOn('Composer', 'high'),
      );
      await openDesignPages(tester, backend);
      await openCard(tester);
      await takeOverWith(tester, 'Claude');
      await moveWith(tester, 'Look at it once more.');
      await openCard(tester);

      await takeOverWith(tester, 'Grok');
      await pick(tester, 'low');

      expect(marksOf(tester), 'Composer / low');
    },
  );

  testWidgets(
    "Given Design pages on the desktop, which Antigravity had on Helium at medium, and Claude has now, "
    'when Antigravity and then Hydrogen are picked on its card, '
    'then it marks Hydrogen, at medium, the effort it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        const AgentKind('antigravity'),
        version: '1.5.22',
        runsOn: const RunsOn('Helium', 'medium'),
      );
      await openDesignPages(tester, backend);
      await openCard(tester);
      await takeOverWith(tester, 'Claude');
      await moveWith(tester, 'Look at it once more.');
      await openCard(tester);

      await takeOverWith(tester, 'Antigravity');
      await pick(tester, 'Hydrogen');

      expect(marksOf(tester), 'Hydrogen / medium');
    },
  );

  testWidgets(
    "Given Design pages on the desktop, which Antigravity had on Helium at medium, and Claude has now, "
    'when Antigravity and then high are picked on its card, '
    'then it marks high, on Helium, the model it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        const AgentKind('antigravity'),
        version: '1.5.22',
        runsOn: const RunsOn('Helium', 'medium'),
      );
      await openDesignPages(tester, backend);
      await openCard(tester);
      await takeOverWith(tester, 'Claude');
      await moveWith(tester, 'Look at it once more.');
      await openCard(tester);

      await takeOverWith(tester, 'Antigravity');
      await pick(tester, 'high');

      expect(marksOf(tester), 'Helium / high');
    },
  );
}
