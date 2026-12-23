import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/widgets/flash.dart' show FlashFade;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';

/// How strongly the patch's flash shows over what [words] are in, in the
/// side panel: its opacity, none once it settled.
double flashOver(WidgetTester tester, String words) {
  final flash = tester
      .widgetList<DecoratedBox>(
        find.ancestor(
          of: inPanel(find.text(words)),
          matching: find.byType(DecoratedBox),
        ),
      )
      .firstWhere((box) => box.position == DecorationPosition.foreground);
  return (flash.decoration as BoxDecoration).color!.a;
}

/// What the panel marks as changed, down it: the first words of the block
/// each mark stands in, but the mark's own.
List<String> markedIn(WidgetTester tester) => [
  for (final mark in inPanel(find.text('changed')).evaluate())
    wordsIn(
      tester,
      find
          .ancestor(
            of: find.byElementPredicate((element) => element == mark),
            matching: find.byType(FlashFade),
          )
          .first,
    ).firstWhere((words) => words != 'changed'),
];

/// P8's row at v2, the newest version you had seen [seen].
Decision p8AtV2Seen(int seen) =>
    DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: seen);

/// Tells the patch in P8's thread, still at v1, as the server does first
/// when P8's agent patches A at 14:38 (decision_service's patch), and lets
/// it reach the window.
Future<void> agentPatchesAInTheThread(
  WidgetTester tester,
  FakeBackend backend,
) async {
  backend.tellView(
    DecisionsPage.p8.id,
    DecisionsPage.p8View.copyWith(thread: [DecisionsPage.p8Patch]),
  );
  await deliver(tester);
}

/// Tells P8's agent's patch of A at 14:38 as the server does: the patch in
/// its thread first, which reaches the window, then its row at v2, for
/// which the window reads v2 again, which the test lets in.
Future<void> agentPatchesA(WidgetTester tester, FakeBackend backend) async {
  await agentPatchesAInTheThread(tester, backend);
  backend
    ..decisions = DecisionsPage.decisionsWith(
      DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 1),
    )
    ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Patched);
}

void main() {
  readsSemantics();

  group('Given P8 at v2, A patched since the v1 you had seen,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2Seen(1)),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
    );

    testWidgets('when it shows in the side panel, '
        'then A is marked changed.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(inOption('A. Docked, with Expand', 'changed'), findsOneWidget);
    });

    testWidgets('when it shows in the side panel, '
        'then B, which no patch changed, is not.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(inOption('B. Always its own window', 'changed'), findsNothing);
    });

    testWidgets('when it shows in the side panel and expands, '
        'then A is still marked changed.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      openDecision(tester, DecisionsPage.p8.id, expanded: true);
      await settle(tester);

      expect(inOption('A. Docked, with Expand', 'changed'), findsOneWidget);
    });

    testWidgets('when it shows in the side panel, P3 after it and P8 again, '
        'then A is no longer marked changed, as you saw v2.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      openDecision(tester, DecisionsPage.p3.id);
      await settle(tester);
      openDecision(tester, DecisionsPage.p8.id);
      await settle(tester);

      expect(inOption('A. Docked, with Expand', 'changed'), findsNothing);
    });
  });

  group(
    'Given P8 at v3, its question and its context patched since the v1 you had seen,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(latestVersion: 3, seenVersion: 1),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Reasked},
        ),
      );

      testWidgets('when it shows in the side panel, '
          'then both are marked changed, and neither option is.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        expect(markedIn(tester), [
          DecisionsPage.p8Reworded,
          DecisionsPage.p8NewContext,
        ]);
      });

      testWidgets('when it shows in the side panel and expands, '
          'then both are still marked changed.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        openDecision(tester, DecisionsPage.p8.id, expanded: true);
        await settle(tester);

        expect(markedIn(tester), [
          DecisionsPage.p8Reworded,
          DecisionsPage.p8NewContext,
        ]);
      });

      testWidgets('when it shows in the side panel, P3 after it and P8 again, '
          'then neither is marked changed, as you saw v3.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        openDecision(tester, DecisionsPage.p3.id);
        await settle(tester);
        openDecision(tester, DecisionsPage.p8.id);
        await settle(tester);

        expect(markedIn(tester), isEmpty);
      });
    },
  );

  testWidgets('Given P8 at v2, its v2 seen, '
      'when it shows in the side panel, '
      'then nothing is marked changed.', (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2Seen(2)),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
      DecisionsPage.p8.id,
    );

    expect(inPanel(find.text('changed')), findsNothing);
  });

  testWidgets('Given P8 at v2, A patched since the v1 you had seen, '
      'when it opens in the side panel, '
      'then A shows with no flash, as its patch came before.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2Seen(1)),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
    );
    await readDecisions(tester);

    openDecision(tester, DecisionsPage.p8.id);
    await tester.pump();
    await tester.pump();

    expect(flashOver(tester, 'Docked, with Expand'), 0);
  });

  group('Given P8 at v1 in the side panel, v1 seen,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(seenVersion: 1),
        ),
      ),
    );

    testWidgets('when its agent patches A, as v2, '
        'then A is marked changed.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await agentPatchesA(tester, backend);
      await deliver(tester);
      await settle(tester);

      expect(inOption('A. Docked, with Expand', 'changed'), findsOneWidget);
    });

    testWidgets('when its agent patches A, as v2, '
        'then halfway through A shows its flash, partly settled.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await agentPatchesA(tester, backend);
      await deliver(tester);
      final flashed = flashOver(tester, 'Docked, with Expand');
      await tester.pump(midMotion);
      final halfway = flashOver(tester, 'Docked, with Expand');

      expect(halfway, inExclusiveRange(0, flashed));
    });

    testWidgets('when its agent patches A, as v2, '
        "then the flash has settled within motion.md's limit.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await agentPatchesA(tester, backend);
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(flashOver(tester, 'Docked, with Expand'), 0);
    });

    testWidgets(
      'when its agent patches A and the patch comes in its thread before v2, '
      'then A, still as v1 has it, does not flash.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await agentPatchesAInTheThread(tester, backend);

        expect(flashOver(tester, 'Docked, with Pop out'), 0);
      },
    );

    testWidgets('when its agent patches A, as v2, '
        'then B, which the patch left, does not flash.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await agentPatchesA(tester, backend);
      await deliver(tester);

      expect(flashOver(tester, 'Always its own window'), 0);
    });

    testWidgets('when its agent patches the question, as v2, '
        'then halfway through the question shows its flash, partly settled.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      backend.tellView(
        DecisionsPage.p8.id,
        DecisionView(
          version: 2,
          blocks: [
            const DecisionBlock(
              id: 'q',
              text: "Where does the live app's window go, docked?",
            ),
            ...DecisionsPage.p8View.blocks.skip(1),
          ],
          captures: DecisionsPage.p8Captures,
          thread: [
            DecisionEntry(
              kind: DecisionEntryKind.patch,
              at: DateTime(2026, 11, 6, 14, 38),
              version: 2,
              block: 'q',
            ),
          ],
        ),
      );
      await deliver(tester);
      final question = "Where does the live app's window go, docked?";
      final flashed = flashOver(tester, question);
      await tester.pump(midMotion);
      final halfway = flashOver(tester, question);

      expect(halfway, inExclusiveRange(0, flashed));
    });
  });

  testWidgets('Given reduced motion, P8 at v1 in the side panel, v1 seen, '
      'when its agent patches A, as v2, '
      'then one frame shows A settled, with no flash, and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = DecisionsPage.backend(
      decisions: DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(seenVersion: 1),
      ),
    );
    await showDecision(tester, backend, DecisionsPage.p8.id);

    await agentPatchesA(tester, backend);
    await deliver(tester);

    expect(
      (flashOver(tester, 'Docked, with Expand'), tester.hasRunningAnimations),
      (0, false),
    );
  });
}
