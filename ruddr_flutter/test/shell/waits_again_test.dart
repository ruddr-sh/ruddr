import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/needs_you.dart' show NeedCard;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough;
import '../support/waits_again.dart';

// What waits on you is ordered and dated by the wait that counts now, since
// its agent last put it on you, in Focus, in the list's counts and in a
// chat's Decisions alike (A626; shell.md, *Needs you is what blocks*).

/// Starts the desktop on [backend] at 14:31.
Future<void> start(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, clock: drawingClock());
  await readDecisions(tester);
}

void main() {
  const asks = [ObservacoesWaits.p2Question, ObservacoesWaits.p3Question];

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
        await start(tester, backend);

        await lookThrough(tester, 'Focus');

        expect(chatsIn(tester, ['Observações', 'Search']), [
          'Search',
          'Observações',
        ]);
      });

      testWidgets('when you look through Focus at 14:31, '
          "then Observações has waited for 6 minutes.", (tester) async {
        await start(tester, backend);

        await lookThrough(tester, 'Focus');

        expect(rowReads(tester, 'Observações').time, '6 min');
      });
    },
  );

  testWidgets(
    "Given Observações' question of 13:00, back on you from a server that doesn't say since when, and Search's waiting since 14:15, "
    'when you look through Focus, '
    'then Observações stands over Search.',
    (tester) async {
      await start(tester, waiting([searchAsks, p2Back(again: null)]));

      await lookThrough(tester, 'Focus');

      expect(chatsIn(tester, ['Search', 'Observações']), [
        'Observações',
        'Search',
      ]);
    },
  );

  group(
    "Given Observações' P2 of 13:00 back on you since 14:25, and its P3 waiting since 14:12,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = waiting([
          p2Back(again: DateTime(2026, 11, 6, 14, 25)),
          p3Waits,
        ]),
      );

      testWidgets("when you rest on its row's counts, "
          'then the card lists P2, the newest to wait, over P3.', (
        tester,
      ) async {
        await start(tester, backend);

        await restOnRow(tester, 'Observações');

        expect(asksIn(tester, find.byType(NeedCard), asks), asks);
      });

      testWidgets("when you rest on its row's counts at 14:31, "
          'then P2 has waited for 6 minutes and P3 for 19.', (tester) async {
        await start(tester, backend);

        await restOnRow(tester, 'Observações');

        expect(cardLines(tester).where((line) => line.endsWith(' min')), [
          '6 min',
          '19 min',
        ]);
      });

      testWidgets('when you open its Decisions, '
          'then they list P2 over P3.', (tester) async {
        await start(tester, backend);
        await showChat(tester, ChatState.observacoes.id);

        await goThrough(tester, PanelKind.decisions);
        await settle(tester);

        expect(asksIn(tester, find.byType(SidePanelView), asks), asks);
      });
    },
  );

  testWidgets(
    "Given Observações' P2 of 14:10 back on you since 14:25, its P3 waiting since 14:12, and its check of 13:50 open, "
    "when you answer the check, "
    'then the panel passes on to P2, the newest to wait.',
    (tester) async {
      final check = DecisionsPage.screenCheck.copyWith(
        openedAt: DateTime(2026, 11, 6, 13, 50),
      );
      await start(
        tester,
        waiting([
          ObservacoesWaits.p2.copyWith(
            waitsSince: () => DateTime(2026, 11, 6, 14, 25),
          ),
          p3Waits,
          check,
        ]),
      );
      await showChat(tester, ChatState.observacoes.id);
      openDecision(tester, check.id);
      await settle(tester);

      await clickFoot(tester, 'Done');
      await settle(tester);

      expect(
        tester.widget<DecisionPane>(find.byType(DecisionPane)).id,
        ObservacoesWaits.p2.id,
      );
    },
  );
}
