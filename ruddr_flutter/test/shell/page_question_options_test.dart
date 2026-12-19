import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/decision_panel.dart' show clickFoot, inOption, optionOf;
import '../support/motion.dart' show midMotion;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_margin_test.dart' show lineOf;
import 'page_one_margin_test.dart' show marginWeb;

// A page's question beside its drawing (asks/p1 A; decisions.md, *A page
// is published with its decision*): each option you pick takes the page
// to the state it's drawn in and reads On the page, the question's ring
// and line on its element there for a moment, then gone (n3); until you
// pick, the question is a focused card, its element ringed as a note's.
// The answer goes only as you send it.

/// P9's options, by their letters and titles.
const optionA = 'A. An overlay with its own instance';
const optionB = 'B. In the App tab';

/// The decisions page at v1 with [question] waiting on you on it, its view
/// [view].
FakeBackend drawnBackend(Decision question, DecisionView view) =>
    PagesPage.backend(
      row: PagesPage.page.copyWith(seenVersion: 1),
      questions: [question],
    )..tellView(question.id, view);

/// Shows the decisions page given the window on [backend], with P9 open
/// beside it, as its card's Open page opens it.
Future<FakePageWeb> openP9(WidgetTester tester, FakeBackend backend) async {
  final web = marginWeb();
  await startWithPage(tester, backend, web);
  await openPageExpanded(tester, shows: PageQuestionShows(PagesPage.p9.id));
  return web;
}

/// Clicks [option] of the question beside the page, and lets the page go
/// where it takes it.
Future<void> pick(WidgetTester tester, String option) async {
  await tester.tap(optionOf(option));
  await letPageSettle(tester);
}

/// Where the page went, in order, since it loaded: each state's address,
/// as `#d-card → #d-tryit`.
String wentOf(FakePageWeb web) =>
    [for (final went in web.shown.wentTo) went.address].join(' → ');

/// How many of [option]'s lines read On the page.
int onThePage(String option) =>
    inOption(option, 'On the page').evaluate().length;

/// The moment the ring and the line stand in an option's state: in, held,
/// then out.
final moment = Motion.full.short + Motion.holdFor + Motion.full.short;

void main() {
  readsSemantics();

  group(
    'Given the decisions page given the window, P9 open beside it, its A drawn at #d-card, its own state, and its B at #d-tryit,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = drawnBackend(
          PagesPage.p9,
          PagesPage.p9ViewDrawn(a: '#d-card', b: '#d-tryit'),
        ),
      );

      testWidgets(
        'when B is picked, '
        "then the page goes to #d-tryit, P9's element in the window's middle.",
        (tester) async {
          final web = await openP9(tester, backend);

          await pick(tester, optionB);

          expect(web.shown.wentTo.last, (
            address: '#d-tryit',
            path: PagesPage.p9.pageOn,
            text: null,
            covered: 0.0,
          ));
        },
      );

      testWidgets('when B is picked, '
          'then B reads On the page, and A not.', (tester) async {
        await openP9(tester, backend);

        await pick(tester, optionB);

        expect((a: onThePage(optionA), b: onThePage(optionB)), (a: 0, b: 1));
      });

      testWidgets(
        'when B and then A are picked, '
        'then the page goes back to #d-card, and A reads On the page, B not.',
        (tester) async {
          final web = await openP9(tester, backend);

          await pick(tester, optionB);
          await pick(tester, optionA);

          expect(
            (went: wentOf(web), a: onThePage(optionA), b: onThePage(optionB)),
            (went: '#d-card → #d-tryit → #d-card', a: 1, b: 0),
          );
        },
      );

      testWidgets(
        'when B is picked, and then picked again, which unpicks it, '
        'then the page stays at #d-tryit, where the first pick took it, and B no longer reads On the page.',
        (tester) async {
          final web = await openP9(tester, backend);

          await pick(tester, optionB);
          await pick(tester, optionB);

          expect(
            (went: wentOf(web), b: onThePage(optionB)),
            (went: '#d-card → #d-tryit', b: 0),
          );
        },
      );

      testWidgets('when B is picked, '
          'then nothing goes to the server.', (tester) async {
        await openP9(tester, backend);

        await pick(tester, optionB);

        expect(backend.decided, isEmpty);
      });

      testWidgets('when B is picked and Answer B is clicked, '
          'then your answer B goes to P9, as from any decision.', (
        tester,
      ) async {
        await openP9(tester, backend);

        await pick(tester, optionB);
        await clickFoot(tester, 'Answer B');

        expect(
          [
            for (final (id, entry) in backend.decided)
              (id, entry.kind, entry.options.join(', ')),
          ],
          [(PagesPage.p9.id, DecisionEntryKind.answer, 'B')],
        );
      });

      testWidgets('when B is picked, '
          "then P9's element takes a moment's ring, which fades.", (
        tester,
      ) async {
        final web = await openP9(tester, backend);

        await pick(tester, optionB);

        final layer = web.shown.layers.last;
        expect(
          (ring: layer.ring, moment: layer.ringMoment != null),
          (ring: (path: PagesPage.p9.pageOn!, text: ''), moment: true),
        );
      });

      testWidgets('when B and then A are picked, '
          "then A's ring is a moment of its own, apart from B's.", (
        tester,
      ) async {
        final web = await openP9(tester, backend);

        await pick(tester, optionB);
        final b = web.shown.layers.last.ringMoment;
        await pick(tester, optionA);
        final a = web.shown.layers.last.ringMoment;

        expect(
          (b: b != null, a: a != null, apart: a != b),
          (b: true, a: true, apart: true),
        );
      });

      testWidgets(
        "when B is picked while P9's line stands whole to its element, and the frames pass to midway through motion.md's short time, "
        'then the line is fading in anew, from nothing.',
        (tester) async {
          final web = await openP9(tester, backend);
          final before = lineOf(tester)?.shown;

          await tester.tap(optionOf(optionB));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = lineOf(tester)?.shown;

          expect(web.shown.wentTo.last.address, '#d-tryit');
          expect(before, closeTo(1, 1e-6));
          expect(midway, inExclusiveRange(0, 1));
        },
      );

      testWidgets(
        'when B is picked and its moment passes, '
        "then P9's element has no ring and no line, nothing left on the drawing.",
        (tester) async {
          final web = await openP9(tester, backend);

          await pick(tester, optionB);
          await tester.pump(moment);
          await letPageSettle(tester);

          expect(
            (ring: web.shown.layers.last.ring, line: lineOf(tester)),
            (ring: null, line: null),
          );
        },
      );

      testWidgets('when P9 has stood open for as long as a moment, '
          "then its element keeps today's ring, which stays, and its line.", (
        tester,
      ) async {
        final web = await openP9(tester, backend);

        await tester.pump(moment);
        await letPageSettle(tester);

        final layer = web.shown.layers.last;
        expect(
          (ring: layer.ring, moment: layer.ringMoment),
          (ring: (path: PagesPage.p9.pageOn!, text: ''), moment: null),
        );
        expect(lineOf(tester)?.shown, closeTo(1, 1e-6));
      });

      testWidgets(
        'when B is picked, its moment passes, and the page goes on to #d-card itself, by its own tab, '
        "then P9's element takes today's ring again, which stays.",
        (tester) async {
          final web = await openP9(tester, backend);

          await pick(tester, optionB);
          await tester.pump(moment);
          await letPageSettle(tester);
          web.shown.tell(const PageAt(address: '#d-card'));
          await letPageSettle(tester);

          final layer = web.shown.layers.last;
          expect(
            (ring: layer.ring, moment: layer.ringMoment),
            (ring: (path: PagesPage.p9.pageOn!, text: ''), moment: null),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page given the window, P9 open beside it, its A drawn at #d-tryit and its B drawn nowhere, '
    'when B is picked, '
    'then the page stays where it opened, at #d-card, and B reads nothing of the page.',
    (tester) async {
      final web = await openP9(
        tester,
        drawnBackend(PagesPage.p9, PagesPage.p9ViewDrawn(a: '#d-tryit')),
      );

      await pick(tester, optionB);

      expect(
        (went: wentOf(web), b: onThePage(optionB)),
        (went: '#d-card', b: 0),
      );
    },
  );

  group(
    'Given the decisions page given the window, P9 of several choices open beside it, its A drawn at #d-tryit and its B at #d-card,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = drawnBackend(
          PagesPage.p9Several,
          PagesPage.p9ViewDrawn(a: '#d-tryit', b: '#d-card'),
        ),
      );

      testWidgets('when A and then B are ticked, '
          'then the page goes to #d-card, the state of B, ticked last.', (
        tester,
      ) async {
        final web = await openP9(tester, backend);

        await pick(tester, optionA);
        await pick(tester, optionB);

        expect(wentOf(web), '#d-card → #d-tryit → #d-card');
      });

      testWidgets('when A and then B are ticked, and B is unticked, '
          'then the page stays at #d-card, where B took it.', (tester) async {
        final web = await openP9(tester, backend);

        await pick(tester, optionA);
        await pick(tester, optionB);
        await pick(tester, optionB);

        expect(wentOf(web), '#d-card → #d-tryit → #d-card');
      });
    },
  );

  testWidgets(
    'Given reduced motion, the decisions page given the window, P9 open beside it, its A drawn at #d-card and its B at #d-tryit, '
    'when B is picked and its hold passes, '
    "then P9's element has no ring, and its line went with no fade.",
    (tester) async {
      setReducedMotion(tester);
      final web = await openP9(
        tester,
        drawnBackend(
          PagesPage.p9,
          PagesPage.p9ViewDrawn(a: '#d-card', b: '#d-tryit'),
        ),
      );

      await pick(tester, optionB);
      await tester.pump(Motion.holdFor);
      await tester.pump();
      await tester.pump();

      expect(
        (ring: web.shown.layers.last.ring, line: lineOf(tester)),
        (ring: null, line: null),
      );
    },
  );
}
