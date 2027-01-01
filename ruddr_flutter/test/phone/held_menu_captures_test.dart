import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/captures.dart';
import '../support/held_words.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart' show readsSemantics;
import '../support/system.dart';

// Captures of the menu over the words you hold on the phone (L744), over a
// message, in a sheet and over a box's own words, for the coordinator to read
// by eye. The menu sets its words in the phone's own font, which a test can
// only draw as squares. An iPhone's are in held_menu_iphone_captures_test.dart.

void main() {
  // The way to the note's sheet reads its list's nodes.
  readsSemantics();

  testWidgets(
    "Given an agent's message in a chat on the phone, in the light theme, "
    'when words in it are held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await holdInMessage(tester);
      final size = await captureWindow(tester, 'l744/message.light.android');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given an agent's message in a chat on the phone, in the dark theme, "
    'when words in it are held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await holdInMessage(tester);
      final size = await captureWindow(tester, 'l744/message.dark.android');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given your note open in its page's sheet on the phone, in the light theme, "
    'when a word in it is held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await holdInSheet(tester);
      final size = await captureWindow(tester, 'l744/sheet.light.android');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given your note open in its page's sheet on the phone, in the dark theme, "
    'when a word in it is held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await holdInSheet(tester);
      final size = await captureWindow(tester, 'l744/sheet.dark.android');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's box with words in it on the phone, in the light theme, "
    'when one of them is held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await holdInBox(tester);
      final size = await captureWindow(tester, 'l744/box.light.android');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's box with words in it on the phone, in the dark theme, "
    'when one of them is held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await holdInBox(tester);
      final size = await captureWindow(tester, 'l744/box.dark.android');

      expect(size, phoneDrawing);
    },
  );
}
