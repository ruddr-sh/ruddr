import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/theme_choice.dart';

import '../support/app.dart' show FakeFrame;
import '../support/keys.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart' show artifactBackend, openLink, startWithPage;
import '../support/system.dart';
import '../support/webview.dart' show MacRunner, MacWebViewCreation;

// A Mac's window takes the app's theme as its appearance (navigation.md,
// *Ctrl+Shift+L turns the theme*; A374): the app tells its runner the
// theme the device keeps as the window starts and at each turn, on its first
// channel into it, and the window's web views, a page's and a site's,
// which read their pages' `prefers-color-scheme` from its appearance
// alone, draw in it, with nothing to wait for of their own.

/// A Mac, where ⌘ is the primary key.
final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

/// What a Mac's `main` sets: the window taking the app's theme.
final onAMac = macAppearanceProvider.overrideWithValue(const MacAppearance());

/// Starts a Mac's window, its machine read, the device keeping [kept] as
/// its theme, as the window before left it.
Future<void> startMacKeeping(
  WidgetTester tester, {
  required ThemeChoice kept,
}) => showDesktop(
  tester,
  FakeBackend(machine: MachinePage.drawn),
  overrides: [themeChoiceAtStartProvider.overrideWithValue(kept), onAMac],
);

/// Presses ⇧⌘L, the theme's next on a Mac, and waits out the turn's fade.
Future<void> pressMacThemeKey(WidgetTester tester) async {
  await pressKey(tester, LogicalKeyboardKey.keyL, command: true, shift: true);
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    "Given a Mac's window, the device keeping the dark theme, under a light system, "
    'when the window starts, '
    "then the app tells its runner the window's dark theme alone.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final runner = MacRunner()..answer(tester);

      await startMacKeeping(tester, kept: ThemeChoice.dark);

      expect(runner.themes, ['dark']);
    },
    variant: mac,
  );

  testWidgets(
    "Given a Mac's window started on Auto, under a dark system, "
    'when ⇧⌘L is pressed three times, '
    'then the app tells its runner Auto as it starts, then Light, Dark, and Auto again.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final runner = MacRunner()..answer(tester);
      await startMacKeeping(tester, kept: ThemeChoice.auto);

      for (var turn = 0; turn < 3; turn++) {
        await pressMacThemeKey(tester);
      }

      expect(runner.themes, ['auto', 'light', 'dark', 'auto']);
    },
    variant: mac,
  );

  testWidgets(
    "Given a Mac's window, the device keeping the dark theme, under a light system, "
    "when the artifact's site opens in Design pages' panel, "
    "then its view loads it at once, in the window's dark theme, which the app told its runner.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final views = MacWebViewCreation()..answer(tester);
      final backend = artifactBackend();
      final web = WebPageWeb(backend, windows: false);
      addTearDown(web.dispose);
      await startWithPage(
        tester,
        backend,
        web,
        frame: FakeFrame(),
        overrides: [
          themeChoiceAtStartProvider.overrideWithValue(ThemeChoice.dark),
          onAMac,
        ],
      );

      await openLink(tester, ClaudeArtifact.url);

      expect(
        {'window': views.runner.themes, 'loads': views.loadsAsked},
        {
          'window': ['dark'],
          'loads': ['${ClaudeArtifact.url}'],
        },
      );
    },
    variant: mac,
  );
}
