import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/awake.dart';
import 'package:ruddr_flutter/src/widgets/hold_button.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetTitle;

import '../support/app.dart' show deliver;
import '../support/awake_line.dart';
import '../support/large_text.dart' show unreadable;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// What keeps the computer awake, at the foot of Machine's sheet on the phone,
// over Pause all (A668; design page 139's #machine; machine.md, *Awake while
// your agents work*): the desktop's own line, laid out by the phone's room.

/// The machine page's PC, Windows 11 with WSL, with [awake] told of it; from
/// a server that says nothing of it with none.
FakeBackend onWindows([MachineAwake? awake]) =>
    FakeBackend(machine: MachineDrawn.pc.copyWith(awake: awake));

/// The sheet's name and system, at its head.
final sheetHead = inMachinePanel(find.byType(SheetTitle));

/// Pause all in the sheet.
final pauseAll = inMachinePanel(find.byType(HoldButton));

/// Starts the phone on [backend], its screen [size] and its text [scale]
/// times its own, and opens Machine's sheet.
Future<void> openSheetOn(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = phoneDrawing,
  double scale = 1,
}) async {
  setTextScale(tester, scale);
  await showPhone(tester, backend);
  setWindowSize(tester, size);
  await tester.pump();
  await openMachineSheet(tester);
}

void main() {
  testWidgets(
    'Given a PC held awake while agents work, 3 of them at work and 1 waiting for you, '
    "when you open Machine's sheet on the phone, "
    'then the line stands over Pause all, with While agents work at its end (stay-awake/p1 A).',
    (tester) async {
      final backend = onWindows(const MachineAwake(working: 3, waiting: 1));

      await openSheetOn(tester, backend);

      expect(awakeRead(tester), [
        'Awake for 3 agents at work and 1 that waits for you',
        'While agents work',
      ]);
      expect(
        tester.getRect(awakeLine).bottom,
        lessThanOrEqualTo(tester.getRect(pauseAll).top),
      );
    },
  );

  testWidgets(
    'Given a PC that should stay awake for 3 agents at work, its Ruddr quit, '
    "when you open Machine's sheet on the phone, "
    "then the line says that Ruddr's app is closed.",
    (tester) async {
      final backend = onWindows(const MachineAwake(working: 3, held: false));

      await openSheetOn(tester, backend);

      expect(
        awakeRead(tester).first,
        "Ruddr's app is closed, so it sleeps as Windows is set",
      );
    },
  );

  group(
    "Given Machine's sheet open on the phone, the PC held awake for 3 agents at work and 1 that waits for you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = onWindows(const MachineAwake(working: 3, waiting: 1)),
      );

      testWidgets(
        'when you press its pick and pick Always, '
        'then its sheet goes, the line says it, and the PC keeps it for the desktop too.',
        (tester) async {
          await openSheetOn(tester, backend);

          await pickAwake(tester, 'Always, while Ruddr runs');

          expect(awakeMenu, findsNothing);
          expect(awakeRead(tester), ['Awake while Ruddr runs', 'Always']);
          expect(backend.machine.awake?.pick, AwakePick.always);
        },
      );

      testWidgets('when Never is picked on the desktop, '
          'then the line says it.', (tester) async {
        await openSheetOn(tester, backend);

        backend.tellAwake(
          const MachineAwake(
            pick: AwakePick.never,
            wanted: false,
            held: false,
            working: 3,
            waiting: 1,
          ),
        );
        await settle(tester);

        expect(awakeRead(tester), ['It sleeps as Windows is set', 'Never']);
      });

      testWidgets(
        'when the one that waits goes, and 1 of the 3 stops, '
        'then the line says 2, and neither the sheet, the pick nor Pause all moves.',
        (tester) async {
          await openSheetOn(tester, backend);
          final sheet = tester.getRect(machinePanel);
          final pick = tester.getRect(awakePick);
          final pause = tester.getRect(pauseAll);

          backend.tellAwake(const MachineAwake(working: 2));
          await deliver(tester);

          expect(awakeRead(tester).first, 'Awake for 2 agents at work');
          expect(tester.getRect(machinePanel), sheet);
          expect(tester.getRect(awakePick), pick);
          expect(tester.getRect(pauseAll), pause);
        },
      );
    },
  );

  testWidgets(
    'Given a phone 320 wide, and a PC held awake for 3 agents at work, 1 that waits for you and 1 that resumes at 03:00, '
    "when you open Machine's sheet, "
    'then the line stands whole, its pick on a line under its words.',
    (tester) async {
      final backend = onWindows(
        MachineAwake(
          working: 3,
          waiting: 1,
          resuming: 1,
          resumesAt: DateTime(2026, 11, 13, 3),
        ),
      );

      await openSheetOn(tester, backend, size: const Size(320, 640));

      final words = tester.getRect(
        find.text(
          'Awake for 3 agents at work, 1 that waits for you and 1 that resumes at 03:00',
        ),
      );
      expect(endingShort(tester, awakeLine), isEmpty);
      expect(unreadable(tester, within: awakeLine), isEmpty);
      expect(tester.getRect(awakePick).top, greaterThanOrEqualTo(words.bottom));
    },
  );

  testWidgets(
    "Given Machine's sheet open on a phone 320 wide with its text at its largest, the PC held awake for 3 agents at work, "
    'when 9 more begin to work, 1 waits for you and 1 will resume at 03:00, '
    'then the line names all three, and neither the pick nor Pause all moves.',
    (tester) async {
      final backend = onWindows(const MachineAwake(working: 3));
      await openSheetOn(
        tester,
        backend,
        size: const Size(320, 640),
        scale: largestText,
      );
      await tester.ensureVisible(awakePick);
      await settle(tester);
      final pick = tester.getRect(awakePick);
      final pause = tester.getRect(pauseAll);

      backend.tellAwake(
        MachineAwake(
          working: 12,
          waiting: 1,
          resuming: 1,
          resumesAt: DateTime(2026, 11, 13, 3),
        ),
      );
      await settle(tester);

      expect(
        awakeRead(tester).first,
        'Awake for 12 agents at work, 1 that waits for you and 1 that resumes at 03:00',
      );
      expect(tester.getRect(awakePick), pick);
      expect(tester.getRect(pauseAll), pause);
    },
  );

  testWidgets(
    'Given a phone 320 wide, and a PC held awake for 3 agents at work, '
    'when you press the pick, '
    'then its sheet lists the three whole, each on as many lines as it needs.',
    (tester) async {
      final backend = onWindows(const MachineAwake(working: 3));
      await openSheetOn(tester, backend, size: const Size(320, 640));
      await tester.ensureVisible(awakePick);
      await settle(tester);

      await openAwakePick(tester);

      expect(awakeItems(tester), [
        '✓ While an agent works, or waits for you',
        'Always, while Ruddr runs',
        'Never, so it sleeps as Windows is set',
      ]);
      expect(endingShort(tester, awakeMenu), isEmpty);
      expect(unreadable(tester, within: awakeMenu), isEmpty);
    },
  );

  testWidgets(
    "Given a phone 412 wide with its text at its largest, and a PC held awake for 3 agents at work and 1 that waits for you, "
    "when you open Machine's sheet, "
    'then the line stands whole, its pick on a line under its words.',
    (tester) async {
      final backend = onWindows(const MachineAwake(working: 3, waiting: 1));

      await openSheetOn(tester, backend, scale: largestText);
      await tester.ensureVisible(awakePick);
      await settle(tester);

      final words = tester.getRect(
        find.text('Awake for 3 agents at work and 1 that waits for you'),
      );
      expect(endingShort(tester, awakeLine), isEmpty);
      expect(unreadable(tester, within: awakeLine), isEmpty);
      expect(tester.getRect(awakePick).top, greaterThanOrEqualTo(words.bottom));
    },
  );

  testWidgets(
    'Given a phone 320 wide with its text at its largest, and a PC held awake for 3 agents at work, '
    'when you press the pick, '
    'then its sheet lists the three whole.',
    (tester) async {
      final backend = onWindows(const MachineAwake(working: 3));
      await openSheetOn(
        tester,
        backend,
        size: const Size(320, 640),
        scale: largestText,
      );
      await tester.ensureVisible(awakePick);
      await settle(tester);

      await openAwakePick(tester);

      expect(endingShort(tester, awakeMenu), isEmpty);
      expect(unreadable(tester, within: awakeMenu), isEmpty);
    },
  );

  testWidgets(
    "Given Machine's sheet open on the phone, its server from before it told what keeps its computer awake, "
    'when the server is updated and says it, '
    'then the line folds open over Pause all, and nothing over it moves.',
    (tester) async {
      final backend = onWindows();
      await openSheetOn(tester, backend);
      final before = awakeLine.evaluate().length;
      final head = tester.getRect(sheetHead);

      backend.tellAwake(const MachineAwake(working: 3));
      await settle(tester);

      expect(before, 0);
      expect(awakeRead(tester).first, 'Awake for 3 agents at work');
      expect(tester.getRect(sheetHead), head);
      expect(
        tester.getRect(awakeLine).bottom,
        lessThanOrEqualTo(tester.getRect(pauseAll).top),
      );
    },
  );
}
