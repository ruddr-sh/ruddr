import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'on_its_way_test.dart' show send;
import 'queue_test.dart' as queue;

// Captures of a message on its way while the server is out of reach (A515),
// for the coordinator: On its way, with Cancel, under it, on both devices.

/// Opens Search in a window [size] big, takes its server out of reach, and
/// sends "B it is.".
Future<void> _sendOutOfReach(
  WidgetTester tester,
  Size size,
  Brightness theme,
) async {
  setSystemBrightness(tester, theme);
  setWindowSize(tester, size);
  final backend = CutOff(
    chats: ChatState.atRest,
    projects: Projects.all,
    threads: {ChatState.search.id: ChatState.searchThread},
    clock: drawingClock(),
  );
  await pumpApp(
    tester,
    backend: backend,
    overrides: cutOffStart(backend, sends: SendsOnDevice()),
  );
  await queue.showChat(tester, ChatState.search.id);
  backend.goAway();
  await send(tester, 'B it is.');
  await settle(tester);
}

void main() {
  testWidgets(
    'Given "B it is." sent on the desktop with the server out of reach, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _sendOutOfReach(tester, desktopDrawing, Brightness.light);

      final size = await captureWindow(tester, 'a515/desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given "B it is." sent on the desktop with the server out of reach, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _sendOutOfReach(tester, desktopDrawing, Brightness.dark);

      final size = await captureWindow(tester, 'a515/desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given "B it is." sent on the phone with the computer out of reach, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _sendOutOfReach(tester, phoneDrawing, Brightness.light);

      final size = await captureWindow(tester, 'a515/phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given "B it is." sent on the phone with the computer out of reach, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _sendOutOfReach(tester, phoneDrawing, Brightness.dark);

      final size = await captureWindow(tester, 'a515/phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
