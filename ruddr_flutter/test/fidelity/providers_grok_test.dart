import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';

import '../shell/grok_subscriptions_test.dart'
    show grokFigure, grokMainAndSecond;
import '../support/app.dart' show openChat;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

// Captures of Providers with Grok's subscriptions (S383, L400), for the
// coordinator to hold to design page 83's `#grok-built`
// (design/subscriptions/grok.html): Grok's section holding Main and
// Second, each login with its own month's bar, opened from Grok's figure,
// which shows Grok's section alone.

/// Starts the app as a desktop drawing on the shell page's chats and
/// [machine], with Grok in the registry, and opens Search.
Future<void> showSearchWithGrok(WidgetTester tester, Machine machine) async {
  await showDesktop(
    tester,
    FakeBackend(
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchThread},
      machine: machine,
      described: FakeAgents.withGrok,
    ),
  );
  openChat(tester, ChatState.search.id);
  // Design pages' agent works and its avatar never comes to rest, so the
  // capture waits out the rest's motion instead.
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    "Given Search's chat with Grok's Main, its month 40% used, and Second, its month 20% used, both read 1 min ago, in the light theme, "
    'when Providers opens from Grok and the window is captured, '
    "then the capture shows Grok's Main with its month 60% left and Second with its own 80% left.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithGrok(
        tester,
        grokMainAndSecond(
          mainUsed: 40,
          secondUsed: 20,
          readAt: MachinePage.readAt.subtract(const Duration(minutes: 1)),
        ),
      );

      await openProvidersPanel(tester, grokFigure);
      await captureWindow(tester, 'providers-grok.light');

      expect(
        (
          inProvidersPanel(find.text('60% left')).evaluate().length,
          inProvidersPanel(find.text('80% left')).evaluate().length,
        ),
        (1, 1),
      );
    },
  );

  testWidgets(
    "Given Search's chat with Grok's Main, its month 40% used, and Second, its month 20% used, both read 1 min ago, in the dark theme, "
    'when Providers opens from Grok and the window is captured, '
    "then the capture shows Grok's Main with its month 60% left and Second with its own 80% left.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithGrok(
        tester,
        grokMainAndSecond(
          mainUsed: 40,
          secondUsed: 20,
          readAt: MachinePage.readAt.subtract(const Duration(minutes: 1)),
        ),
      );

      await openProvidersPanel(tester, grokFigure);
      await captureWindow(tester, 'providers-grok.dark');

      expect(
        (
          inProvidersPanel(find.text('60% left')).evaluate().length,
          inProvidersPanel(find.text('80% left')).evaluate().length,
        ),
        (1, 1),
      );
    },
  );
}
