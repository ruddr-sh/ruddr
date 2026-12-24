import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/app.dart' show deliver;
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/threads.dart' show restOn;
import 'background_command_test.dart' show stripTextsOf;
import 'team_test.dart' show openStrip, stripRowOf, withMember;

// The team's strip says each member's model and effort in place of Claude
// or Codex, read-only (picker.md, p4; design page 12's `.strip-row`), and
// while a pick waits, an arrow, then what comes, in ink, what it runs on
// meanwhile in its tip; as it applies, its word and its step say so,
// compacting, then switching (polish.md, *9*; design page 40, `#d-pick`).

/// [text] in the strip's row of the member named [name].
Finder inStripRow(String name, String text) =>
    find.descendant(of: stripRowOf(name), matching: find.text(text));

void main() {
  testWidgets(
    "Given Search's team at rest, its implementer on Codex running terra · high, "
    "when Search's strip opens, "
    "then the implementer's row says terra · high.",
    (tester) async {
      final backend = FakeBackend(
        chats: withMember(
          TeamState.atRest,
          TeamState.implementer.copyWith(runsOn: const RunsOn('terra', 'high')),
        ),
      );

      await openStrip(tester, TeamState.search.id, backend: backend);

      expect(inStripRow('implementer', 'terra · high'), findsOneWidget);
    },
  );

  group(
    "Given Search's team, its implementer working on terra · high with sol · high picked to run on from its next turn,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.implementer.copyWith(
              state: AgentState.working,
              runsOn: const RunsOn('terra', 'high'),
              pick: const RunsOn('sol', 'high'),
            ),
          ),
        ),
      );

      testWidgets(
        "when Search's strip opens, "
        "then the implementer's row says → sol · high in place of terra · high.",
        (tester) async {
          await openStrip(tester, TeamState.search.id, backend: backend);

          expect(
            (
              arrow: inStripRow('implementer', '→').evaluate().length,
              comes: inStripRow('implementer', 'sol · high').evaluate().length,
              runs: inStripRow('implementer', 'terra · high').evaluate().length,
            ),
            (arrow: 1, comes: 1, runs: 0),
          );
        },
      );

      testWidgets("when the pointer rests on sol · high in Search's strip, "
          'then its tip says it runs on terra · high until its turn ends.', (
        tester,
      ) async {
        await openStrip(tester, TeamState.search.id, backend: backend);

        await restOn(tester, inStripRow('implementer', 'sol · high'));

        expect(
          tipSays(
            inStripRow('implementer', 'sol · high'),
            'Runs on terra · high until its turn ends',
          ),
          findsOneWidget,
        );
      });

      testWidgets("when Search's strip is open and the pick applies, "
          "then the implementer's row says sol · high, with no arrow.", (
        tester,
      ) async {
        await openStrip(tester, TeamState.search.id, backend: backend);

        backend.applyPick(TeamState.implementer.id);
        await settle(tester);

        expect(
          (
            arrow: inStripRow('implementer', '→').evaluate().length,
            runs: inStripRow('implementer', 'sol · high').evaluate().length,
          ),
          (arrow: 0, runs: 1),
        );
      });
    },
  );

  group(
    "Given Search's implementer at rest on terra · high at 182k of its window, the compaction its pick of sol · high asked for running,",
    () {
      late FakeBackend backend;
      final compacting = TeamState.implementer.copyWith(
        runsOn: const RunsOn('terra', 'high'),
        pick: const RunsOn('sol', 'high'),
        pickStep: PickStep.compacting,
        compactingSince: DateTime(2026, 11, 6, 14, 28),
        context: const AgentContext(tokens: 182000, window: 600000),
      );

      setUp(
        () => backend = FakeBackend(
          chats: withMember(TeamState.atRest, compacting),
        ),
      );

      testWidgets(
        "when Search's strip opens, "
        "then the implementer's row reads → sol · high, compacting, Compacting 182k, then switching.",
        (tester) async {
          await openStrip(tester, TeamState.search.id, backend: backend);

          expect(stripTextsOf(tester, 'implementer').sublist(0, 5), [
            'implementer',
            '→',
            'sol · high',
            'compacting',
            'Compacting 182k, then switching',
          ]);
        },
      );

      testWidgets(
        "when Search's strip is open and its compaction ends, the pick's commands going in, "
        "then the implementer's row reads → sol · high, switching, Switching to sol · high.",
        (tester) async {
          await openStrip(tester, TeamState.search.id, backend: backend);

          backend.chats = withMember(
            TeamState.atRest,
            compacting.copyWith(
              pickStep: PickStep.switching,
              compactingSince: null,
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(stripTextsOf(tester, 'implementer').sublist(0, 5), [
            'implementer',
            '→',
            'sol · high',
            'switching',
            'Switching to sol · high',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given Search's implementer at rest on terra · high, its chat's compaction off, its pick of sol · high going in with no compaction first, "
    "when Search's strip opens, "
    "then the implementer's row reads → sol · high, switching, Switching to sol · high.",
    (tester) async {
      final backend = FakeBackend(
        chats: withMember(
          TeamState.atRest,
          TeamState.implementer.copyWith(
            autoCompact: false,
            runsOn: const RunsOn('terra', 'high'),
            pick: const RunsOn('sol', 'high'),
            pickStep: PickStep.switching,
          ),
        ),
      );

      await openStrip(tester, TeamState.search.id, backend: backend);

      expect(stripTextsOf(tester, 'implementer').sublist(0, 5), [
        'implementer',
        '→',
        'sol · high',
        'switching',
        'Switching to sol · high',
      ]);
    },
  );

  group(
    "Given Search's implementer working on terra · high with the role reviewer given it, which waits for its next launch,",
    () {
      late FakeBackend backend;
      final given = TeamState.implementer.copyWith(
        state: AgentState.working,
        runsOn: const RunsOn('terra', 'high'),
        takesRole: const TakenRole('reviewer'),
      );

      setUp(
        () => backend = FakeBackend(chats: withMember(TeamState.atRest, given)),
      );

      testWidgets("when Search's strip opens, "
          "then the implementer's row says → reviewer.", (tester) async {
        await openStrip(tester, TeamState.search.id, backend: backend);

        expect(
          (
            arrow: inStripRow('implementer', '→').evaluate().length,
            comes: inStripRow('implementer', 'reviewer').evaluate().length,
          ),
          (arrow: 1, comes: 1),
        );
      });

      testWidgets(
        "when Search's strip is open and its turn ends, its relaunch for the role under way, "
        "then the implementer's row reads → reviewer, switching, Switching to reviewer.",
        (tester) async {
          await openStrip(tester, TeamState.search.id, backend: backend);

          backend.chats = withMember(
            TeamState.atRest,
            given.copyWith(
              state: AgentState.idle,
              pausing: true,
              pickStep: PickStep.switching,
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(stripTextsOf(tester, 'implementer').sublist(0, 5), [
            'implementer',
            '→',
            'reviewer',
            'switching',
            'Switching to reviewer',
          ]);
        },
      );
    },
  );

  group(
    "Given Search's team, its implementer on Codex running terra · high with Claude on Opus · high waiting to take it over in its own role (A458),",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.implementer.copyWith(
              runsOn: const RunsOn('terra', 'high'),
              nextAgent: NextAgent(
                AgentKind.claude,
                runsOn: const RunsOn('Opus', 'high'),
                role: TeamState.implementer.role,
              ),
            ),
          ),
        ),
      );

      testWidgets(
        "when Search's strip opens, "
        "then the implementer's row says → Claude · Opus · high in place of terra · high.",
        (tester) async {
          await openStrip(tester, TeamState.search.id, backend: backend);

          expect(
            (
              arrow: inStripRow('implementer', '→').evaluate().length,
              comes: inStripRow(
                'implementer',
                'Claude · Opus · high',
              ).evaluate().length,
              runs: inStripRow('implementer', 'terra · high').evaluate().length,
            ),
            (arrow: 1, comes: 1, runs: 0),
          );
        },
      );

      testWidgets(
        "when the pointer rests on Claude · Opus · high in Search's strip, "
        'then its tip says it runs on Codex · terra · high until its next message.',
        (tester) async {
          await openStrip(tester, TeamState.search.id, backend: backend);

          await restOn(
            tester,
            inStripRow('implementer', 'Claude · Opus · high'),
          );

          expect(
            tipSays(
              inStripRow('implementer', 'Claude · Opus · high'),
              'Runs on Codex · terra · high until its next message',
            ),
            findsOneWidget,
          );
        },
      );
    },
  );
}
