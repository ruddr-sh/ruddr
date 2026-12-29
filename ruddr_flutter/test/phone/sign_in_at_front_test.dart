import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/machine.dart' show showPhone;
import '../support/system.dart' show moveAppTo;

// What your PC waits for, finished in the phone's browser from the link the
// PC gives (S784): the phone shows nothing of your account (payments.md,
// *The phone*), and has the PC's server ask ruddr.sh of it at once as you
// come back to Ruddr, whatever the phone's size. It reads where the account
// stands then, once.

/// A sign-in under way on the PC, its link open until 14:45.
final signingIn = SigningIn(
  link: FakeBackend.signInLink,
  endsAt: DateTime(2026, 12, 10, 14, 45),
);

void main() {
  group('Given the phone, its PC signed out, and Ruddr behind,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
      );
    });

    testWidgets(
      'when a sign-in starts on the PC, and Ruddr comes back to the front, '
      'then the server is asked at once whether your browser finished it.',
      (tester) async {
        await showPhone(tester, backend);
        await moveAppTo(tester, AppLifecycleState.paused);

        backend.account = signingIn;
        await moveAppTo(tester, AppLifecycleState.resumed);
        await deliver(tester);

        expect(backend.accountCalls, ['readPlan']);
      },
    );

    testWidgets(
      'when Ruddr comes back to the front, '
      'then nothing is asked of ruddr.sh, and no more watches of your account stand open than before.',
      (tester) async {
        await showPhone(tester, backend);
        final before = backend.accountWatches;
        await moveAppTo(tester, AppLifecycleState.paused);

        await moveAppTo(tester, AppLifecycleState.resumed);
        await deliver(tester);

        expect(
          [backend.accountCalls, backend.accountWatches],
          [isEmpty, before],
        );
      },
    );
  });

  group('Given the phone, its PC signed in with no plan, and Ruddr behind,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedIn(email: 'you@example.com'),
      );
    });

    testWidgets(
      'when Ruddr comes back to the front, '
      'then nothing is asked of ruddr.sh, and no more watches of your account stand open than before.',
      (tester) async {
        await showPhone(tester, backend);
        final before = backend.accountWatches;
        await moveAppTo(tester, AppLifecycleState.paused);

        await moveAppTo(tester, AppLifecycleState.resumed);
        await deliver(tester);

        expect(
          [backend.accountCalls, backend.accountWatches],
          [isEmpty, before],
        );
      },
    );

    testWidgets(
      'when a checkout starts on the PC, and Ruddr comes back to the front, '
      'then the server is asked at once whether it bought a plan.',
      (tester) async {
        await showPhone(tester, backend);
        await moveAppTo(tester, AppLifecycleState.paused);

        backend.account = const SignedIn(
          email: 'you@example.com',
          looksForPlan: true,
        );
        await moveAppTo(tester, AppLifecycleState.resumed);
        await deliver(tester);

        expect(backend.accountCalls, ['readPlan']);
      },
    );
  });

  testWidgets('Given the phone, its PC waiting on a sign-in, '
      'when Ruddr opens, '
      'then the server is asked at once whether your browser finished it.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: [ChatState.search], account: signingIn);

    await showPhone(tester, backend);

    expect(backend.accountCalls, ['readPlan']);
  });

  testWidgets(
    "Given a phone as big as a desktop's window, its PC signed out, and Ruddr behind, "
    'when a sign-in starts on the PC, and Ruddr comes back to the front, '
    'then the server is asked at once whether your browser finished it.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
      );
      await pumpApp(tester, backend: backend, onPhone: true);
      await deliver(tester);
      await moveAppTo(tester, AppLifecycleState.paused);

      backend.account = signingIn;
      await moveAppTo(tester, AppLifecycleState.resumed);
      await deliver(tester);

      expect(backend.accountCalls, ['readPlan']);
    },
  );
}
