import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart' show workRow;

// Captures of a chat's Code door as review.md's *Round 4* draws it (A156):
// Optimizer's door counting its work that waits on you; Brief's work in the
// door; Brief's review in the door, its list folded into the button at its
// head's left; and that list shown in the code's place.

void main() {
  testWidgets(
    "Given Optimizer's chat in kestrel, its work waiting on you, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(tester, CodeWork.backend());
      await showChat(tester, CodeWork.optimizer.id);

      final size = await captureWindow(tester, 'code-door-count.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given Brief's Code door open on its work, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnKestrel(tester, CodeWork.backend());
    await openCodeDoor(tester, CodeWork.brief.id);

    final size = await captureWindow(tester, 'code-door-work.light');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given Brief's review in its Code door, its list folded, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(tester, CodeWork.backend());
      await openCodeDoor(tester, CodeWork.brief.id);
      await tester.tap(workRow('Brief'));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'code-door-review.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Brief's review in its Code door, its list shown with the list's button, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(tester, CodeWork.backend());
      await openCodeDoor(tester, CodeWork.brief.id);
      await tester.tap(workRow('Brief'));
      await letPageSettle(tester);
      await showReviewList(tester);

      final size = await captureWindow(tester, 'code-door-list.dark');

      expect(size, desktopDrawing);
    },
  );
}
