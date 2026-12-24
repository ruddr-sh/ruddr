import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/routines.dart';
import '../support/routines_fixtures.dart';
import '../support/system.dart';

// Captures of a project's routines in its Overview (A478; design page 117
// v2), for the coordinator to hold to the drawings: `#project-part` on the
// desktop at 1280 × 800 and `#phone-project` on the phone, each in the light
// and the dark theme.

/// Larch with five routines, Stars and visits off.
FakeBackend _larch() => FakeBackend(
  chats: ChatState.chats,
  routines: [
    ProjectRoutinesPage.slowTests,
    ProjectRoutinesPage.relays,
    ProjectRoutinesPage.posts,
    ProjectRoutinesPage.stores,
    ProjectRoutinesPage.visits,
  ],
);

void main() {
  testWidgets('Given Larch with five routines, one off, and the light theme, '
      'when its Overview shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnOverview(tester, _larch(), project: Projects.larch.id);

    final size = await captureWindow(tester, 'routines-project-part');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Larch with five routines, one off, and the dark theme, '
      'when its Overview shows and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnOverview(tester, _larch(), project: Projects.larch.id);

    final size = await captureWindow(tester, 'routines-project-part.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Larch with five routines, one off, on the phone, and the light theme, '
    'when its Overview shows and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnOverview(tester, _larch(), project: Projects.larch.id);

      final size = await captureWindow(tester, 'routines-phone-project');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Larch with five routines, one off, on the phone, and the dark theme, '
    'when its Overview shows and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneOnOverview(tester, _larch(), project: Projects.larch.id);

      final size = await captureWindow(tester, 'routines-phone-project.dark');

      expect(size, phoneDrawing);
    },
  );
}
