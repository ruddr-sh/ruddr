import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/row_faces_test.dart' show searchWith, workingMembers;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/system.dart';

// A row's counts and time end at its right edge, however many faces its foot
// shows (L453): Search's row, eight faces and a ball under its time, beside
// the rows with none.

void main() {
  testWidgets('Given Search with twelve members at work in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: searchWith(workingMembers(12)),
      frame: FakeFrame(),
    );

    final size = await captureWindow(tester, 'row-faces.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search with twelve members at work in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: searchWith(workingMembers(12)),
      frame: FakeFrame(),
    );

    final size = await captureWindow(tester, 'row-faces.dark');

    expect(size, desktopDrawing);
  });
}
