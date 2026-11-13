import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';

import '../support/fixtures.dart';
import '../support/motion.dart';
import 'team_test.dart' show openStrip, stripRowOf, withMember;

// The team's strip says each member's model and effort in place of Claude
// or Codex, read-only, with the ring while a pick waits (picker.md, p4;
// design page 12's `.strip-row`).

/// The ring in the strip's row of the member named [name].
Finder ringIn(String name) =>
    find.descendant(of: stripRowOf(name), matching: find.byType(PickRing));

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

      expect(
        find.descendant(
          of: stripRowOf('implementer'),
          matching: find.text('terra · high'),
        ),
        findsOneWidget,
      );
    },
  );

  group(
    "Given Search's team at rest, its implementer on terra · high with sol · high picked to run on from its next turn,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.implementer.copyWith(
              runsOn: const RunsOn('terra', 'high'),
              pick: const RunsOn('sol', 'high'),
            ),
          ),
        ),
      );

      testWidgets("when Search's strip opens, "
          "then the implementer's row wears the ring.", (tester) async {
        await openStrip(tester, TeamState.search.id, backend: backend);

        expect(ringIn('implementer'), findsOneWidget);
      });

      testWidgets("when Search's strip is open and the pick applies, "
          "then the implementer's row says sol · high.", (tester) async {
        await openStrip(tester, TeamState.search.id, backend: backend);

        backend.applyPick(TeamState.implementer.id);
        await settle(tester);

        expect(
          find.descendant(
            of: stripRowOf('implementer'),
            matching: find.text('sol · high'),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when Search's strip is open and the pick applies, "
          "then the implementer's ring folds away.", (tester) async {
        await openStrip(tester, TeamState.search.id, backend: backend);

        backend.applyPick(TeamState.implementer.id);
        await settle(tester);

        expect(ringIn('implementer'), findsNothing);
      });
    },
  );
}
