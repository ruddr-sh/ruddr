import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/app.dart' show FakeFrame, deliver;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setSystemBrightness;
import 'margin_rules_test.dart' show tellN4;
import 'page_margin_test.dart' show n4Card;
import 'page_one_margin_test.dart' show marginBackend, marginWeb;

// Captures of a card an answer reaches (L310), for the coordinator to hold
// beside the owner's capture of 2026-12-02 ("When an answer comes on a
// thread, it shows like this until I click on it"): n4's card clicked
// whole in a margin about as wide as the owner's, as its agent's long
// answer comes in and resolves it.

/// n4's agent's long answer, which resolves it.
final _longAnswer = [
  PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 6, 14, 30),
    id: 'n7',
    note: 'n4',
    words:
        'It does now: the card names who opened it on its line, and when, '
        'beside the count of its replies. The phone shows the same line '
        'under the sheet, and the decision itself keeps it in its thread, '
        'so the three places say it alike. I left the colours as they were.',
  ),
  PageEntry(
    kind: PageEntryKind.resolve,
    at: DateTime(2026, 11, 6, 14, 31),
    note: 'n4',
    upTo: 4,
  ),
];

/// The page given the window, its threads beside it in a margin [margin]
/// wide, and n4's card clicked whole, in [brightness]; the backend.
Future<FakeBackend> _showN4Whole(
  WidgetTester tester, {
  required double margin,
  required Brightness brightness,
}) async {
  setSystemBrightness(tester, brightness);
  final backend = marginBackend();
  await startWithPage(
    tester,
    backend,
    marginWeb(),
    frame: FakeFrame(sideWidths: SideWidths(margin: margin)),
  );
  await openPageExpanded(tester);
  await openThreads(tester);
  await tester.tap(n4Card);
  await letPageSettle(tester);
  return backend;
}

void main() {
  readsSemantics();

  testWidgets(
    'Given v1 given the window, its threads beside it in a margin 470 wide, n4 clicked whole, in the light theme, '
    "when its agent's long answer comes in, resolving it, and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final backend = await _showN4Whole(
        tester,
        margin: 470,
        brightness: Brightness.light,
      );

      tellN4(backend, _longAnswer);
      await deliver(tester);
      await settle(tester);
      final size = await captureWindow(tester, 'answer-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given v1 given the window, its threads beside it in a margin 470 wide, n4 clicked whole, in the dark theme, '
    "when its agent's long answer comes in, resolving it, and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final backend = await _showN4Whole(
        tester,
        margin: 470,
        brightness: Brightness.dark,
      );

      tellN4(backend, _longAnswer);
      await deliver(tester);
      await settle(tester);
      final size = await captureWindow(tester, 'answer-card.dark');

      expect(size, desktopDrawing);
    },
  );
}
