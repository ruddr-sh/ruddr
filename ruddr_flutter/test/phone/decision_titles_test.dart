import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decisions_view.dart' show inView;
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart' show setWindowSize;

// A row of a project's Decisions with no answer to show gives that column's
// room to its question, and those with one keep theirs in line (L722).

/// Shows kestrel's Decisions, those of [backend], on a tablet or an unfolded
/// phone [size] large.
Future<void> showDecisionsAt(
  WidgetTester tester,
  FakeBackend backend,
  Size size,
) async {
  setWindowSize(tester, size);
  await pumpApp(tester, backend: backend, onPhone: true);
  await readDecisions(tester);
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.decisions);
}

/// The row's words that read [words], of the list.
Finder said(String words) => inView(find.text(words));

/// Whether [words] show whole, with no … at their end.
bool isWhole(WidgetTester tester, String words) => !tester
    .renderObject<RenderParagraph>(
      find.descendant(of: said(words), matching: find.byType(RichText)),
    )
    .didExceedMaxLines;

void main() {
  group(
    "Given kestrel's P8 waiting on you with no answer to show, P10 you answered A, and Brief's P1, which goes on with A,",
    () {
      const waiting = "Where does the live app's window go?";
      const answered = 'Which machine figures does the bar show?';
      const goesOn = 'goes on with A · No, editing stays in VS Code';
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsView.backend(
          decisions: [
            DecisionsPage.p8.copyWith(question: waiting),
            DecisionsPage.p10.copyWith(
              question: answered,
              waitsOn: () => WaitsOn.agent,
              answered: () => const [TitledOption('A', 'Both')],
            ),
            DecisionsView.reviewScreen,
          ],
        ),
      );

      /// Where the answers of P10 and Brief's P1 start across the screen.
      ({double p10, double p1}) answersStart(WidgetTester tester) => (
        p10: tester
            .getTopLeft(inView(find.textContaining('you answered A')))
            .dx,
        p1: tester.getTopLeft(said(goesOn)).dx,
      );

      testWidgets('when its Decisions show 800 wide, '
          "then P8's question shows whole, over the answers' column.", (
        tester,
      ) async {
        await showDecisionsAt(tester, backend, const Size(800, 1280));

        expect(isWhole(tester, waiting), isTrue);
        expect(
          tester.getTopRight(said(waiting)).dx,
          greaterThan(answersStart(tester).p10),
        );
      });

      testWidgets('when its Decisions show 800 wide, '
          "then P10's answer and P1's start in line, after P10's question.", (
        tester,
      ) async {
        await showDecisionsAt(tester, backend, const Size(800, 1280));

        final starts = answersStart(tester);
        expect(starts.p10, starts.p1);
        expect(tester.getTopRight(said(answered)).dx, lessThan(starts.p10));
      });

      testWidgets('when its Decisions show 841 wide, '
          "then P8's question shows whole, over the answers' column.", (
        tester,
      ) async {
        await showDecisionsAt(tester, backend, const Size(841, 673));

        expect(isWhole(tester, waiting), isTrue);
        expect(
          tester.getTopRight(said(waiting)).dx,
          greaterThan(answersStart(tester).p10),
        );
      });

      testWidgets('when its Decisions show 841 wide, '
          "then P10's answer and P1's start in line, after P10's question.", (
        tester,
      ) async {
        await showDecisionsAt(tester, backend, const Size(841, 673));

        final starts = answersStart(tester);
        expect(starts.p10, starts.p1);
        expect(tester.getTopRight(said(answered)).dx, lessThan(starts.p10));
      });

      testWidgets('when its Decisions show 1280 wide, '
          "then P8's question shows whole, over the answers' column.", (
        tester,
      ) async {
        await showDecisionsAt(tester, backend, const Size(1280, 800));

        expect(isWhole(tester, waiting), isTrue);
        expect(
          tester.getTopRight(said(waiting)).dx,
          greaterThan(answersStart(tester).p10),
        );
      });

      testWidgets('when its Decisions show 1280 wide, '
          "then P10's answer and P1's start in line, after P10's question.", (
        tester,
      ) async {
        await showDecisionsAt(tester, backend, const Size(1280, 800));

        final starts = answersStart(tester);
        expect(starts.p10, starts.p1);
        expect(tester.getTopRight(said(answered)).dx, lessThan(starts.p10));
      });
    },
  );
}
