import 'package:flutter_inappwebview_android/flutter_inappwebview_android.dart';
import 'package:flutter_inappwebview_windows/flutter_inappwebview_windows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/webview.dart';

// The web's timers while the app is in the background (A93): on Android, a
// hidden live page's script runs on, and its timers stop only as one with
// every other view's, which the plugin, as the app forks it, does through
// its manager; WebView2 suspends each hidden page whole.

void main() {
  group("Given the web side of pages on Android's web view,", () {
    testWidgets('when its timers are stopped, '
        "then it asks the plugin's manager to pause every view's timers.", (
      tester,
    ) async {
      AndroidInAppWebViewPlatform.registerWith();
      final calls = answerManager(tester);
      final web = WebPageWeb(FakeBackend());
      addTearDown(web.dispose);

      web.timers(running: false);
      await tester.pump();

      expect(calls, ['pauseTimers']);
    });

    testWidgets(
      'when its timers are stopped and then let run, '
      "then it asks the plugin's manager to pause them and then resume them.",
      (tester) async {
        AndroidInAppWebViewPlatform.registerWith();
        final calls = answerManager(tester);
        final web = WebPageWeb(FakeBackend());
        addTearDown(web.dispose);

        web
          ..timers(running: false)
          ..timers(running: true);
        await tester.pump();

        expect(calls, ['pauseTimers', 'resumeTimers']);
      },
    );
  });

  testWidgets('Given the web side of pages on WebView2, '
      'when its timers are stopped, '
      "then it asks nothing of the plugin's manager.", (tester) async {
    WindowsInAppWebViewPlatform.registerWith();
    final calls = answerManager(tester);
    final web = WebPageWeb(FakeBackend());
    addTearDown(web.dispose);

    web.timers(running: false);
    await tester.pump();

    expect(calls, isEmpty);
  });
}
