import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/material.dart';

import '../support/app.dart' show deliver;
import '../support/captures.dart';
import '../support/earlier_units.dart';
import '../support/phone.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// The day's oldest hours while the week's older units are on their way
// (S924; A697; loading.md): still bars down its lanes, and why, where they
// couldn't be read. No page draws them: for the coordinator to judge.

/// Opens Sync v2's state in a desktop window the size of a drawing, its older
/// units held until what this gives completes, its day turned back as far as
/// it goes.
Future<Completer<void>> _openAtTheOldest(WidgetTester tester) async {
  final backend = olderBackend(leavesOutOlder(), older: [olderUnit]);
  final held = holdOlder(backend);
  await showStatePage(tester, backend, StatePage.syncV2.id);
  await openState(tester);
  await turnToTheOldest(tester);
  return held;
}

void main() {
  testWidgets(
    "Given Sync v2's state open at its day's oldest hours, its older units on their way, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openAtTheOldest(tester);

      final size = await captureWindow(tester, 'state-older-coming.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's state open at its day's oldest hours, its older units on their way, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _openAtTheOldest(tester);

      final size = await captureWindow(tester, 'state-older-coming.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's state open at its day's oldest hours, its older units not read, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final held = await _openAtTheOldest(tester);
      held.completeError(
        const Refused('Ruddr is starting on Studio-PC.', passes: true),
      );
      await deliver(tester);
      await letMotionEnd(tester);

      final size = await captureWindow(tester, 'state-older-failed.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's state open at its day's oldest hours, Older sync read before, and its older units not read again, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = olderBackend(leavesOutOlder(), older: [olderUnit]);
      await showStatePage(tester, backend, StatePage.syncV2.id);
      await openState(tester);
      await turnToTheOldest(tester);
      final held = holdOlder(backend);
      backend.tellState(StatePage.syncV2.id, leavesOutOlder(mark: 'two'));
      await deliver(tester);
      held.completeError(
        const Refused('Ruddr is starting on Studio-PC.', passes: true),
      );
      await deliver(tester);
      await letMotionEnd(tester);

      final size = await captureWindow(tester, 'state-older-kept-failed.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's state open at its day's oldest hours, Quick sync alone left out of it, landed in 6 minutes a day ago, and not read, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = olderBackend(
        leavesOutOlder(since: quickUnit.steps.first.at),
        older: [quickUnit],
      );
      final held = holdOlder(backend);
      await showStatePage(tester, backend, StatePage.syncV2.id);
      await openState(tester);
      await failOlder(tester, held);
      await turnToTheOldest(tester);

      final size = await captureWindow(
        tester,
        'state-older-short-failed.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's state open on the phone at its day's oldest hours, its older units on their way, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = olderBackend(leavesOutOlder(), older: [olderUnit]);
      holdOlder(backend);
      await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);
      await openState(tester);
      await swipeToTheOldest(tester);

      final size = await captureWindow(
        tester,
        'phone-state-older-coming.light',
      );

      expect(size, phoneDrawing);
    },
  );
}
