import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/sign_in.dart';
import '../support/system.dart';

// Signing in as design page 79 v3 draws it, at its window's size: C's
// sign-in holding the window (#r-gate), its wait while your browser signs
// you in (#r-gwait), and the R's menu once you're in (#r-in), its head
// naming the plan alone until the pass names the account (the coordinator
// on A285, 1). Made-up chats, each a still.

/// A clock at 14:30 that day, so that the link works until 14:45.
Clock halfPastTwo() => drawingClock(DateTime(2026, 12, 10, 14, 30));

/// Draws the window in [brightness], signed out, its chats those the shell
/// page draws at rest.
Future<FakeBackend> drawGate(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  final backend = FakeBackend(
    chats: ChatState.atRest,
    account: const SignedOut(),
    clock: halfPastTwo(),
  );
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: halfPastTwo(),
    overrides: [OpenedLinks().override],
  );
  await settle(tester);
  return backend;
}

/// Draws the window in [brightness], signed out, after Sign in was clicked:
/// its wait, the link and until when.
Future<void> drawWait(WidgetTester tester, Brightness brightness) async {
  await drawGate(tester, brightness);
  await tester.tap(inSignIn(find.text('Sign in')));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump(motionLimit);
}

/// Draws the window in [brightness], signed in on Anywhere, Search open,
/// the R's menu risen.
Future<void> drawIn(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
    frame: FakeFrame(),
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await clickAndSettle(tester, theR);
}

void main() {
  testWidgets('Given Ruddr signed out, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawGate(tester, Brightness.light);

    expect(await captureWindow(tester, 'a285/r-gate.light'), desktopDrawing);
  });

  testWidgets('Given Ruddr signed out, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawGate(tester, Brightness.dark);

    expect(await captureWindow(tester, 'a285/r-gate.dark'), desktopDrawing);
  });

  testWidgets('Given Ruddr signing in, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWait(tester, Brightness.light);

    expect(await captureWindow(tester, 'a285/r-gwait.light'), desktopDrawing);
  });

  testWidgets('Given Ruddr signing in, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWait(tester, Brightness.dark);

    expect(await captureWindow(tester, 'a285/r-gwait.dark'), desktopDrawing);
  });

  testWidgets(
    "Given Ruddr signed in on Anywhere, the R's menu risen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawIn(tester, Brightness.light);

      expect(await captureWindow(tester, 'a285/r-in.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere, the R's menu risen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawIn(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a285/r-in.dark'), desktopDrawing);
    },
  );
}
