import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../shell/agent_card_test.dart' show openCard, pick, tabOf;
import '../shell/next_agent_alone_test.dart'
    show marksOf, moveWith, noDefaultsOn;
import '../shell/next_agent_test.dart'
    show agentRowOf, closeCard, footOf, switchLineOf, takeOverWith;
import '../support/handover_fixtures.dart';
import 'compaction_test.dart' show openOnPhone;

// The model and the effort picked on the phone's sheet for the agent that
// takes a chat over (A526): the desktop's card, with the same marks and
// words (next_agent_alone_test.dart).

/// Opens Design pages on the phone at the page's time on [backend].
Future<void> openDesignPagesThere(WidgetTester tester, FakeBackend backend) =>
    openOnPhone(
      tester,
      backend,
      now: HandoverPage.now,
      row: 'Design pages · kestrel',
    );

void main() {
  group(
    "Given Design pages at rest on the phone, kestrel's coordinator on Claude running Opus · high, on a server that knows no default of Codex's,",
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
          await openDesignPagesThere(tester, backend);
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
        await openDesignPagesThere(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');
        await pick(tester, 'sol');

        expect(marksOf(tester), 'sol / -');
      });

      testWidgets('when Codex is picked on its card, and then high, '
          'then high is marked, on no model.', (tester) async {
        await openDesignPagesThere(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');
        await pick(tester, 'high');

        expect(marksOf(tester), '- / high');
      });

      testWidgets(
        'when Codex is picked on its card, then sol, then high, '
        'then both are marked, and the server is asked last for Codex on sol at high.',
        (tester) async {
          await openDesignPagesThere(tester, backend);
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
        await openDesignPagesThere(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Codex');
        await pick(tester, 'high');
        await pick(tester, 'sol');

        expect(marksOf(tester), 'sol / high');
      });

      testWidgets('when Codex is picked on its card, then sol, then luna, '
          'then luna is marked, still with no effort.', (tester) async {
        await openDesignPagesThere(tester, backend);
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
          await openDesignPagesThere(tester, backend);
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
          await openDesignPagesThere(tester, backend);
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
          await openDesignPagesThere(tester, backend);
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
        await openDesignPagesThere(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Grok');
        await pick(tester, 'Composer');

        expect(marksOf(tester), 'Composer / -');
      });

      testWidgets('when Grok is picked on its card, and then low, '
          'then low is marked, on no model.', (tester) async {
        await openDesignPagesThere(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Grok');
        await pick(tester, 'low');

        expect(marksOf(tester), '- / low');
      });

      testWidgets(
        'when Antigravity is picked on its card, and then Hydrogen, '
        'then Hydrogen is marked, at low, its lowest, as the server fills it in.',
        (tester) async {
          await openDesignPagesThere(tester, backend);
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
          await openDesignPagesThere(tester, backend);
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
          await openDesignPagesThere(tester, backend);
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
          await openDesignPagesThere(tester, backend);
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
          await openDesignPagesThere(tester, backend);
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
          await openDesignPagesThere(tester, backend);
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
    },
  );

  group(
    "Given Design pages at rest on the phone on Codex running sol · high, its coordinator role naming no model or effort, on a server that knows no default of Claude's,",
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
        await openDesignPagesThere(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Claude');
        await pick(tester, 'Opus');

        expect(marksOf(tester), 'Opus / -');
      });

      testWidgets('when Claude is picked on its card, and then max, '
          'then max is marked, on no model.', (tester) async {
        await openDesignPagesThere(tester, backend);
        await openCard(tester);

        await takeOverWith(tester, 'Claude');
        await pick(tester, 'max');

        expect(marksOf(tester), '- / max');
      });
    },
  );

  testWidgets(
    "Given Design pages on the phone, which Claude had on Opus at max, and Codex has now, "
    'when Claude and then Haiku are picked on its card, '
    'then it marks Haiku, at max, the effort it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        AgentKind.claude,
        version: '2.1.356',
        runsOn: const RunsOn('Opus', 'max'),
      );
      await openDesignPagesThere(tester, backend);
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
    "Given Design pages on the phone, which Claude had on Opus at max, and Codex has now, "
    'when Claude and then low are picked on its card, '
    'then it marks low, on Opus, the model it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        AgentKind.claude,
        version: '2.1.356',
        runsOn: const RunsOn('Opus', 'max'),
      );
      await openDesignPagesThere(tester, backend);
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
    "Given Design pages on the phone, which Codex had on sol at xhigh, and Claude has now, "
    'when Codex and then luna are picked on its card, '
    'then it marks luna, at xhigh, the effort it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        AgentKind.codex,
        version: '0.130.0',
        runsOn: const RunsOn('sol', 'xhigh'),
      );
      await openDesignPagesThere(tester, backend);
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
    "Given Design pages on the phone, which Codex had on sol at xhigh, and Claude has now, "
    'when Codex and then low are picked on its card, '
    'then it marks low, on sol, the model it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        AgentKind.codex,
        version: '0.130.0',
        runsOn: const RunsOn('sol', 'xhigh'),
      );
      await openDesignPagesThere(tester, backend);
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
    "Given Design pages on the phone, which Grok had on Composer at high, and Claude has now, "
    'when Grok and then 4.7 256k are picked on its card, '
    'then it marks 4.7 256k, at high, the effort it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        const AgentKind('grok'),
        version: '2.0.21',
        runsOn: const RunsOn('Composer', 'high'),
      );
      await openDesignPagesThere(tester, backend);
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
    "Given Design pages on the phone, which Grok had on Composer at high, and Claude has now, "
    'when Grok and then low are picked on its card, '
    'then it marks low, on Composer, the model it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        const AgentKind('grok'),
        version: '2.0.21',
        runsOn: const RunsOn('Composer', 'high'),
      );
      await openDesignPagesThere(tester, backend);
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
    "Given Design pages on the phone, which Antigravity had on Helium at medium, and Claude has now, "
    'when Antigravity and then Hydrogen are picked on its card, '
    'then it marks Hydrogen, at medium, the effort it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        const AgentKind('antigravity'),
        version: '1.5.22',
        runsOn: const RunsOn('Helium', 'medium'),
      );
      await openDesignPagesThere(tester, backend);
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
    "Given Design pages on the phone, which Antigravity had on Helium at medium, and Claude has now, "
    'when Antigravity and then high are picked on its card, '
    'then it marks high, on Helium, the model it kept.',
    (tester) async {
      final backend = noDefaultsOn(
        const AgentKind('antigravity'),
        version: '1.5.22',
        runsOn: const RunsOn('Helium', 'medium'),
      );
      await openDesignPagesThere(tester, backend);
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
