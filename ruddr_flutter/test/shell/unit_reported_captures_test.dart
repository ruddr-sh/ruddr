import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;

import '../phone/state_today_test.dart' show openTodayOnPhone;
import '../support/captures.dart';
import '../support/named_files.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/reported_unit.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import 'state_today_test.dart' show markOf, openToday;

// Captures of a unit whose result is a report (S794; state.md, *An item's
// history*): its history open under Today and Next, its report's chip in its
// last line; its report opened from there; and its sheet on the phone.

/// Opens the state of Sync v2, whose How long a sync takes reported, and its
/// history there, in [theme].
Future<void> showHistory(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  await openToday(
    tester,
    ReportedUnit.backend(ReportedUnit.reported),
    overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
  );
  await tapAndLetEnd(tester, markOf('How long a sync takes reported'));
}

/// Opens its sheet on the phone, in [theme].
Future<void> showSheet(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  await openTodayOnPhone(tester, ReportedUnit.backend(ReportedUnit.reported));
  await tapAndLetEnd(tester, markOf('How long a sync takes reported'));
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    'Given the history of a unit that reported, open, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showHistory(tester, Brightness.light);

      final size = await captureWindow(tester, 'unit-reported.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the history of a unit that reported, open, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showHistory(tester, Brightness.dark);

      final size = await captureWindow(tester, 'unit-reported.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a unit's report opened from its history, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showHistory(tester, Brightness.light);
      await clickFileChip(tester, ReportedUnit.file);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'unit-report-open.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the sheet of a unit that reported, on the phone, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showSheet(tester, Brightness.light);

      final size = await captureWindow(tester, 'unit-reported-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the sheet of a unit that reported, on the phone, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showSheet(tester, Brightness.dark);

      final size = await captureWindow(tester, 'unit-reported-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
