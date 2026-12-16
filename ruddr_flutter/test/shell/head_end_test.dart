import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesHeadActions;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show openCode;

// A head's last part stands at its end (L208; the owner, machine-r2 n11):
// Machine's ✕, and Files' worktree and VS Code in Code's head, however
// long what comes before them.

/// How far short of the end of the row it stands in [finder] stops: 0 at
/// its end, to a thousandth of a pixel.
double shortOfRowEnd(WidgetTester tester, Finder finder) {
  final row = find.ancestor(of: finder, matching: find.byType(Row)).first;
  final short = tester.getRect(row).right - tester.getRect(finder).right;
  return (short * 1000).round() / 1000;
}

/// Machine's ✕, its button whole.
Finder get machineClose => inMachinePanel(
  find.ancestor(
    of: findGlyph(Glyphs.x),
    matching: find.byType(IconButtonGhost),
  ),
);

/// [machine], its figures This PC's on design page 24, read on the
/// desktop.
FakeBackend machineBackend(Machine machine) => FakeBackend(
  chats: ChatState.atRest,
  projects: Projects.all,
  machine: machine,
  disk: MachineDrawn.pcDisk,
);

void main() {
  testWidgets('Given This PC, its system Windows 11 · WSL, on the desktop, '
      'when Machine opens, '
      'then its ✕ stands at the end of its head.', (tester) async {
    await showDesktop(tester, machineBackend(MachineDrawn.pc));

    await openMachinePanel(tester, findGlyph(Glyphs.cpu));

    expect(shortOfRowEnd(tester, machineClose), 0);
  });

  testWidgets('Given desk, its system not read yet, on the desktop, '
      'when Machine opens, '
      'then its ✕ stands at the end of its head.', (tester) async {
    await showDesktop(
      tester,
      machineBackend(
        Machine(
          cpu: 23,
          ramTotal: 80 * MachineDrawn.gb,
          ramUsed: 42 * MachineDrawn.gb,
          host: 'desk',
        ),
      ),
    );

    await openMachinePanel(tester, findGlyph(Glyphs.cpu));

    expect(shortOfRowEnd(tester, machineClose), 0);
  });

  testWidgets(
    'Given This PC, its system a name longer than its head, on the desktop, '
    'when Machine opens, '
    'then its ✕ stands at the end of its head.',
    (tester) async {
      await showDesktop(
        tester,
        machineBackend(
          Machine(
            cpu: 23,
            ramTotal: 80 * MachineDrawn.gb,
            ramUsed: 42 * MachineDrawn.gb,
            os:
                'Windows 11 Pro for Workstations Insider Preview, build '
                '26200.7019, with its long name',
            vm: 'WSL',
          ),
        ),
      );

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      expect(shortOfRowEnd(tester, machineClose), 0);
    },
  );

  testWidgets("Given kestrel's Code on the desktop, "
      'when it shows its Files, '
      'then its worktree and VS Code stand at the end of its head.', (
    tester,
  ) async {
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

    expect(shortOfRowEnd(tester, find.byType(FilesHeadActions)), 0);
  });
}
