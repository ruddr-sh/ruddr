import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/awake.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../fidelity/machine_test.dart' show showSearchWithMachine;
import '../support/app.dart';
import '../support/awake_line.dart';
import '../support/captures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/system.dart';

// Captures of Machine's foot as design page 139 draws it (#machine; A668):
// what keeps the computer awake, and its pick, at the window's size.

/// The machine page's PC, held awake as the page draws it: 3 agents at work
/// and 1 that waits for you.
final heldAwake = MachineDrawn.pc.copyWith(
  awake: const MachineAwake(working: 3, waiting: 1),
);

void main() {
  testWidgets(
    'Given a PC held awake for 3 agents at work and 1 that waits for you, in the light theme, '
    'when Machine opens on CPU and the window is captured, '
    'then the capture shows the line at its foot.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, heldAwake);

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));
      await captureWindow(tester, 'machine-awake.light');

      expect(awakeRead(tester), [
        'Awake for 3 agents at work and 1 that waits for you',
        'While agents work',
      ]);
    },
  );

  testWidgets(
    'Given a PC held awake for 3 agents at work and 1 that waits for you, in the dark theme, '
    'when Machine opens on CPU and the window is captured, '
    'then the capture shows the line at its foot.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, heldAwake);

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));
      await captureWindow(tester, 'machine-awake.dark');

      expect(awakeRead(tester), [
        'Awake for 3 agents at work and 1 that waits for you',
        'While agents work',
      ]);
    },
  );

  testWidgets(
    'Given a PC held awake for 3 agents at work and 1 that waits for you, in the light theme, '
    'when the pick opens at the foot of Machine and the window is captured, '
    'then the capture shows its three.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, heldAwake);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      await openAwakePick(tester);
      await captureWindow(tester, 'machine-awake-pick.light');

      expect(awakeItems(tester), hasLength(3));
    },
  );

  testWidgets(
    'Given a PC held awake for 3 agents at work and 1 that waits for you, in the dark theme, '
    'when the pick opens at the foot of Machine and the window is captured, '
    'then the capture shows its three.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, heldAwake);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      await openAwakePick(tester);
      await captureWindow(tester, 'machine-awake-pick.dark');

      expect(awakeItems(tester), hasLength(3));
    },
  );
}
