import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/margin.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_margin_test.dart' show n1Card, p9Card;
import 'page_one_margin_test.dart'
    show marginBackend, marginWeb, resolvedBackend, resolvedTab;

// A page's settled questions stay among its threads (L135): one that
// settles folds away from the open ones and stands under the margin's
// Resolved, a card as any other beside its element (patches/c6, rule 10),
// with what settled it, as a resolved thread does; the bar's Threads
// doesn't count it, and a click shows it whole.

/// P9 as its agent settles it on A at 14:30.
final p9Settled = PagesPage.p9.copyWith(
  state: DecisionState.settled,
  chosen: const [TitledOption('A', 'An overlay with its own instance')],
  settledAt: DateTime(2026, 11, 6, 14, 30),
);

/// P9 as its agent withdraws it at 14:30.
final p9Withdrawn = PagesPage.p9.copyWith(
  state: DecisionState.withdrawn,
  withdrawnAt: DateTime(2026, 11, 6, 14, 30),
);

/// Where P9 stands once settled on A, as its card under the margin's
/// Resolved says it beside its question.
const settledOnA = 'Settled · A';

/// P9's line under its question once settled on A: what it's on, then the
/// option chosen.
const onWithA = 'From the card · An overlay with its own instance';

/// Tells, as the server does, that [backend]'s P9 is now [p9], and lets
/// the window hear it.
Future<void> tellP9(
  WidgetTester tester,
  FakeBackend backend,
  Decision p9,
) async {
  backend.decisions = [
    for (final each in backend.decisions) each.id == p9.id ? p9 : each,
  ];
  await deliver(tester);
}

/// [finder]'s widgets in the margin, as its Resolved shows them.
Finder inResolved(Finder finder) => inMargin(finder);

/// How much of [card] shows as it opens or folds: the height of what
/// grows it.
double grownOf(WidgetTester tester, Finder card) => tester
    .getSize(find.ancestor(of: card, matching: find.byType(Grow)).first)
    .height;

void main() {
  readsSemantics();

  group(
    'Given v1 given the window, its threads beside it, P9 and P10 open on it, and your two open notes,',
    () {
      late FakeBackend backend;

      setUp(() => backend = marginBackend());

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, backend, marginWeb());
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets("when P9 is settled on A and the margin's Resolved chosen, "
          "then P9's card stands among the margin's cards.", (tester) async {
        await show(tester);

        await tellP9(tester, backend, p9Settled);
        await letPageSettle(tester);
        await tester.tap(resolvedTab);
        await letPageSettle(tester);

        expect(p9Card, findsOneWidget);
      });

      testWidgets('when P9 is settled on A, '
          "then midway its card is folding away at the top it stood at.", (
        tester,
      ) async {
        await show(tester);
        final stood = tester.getRect(p9Card);

        await tellP9(tester, backend, p9Settled);
        await tester.pump(midMotion);
        final midway = tester.getRect(p9Card);

        expect(midway.top, stood.top);
        expect(grownOf(tester, p9Card), inExclusiveRange(0, stood.height));
      });

      testWidgets('when P9 is settled on A, '
          "then by motion.md's limit its card is gone from the margin.", (
        tester,
      ) async {
        await show(tester);

        await tellP9(tester, backend, p9Settled);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(p9Card, findsNothing);
      });

      testWidgets(
        'when P9 is settled on A, '
        "then the bar's Threads counts the two that still wait on you, P10 and n4.",
        (tester) async {
          await show(tester);

          await tellP9(tester, backend, p9Settled);
          await letPageSettle(tester);

          expect(
            [
              inPageBar(find.text('3')),
              inPageBar(find.text('2')),
            ].map((each) => each.evaluate().length),
            [1, 1],
          );
        },
      );

      testWidgets("when P9 is settled on A and the margin's Resolved chosen, "
          'then its card says Settled · A, '
          "and the option's title after what it's on.", (tester) async {
        await show(tester);

        await tellP9(tester, backend, p9Settled);
        await letPageSettle(tester);
        await tester.tap(resolvedTab);
        await letPageSettle(tester);

        expect(
          [
            inResolved(find.text(settledOnA)),
            inResolved(find.text(onWithA)),
          ].map((each) => each.evaluate().length),
          [1, 1],
        );
      });

      testWidgets("when P9 is settled on A and the margin's Resolved chosen, "
          'then its card shows its question whole.', (tester) async {
        await show(tester);

        await tellP9(tester, backend, p9Settled);
        await letPageSettle(tester);
        await tester.tap(resolvedTab);
        await letPageSettle(tester);

        expect(
          tester
              .renderObject<RenderParagraph>(
                inResolved(
                  find.text('P9 · ${PagesPage.p9Question}', findRichText: true),
                ),
              )
              .didExceedMaxLines,
          isFalse,
        );
      });

      testWidgets(
        "when P9 is settled on A, the margin's Resolved chosen and its card there clicked, "
        "then the margin shows P9, ‹ Threads at the margin's head.",
        (tester) async {
          await show(tester);

          await tellP9(tester, backend, p9Settled);
          await letPageSettle(tester);
          await tester.tap(resolvedTab);
          await letPageSettle(tester);
          await tester.tap(inResolved(p9Card));
          await letPageSettle(tester);

          final pane = tester.widget<DecisionPane>(find.byType(DecisionPane));
          expect((pane.id, pane.onPage), (PagesPage.p9.id, true));
          expect(
            inMargin(find.bySemanticsLabel('Back to Threads')),
            findsOneWidget,
          );
        },
      );

      testWidgets("when P9 is withdrawn and the margin's Resolved chosen, "
          'then its card says Withdrawn.', (tester) async {
        await show(tester);

        await tellP9(tester, backend, p9Withdrawn);
        await letPageSettle(tester);
        await tester.tap(resolvedTab);
        await letPageSettle(tester);

        expect(inResolved(find.text('Withdrawn')), findsOneWidget);
      });
    },
  );

  group(
    'Given v1 given the window, its threads beside it, P9 and P10 open on it, n4 open and n1 resolved, its Resolved chosen,',
    () {
      late FakeBackend backend;

      setUp(() => backend = resolvedBackend());

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, backend, marginWeb());
        await openPageExpanded(tester);
        await openThreads(tester);
        await tester.tap(resolvedTab);
        await letPageSettle(tester);
      }

      testWidgets('when P9 is settled on A, '
          'then midway its card opens in where it stands.', (tester) async {
        await show(tester);

        await tellP9(tester, backend, p9Settled);
        await tester.pump(midMotion);
        final midway = grownOf(tester, inResolved(p9Card));
        await letPageSettle(tester);

        expect(
          midway,
          inExclusiveRange(0, grownOf(tester, inResolved(p9Card))),
        );
      });

      testWidgets('when P9 is settled on A, '
          "then P9's card stands above n1's, each beside its element.", (
        tester,
      ) async {
        await show(tester);

        await tellP9(tester, backend, p9Settled);
        await letPageSettle(tester);

        expect(
          tester.getTopLeft(inResolved(p9Card)).dy,
          lessThan(tester.getTopLeft(inResolved(n1Card)).dy),
        );
      });
    },
  );

  testWidgets(
    'Given reduced motion and v1 given the window, its threads beside it, P9 and P10 open on it, and your two open notes, '
    'when P9 is settled on A, '
    'then one frame takes its card from the margin, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = marginBackend();
      await startWithPage(tester, backend, marginWeb());
      await openPageExpanded(tester);
      await openThreads(tester);

      await tellP9(tester, backend, p9Settled);
      await tester.pump();

      expect(p9Card, findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  group(
    'Given v1 given the window, its threads beside it, n4 open, n1 resolved and P9 settled on A, its Resolved chosen,',
    () {
      Future<void> show(WidgetTester tester) async {
        final backend = resolvedBackend();
        await startWithPage(tester, backend, marginWeb());
        await openPageExpanded(tester);
        await openThreads(tester);
        await tellP9(tester, backend, p9Settled);
        await letPageSettle(tester);
        await tester.tap(resolvedTab);
        await letPageSettle(tester);
      }

      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await show(tester);

        expect(
          await captureWindow(tester, 'l135/desktop.light'),
          desktopDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await show(tester);

        expect(
          await captureWindow(tester, 'l135/desktop.dark'),
          desktopDrawing,
        );
      });
    },
  );
}
