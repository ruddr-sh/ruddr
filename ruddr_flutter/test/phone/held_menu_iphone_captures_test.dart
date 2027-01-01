import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/captures.dart';
import '../support/held_words.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart' show readsSemantics;
import '../support/system.dart';

// Captures of the menu over the words you hold on an iPhone (L744), over a
// message, in a sheet and over a box's own words, for the coordinator to read
// by eye. The menu sets its words in the phone's own font, which a test can
// only draw as squares.

void main() {
  // The way to the note's sheet reads its list's nodes.
  readsSemantics();

  final iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets(
    "Given an agent's message in a chat on an iPhone, in the light theme, "
    'when words in it are held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await holdInMessage(tester);
      final size = await captureWindow(tester, 'l744/message.light.iphone');

      expect(size, phoneDrawing);
    },
    variant: iPhone,
  );

  testWidgets(
    "Given an agent's message in a chat on an iPhone, in the dark theme, "
    'when words in it are held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await holdInMessage(tester);
      final size = await captureWindow(tester, 'l744/message.dark.iphone');

      expect(size, phoneDrawing);
    },
    variant: iPhone,
  );

  testWidgets(
    "Given your note open in its page's sheet on an iPhone, in the light theme, "
    'when a word in it is held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await holdInSheet(tester);
      final size = await captureWindow(tester, 'l744/sheet.light.iphone');

      expect(size, phoneDrawing);
    },
    variant: iPhone,
  );

  testWidgets(
    "Given your note open in its page's sheet on an iPhone, in the dark theme, "
    'when a word in it is held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await holdInSheet(tester);
      final size = await captureWindow(tester, 'l744/sheet.dark.iphone');

      expect(size, phoneDrawing);
    },
    variant: iPhone,
  );

  testWidgets(
    "Given a chat's box with words in it on an iPhone, in the light theme, "
    'when one of them is held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await holdInBox(tester);
      final size = await captureWindow(tester, 'l744/box.light.iphone');

      expect(size, phoneDrawing);
    },
    variant: iPhone,
  );

  testWidgets(
    "Given a chat's box with words in it on an iPhone, in the dark theme, "
    'when one of them is held and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await holdInBox(tester);
      final size = await captureWindow(tester, 'l744/box.dark.iphone');

      expect(size, phoneDrawing);
    },
    variant: iPhone,
  );
}
