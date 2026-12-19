import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show agentWithdraws;
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'decisions_test.dart' show drawDecision;
import 'pages_test.dart' show drawPage;

// Withdrawn decisions and dropped pages (A72): P8 withdrawn, its card in
// Design pages and its panel; Larch's Decisions view with its Home P1
// withdrawn; the decisions page dropped, its line in Design pages and its
// panel; the page brought back; and P13 withdrawn on the phone. Made-up
// reasons, as the fixtures' words are.

/// When the agents withdraw and drop them.
final at1433 = DateTime(2026, 11, 6, 14, 33);

/// Design pages with P8's card and P8 withdrawn at 14:33 with its reason.
FakeBackend p8Withdrawn() {
  final backend = DecisionsPage.backend(
    threads: {
      DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
    },
  );
  agentWithdraws(
    backend,
    DecisionsPage.p8,
    view: DecisionsPage.p8View,
    reason: 'Opened twice: P7 asks where the window goes.',
    at: at1433,
  );
  return backend;
}

/// Larch's decisions, its Home P1 withdrawn at 14:33 with its reason.
FakeBackend larchWithdrawn() => DecisionsView.backend(
  decisions: [
    DecisionsView.field,
    DecisionsView.rows,
    DecisionsView.spacing.copyWith(
      state: DecisionState.withdrawn,
      withdrawnAt: at1433,
      withdrawnReason: 'Header spacing moves to the theme.',
    ),
    DecisionsView.search,
  ],
);

/// The decisions page's drop at [at], which withdrew P9, and its line in
/// Design pages.
PageLine dropLine(DateTime at) => PageLine(
  id: 'page:1:drop',
  at: at,
  page: PagesPage.id,
  entry: PageEntry(kind: PageEntryKind.drop, at: at, opened: const ['p9']),
);

/// Design pages with the decisions page dropped at 14:22, withdrawing P9,
/// and its drop's line.
FakeBackend pageDropped() {
  final at = DateTime(2026, 11, 6, 14, 22);
  final backend = KestrelPages.backend(lines: [dropLine(at)]);
  agentDrops(backend, KestrelPages.decisions, withdrew: const ['p9'], at: at);
  return backend;
}

/// Design pages with the decisions page's drop at 14:22 and its coming
/// back at 14:23, each with its line.
FakeBackend pageBack() {
  final dropped = DateTime(2026, 11, 6, 14, 22);
  final back = DateTime(2026, 11, 6, 14, 23);
  final backend = KestrelPages.backend(
    lines: [
      dropLine(dropped),
      PageLine(
        id: 'page:1:back',
        at: back,
        page: PagesPage.id,
        entry: PageEntry(kind: PageEntryKind.back, at: back),
      ),
    ],
  );
  agentDrops(
    backend,
    KestrelPages.decisions,
    withdrew: const ['p9'],
    at: dropped,
  );
  agentBringsBack(backend, KestrelPages.decisions, at: back);
  return backend;
}

/// Draws Larch's Decisions view in [brightness], its Home topic open under
/// Settled.
Future<void> drawLarch(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showDecisionsView(
    tester,
    larchWithdrawn(),
    Projects.larch.id,
    clock: drawingClock(DecisionsPage.drawnAt),
  );
  await clickRow(tester, 'Home');
}

/// Draws Design pages in [brightness] with the decisions page dropped and
/// back, and its Pages open.
Future<void> drawBack(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, pageBack(), FakePageWeb());
  await openPages(tester);
}

/// Draws P13's screen on the phone in [brightness], withdrawn at 14:33 with
/// its reason.
Future<void> drawPhone(WidgetTester tester, Brightness brightness) async {
  final backend = PhoneDecisionPage.backend();
  agentWithdraws(
    backend,
    PhoneDecisionPage.p13,
    view: PhoneDecisionPage.p13View,
    reason: 'Opened twice: P12 asks it.',
    at: at1433,
  );
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
}

void main() {
  readsSemantics();

  testWidgets('Given P8 withdrawn, its card in Design pages and its panel, '
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: p8Withdrawn(),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );

    expect(await captureWindow(tester, 'a72-withdrawn.light'), desktopDrawing);
  });

  testWidgets('Given P8 withdrawn, its card in Design pages and its panel, '
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: p8Withdrawn(),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );

    expect(await captureWindow(tester, 'a72-withdrawn.dark'), desktopDrawing);
  });

  testWidgets(
    "Given Larch's Decisions view, its Home P1 withdrawn, Home open under Settled, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLarch(tester, Brightness.light);

      expect(await captureWindow(tester, 'a72-view.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Larch's Decisions view, its Home P1 withdrawn, Home open under Settled, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLarch(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a72-view.dark'), desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page dropped, its line in Design pages and its panel docked, '
    'in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPage(
        tester,
        Brightness.light,
        backend: pageDropped(),
        docked: true,
      );

      expect(await captureWindow(tester, 'a72-dropped.light'), desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page dropped, its line in Design pages and its panel docked, '
    'in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPage(
        tester,
        Brightness.dark,
        backend: pageDropped(),
        docked: true,
      );

      expect(await captureWindow(tester, 'a72-dropped.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page dropped and back, its lines in Design pages and its Pages open, "
    'in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBack(tester, Brightness.light);

      expect(await captureWindow(tester, 'a72-back.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page dropped and back, its lines in Design pages and its Pages open, "
    'in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawBack(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a72-back.dark'), desktopDrawing);
    },
  );

  testWidgets("Given P13's screen on the phone, P13 withdrawn, "
      'in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhone(tester, Brightness.light);

    expect(await captureWindow(tester, 'a72-phone.light'), phoneDrawing);
  });

  testWidgets("Given P13's screen on the phone, P13 withdrawn, "
      'in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhone(tester, Brightness.dark);

    expect(await captureWindow(tester, 'a72-phone.dark'), phoneDrawing);
  });
}
