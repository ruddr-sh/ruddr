import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/model/machine.dart';

import '../shell/offer_test.dart' show holdsNone, startOn, yearlyEnded;
import '../shell/sign_in_test.dart' show halfPastTwo;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/pair_phone.dart';
import '../support/sign_in.dart';
import '../support/system.dart';

// Anywhere offered behind the R as design page 110 draws it, at its window's
// size (A438; offer/p1 A): the R's menu signed out (#r-out), signed in with
// no plan (#r-in), once a plan ended (#r-ended), and the toast of a phone
// just paired on the Wi-Fi (#r-paired). Made-up chats, each a still.

/// Draws the window in [brightness], its chats those the shell page draws
/// at rest, Search open, signed in as [account], the R's menu risen.
Future<void> drawMenu(
  WidgetTester tester,
  Brightness brightness,
  Account account,
) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await startOn(
    tester,
    FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
      account: account,
      clock: halfPastTwo(),
    ),
    links: OpenedLinks(),
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await clickAndSettle(tester, theR);
}

/// Draws the window in [brightness], signed out, its chats those the shell
/// page draws at rest, Search open, a phone on Android just paired on this
/// PC's Wi-Fi, its toast showing.
Future<void> drawPaired(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  final backend = FakeBackend(
    chats: ChatState.atRest,
    threads: {ChatState.search.id: ChatState.searchThread},
    account: const SignedOut(),
    clock: halfPastTwo(),
    machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
  );
  await startPairing(
    tester,
    backend,
    clock: halfPastTwo(),
    network: TableNetwork([
      (address: '127.0.0.1', interface: 1),
      (address: '192.168.1.23', interface: 12),
    ], routed: 12),
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await openPairPhone(tester);
  backend.phonePairs(system: 'Android');
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets("Given Ruddr signed out, the R's menu risen, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawMenu(tester, Brightness.light, const SignedOut());

    expect(await captureWindow(tester, 'a438/r-out.light'), desktopDrawing);
  });

  testWidgets("Given Ruddr signed out, the R's menu risen, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawMenu(tester, Brightness.dark, const SignedOut());

    expect(await captureWindow(tester, 'a438/r-out.dark'), desktopDrawing);
  });

  testWidgets(
    "Given Ruddr signed in to an account that holds no plan, the R's menu risen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMenu(tester, Brightness.light, holdsNone);

      expect(await captureWindow(tester, 'a438/r-in.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in to an account that holds no plan, the R's menu risen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMenu(tester, Brightness.dark, holdsNone);

      expect(await captureWindow(tester, 'a438/r-in.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in to an account whose plan ended on Nov 26, the R's menu risen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMenu(tester, Brightness.light, yearlyEnded);

      expect(await captureWindow(tester, 'a438/r-ended.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in to an account whose plan ended on Nov 26, the R's menu risen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMenu(tester, Brightness.dark, yearlyEnded);

      expect(await captureWindow(tester, 'a438/r-ended.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed out, a phone on Android just paired on this PC's Wi-Fi, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPaired(tester, Brightness.light);

      expect(
        await captureWindow(tester, 'a438/r-paired.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Ruddr signed out, a phone on Android just paired on this PC's Wi-Fi, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPaired(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a438/r-paired.dark'), desktopDrawing);
    },
  );
}
