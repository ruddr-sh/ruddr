import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/margin.dart';

import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_one_margin_test.dart' show marginBackend, resolvedBackend;
import '../shell/page_settled_questions_test.dart'
    show onWithA, p9Settled, settledOnA, tellP9;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;

// A page's settled questions stay in its list in the phone's sheet (L135):
// one that settles folds away from its Questions, and stands under the
// list's Resolved, above the resolved threads, with what settled it.

/// P9's row in the sheet's list.
Finder get p9Row =>
    inSheet(find.text('P9 · ${PagesPage.p9Question}', findRichText: true));

/// How far P10's row stands under P9's top in the sheet's list.
double underP9(WidgetTester tester) =>
    tester
        .getTopLeft(
          inSheet(
            find.text('P10 · ${PagesPage.p10Question}', findRichText: true),
          ),
        )
        .dy -
    tester.getTopLeft(p9Row).dy;

/// The list's Resolved, a filter as the margin's (A500).
Finder get resolvedInSheet => inSheet(find.text(ThreadsFilter.resolved.label));

/// Opens the page from Design pages' card on [backend], and takes the sheet
/// to its list.
Future<void> openList(WidgetTester tester, FakeBackend backend) async {
  await startPhoneWithPage(
    tester,
    backend,
    webWith(n4: n4OnPhone, n1: n1OnPhone),
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
}

void main() {
  readsSemantics();

  group(
    'Given Design pages open on the phone, the decisions page with P9 and P10 open on it and your two open notes, its sheet at its list,',
    () {
      late FakeBackend backend;

      setUp(() => backend = marginBackend());

      testWidgets('when P9 is settled on A, '
          'then midway its row is folding away from Questions.', (
        tester,
      ) async {
        await openList(tester, backend);
        final stood = underP9(tester);

        await tellP9(tester, backend, p9Settled);
        await tester.pump(midMotion);
        final midway = underP9(tester);

        expect(midway, inExclusiveRange(0, stood));
      });

      testWidgets('when P9 is settled on A, '
          'then the list counts the three still open, P9 not among them.', (
        tester,
      ) async {
        await openList(tester, backend);

        await tellP9(tester, backend, p9Settled);
        await letPageSettle(tester);

        expect(
          (title: wordsIn(tester, theSheet).first, p9: p9Row.evaluate().length),
          (title: 'Threads  3', p9: 0),
        );
      });

      testWidgets('when P9 is settled on A and Resolved is tapped, '
          'then its row under Resolved says Settled · A, '
          "and the option's title after what it's on.", (tester) async {
        await openList(tester, backend);

        await tellP9(tester, backend, p9Settled);
        await letPageSettle(tester);
        await tester.tap(resolvedInSheet);
        await letPageSettle(tester);

        expect(
          [
            p9Row,
            inSheet(find.text(settledOnA)),
            inSheet(find.text(onWithA)),
          ].map((each) => each.evaluate().length),
          [1, 1, 1],
        );
      });

      testWidgets(
        'when P9 is settled on A, Resolved is tapped and its row there tapped, '
        'then the sheet shows P9.',
        (tester) async {
          await openList(tester, backend);

          await tellP9(tester, backend, p9Settled);
          await letPageSettle(tester);
          await tester.tap(resolvedInSheet);
          await letPageSettle(tester);
          await tester.tap(p9Row);
          await letPageSettle(tester);

          final pane = tester.widget<DecisionPane>(
            inSheet(find.byType(DecisionPane)),
          );
          expect(pane.id, PagesPage.p9.id);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the decisions page with P9 and P10 open on it, n4 open and n1 resolved, its sheet at its list, '
    'when P9 is settled on A and Resolved is tapped, '
    "then P9's row stands above n1's under Resolved, its questions above its threads.",
    (tester) async {
      final backend = resolvedBackend();
      await openList(tester, backend);

      await tellP9(tester, backend, p9Settled);
      await letPageSettle(tester);
      await tester.tap(resolvedInSheet);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(p9Row).dy,
        lessThan(tester.getTopLeft(inSheet(find.text(PagesPage.noteWords))).dy),
      );
    },
  );

  group(
    'Given Design pages open on the phone, the decisions page with n4 open, n1 resolved and P9 settled on A, its sheet at its list, Resolved chosen,',
    () {
      Future<void> show(WidgetTester tester) async {
        final backend = resolvedBackend();
        await openList(tester, backend);
        await tellP9(tester, backend, p9Settled);
        await letPageSettle(tester);
        await tester.tap(resolvedInSheet);
        await letPageSettle(tester);
      }

      testWidgets('when it is captured in the light theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await show(tester);

        expect(await captureWindow(tester, 'l135/phone.light'), phoneDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await show(tester);

        expect(await captureWindow(tester, 'l135/phone.dark'), phoneDrawing);
      });
    },
  );
}
