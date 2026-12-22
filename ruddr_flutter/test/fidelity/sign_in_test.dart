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

// Signing in as design page 79 v3 draws it, at its window's size: the R's
// menu signed out (#r-out), its wait while your browser signs you in
// (#r-wait), a link that ran out (#r-ended), and your account once you're
// in (#r-in), its head naming the plan alone until the server names the
// account (the coordinator on A285, 1). Made-up chats, each a still.

/// A clock at 14:30 that day, so that the link works until 14:45.
Clock halfPastTwo() => drawingClock(DateTime(2026, 12, 10, 14, 30));

/// Draws the window in [brightness], signed out, its chats those the shell
/// page draws at rest, Search open, the R's menu risen.
Future<FakeBackend> drawOut(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  final backend = FakeBackend(
    chats: ChatState.atRest,
    threads: {ChatState.search.id: ChatState.searchThread},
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
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await clickAndSettle(tester, theR);
  return backend;
}

/// Draws the window in [brightness], signed out, after Sign in was clicked
/// in the R's menu: its wait, the link and until when.
Future<FakeBackend> drawWait(WidgetTester tester, Brightness brightness) async {
  final backend = await drawOut(tester, brightness);
  await tester.tap(inAccountMenu(find.text('Sign in')));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump(motionLimit);
  return backend;
}

/// Draws the window in [brightness], its sign-in's link run out unfinished
/// at 14:45.
Future<void> drawEnded(WidgetTester tester, Brightness brightness) async {
  final backend = await drawWait(tester, brightness);
  backend.account = const SignedOut();
  await settle(tester);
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
  testWidgets("Given Ruddr signed out, the R's menu risen, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawOut(tester, Brightness.light);

    expect(await captureWindow(tester, 'a299/r-out.light'), desktopDrawing);
  });

  testWidgets("Given Ruddr signed out, the R's menu risen, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawOut(tester, Brightness.dark);

    expect(await captureWindow(tester, 'a299/r-out.dark'), desktopDrawing);
  });

  testWidgets("Given Ruddr signing in from the R's menu, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWait(tester, Brightness.light);

    expect(await captureWindow(tester, 'a299/r-wait.light'), desktopDrawing);
  });

  testWidgets("Given Ruddr signing in from the R's menu, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWait(tester, Brightness.dark);

    expect(await captureWindow(tester, 'a299/r-wait.dark'), desktopDrawing);
  });

  testWidgets(
    "Given a sign-in's link run out unfinished, the R's menu risen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawEnded(tester, Brightness.light);

      expect(await captureWindow(tester, 'a299/r-ended.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given a sign-in's link run out unfinished, the R's menu risen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawEnded(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a299/r-ended.dark'), desktopDrawing);
    },
  );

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
