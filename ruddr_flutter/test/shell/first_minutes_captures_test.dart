import 'dart:async';
import 'dart:ui' show Brightness, Size;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart' show tryDemoProvider;
import 'package:ruddr_flutter/src/shell/mac_install.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart' show SetupFailed;
import 'package:ruddr_flutter/src/shell/windows_processor.dart';
import 'package:ruddr_flutter/src/shell/windows_version.dart';

import '../support/captures.dart';
import '../support/desktop_roots.dart' show startFirstRoots;
import '../support/first_minutes.dart';
import '../support/mac_install.dart' show HeldOffer;
import '../support/server_setup.dart';
import '../support/system.dart';
import '../support/wsl_pc.dart';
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
// a Mac's offer to install Ruddr, page 107's, with Try a demo beside it, as
// it offers, installs and fails (A408); WSL's stop on a PC with none, in
// each of its five drawn states (A465); and an ARM PC's (A495).

/// A desktop window narrowed to the phone's frame, as page 104's narrow
/// state is drawn from.
const narrow = Size(500, 700);

/// What opens the demo, as the app's window has it, for WSL's stop, whose
/// captures stand beside page 104's whole.
final triesDemo = tryDemoProvider.overrideWithValue(() {});

void main() {
  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, and the light theme, "
    "when Ruddr's stop shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = notAnsweringYet();
      await startFirst(tester, backend, overrides: [noServerFound]);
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
      await startFirst(tester, backend, overrides: [noServerFound]);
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
      await startFirst(tester, backend, overrides: [noServerFound]);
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
      await startFirst(tester, backend, overrides: [noServerFound]);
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
      await startFirst(
        tester,
        backend,
        window: narrow,
        overrides: [noServerFound],
      );
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-ruddr.narrow');

      expect(size, narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given a computer new to Ruddr, whose server couldn't be installed for want of a network, Ruddr closed since, and the light theme, "
    'when Ruddr is opened again and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final computer = NewComputer();
      final pc = WslPc(defaultName: 'Ubuntu', running: {'Ubuntu'});
      final setup = FakeServerSetup()
        ..failure = const SetupFailed('curl: (6) Could not resolve host');
      await openOn(tester, pc, computer: computer, setup: setup);
      await closeOn(tester, pc);

      await openOn(
        tester,
        pc,
        computer: computer,
        setup: setup,
        overrides: [triesDemo],
      );
      final size = await captureWindow(tester, 'first-again.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given a computer new to Ruddr, whose server couldn't be installed for want of a network, Ruddr closed since, and the dark theme, "
    'when Ruddr is opened again and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final computer = NewComputer();
      final pc = WslPc(defaultName: 'Ubuntu', running: {'Ubuntu'});
      final setup = FakeServerSetup()
        ..failure = const SetupFailed('curl: (6) Could not resolve host');
      await openOn(tester, pc, computer: computer, setup: setup);
      await closeOn(tester, pc);

      await openOn(
        tester,
        pc,
        computer: computer,
        setup: setup,
        overrides: [triesDemo],
      );
      final size = await captureWindow(tester, 'first-again.windows.dark');

      expect(size, desktopDrawing);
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
      await startFirst(
        tester,
        backend,
        window: narrow,
        overrides: [noServerFound],
      );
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
        overrides: [
          noServerFound,
          installOfferProvider.overrideWithValue(offer),
        ],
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
        overrides: [
          noServerFound,
          installOfferProvider.overrideWithValue(offer),
        ],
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
        overrides: [
          noServerFound,
          installOfferProvider.overrideWithValue(offer),
        ],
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
        overrides: [
          noServerFound,
          installOfferProvider.overrideWithValue(offer),
        ],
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
        overrides: [
          noServerFound,
          installOfferProvider.overrideWithValue(offer),
        ],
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
        overrides: [
          noServerFound,
          installOfferProvider.overrideWithValue(offer),
        ],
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

  testWidgets(
    "Given Ruddr's first start on a PC with no WSL, and the light theme, "
    "when Install WSL shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(withWsl: false, defaultName: null);
      await openOn(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(tester, 'first-wsl-asked.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with no WSL, and the dark theme, "
    "when Install WSL shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(withWsl: false, defaultName: null);
      await openOn(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(tester, 'first-wsl-asked.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with WSL and no distro in it, where you clicked Install WSL, and the light theme, "
    "when Installing WSL shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(defaultName: null);
      await openAndInstall(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(tester, 'first-wsl-installing.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with WSL and no distro in it, where you clicked Install WSL, and the dark theme, "
    "when Installing WSL shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(defaultName: null);
      await openAndInstall(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(
        tester,
        'first-wsl-installing.windows.dark',
      );

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with no WSL, whose Windows hasn't the part its machine runs on, and the light theme, "
    "when Restart your PC shows, once you said Yes to Windows and its installer ended and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(withWsl: false, defaultName: null, hasPart: false);
      await openOn(tester, pc, overrides: [triesDemo]);
      await press(tester, 'Install WSL');
      pc.youSayYes();
      await letItMove(tester);
      pc.installerEnds();
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-wsl-restart.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with no WSL, whose Windows hasn't the part its machine runs on, and the dark theme, "
    "when Restart your PC shows, once you said Yes to Windows and its installer ended and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(withWsl: false, defaultName: null, hasPart: false);
      await openOn(tester, pc, overrides: [triesDemo]);
      await press(tester, 'Install WSL');
      pc.youSayYes();
      await letItMove(tester);
      pc.installerEnds();
      await letItMove(tester);

      final size = await captureWindow(
        tester,
        'first-wsl-restart.windows.dark',
      );

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with WSL and no distro in it, its virtualization off, where you clicked Install WSL, and the light theme, "
    "when This PC can't run WSL yet shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(defaultName: null, virtualization: false);
      await openAndInstall(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(
        tester,
        'first-wsl-virtualization-off.windows',
      );

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with WSL and no distro in it, its virtualization off, where you clicked Install WSL, and the dark theme, "
    "when This PC can't run WSL yet shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(defaultName: null, virtualization: false);
      await openAndInstall(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(
        tester,
        'first-wsl-virtualization-off.windows.dark',
      );

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with no WSL, whose rules refuse it, and the light theme, "
    "when This PC's rules don't allow it shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(withWsl: false, defaultName: null);
      await openOn(tester, pc, overrides: [triesDemo]);
      await press(tester, 'Install WSL');
      pc.refuses(theRulesNo);
      await letItMove(tester);

      final size = await captureWindow(tester, 'first-wsl-not-allowed.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with no WSL, whose rules refuse it, and the dark theme, "
    "when This PC's rules don't allow it shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(withWsl: false, defaultName: null);
      await openOn(tester, pc, overrides: [triesDemo]);
      await press(tester, 'Install WSL');
      pc.refuses(theRulesNo);
      await letItMove(tester);

      final size = await captureWindow(
        tester,
        'first-wsl-not-allowed.windows.dark',
      );

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with an ARM processor and no WSL, and the light theme, "
    'when it says so and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(
        withWsl: false,
        defaultName: null,
        machine: WindowsProcessor.arm64,
      );
      await openOn(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(tester, 'first-arm.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with an ARM processor and no WSL, and the dark theme, "
    'when it says so and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(
        withWsl: false,
        defaultName: null,
        machine: WindowsProcessor.arm64,
      );
      await openOn(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(tester, 'first-arm.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with no WSL, whose Windows 10 has had no update since November 2022, and the light theme, "
    'when it says so and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(
        withWsl: false,
        defaultName: null,
        version: const WindowsVersion(19045, 2006),
      );
      await openOn(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(tester, 'first-old-windows.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given Ruddr's first start on a PC with no WSL, whose Windows 10 has had no update since November 2022, and the dark theme, "
    'when it says so and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(
        withWsl: false,
        defaultName: null,
        version: const WindowsVersion(19045, 2006),
      );
      await openOn(tester, pc, overrides: [triesDemo]);

      final size = await captureWindow(
        tester,
        'first-old-windows.windows.dark',
      );

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given an Ubuntu-22.04 that runs without systemd, with five programs in it, and the light theme, "
    'when Ruddr opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
        ..systemdOff.add('Ubuntu-22.04')
        ..itRuns['Ubuntu-22.04'] = ['vim', 'node', 'bash', 'python3', 'ruby'];

      await openOn(tester, pc, overrides: [triesDemo]);
      final size = await captureWindow(tester, 'first-systemd.runs.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given an Ubuntu-22.04 that runs without systemd, with nothing in it, and the light theme, "
    'when Ruddr opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
        ..systemdOff.add('Ubuntu-22.04');

      await openOn(tester, pc, overrides: [triesDemo]);
      final size = await captureWindow(tester, 'first-systemd.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given an Ubuntu-22.04 that runs without systemd, whose settings are still being written, and the light theme, "
    'when Turn it on is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
        ..systemdOff.add('Ubuntu-22.04')
        ..writes = Completer();

      await openOn(tester, pc, overrides: [triesDemo]);
      await press(tester, 'Turn it on');
      final size = await captureWindow(tester, 'first-systemd.turning.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets("Given an Ubuntu-22.04 of WSL's version 1, and the light theme, "
      'when Ruddr opens and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
      ..ofVersion1.add('Ubuntu-22.04');

    await openOn(tester, pc, overrides: [triesDemo]);
    final size = await captureWindow(tester, 'first-wsl2.windows');

    expect(size, desktopDrawing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    "Given an Alpine, which has no systemd, alone in WSL, and the light theme, "
    'when Ruddr opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final pc = WslPc(defaultName: 'Alpine', running: {'Alpine'})
        ..withoutSystemd.add('Alpine');

      await openOn(tester, pc, overrides: [triesDemo]);
      final size = await captureWindow(tester, 'first-no-systemd.windows');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given an Ubuntu-22.04 that runs without systemd, with five programs in it, and the dark theme, "
    'when Ruddr opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
        ..systemdOff.add('Ubuntu-22.04')
        ..itRuns['Ubuntu-22.04'] = ['vim', 'node', 'bash', 'python3', 'ruby'];

      await openOn(tester, pc, overrides: [triesDemo]);
      final size = await captureWindow(
        tester,
        'first-systemd.runs.windows.dark',
      );

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given an Ubuntu-22.04 that runs without systemd, with nothing in it, and the dark theme, "
    'when Ruddr opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
        ..systemdOff.add('Ubuntu-22.04');

      await openOn(tester, pc, overrides: [triesDemo]);
      final size = await captureWindow(tester, 'first-systemd.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given an Ubuntu-22.04 that runs without systemd, whose settings are still being written, and the dark theme, "
    'when Turn it on is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
        ..systemdOff.add('Ubuntu-22.04')
        ..writes = Completer();

      await openOn(tester, pc, overrides: [triesDemo]);
      await press(tester, 'Turn it on');
      final size = await captureWindow(
        tester,
        'first-systemd.turning.windows.dark',
      );

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets("Given an Ubuntu-22.04 of WSL's version 1, and the dark theme, "
      'when Ruddr opens and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    final pc = WslPc(defaultName: 'Ubuntu-22.04', running: {'Ubuntu-22.04'})
      ..ofVersion1.add('Ubuntu-22.04');

    await openOn(tester, pc, overrides: [triesDemo]);
    final size = await captureWindow(tester, 'first-wsl2.windows.dark');

    expect(size, desktopDrawing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    "Given an Alpine, which has no systemd, alone in WSL, and the dark theme, "
    'when Ruddr opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final pc = WslPc(defaultName: 'Alpine', running: {'Alpine'})
        ..withoutSystemd.add('Alpine');

      await openOn(tester, pc, overrides: [triesDemo]);
      final size = await captureWindow(tester, 'first-no-systemd.windows.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
