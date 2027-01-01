import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart' show findGlyph;
import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'head_end_test.dart' show machineBackend;
import 'project_code_test.dart' show openCode;

// Captures of L208, for the coordinator: Machine's ✕ at its head's end
// beside the system's name, and Files' worktree and VS Code at the end of
// Code's head.

void main() {
  testWidgets(
    'Given This PC, its system Windows 11 · WSL, on the desktop, in the light theme, '
    'when Machine opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, machineBackend(MachineDrawn.pc));
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final size = await captureWindow(tester, 'head-end.machine.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given kestrel's Code on the desktop, in the light theme, "
      'when it shows its Files and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnKestrel(
      tester,
      CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      ),
    );
    await openCode(tester);
    await showFiles(tester);

    final size = await captureWindow(tester, 'head-end.code-files.light');

    expect(size, desktopDrawing);
  });
}
