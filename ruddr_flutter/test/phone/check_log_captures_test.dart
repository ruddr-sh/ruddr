import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/check_logs.dart';
import '../support/phone.dart';
import '../support/pull_checks.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of a check's log on the phone (A750), for the coordinator to hold to
// design page 149's *On the phone*.

void main() {
  testWidgets(
    "Given PR #212's checks on the phone, one of two failed, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, CheckLogs.backend());
      await openChecks(tester);

      final size = await captureWindow(tester, 'check-log-phone-list.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's checks on the phone, one of two failed, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, CheckLogs.backend());
      await openChecks(tester);

      final size = await captureWindow(tester, 'check-log-phone-list.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's failed check on the phone, its log open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLogOnPhone(tester, CheckLogs.backend());

      final size = await captureWindow(tester, 'check-log-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's failed check on the phone, its log open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLogOnPhone(tester, CheckLogs.backend());

      final size = await captureWindow(tester, 'check-log-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's checks on the phone, twelve of one kind failed, that kind open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, CheckLogs.backend(CheckLogs.many));
      await openChecks(tester);
      await pressOn(tester, inChecks(find.text(CheckLogs.kind)));

      final size = await captureWindow(tester, 'check-log-phone-many.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's checks on the phone, twelve of one kind failed, that kind open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, CheckLogs.backend(CheckLogs.many));
      await openChecks(tester);
      await pressOn(tester, inChecks(find.text(CheckLogs.kind)));

      final size = await captureWindow(tester, 'check-log-phone-many.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's running check on the phone, its steps open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLogOnPhone(
        tester,
        CheckLogs.backend(MadeChecks.of([CheckLogs.running, CheckLogs.analyze]))
          ..setCheck(CheckLogs.runs),
        name: CheckLogs.running.name,
      );

      final size = await captureWindow(tester, 'check-log-phone-runs.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's running check on the phone, its steps open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLogOnPhone(
        tester,
        CheckLogs.backend(MadeChecks.of([CheckLogs.running, CheckLogs.analyze]))
          ..setCheck(CheckLogs.runs),
        name: CheckLogs.running.name,
      );

      final size = await captureWindow(tester, 'check-log-phone-runs.dark');

      expect(size, phoneDrawing);
    },
  );
}
