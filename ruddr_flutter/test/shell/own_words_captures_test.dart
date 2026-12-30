import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../phone/threads_test.dart' show filterTab;
import '../support/captures.dart';
import '../support/motion.dart' show settle;
import '../support/pages.dart' show goThrough;
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'margin_rules_test.dart' show panelTab;

// Captures of a chat's Threads at rest, for the coordinator (L742): one whose
// last words are its agent's, one whose last are yours, one you resolved and
// one its agent did. What Find found is in chat_find_captures_test.dart.

/// Design pages' threads, the first of its settled ones resolved by you.
FakeBackend resolvedByEach() => Threaded.backend()
  ..tellThread(Threaded.resolved.first.copyWith(resolvedByAgent: () => false));

/// All of them in the panel, in [brightness], in a window tall enough to show
/// them at once.
Future<void> showAll(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showThreads(
    tester,
    resolvedByEach(),
    size: Size(desktopDrawing.width, 2 * desktopDrawing.height),
  );
  await tapThenSettle(tester, panelTab('All'));
}

/// All of them on the phone, in [brightness], on a screen tall enough to show
/// them at once.
Future<void> showAllOnPhone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startThreadedPhone(
    tester,
    resolvedByEach(),
    size: Size(phoneDrawing.width, 2 * phoneDrawing.height),
  );
  await goThrough(tester, PanelKind.threads);
  await settle(tester);
  await tapThenSettle(tester, filterTab('All'));
}

void main() {
  readsSemantics();

  testWidgets(
    "Given all of Design pages' threads in the panel, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      await showAll(tester, Brightness.light);

      final size = await captureWindow(tester, 'threads.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given all of Design pages' threads in the panel, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      await showAll(tester, Brightness.dark);

      final size = await captureWindow(tester, 'threads.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given all of Design pages' threads on the phone, in the light theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      await showAllOnPhone(tester, Brightness.light);

      final size = await captureWindow(tester, 'phone-threads.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given all of Design pages' threads on the phone, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      await showAllOnPhone(tester, Brightness.dark);

      final size = await captureWindow(tester, 'phone-threads.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );
}
