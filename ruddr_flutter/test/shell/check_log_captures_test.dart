import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/check_log.dart';

import '../support/captures.dart';
import '../support/check_logs.dart';
import '../support/pull_checks.dart';
import '../support/system.dart';

// Captures of a check's log in its review (A750), for the coordinator to hold to
// design page 149's *A*, *Many failed*, *One still running* and *Its log is
// gone*. The phone's are in test/phone/check_log_captures_test.dart.

void main() {
  testWidgets(
    "Given PR #212's checks given the window, one of two failed, its log beside them, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLogOn(tester, CheckLogs.backend());

      final size = await captureWindow(tester, 'check-log.light');

      expect(size, checksWindow);
    },
  );

  testWidgets(
    "Given PR #212's checks given the window, one of two failed, its log beside them, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLogOn(tester, CheckLogs.backend());

      final size = await captureWindow(tester, 'check-log.dark');

      expect(size, checksWindow);
    },
  );

  testWidgets(
    "Given PR #212's checks given the window, 14 of 30 failed, twelve of one kind, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openChecksOn(
        tester,
        CheckLogs.backend(CheckLogs.many)..setCheck(
          CheckLogs.readOf(CheckLogs.station1),
          lines: CheckLogs.lines,
        ),
      );
      await pressOn(tester, inChecks(find.text(CheckLogs.kind)));
      await pressOn(tester, checkLine(CheckLogs.station1.name));

      final size = await captureWindow(tester, 'check-log-many.light');

      expect(size, checksWindow);
    },
  );

  testWidgets(
    "Given PR #212's checks given the window, 14 of 30 failed, twelve of one kind, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openChecksOn(
        tester,
        CheckLogs.backend(CheckLogs.many)..setCheck(
          CheckLogs.readOf(CheckLogs.station1),
          lines: CheckLogs.lines,
        ),
      );
      await pressOn(tester, inChecks(find.text(CheckLogs.kind)));
      await pressOn(tester, checkLine(CheckLogs.station1.name));

      final size = await captureWindow(tester, 'check-log-many.dark');

      expect(size, checksWindow);
    },
  );

  testWidgets(
    "Given PR #212's checks given the window, the log of one that runs beside them, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openChecksOn(
        tester,
        CheckLogs.backend(MadeChecks.of([CheckLogs.running, CheckLogs.analyze]))
          ..setCheck(CheckLogs.runs),
      );
      await pressOn(tester, checkLine(CheckLogs.running.name));

      final size = await captureWindow(tester, 'check-log-runs.light');

      expect(size, checksWindow);
    },
  );

  testWidgets(
    "Given PR #212's checks given the window, the log of one that runs beside them, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openChecksOn(
        tester,
        CheckLogs.backend(MadeChecks.of([CheckLogs.running, CheckLogs.analyze]))
          ..setCheck(CheckLogs.runs),
      );
      await pressOn(tester, checkLine(CheckLogs.running.name));

      final size = await captureWindow(tester, 'check-log-runs.dark');

      expect(size, checksWindow);
    },
  );

  testWidgets(
    "Given PR #212's checks given the window, the one that failed with no log on GitHub, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLogOn(
        tester,
        CheckLogs.backend()..setCheck(
          CheckLogs.readOf(
            CheckLogs.failed,
            log: const CheckLog(state: CheckLogState.gone, keptDays: 90),
          ),
        ),
      );

      final size = await captureWindow(tester, 'check-log-gone.light');

      expect(size, checksWindow);
    },
  );

  testWidgets(
    "Given PR #212's checks given the window, the one that failed with no log on GitHub, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLogOn(
        tester,
        CheckLogs.backend()..setCheck(
          CheckLogs.readOf(
            CheckLogs.failed,
            log: const CheckLog(state: CheckLogState.gone, keptDays: 90),
          ),
        ),
      );

      final size = await captureWindow(tester, 'check-log-gone.dark');

      expect(size, checksWindow);
    },
  );

  testWidgets(
    "Given PR #212's failed check given the window, part 5 found in its log, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLogOn(tester, CheckLogs.backend());
      await pressOn(tester, logButton('Find in this log'));
      await findInLog(tester, 'part 5');

      final size = await captureWindow(tester, 'check-log-find.light');

      expect(size, checksWindow);
    },
  );

  testWidgets(
    "Given PR #212's failed check given the window, part 5 found in its log, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLogOn(tester, CheckLogs.backend());
      await pressOn(tester, logButton('Find in this log'));
      await findInLog(tester, 'part 5');

      final size = await captureWindow(tester, 'check-log-find.dark');

      expect(size, checksWindow);
    },
  );
}
