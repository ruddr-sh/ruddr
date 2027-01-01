import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/disk_trouble.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';
import 'not_sent_in_every_box_test.dart' show FailsMessages, sendFrom;

// Captures of a disk that keeps nothing (A536), for the coordinator to hold
// to design page 128: the window's foot refusing, full, nearly full and
// back, with what you sent in its box again and the agent's words from
// memory; Machine; and the phone's chat, Home and Machine's sheet.

/// A server whose PC's disk is in [trouble], which refuses what you send
/// for [refuses], none for null, with Search's thread as page 128's: your
/// question, and its agent's words, the last [held] in memory alone, and
/// from when to when it was once it's [back].
FailsMessages diskBackend(
  DiskTrouble? trouble, {
  String? refuses,
  bool held = false,
  bool back = false,
}) {
  DateTime at(int minute) => DateTime(2026, 11, 6, 14, minute);
  return FailsMessages(
      chats: ChatState.atRest,
      machine: MachinePage.drawn.copyWith(diskTrouble: trouble),
    )
    ..failure = refuses == null ? null : Refused(refuses)
    ..write(diskChat, [
      YourMessage(
        id: 'disk-ask',
        at: at(16),
        text: "Find why it doesn't start on a Mac, and mend it.",
      ),
      AgentMessage(
        id: 'disk-reply',
        at: at(17),
        text:
            "It looks for its socket in a folder a Mac doesn't have. I'm giving it one of its own, with a test.",
      ),
      heldWords(fromMemory: held),
      if (back)
        DiskOutage(id: 'disk:1', at: at(28), since: at(20), until: at(28)),
    ]);
}

/// The desktop's window on [backend] with Search open, in [brightness], and
/// [sends] sent from its composer when given.
Future<void> showDisk(
  WidgetTester tester,
  FailsMessages backend,
  Brightness brightness, {
  String? sends,
}) async {
  setSystemBrightness(tester, brightness);
  await showDesktop(tester, backend);
  await showChat(tester, diskChat);
  if (sends != null) await sendFrom(tester, composerField, sends);
  await settle(tester);
}

/// The phone on [backend] at Home, in [brightness].
Future<void> showDiskOnPhone(
  WidgetTester tester,
  FailsMessages backend,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await showPhone(tester, backend);
  await settle(tester);
}

void main() {
  group(
    "Given Search open, its PC's disk taking no writes, and its agent's words in memory alone,",
    () {
      late FailsMessages backend;

      setUp(
        () => backend = diskBackend(
          DiskState.refuses,
          refuses: "your PC's disk takes no writes",
          held: true,
        ),
      );

      testWidgets(
        'when "Is it full, or broken?" comes back in the light theme and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          await showDisk(
            tester,
            backend,
            Brightness.light,
            sends: 'Is it full, or broken?',
          );

          final size = await captureWindow(tester, 'disk-refuses.light');

          expect(size, desktopDrawing);
        },
      );

      testWidgets(
        'when "Is it full, or broken?" comes back in the dark theme and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          await showDisk(
            tester,
            backend,
            Brightness.dark,
            sends: 'Is it full, or broken?',
          );

          final size = await captureWindow(tester, 'disk-refuses.dark');

          expect(size, desktopDrawing);
        },
      );

      testWidgets(
        'when Machine opens in the light theme and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          await showDisk(tester, backend, Brightness.light);
          await openMachinePanel(tester, barFigure(Glyphs.disk));

          final size = await captureWindow(tester, 'disk-machine.light');

          expect(size, desktopDrawing);
        },
      );

      testWidgets(
        'when Machine opens in the dark theme and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          await showDisk(tester, backend, Brightness.dark);
          await openMachinePanel(tester, barFigure(Glyphs.disk));

          final size = await captureWindow(tester, 'disk-machine.dark');

          expect(size, desktopDrawing);
        },
      );
    },
  );

  group("Given Search open, and its PC's disk full,", () {
    late FailsMessages backend;

    setUp(
      () => backend = diskBackend(
        DiskState.full,
        refuses: "your PC's disk is full",
        held: true,
      ),
    );

    testWidgets(
      'when "What takes the most room?" comes back in the light theme and the window is captured, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        await showDisk(
          tester,
          backend,
          Brightness.light,
          sends: 'What takes the most room?',
        );

        final size = await captureWindow(tester, 'disk-full.light');

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      'when "What takes the most room?" comes back in the dark theme and the window is captured, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        await showDisk(
          tester,
          backend,
          Brightness.dark,
          sends: 'What takes the most room?',
        );

        final size = await captureWindow(tester, 'disk-full.dark');

        expect(size, desktopDrawing);
      },
    );
  });

  group("Given Search open, and 9 GB left on its PC's C:,", () {
    late FailsMessages backend;

    setUp(() => backend = diskBackend(DiskState.low));

    testWidgets('when the window is captured in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      await showDisk(tester, backend, Brightness.light);

      final size = await captureWindow(tester, 'disk-low.light');

      expect(size, desktopDrawing);
    });

    testWidgets('when the window is captured in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      await showDisk(tester, backend, Brightness.dark);

      final size = await captureWindow(tester, 'disk-low.dark');

      expect(size, desktopDrawing);
    });
  });

  group("Given Search open, and its PC's disk back at 14:28 since 14:20,", () {
    late FailsMessages backend;

    setUp(() => backend = diskBackend(null, back: true));

    testWidgets('when the window is captured in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      await showDisk(tester, backend, Brightness.light);

      final size = await captureWindow(tester, 'disk-back.light');

      expect(size, desktopDrawing);
    });

    testWidgets('when the window is captured in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      await showDisk(tester, backend, Brightness.dark);

      final size = await captureWindow(tester, 'disk-back.dark');

      expect(size, desktopDrawing);
    });
  });

  group("Given the phone, its PC's disk taking no writes,", () {
    late FailsMessages backend;

    setUp(
      () => backend = diskBackend(
        DiskState.refuses,
        refuses: "your PC's disk takes no writes",
        held: true,
      ),
    );

    testWidgets('when Home is captured in the light theme, '
        'then the capture is the size of a phone drawing.', (tester) async {
      await showDiskOnPhone(tester, backend, Brightness.light);

      final size = await captureWindow(tester, 'disk-phone-home.light');

      expect(size, phoneDrawing);
    });

    testWidgets('when Home is captured in the dark theme, '
        'then the capture is the size of a phone drawing.', (tester) async {
      await showDiskOnPhone(tester, backend, Brightness.dark);

      final size = await captureWindow(tester, 'disk-phone-home.dark');

      expect(size, phoneDrawing);
    });

    testWidgets(
      "when Machine's sheet opens in the light theme and is captured, "
      'then the capture is the size of a phone drawing.',
      (tester) async {
        await showDiskOnPhone(tester, backend, Brightness.light);
        await openMachineSheet(tester);

        final size = await captureWindow(tester, 'disk-phone-machine.light');

        expect(size, phoneDrawing);
      },
    );

    testWidgets("when Machine's sheet opens in the dark theme and is captured, "
        'then the capture is the size of a phone drawing.', (tester) async {
      await showDiskOnPhone(tester, backend, Brightness.dark);
      await openMachineSheet(tester);

      final size = await captureWindow(tester, 'disk-phone-machine.dark');

      expect(size, phoneDrawing);
    });

    testWidgets(
      'when Home turns to Projects in the light theme and is captured, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        await showDiskOnPhone(tester, backend, Brightness.light);
        await tester.tap(find.text('Projects'));
        await settle(tester);

        final size = await captureWindow(tester, 'disk-phone-projects.light');

        expect(size, phoneDrawing);
      },
    );

    testWidgets(
      'when "Is it full, or broken?" comes back in Search in the light theme and is captured, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        await showDiskOnPhone(tester, backend, Brightness.light);
        await showChat(tester, diskChat);
        await sendFrom(tester, composerField, 'Is it full, or broken?');

        final size = await captureWindow(tester, 'disk-phone-chat.light');

        expect(size, phoneDrawing);
      },
    );

    testWidgets(
      'when "Is it full, or broken?" comes back in Search in the dark theme and is captured, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        await showDiskOnPhone(tester, backend, Brightness.dark);
        await showChat(tester, diskChat);
        await sendFrom(tester, composerField, 'Is it full, or broken?');

        final size = await captureWindow(tester, 'disk-phone-chat.dark');

        expect(size, phoneDrawing);
      },
    );
  });

  group("Given the phone, and 9 GB left on its PC's C:,", () {
    late FailsMessages backend;

    setUp(() => backend = diskBackend(DiskState.low));

    testWidgets('when Home is captured in the light theme, '
        'then the capture is the size of a phone drawing.', (tester) async {
      await showDiskOnPhone(tester, backend, Brightness.light);

      final size = await captureWindow(tester, 'disk-phone-low.light');

      expect(size, phoneDrawing);
    });

    testWidgets('when Home is captured in the dark theme, '
        'then the capture is the size of a phone drawing.', (tester) async {
      await showDiskOnPhone(tester, backend, Brightness.dark);

      final size = await captureWindow(tester, 'disk-phone-low.dark');

      expect(size, phoneDrawing);
    });

    testWidgets(
      'when Home turns to Projects in the light theme and is captured, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        await showDiskOnPhone(tester, backend, Brightness.light);
        await tester.tap(find.text('Projects'));
        await settle(tester);

        final size = await captureWindow(
          tester,
          'disk-phone-projects-low.light',
        );

        expect(size, phoneDrawing);
      },
    );
  });

  testWidgets("Given the phone, and its PC's disk full, in the light theme, "
      'when Home is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await showDiskOnPhone(
      tester,
      diskBackend(DiskState.full),
      Brightness.light,
    );

    final size = await captureWindow(tester, 'disk-phone-full.light');

    expect(size, phoneDrawing);
  });
}
