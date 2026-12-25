import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';

// Machine's Disk while its first measure is on its way shows Ruddr's face
// where its list will stand (loading.md), whole: the face keeps the room
// its working avatar draws past it in, under the edge of the view the list
// will scroll in (L247).

/// Ruddr's face, working, where Disk's list will stand.
final measuringFace = inMachinePanel(
  find.descendant(of: find.byType(OnItsWayFace), matching: find.byType(Avatar)),
);

/// Lets the measure be on its way long enough for its face to show, and
/// the face fade in whole.
Future<void> waitForFace(WidgetTester tester) async {
  await tester.pump(onItsWayAfter);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The face's square with the room its working avatar draws past it.
Rect drawnFace(WidgetTester tester) =>
    tester.getRect(measuringFace).inflate(Avatar.reach);

void main() {
  group('Given This PC on design page 24, its disk not measured yet,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.atRest,
        projects: Projects.all,
        machine: MachineDrawn.pc,
      );
    });

    testWidgets(
      "when the phone's machine sheet opens on Disk and the measure has been on its way a while, "
      'then all its working face draws stands where the sheet draws.',
      (tester) async {
        await showPhone(tester, backend);
        await openMachineSheet(tester);
        await tapInMachine(tester, find.text('Disk'));
        await waitForFace(tester);

        final drawn = drawnFace(tester);

        expect(uncutOf(tester, measuringFace).intersect(drawn), drawn);
      },
    );

    testWidgets(
      'when Machine opens on Disk and the measure has been on its way a while, '
      'then all its working face draws stands where the panel draws.',
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, findGlyph(Glyphs.disk));
        await waitForFace(tester);

        final drawn = drawnFace(tester);

        expect(uncutOf(tester, measuringFace).intersect(drawn), drawn);
      },
    );
  });
}
