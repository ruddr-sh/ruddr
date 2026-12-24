import 'dart:ui' show Brightness, Size;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/mac_install.dart';

import '../support/captures.dart';
import '../support/desktop_roots.dart' show startFirstRoots;
import '../support/first_minutes.dart';
import '../support/mac_install.dart' show HeldOffer;
import '../support/system.dart';
import 'first_minutes_test.dart'
    show
        antigravityMissing,
        claudeMissing,
        codexMissing,
        everyAgentMissing,
        grokMissing;

// A first start's minutes captured (A401; design page 104, *The first
// minutes*), at 1280 × 800, light and dark: Ruddr's stop, the agents' tiles
// and Codex's sign-in, on Windows' line and on a Mac's, and Grok Build's
// two kinds of account on Windows', and each of them again in a window
// 500 by 700, the phone's frame, for the coordinator to hold page 104 to;
// and a Mac's offer to install Ruddr, page 107's, with Try a demo beside
// it, as it offers, installs and fails (A408).

/// A desktop window narrowed to the phone's frame, as page 104's narrow
/// state is drawn from.
const narrow = Size(500, 700);

void main() {
  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, and the light theme, "
    "when Ruddr's stop shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-ruddr.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, and the dark theme, "
    "when Ruddr's stop shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-ruddr.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server answering with hc here and every agent missing, and the light theme, "
    "when the agents' tiles show and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(missing: everyAgentMissing),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-agent.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server answering with hc here and every agent missing, and the dark theme, "
    "when the agents' tiles show and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(missing: everyAgentMissing),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-agent.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server answering with hc and Codex here, Codex signed out, the other agents missing, and the light theme, "
    "when Codex's sign-in shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, antigravityMissing, grokMissing],
          signedOut: [AgentKind.codex],
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-sign-in.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server answering with hc and Codex here, Codex signed out, the other agents missing, and the dark theme, "
    "when Codex's sign-in shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, antigravityMissing, grokMissing],
          signedOut: [AgentKind.codex],
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-sign-in.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given a Mac's first start, no build of Ruddr run here before, its server not answering yet, and the light theme, "
    "when Ruddr's stop shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-ruddr.mac');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given a Mac's first start, no build of Ruddr run here before, its server not answering yet, and the dark theme, "
    "when Ruddr's stop shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-ruddr.mac.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given a Mac's first start, no build of Ruddr run here before, its server answering with hc here and every agent missing, and the light theme, "
    "when the agents' tiles show and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(missing: everyAgentMissing),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-agent.mac');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given a Mac's first start, no build of Ruddr run here before, its server answering with hc here and every agent missing, and the dark theme, "
    "when the agents' tiles show and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(missing: everyAgentMissing),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-agent.mac.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given a Mac's first start, no build of Ruddr run here before, its server answering with hc and Codex here, Codex signed out, the other agents missing, and the light theme, "
    "when Codex's sign-in shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, antigravityMissing, grokMissing],
          signedOut: [AgentKind.codex],
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-sign-in.mac');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given a Mac's first start, no build of Ruddr run here before, its server answering with hc and Codex here, Codex signed out, the other agents missing, and the dark theme, "
    "when Codex's sign-in shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, antigravityMissing, grokMissing],
          signedOut: [AgentKind.codex],
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-sign-in.mac.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server answering with hc and Grok Build here, Grok Build signed out, signing in with a Cursor account or a Grok account, and the light theme, "
    "when Grok Build's sign-in shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, codexMissing, antigravityMissing],
          signedOut: [grok],
          signInWays: grokWays,
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-sign-in-grok.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server answering with hc and Grok Build here, Grok Build signed out, signing in with a Cursor account or a Grok account, and the dark theme, "
    "when Grok Build's sign-in shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, codexMissing, antigravityMissing],
          signedOut: [grok],
          signInWays: grokWays,
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(
        tester,
        'first-sign-in-grok.windows.dark',
      );

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start in a window 500 by 700, the phone's frame, no build of Ruddr run here before, its server not answering yet, and the light theme, "
    "when Ruddr's stop shows and the window is captured, "
    'then the capture is the window\'s size.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend, window: narrow);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-ruddr.narrow');

      expect(size, narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start in a window 500 by 700, the phone's frame, no build of Ruddr run here before, its server not answering yet, and the dark theme, "
    "when Ruddr's stop shows and the window is captured, "
    'then the capture is the window\'s size.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend, window: narrow);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-ruddr.narrow.dark');

      expect(size, narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start in a window 500 by 700, the phone's frame, no build of Ruddr run here before, its server answering with hc here and every agent missing, and the light theme, "
    "when the agents' tiles shows and the window is captured, "
    'then the capture is the window\'s size.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend, window: narrow);
      await answerWith(
        tester,
        backend,
        readingWith(missing: everyAgentMissing),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-agent.narrow');

      expect(size, narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start in a window 500 by 700, the phone's frame, no build of Ruddr run here before, its server answering with hc here and every agent missing, and the dark theme, "
    "when the agents' tiles shows and the window is captured, "
    'then the capture is the window\'s size.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend, window: narrow);
      await answerWith(
        tester,
        backend,
        readingWith(missing: everyAgentMissing),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-agent.narrow.dark');

      expect(size, narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start in a window 500 by 700, the phone's frame, no build of Ruddr run here before, its server answering with hc and Codex here, Codex signed out, the other agents missing, and the light theme, "
    "when Codex's sign-in shows and the window is captured, "
    'then the capture is the window\'s size.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend, window: narrow);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, antigravityMissing, grokMissing],
          signedOut: [AgentKind.codex],
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-sign-in.narrow');

      expect(size, narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start in a window 500 by 700, the phone's frame, no build of Ruddr run here before, its server answering with hc and Codex here, Codex signed out, the other agents missing, and the dark theme, "
    "when Codex's sign-in shows and the window is captured, "
    'then the capture is the window\'s size.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend, window: narrow);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, antigravityMissing, grokMissing],
          signedOut: [AgentKind.codex],
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-sign-in.narrow.dark');

      expect(size, narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start in a window 500 by 700, the phone's frame, no build of Ruddr run here before, its server answering with hc and Grok Build here, Grok Build signed out, signing in with a Cursor account or a Grok account, and the light theme, "
    "when Grok Build's sign-in shows and the window is captured, "
    'then the capture is the window\'s size.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend, window: narrow);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, codexMissing, antigravityMissing],
          signedOut: [grok],
          signInWays: grokWays,
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-sign-in-grok.narrow');

      expect(size, narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Windows' first start in a window 500 by 700, the phone's frame, no build of Ruddr run here before, its server answering with hc and Grok Build here, Grok Build signed out, signing in with a Cursor account or a Grok account, and the dark theme, "
    "when Grok Build's sign-in shows and the window is captured, "
    'then the capture is the window\'s size.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = notAnsweringYet();
      await startFirst(tester, backend, window: narrow);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, codexMissing, antigravityMissing],
          signedOut: [grok],
          signInWays: grokWays,
        ),
      );
      await letItMove(tester);

      final size = await captureWindow(
        tester,
        'first-sign-in-grok.narrow.dark',
      );

      expect(size, narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'Given Ruddr opened on a Mac from Downloads, its server not answering, and the light theme, '
    'when it offers to install itself and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final offer = HeldOffer();
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: [installOfferProvider.overrideWithValue(offer)],
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'install-offer.macos');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'Given Ruddr opened on a Mac from Downloads, its server not answering, and the dark theme, '
    'when it offers to install itself and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final offer = HeldOffer();
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: [installOfferProvider.overrideWithValue(offer)],
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'install-offer.macos.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'Given Ruddr opened on a Mac from Downloads, its server not answering, and the light theme, '
    'when Install is pressed and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final offer = HeldOffer();
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: [installOfferProvider.overrideWithValue(offer)],
      );
      await tester.tap(firstButton('Install'));
      await letItMove(tester);

      final size = await captureWindow(tester, 'install-going.macos');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'Given Ruddr opened on a Mac from Downloads, its server not answering, and the dark theme, '
    'when Install is pressed and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final offer = HeldOffer();
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: [installOfferProvider.overrideWithValue(offer)],
      );
      await tester.tap(firstButton('Install'));
      await letItMove(tester);

      final size = await captureWindow(tester, 'install-going.macos.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'Given Ruddr opened on a Mac from Downloads, its server not answering, and the light theme, '
    'when Install is pressed, the disk is full and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final offer = HeldOffer();
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: [installOfferProvider.overrideWithValue(offer)],
      );
      await tester.tap(firstButton('Install'));
      offer.installs.single.completeError(
        const NotInstalled('No space left on device'),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'install-failed.macos');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'Given Ruddr opened on a Mac from Downloads, its server not answering, and the dark theme, '
    'when Install is pressed, the disk is full and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final offer = HeldOffer();
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: [installOfferProvider.overrideWithValue(offer)],
      );
      await tester.tap(firstButton('Install'));
      offer.installs.single.completeError(
        const NotInstalled('No space left on device'),
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'install-failed.macos.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
