import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/images.dart' show searchScreen;
import '../support/kept_not_sent.dart';
import '../support/phone.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/system.dart';
import 'queue_test.dart' as queue;

// Captures of a message Not sent as its agent ended first (S766; A557), for
// the reviewer: the line under it, with its picture, on both devices.

/// The picture the message carries, by the id the server keeps it by.
const _picture = '20261106T143000.000Z-search-dark.png';

/// Opens Search in a window [size] big, your message "And the empty state,
/// like this." Not sent in it with a picture, as its agent ended.
Future<void> _openNotSent(
  WidgetTester tester,
  Size size,
  Brightness theme,
) async {
  setSystemBrightness(tester, theme);
  setWindowSize(tester, size);
  final backend = searchKeeping(
    [
      keptMessage(
        'And the empty state, like this.',
        notSent: 'its agent ended',
        images: const [_picture],
      ),
    ],
    images: {_picture: searchScreen(dark: theme == Brightness.dark)},
  );
  await pumpApp(
    tester,
    backend: backend,
    overrides: cutOffStart(backend, sends: SendsOnDevice()),
  );
  await queue.showChat(tester, ChatState.search.id);
  await decodePictures(tester);
}

void main() {
  testWidgets(
    'Given a message Not sent in Search on the desktop, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _openNotSent(tester, desktopDrawing, Brightness.light);

      final size = await captureWindow(tester, 'a557/desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a message Not sent in Search on the desktop, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _openNotSent(tester, desktopDrawing, Brightness.dark);

      final size = await captureWindow(tester, 'a557/desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a message Not sent in Search on the phone, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the narrow phone's screen.",
    (tester) async {
      await _openNotSent(tester, narrowPhone, Brightness.light);

      final size = await captureWindow(tester, 'a557/phone.light');

      expect(size, narrowPhone);
    },
  );

  testWidgets(
    'Given a message Not sent in Search on the phone, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the narrow phone's screen.",
    (tester) async {
      await _openNotSent(tester, narrowPhone, Brightness.dark);

      final size = await captureWindow(tester, 'a557/phone.dark');

      expect(size, narrowPhone);
    },
  );
}
