import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/project_decisions.dart'
    show ChatDecisions;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough;
import '../support/phone_decision.dart' show showHome;
import '../support/waits_again.dart';

// What waits on you is ordered and dated by the wait that counts now, on the
// phone as on the desktop (A626; shell.md, *Needs you is what blocks*).

void main() {
  const asks = [ObservacoesWaits.p2Question, ObservacoesWaits.p3Question];
  final at1431 = DateTime(2026, 11, 6, 14, 31);

  group(
    "Given Observações' question of 13:00 back on you since 14:25, and Search's waiting since 14:15,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = waiting([
          p2Back(again: DateTime(2026, 11, 6, 14, 25)),
          searchAsks,
        ]),
      );

      testWidgets('when you look through Focus at 14:31, '
          "then Search, which waited longer, stands over Observações.", (
        tester,
      ) async {
        await showHome(tester, backend, at: at1431);

        await lookThrough(tester, 'Focus');

        expect(chatsIn(tester, ['Observações', 'Search']), [
          'Search',
          'Observações',
        ]);
      });

      testWidgets('when you look through Focus at 14:31, '
          "then Observações has waited for 6 minutes.", (tester) async {
        await showHome(tester, backend, at: at1431);

        await lookThrough(tester, 'Focus');

        expect(rowReads(tester, 'Observações').time, '6 min');
      });
    },
  );

  testWidgets(
    "Given Observações' P2 of 13:00 back on you since 14:25, and its P3 waiting since 14:12, "
    'when you open its Decisions, '
    'then they list P2, the newest to wait, over P3.',
    (tester) async {
      await showHome(
        tester,
        waiting([p2Back(again: DateTime(2026, 11, 6, 14, 25)), p3Waits]),
        at: at1431,
      );
      await showChat(tester, ChatState.observacoes.id);
      await settle(tester);

      await goThrough(tester, PanelKind.decisions);
      await settle(tester);

      expect(asksIn(tester, find.byType(ChatDecisions), asks), asks);
    },
  );
}
