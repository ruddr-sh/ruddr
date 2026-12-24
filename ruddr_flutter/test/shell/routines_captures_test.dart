import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/routines.dart';
import '../support/routines_fixtures.dart';
import '../support/system.dart';

// Captures of a chat's routines (A477; design page 117 v2), for the
// coordinator to hold to the drawings: `#chat-list`, `#chat-open` and
// `#chat-run` on the desktop at 1280 × 800, `#phone-sheet` and `#phone-one`
// on the phone, each in the light and the dark theme; and one that starts
// fresh, opened on both (L580).

void main() {
  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, and the light theme, '
    'when you click its clock and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);

      final size = await captureWindow(tester, 'routines-chat-list');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, and the dark theme, '
    'when you click its clock and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);

      final size = await captureWindow(tester, 'routines-chat-list.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, and the light theme, '
    "when you open The week's posts from its clock and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed("The week's posts"));

      final size = await captureWindow(tester, 'routines-chat-open');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, and the dark theme, '
    "when you open The week's posts from its clock and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed("The week's posts"));

      final size = await captureWindow(tester, 'routines-chat-open.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, and the light theme, '
    'when its thread shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );

      final size = await captureWindow(tester, 'routines-chat-run');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, and the dark theme, '
    'when its thread shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );

      final size = await captureWindow(tester, 'routines-chat-run.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, on the phone, and the light theme, '
    'when you tap its clock and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);

      final size = await captureWindow(tester, 'routines-phone-sheet');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, on the phone, and the dark theme, '
    'when you tap its clock and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);

      final size = await captureWindow(tester, 'routines-phone-sheet.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, on the phone, and the light theme, '
    "when you open The week's posts from its clock and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed("The week's posts"));

      final size = await captureWindow(tester, 'routines-phone-one');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Marketing with two routines, one off, one that ran this morning, on the phone, and the dark theme, '
    "when you open The week's posts from its clock and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed("The week's posts"));

      final size = await captureWindow(tester, 'routines-phone-one.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Marketing with one routine, Sundays at 10:00, which starts fresh and the light theme, '
    'when you click its clock and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnRoutines(
        tester,
        RoutinesPage.fresh(runs: 'Sundays at 10:00'),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);

      final size = await captureWindow(tester, 'routines-chat-fresh');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Marketing with one routine, Sundays at 10:00, which starts fresh and the dark theme, '
    'when you click its clock and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnRoutines(
        tester,
        RoutinesPage.fresh(runs: 'Sundays at 10:00'),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);

      final size = await captureWindow(tester, 'routines-chat-fresh.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Marketing with one routine, Mondays, Wednesdays and Fridays at 09:00, which starts fresh, on the phone, and the light theme, '
    'when you tap its clock and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnRoutines(
        tester,
        RoutinesPage.fresh(runs: 'Mondays, Wednesdays and Fridays at 09:00'),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);

      final size = await captureWindow(tester, 'routines-phone-fresh');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Marketing with one routine, Mondays, Wednesdays and Fridays at 09:00, which starts fresh, on the phone, and the dark theme, '
    'when you tap its clock and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneOnRoutines(
        tester,
        RoutinesPage.fresh(runs: 'Mondays, Wednesdays and Fridays at 09:00'),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);

      final size = await captureWindow(tester, 'routines-phone-fresh.dark');

      expect(size, phoneDrawing);
    },
  );
}
