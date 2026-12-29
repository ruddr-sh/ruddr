import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../phone/file_note_lines_test.dart' as phone;
import '../phone/files_test.dart' show inFileScreen;
import '../support/app.dart' show deliver;
import '../support/captures.dart';
import '../support/code_read.dart';
import '../support/files_fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/noted_lines.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart';
import '../support/system.dart';
import 'file_note_on_its_way_test.dart' show send;
import 'files_test.dart' show ctrlClickLine, showKestrelFiles;

// Captures of a file's note whose line its agent rewrote since (A617), for the
// coordinator: in Files' margin at the file's foot, and on the phone in the
// sheet's list and whole.

/// Shows the note's card on the desktop, at the foot of moorings.dart.
Future<void> showOutdatedInMargin(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = mooringsOnDisk(from: 60);
  await showKestrelFiles(tester, backend);
  await openFileInFiles(tester, mooringsPath);
  await readLineAt(tester, filesCode, mooring(100), under: 165);
  await ctrlClickLine(tester, mooring(100));
  mooring100Rewritten(backend);
  await send(tester, phone.words);
  await deliver(tester);
  await readLineAt(tester, filesCode, mooring(200), under: 165);
}

/// Shows the note whole in the sheet over moorings.dart on the phone.
Future<void> showOutdatedOnPhone(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = mooringsOnDisk(from: 60);
  await phone.openMooring100(tester, backend);
  mooring100Rewritten(backend);
  await phone.beginNote(tester, phone.words);
  await phone.tapSend(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a note in Files' margin whose line its agent rewrote since, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showOutdatedInMargin(tester, Brightness.light);

      final size = await captureWindow(tester, 'a617/margin-outdated.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note in Files' margin whose line its agent rewrote since, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showOutdatedInMargin(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a617/margin-outdated.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note whole in the phone's sheet whose line its agent rewrote since, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showOutdatedOnPhone(tester, Brightness.light);

      final size = await captureWindow(tester, 'a617/phone-outdated.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a note in the list of the phone's sheet whose line its agent rewrote since, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showOutdatedOnPhone(tester, Brightness.dark);
      await tester.tap(inFileScreen(findTip('Threads')));
      await letPageSettle(tester);
      await tester.tap(inFileScreen(findTip('Threads')));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'a617/phone-list-outdated.dark');

      expect(size, phoneDrawing);
    },
  );
}
