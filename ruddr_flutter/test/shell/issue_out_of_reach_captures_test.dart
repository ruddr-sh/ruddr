import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_issues.dart';
import '../support/system.dart';

// Captures of an issue opened while GitHub is out of reach (L756), on the
// desktop and the phone, light and dark, for the coordinator to hold to its
// list's line.

/// harbor's issues, #6150 as it was read 2 h ago, GitHub out of reach since.
FakeBackend _outOfReach() => HarborIssues.backend()
  ..tellIssue(
    MadeUp.harbor.id,
    HarborIssues.localDatabaseGlance.standing(
      HarborIssues.ago(const Duration(hours: 2)),
    ),
  );

void main() {
  testWidgets(
    "Given harbor's #6150, GitHub out of reach since it was read 2 h ago, and the light theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLocalDatabase(tester, _outOfReach());

      final size = await captureWindow(tester, 'issue-out-of-reach');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150, GitHub out of reach since it was read 2 h ago, and the dark theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLocalDatabase(tester, _outOfReach());

      final size = await captureWindow(tester, 'issue-out-of-reach.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, GitHub out of reach since it was read 2 h ago, and the light theme, "
    'when it opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLocalDatabaseOnPhone(tester, _outOfReach());

      final size = await captureWindow(tester, 'issue-out-of-reach-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, GitHub out of reach since it was read 2 h ago, and the dark theme, "
    'when it opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLocalDatabaseOnPhone(tester, _outOfReach());

      final size = await captureWindow(tester, 'issue-out-of-reach-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
