import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart' show StatusBar;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../shell/warm_chat_test.dart' show rowOf;
import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/sign_in.dart';

// A paired phone shows the same sign-in while its server is signed out
// (sign-in/p1 C; design page 79, rule 11), and its Sign in opens the link
// in the phone's own browser.

void main() {
  group('Given the phone, its server signed out, Search its chat,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
      ),
    );

    testWidgets(
      'when the app opens, '
      'then it shows the sign-in alone: "Sign in to go on" and Sign in, and no Home.',
      (tester) async {
        setPhoneDrawingSize(tester);

        await pumpApp(tester, backend: backend);
        await settle(tester);

        expect(
          (
            inSignIn(find.text('Sign in to go on')).evaluate().length,
            inSignIn(find.text('Sign in')).evaluate().length,
            find.byType(Home).evaluate().length,
          ),
          (1, 1, 0),
        );
      },
    );

    testWidgets(
      'when Sign in is tapped, '
      "then the server is asked to sign in, and the phone's browser opens at its link.",
      (tester) async {
        setPhoneDrawingSize(tester);
        final links = OpenedLinks();
        await pumpApp(tester, backend: backend, overrides: [links.override]);
        await settle(tester);

        await tester.tap(inSignIn(find.text('Sign in')));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(backend.accountCalls, ['signIn']);
        expect(links.opened, [
          (Uri.parse(FakeBackend.signInLink), LaunchMode.externalApplication),
        ]);
      },
    );

    testWidgets('when the server reads it signed in, '
        'then Home shows, and no sign-in.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await settle(tester);

      backend.account = const SignedIn(plan: 'anywhere');
      await settle(tester);

      expect(
        (find.byType(Home).evaluate().length, signInView.evaluate().length),
        (1, 0),
      );
    });
  });

  testWidgets("Given the phone signed in, Search's chat open, "
      "when the server reads it signed out, Android's Back is pressed as the chat fades out, "
      'and the server reads it signed in again, '
      "then Search's chat shows.", (tester) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(chats: [ChatState.search]);
    await pumpApp(tester, backend: backend);
    await settle(tester);
    await tester.tap(rowOf(ChatState.search.id));
    await settle(tester);

    backend.account = const SignedOut();
    await deliver(tester);
    await tester.pump(midMotion);
    await tester.binding.handlePopRoute();
    backend.account = const SignedIn(plan: 'anywhere');
    await settle(tester);

    expect(composerField.hitTestable(), findsOneWidget);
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
        'then the sign-in shows alone, with no status bar under it.', (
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
        (
          signInView.evaluate().length,
          find.byType(StatusBar).evaluate().length,
        ),
        (1, 0),
      );
    });
  });
}
