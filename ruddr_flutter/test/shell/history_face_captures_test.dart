import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'history_face_test.dart' show openBackoff;
import 'opens_as_it_stands_test.dart' show holdModelRead;

// Captures of a chat with nothing yet, its agent's face in its middle
// while its history comes (A182; loading.md, design page 26's `.wait`),
// for the coordinator to hold to the page's drawing: Retry backoff,
// archived, its model's read held, at 1280 and on the phone.

void main() {
  testWidgets(
    "Given design page 17's chats, Retry backoff archived and its model's read held, in the light theme, "
    'when it opens, its face comes in and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = AgentsPage.backend();
      holdModelRead(backend, AgentsPage.retryBackoff.id);
      await showAgentsPage(tester, backend, chat: ChatState.search.id);
      await openBackoff(tester, const Duration(milliseconds: 600));
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'history-face.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats, Retry backoff archived and its model's read held, in the dark theme, "
    'when it opens, its face comes in and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = AgentsPage.backend();
      holdModelRead(backend, AgentsPage.retryBackoff.id);
      await showAgentsPage(tester, backend, chat: ChatState.search.id);
      await openBackoff(tester, const Duration(milliseconds: 600));
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'history-face.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats on the phone, Retry backoff archived and its model's read held, in the light theme, "
    'when it opens over Home, its face comes in and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = AgentsPage.backend();
      holdModelRead(backend, AgentsPage.retryBackoff.id);
      await showAgentsPageOnPhone(tester, backend);
      await openBackoff(tester, const Duration(milliseconds: 600));
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'phone-history-face.light');

      expect(size, phoneDrawing);
    },
  );
}
