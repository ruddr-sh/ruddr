import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/machine.dart' show showDesktop;
import '../support/motion.dart';
import '../support/system.dart';

// Captures of the app's tips (L358): a plain one, Bring in's, and one that
// names its keys, New chat's, each on the pages' ink with a control's
// corner (design page 20's `.qtip`), in both themes.

/// Starts the app on the chats at rest, and rests the pointer on the
/// control whose tip is [tip] until its tip shows.
Future<void> restOnTipOf(WidgetTester tester, String tip) async {
  await showDesktop(tester, FakeBackend(chats: ChatState.atRest));
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(findTip(tip)));
  await settle(tester);
}

void main() {
  testWidgets(
    "Given the pointer resting on the rail's Bring in, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing (L358).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await restOnTipOf(tester, 'Bring in');

      final size = await captureWindow(tester, 'l358/tip-plain.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the pointer resting on the rail's Bring in, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing (L358).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await restOnTipOf(tester, 'Bring in');

      final size = await captureWindow(tester, 'l358/tip-plain.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the pointer resting on the rail's New chat, which Ctrl+N does, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing (L358).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await restOnTipOf(tester, 'New chat');

      final size = await captureWindow(tester, 'l358/tip-keys.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the pointer resting on the rail's New chat, which Ctrl+N does, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing (L358).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await restOnTipOf(tester, 'New chat');

      final size = await captureWindow(tester, 'l358/tip-keys.dark');

      expect(size, desktopDrawing);
    },
  );
}
