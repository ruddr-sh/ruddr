import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/captures.dart';
import '../support/project_terminals.dart';
import '../support/system.dart';

// A project's Terminals captured (A258; design page 38 v10, section 8's A,
// Waiting and Open), at the page's 1280 × 800, light and dark, for the
// coordinator to hold to the page.

void main() {
  testWidgets(
    "Given field_notebook's terminals, flutter run -d chrome printed while hidden, and the light theme, "
    'when its Overview shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([
          FieldNotebookTerminals.flutterRun,
          FieldNotebookTerminals.bash,
          FieldNotebookTerminals.dartTest,
        ]),
      );

      final size = await captureWindow(tester, 'project-terminals-waiting');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given field_notebook's terminals, flutter run -d chrome printed while hidden, and the dark theme, "
    'when its Overview shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([
          FieldNotebookTerminals.flutterRun,
          FieldNotebookTerminals.bash,
          FieldNotebookTerminals.dartTest,
        ]),
      );

      final size = await captureWindow(
        tester,
        'project-terminals-waiting.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given field_notebook's terminals, flutter run -d chrome printed while hidden, and the light theme, "
    'when its Terminals shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([
          FieldNotebookTerminals.flutterRun,
          FieldNotebookTerminals.bash,
          FieldNotebookTerminals.dartTest,
        ]),
        page: ProjectPage.terminals,
      );

      final size = await captureWindow(tester, 'project-terminals-open');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given field_notebook's terminals, flutter run -d chrome printed while hidden, and the dark theme, "
    'when its Terminals shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([
          FieldNotebookTerminals.flutterRun,
          FieldNotebookTerminals.bash,
          FieldNotebookTerminals.dartTest,
        ]),
        page: ProjectPage.terminals,
      );

      final size = await captureWindow(tester, 'project-terminals-open.dark');

      expect(size, desktopDrawing);
    },
  );
}
