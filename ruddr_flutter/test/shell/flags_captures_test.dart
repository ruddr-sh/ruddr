import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../phone/projects_test.dart' show tapAndSettle;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'flags_test.dart';
import 'notes_test.dart' show textField;

// Captures of a project's flags (A130; design page 25's notes, post and
// pnotes states), for the coordinator to hold to the drawing: herdr's
// Notes with Design pages' three flags open under yours, Post as an
// issue's sheet over them, and the phone's Notes with the newest flag
// open.

void main() {
  testWidgets(
    "Given herdr's notes and Design pages' three flags, open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openFlagsNotes(tester, herdrsFlags(), open: true);

      final size = await captureWindow(tester, 'flags-notes.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given herdr's notes and Design pages' three flags, open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openFlagsNotes(tester, herdrsFlags(), open: true);

      final size = await captureWindow(tester, 'flags-notes.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given herdr's flags open, in the light theme, "
      "when the newest flag's Post as an issue is clicked and the window captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openFlagsNotes(tester, herdrsFlags(), open: true);

    await openPost(tester, busy);
    final size = await captureWindow(tester, 'flags-post.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given herdr's flags, on the phone, in the light theme, "
      'when the fold and the newest flag are tapped and the window captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: herdrsFlags());
    await showProject(tester, Projects.herdr.id, page: ProjectPage.notes);
    await settle(tester);

    await unfold(tester);
    await tapAndSettle(tester, textField(busy));
    final size = await captureWindow(tester, 'flags-notes.phone.light');

    expect(size, phoneDrawing);
  });
}
