import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/awake.dart';

import '../support/awake_line.dart';
import '../support/captures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/system.dart';

// Captures of Machine's sheet on the phone, what keeps the computer awake at
// its foot, over Pause all (A668; design page 139's #machine).

void main() {
  late FakeBackend backend;

  setUp(
    () => backend = FakeBackend(
      machine: MachineDrawn.pc.copyWith(
        awake: const MachineAwake(working: 3, waiting: 1),
      ),
    ),
  );

  testWidgets(
    'Given a PC held awake for 3 agents at work and 1 that waits for you, in the light theme, '
    "when Machine's sheet opens on the phone and the window is captured, "
    'then the capture shows the line over Pause all.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(tester, backend);

      await openMachineSheet(tester);
      await captureWindow(tester, 'phone-machine-awake.light');

      expect(awakeRead(tester), [
        'Awake for 3 agents at work and 1 that waits for you',
        'While agents work',
      ]);
    },
  );

  testWidgets(
    'Given a PC held awake for 3 agents at work and 1 that waits for you, in the dark theme, '
    "when Machine's sheet opens on the phone and the window is captured, "
    'then the capture shows the line over Pause all.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhone(tester, backend);

      await openMachineSheet(tester);
      await captureWindow(tester, 'phone-machine-awake.dark');

      expect(awakeRead(tester), [
        'Awake for 3 agents at work and 1 that waits for you',
        'While agents work',
      ]);
    },
  );
}
