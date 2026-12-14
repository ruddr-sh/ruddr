import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart' show StatusBar;

import '../shell/warm_chat_test.dart' show rowOf;
import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/sign_in.dart';

// A paired phone needs no sign-in of its own (go-to-market/p1 A; payments.md,
// *Nothing on the desk waits on a sign-in*): signed out or in, it shows Home,
// and Android shows no R, whatever its screen's size.

void main() {
  testWidgets('Given the phone, its server signed out, Search its chat, '
      'when the app opens, '
      "then Home shows with Search's row (go-to-market/p1 A).", (tester) async {
    setPhoneDrawingSize(tester);

    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
      ),
    );
    await settle(tester);

    expect(
      (
        find.byType(Home).evaluate().length,
        rowOf(ChatState.search.id).evaluate().length,
      ),
      (1, 1),
    );
  });

  group("Given Android on a screen as big as a desktop's window,", () {
    testWidgets('when the app opens signed in on Anywhere, '
        'then the status bar ends with no R.', (tester) async {
      setWindowSize(tester, desktopDrawing);

      await pumpApp(tester, backend: FakeBackend(), onPhone: true);
      await settle(tester);

      expect(
        (find.byType(StatusBar).evaluate().length, theR.evaluate().length),
        (1, 0),
      );
    });

    testWidgets('when the app opens signed out, '
        'then the status bar ends with no R (go-to-market/p1 A).', (
      tester,
    ) async {
      setWindowSize(tester, desktopDrawing);

      await pumpApp(
        tester,
        backend: FakeBackend(account: const SignedOut()),
        onPhone: true,
      );
      await settle(tester);

      expect(
        (find.byType(StatusBar).evaluate().length, theR.evaluate().length),
        (1, 0),
      );
    });
  });
}
