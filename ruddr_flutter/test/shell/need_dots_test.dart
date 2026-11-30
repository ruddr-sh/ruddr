import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';

// The dot on a row of Needs you or Not blocking, in round 2 of design page 2
// (round2.html, rlist 10; A67b's answer 2): once its agent changes the
// row's count, by opening a decision, putting one back on you, or settling
// one, until you rest on the row or open it. A count you change yourself,
// by answering, makes none.

/// The row of Needs you or Not blocking with a line that reads [line].
Finder needOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(NeedRow));

/// The mark on the avatar of the row with a line that reads [line].
AvatarMark? rowMarkOf(WidgetTester tester, String line) => tester
    .widget<Avatar>(
      find.descendant(of: needOf(line), matching: find.byType(Avatar)),
    )
    .mark;

/// Starts the desktop on [backend] and lets it read the decisions.
Future<void> startOn(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
}

/// Tells [decisions] as the server does once an agent changed them, and
/// lets the rail show it.
Future<void> agentsChange(
  WidgetTester tester,
  FakeBackend backend,
  List<Decision> decisions,
) async {
  backend.decisions = decisions;
  await readDecisions(tester);
  await settle(tester);
}

const designPagesRow = 'Design pages · herdr';
const briefRow = 'Brief · herdr';

void main() {
  group('Given P3 waiting on you in Brief and P8 in Design pages,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: [DecisionsPage.p3, DecisionsPage.p8],
      ),
    );

    testWidgets('when the rail first shows, '
        "then Design pages' row has no dot.", (tester) async {
      await startOn(tester, backend);

      expect(rowMarkOf(tester, designPagesRow), isNull);
    });

    testWidgets("when Design pages' agent opens P10, "
        "then Design pages' row has the dot.", (tester) async {
      await startOn(tester, backend);

      await agentsChange(tester, backend, [
        DecisionsPage.p3,
        DecisionsPage.p8,
        DecisionsPage.p10,
      ]);

      expect(rowMarkOf(tester, designPagesRow), AvatarMark.need);
    });

    testWidgets("when Design pages' agent opens P10, "
        "then Brief's row has none.", (tester) async {
      await startOn(tester, backend);

      await agentsChange(tester, backend, [
        DecisionsPage.p3,
        DecisionsPage.p8,
        DecisionsPage.p10,
      ]);

      expect(rowMarkOf(tester, briefRow), isNull);
    });

    testWidgets(
      "when Design pages' agent opens P10 and then the mouse rests on its row, "
      'then the dot goes.',
      (tester) async {
        await startOn(tester, backend);

        await agentsChange(tester, backend, [
          DecisionsPage.p3,
          DecisionsPage.p8,
          DecisionsPage.p10,
        ]);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(needOf(designPagesRow)));
        await tester.pump(NeedRow.rest);
        await settle(tester);

        expect(rowMarkOf(tester, designPagesRow), isNull);
      },
    );

    testWidgets(
      "when Design pages' agent opens P10 and then the mouse passes over its row without resting, "
      'then the dot stays.',
      (tester) async {
        await startOn(tester, backend);

        await agentsChange(tester, backend, [
          DecisionsPage.p3,
          DecisionsPage.p8,
          DecisionsPage.p10,
        ]);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(needOf(designPagesRow)));
        await tester.pump(NeedRow.rest ~/ 2);
        await mouse.moveTo(Offset.zero);
        await tester.pump(NeedRow.rest);

        expect(rowMarkOf(tester, designPagesRow), AvatarMark.need);
      },
    );

    testWidgets(
      "when Design pages' agent opens P10 and then its row is clicked, "
      'then the dot goes.',
      (tester) async {
        await startOn(tester, backend);

        await agentsChange(tester, backend, [
          DecisionsPage.p3,
          DecisionsPage.p8,
          DecisionsPage.p10,
        ]);
        await tester.tap(needOf(designPagesRow));
        await settle(tester);

        expect(rowMarkOf(tester, designPagesRow), isNull);
      },
    );

    testWidgets(
      "when Observações's agent opens its question, going on without you, "
      "then Observações's row in Not blocking has the dot.",
      (tester) async {
        await startOn(tester, backend);

        await agentsChange(tester, backend, [
          DecisionsPage.p3,
          DecisionsPage.p8,
          DecisionsPage.observacoesQuestion,
        ]);

        expect(
          rowMarkOf(tester, 'Observações · field_notebook'),
          AvatarMark.need,
        );
      },
    );
  });

  group('Given P8 and P10 waiting on you in Design pages,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: [DecisionsPage.p8, DecisionsPage.p10],
      ),
    );

    testWidgets('when its agent settles P8, '
        "then Design pages' row has the dot.", (tester) async {
      await startOn(tester, backend);

      await agentsChange(tester, backend, [
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
        DecisionsPage.p10,
      ]);

      expect(rowMarkOf(tester, designPagesRow), AvatarMark.need);
    });

    testWidgets('when you answer P8 A in the side panel, '
        "then Design pages' row has no dot.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);
      await clickFoot(tester, 'Answer A');
      await settle(tester);

      expect(rowMarkOf(tester, designPagesRow), isNull);
    });
  });

  testWidgets(
    'Given P8 answered A, waiting on Design pages, and P10 waiting on you there, '
    'when its agent replies to P8, '
    "then Design pages' row has the dot.",
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: [
          DecisionsPage.p8.copyWith(
            waitsOn: () => WaitsOn.agent,
            answered: () => const [TitledOption('A', 'Docked, with Pop out')],
          ),
          DecisionsPage.p10,
        ],
      );
      await startOn(tester, backend);

      backend.replyToDecision(DecisionsPage.p8.id, 'Docked at which width?');
      await readDecisions(tester);
      await settle(tester);

      expect(rowMarkOf(tester, designPagesRow), AvatarMark.need);
    },
  );

  group('Given P8 waiting on you in Design pages, on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend(decisions: [DecisionsPage.p8]));

    testWidgets("when Design pages' agent opens P10, "
        "then Design pages' row on Home has the dot.", (tester) async {
      await showHome(tester, backend);

      await agentsChange(tester, backend, [
        DecisionsPage.p8,
        DecisionsPage.p10,
      ]);

      expect(rowMarkOf(tester, designPagesRow), AvatarMark.need);
    });

    testWidgets(
      "when Design pages' agent opens P10, and you tap its row and come back to Home, "
      'then the dot is gone.',
      (tester) async {
        await showHome(tester, backend);

        await agentsChange(tester, backend, [
          DecisionsPage.p8,
          DecisionsPage.p10,
        ]);
        await tapAndSettle(tester, needOf(designPagesRow));
        // Back goes up the levels Needs you leaves under the decision: its
        // chat's decisions, its chat, and then Home (A79).
        await tapAndSettle(tester, onDecision(find.bySemanticsLabel('Back')));
        await tester.binding.handlePopRoute();
        await settle(tester);
        await tester.binding.handlePopRoute();
        await settle(tester);

        expect(rowMarkOf(tester, designPagesRow), isNull);
      },
    );
  });
}
