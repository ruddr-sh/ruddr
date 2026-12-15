import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../shell/thread_words_test.dart' show levels, onItMessage;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/selection.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'thread_words_test.dart' show longPressWords, startThreadOn;

// Captures of a thread on a chat's message's words on the phone (A304),
// for the coordinator to hold beside the desktop's: the words selected in
// Design pages' "On it", the platform's toolbar as it opens and its rest,
// Start a thread last in it, and the new thread's card on them in the
// phone's Threads. The toolbar sets its words in the phone's own font,
// naming none, which a test can only draw as squares: the test font takes
// every word with no font named, whatever font is loaded.

void main() {
  testWidgets(
    'Given Design pages with its threads on the phone, in the light theme, '
    "when \"a chat's threads and a page's levels\" in the coordinator's \"On it\" is long-pressed across and the window captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startThreadedPhone(tester, Threaded.backend());

      await longPressWords(tester, onItMessage, levels);
      final size = await captureWindow(tester, 'a304/toolbar.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone, in the dark theme, '
    "when \"a chat's threads and a page's levels\" in the coordinator's \"On it\" is long-pressed across and the window captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startThreadedPhone(tester, Threaded.backend());

      await longPressWords(tester, onItMessage, levels);
      final size = await captureWindow(tester, 'a304/toolbar.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone, in the light theme, '
    "when \"a chat's threads and a page's levels\" in the coordinator's \"On it\" is long-pressed across, the rest of its toolbar opened, and the window captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startThreadedPhone(tester, Threaded.backend());

      await longPressWords(tester, onItMessage, levels);
      await openToolbarRest(tester);
      final size = await captureWindow(tester, 'a304/toolbar-rest.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone, in the dark theme, '
    "when \"a chat's threads and a page's levels\" in the coordinator's \"On it\" is long-pressed across, the rest of its toolbar opened, and the window captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startThreadedPhone(tester, Threaded.backend());

      await longPressWords(tester, onItMessage, levels);
      await openToolbarRest(tester);
      final size = await captureWindow(tester, 'a304/toolbar-rest.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone, in the light theme, '
    "when \"a chat's threads and a page's levels\" in the coordinator's \"On it\" is long-pressed across, Start a thread tapped in its toolbar, and the window captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startThreadedPhone(tester, Threaded.backend());

      await startThreadOn(tester, onItMessage, levels);
      await settle(tester);
      final size = await captureWindow(tester, 'a304/thread.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone, in the dark theme, '
    "when \"a chat's threads and a page's levels\" in the coordinator's \"On it\" is long-pressed across, Start a thread tapped in its toolbar, and the window captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startThreadedPhone(tester, Threaded.backend());

      await startThreadOn(tester, onItMessage, levels);
      await settle(tester);
      final size = await captureWindow(tester, 'a304/thread.dark');

      expect(size, phoneDrawing);
    },
  );
}
