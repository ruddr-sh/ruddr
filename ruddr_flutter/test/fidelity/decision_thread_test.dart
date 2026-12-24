import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadNote;

import '../shell/page_one_margin_test.dart'
    show marginBackend, n1At, n4At, p9At;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'pages_test.dart' show drawPage;

// A decision's thread as every other thread is drawn (small-r5/p2 A): the
// drawing's own, P8's beside its options in the whole window (design page
// 123, `#thread-a`); the same on the phone; and in a page's margin, P9's
// thread, and your note's, which stands in the same margin.

/// P8 at v2 with its drawing's thread, which you had seen.
final _backend = DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(
    DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 2),
  ),
  views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
);

/// Draws P8 in the whole window in [brightness], its thread open beside
/// its options.
Future<void> _drawWhole(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showDecision(
    tester,
    _backend,
    DecisionsPage.p8.id,
    expanded: true,
    frame: FakeFrame(),
    clock: drawingClock(DecisionsPage.drawnAt),
  );
  await tester.tap(inPanel(find.text('Thread · 2')));
  await settle(tester);
}

/// Draws P8's own screen on the phone in [brightness], down at its thread.
Future<void> _drawPhone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    _backend,
    DecisionsPage.p8.id,
    at: DecisionsPage.drawnAt,
  );
  await tester.ensureVisible(onDecision(find.byType(ThreadNote)).last);
  await settle(tester);
}

/// Draws the decisions page given the window in [brightness], its margin
/// showing [shows]: P9's thread holds your note on A, its agent's reply and
/// your answer, which waits on it.
Future<void> _drawMargin(
  WidgetTester tester,
  Brightness brightness,
  PageShows shows,
) async {
  final backend = marginBackend();
  await drawPage(
    tester,
    brightness,
    backend: backend,
    shows: shows,
    notePlaces: {'n4': n4At, 'n1': n1At},
    questionPlaces: {'9': p9At},
  );
  backend.decisions = [
    for (final each in backend.decisions)
      each.id == PagesPage.p9.id
          ? each.copyWith(
              watchedUpTo: 4,
              waitsOn: () => WaitsOn.agent,
              answered: () => const [
                TitledOption('A', 'An overlay with its own instance'),
              ],
            )
          : each,
  ];
  backend.tellView(
    PagesPage.p9.id,
    PagesPage.p9ViewNoted.copyWith(
      thread: [
        ...PagesPage.p9ViewNoted.thread,
        DecisionEntry(
          id: 'n3',
          kind: DecisionEntryKind.reply,
          at: DateTime(2026, 11, 6, 14, 25),
          text: 'It does: the size you last gave it, on each screen.',
        ),
        DecisionEntry(
          id: 'n4',
          kind: DecisionEntryKind.answer,
          at: DateTime(2026, 11, 6, 14, 26),
          version: 1,
          options: const ['A'],
          text: 'As drawn, then.',
        ),
      ],
    ),
  );
  await deliver(tester);
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given P8 in the whole window with its thread beside it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawWhole(tester, Brightness.light);

      final size = await captureWindow(tester, 'decision-thread.whole.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P8 in the whole window with its thread beside it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawWhole(tester, Brightness.dark);

      final size = await captureWindow(tester, 'decision-thread.whole.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P8's screen on the phone, down at its thread, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _drawPhone(tester, Brightness.light);

      final size = await captureWindow(tester, 'decision-thread.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P8's screen on the phone, down at its thread, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _drawPhone(tester, Brightness.dark);

      final size = await captureWindow(tester, 'decision-thread.phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P9 open in its page's margin with its thread, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawMargin(
        tester,
        Brightness.light,
        PageQuestionShows(PagesPage.p9.id),
      );

      final size = await captureWindow(tester, 'decision-thread.margin.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P9 open in its page's margin with its thread, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawMargin(
        tester,
        Brightness.dark,
        PageQuestionShows(PagesPage.p9.id),
      );

      final size = await captureWindow(tester, 'decision-thread.margin.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your note open in the same page's margin, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawMargin(tester, Brightness.light, const PageNoteShows('n1'));

      final size = await captureWindow(tester, 'decision-thread.note.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your note open in the same page's margin, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawMargin(tester, Brightness.dark, const PageNoteShows('n1'));

      final size = await captureWindow(tester, 'decision-thread.note.dark');

      expect(size, desktopDrawing);
    },
  );
}
