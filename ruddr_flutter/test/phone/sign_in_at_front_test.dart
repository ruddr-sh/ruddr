import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show OutOfReach;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/machine.dart' show showPhone;
import '../support/system.dart' show moveAppTo;

// What your PC waits for, finished in the phone's browser from the link the
// PC gives (S784), or a plan that began another way (S891): the phone shows
// nothing of your account (payments.md,
// *The phone*), and has the PC's server ask ruddr.sh of it at once as you
// come back to Ruddr, whatever the phone's size. It reads where the account
// stands then, once. An ask the connection loses, as a phone's that changes
// networks, goes again once the PC is reached, by where the account stands by
// then, until it's answered (A609).

/// A sign-in under way on the PC, its link open until 14:45.
final signingIn = SigningIn(
  link: FakeBackend.signInLink,
  endsAt: DateTime(2026, 12, 10, 14, 45),
);

/// A checkout under way on the PC, which looks for the plan it buys.
const checkingOut = SignedIn(email: 'you@example.com', looksForPlan: true);

/// Anywhere, as ruddr.sh holds it for your account once you bought it.
const bought = HeldPlan(
  plan: PlanName.anywhere,
  through: PlanHolding.subscription,
  status: PlanStatus.active,
);

/// Shows the phone on [backend] and goes to its browser, your account then
/// standing at [account], and [FakeBackend.accountCalls] holding what's asked
/// from there on, not what Ruddr asked as it opened.
Future<void> goToBrowser(
  WidgetTester tester,
  FakeBackend backend, {
  required Account account,
}) async {
  await showPhone(tester, backend);
  await moveAppTo(tester, AppLifecycleState.paused);
  backend
    ..accountCalls.clear()
    ..account = account;
}

/// Comes back to Ruddr, its PC lost once Ruddr asked of your account, and
/// that ask with it.
Future<void> comeBackLosingTheAsk(
  WidgetTester tester,
  FakeBackend backend,
) async {
  final ask = Completer<void>();
  backend.planReadsWait.add(ask.future);
  await moveAppTo(tester, AppLifecycleState.resumed);
  await deliver(tester);
  backend.loseServer(after: const Duration(seconds: 4));
  ask.completeError(const OutOfReach());
  await deliver(tester);
}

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
      'when Anywhere is given to your account on the site, and Ruddr comes back to the front, '
      'then your account holds Anywhere, and no more watches of it stand open than before (payments.md, What the R shows, your server holds).',
      (tester) async {
        await showPhone(tester, backend);
        await deliver(tester);
        final before = backend.accountWatches;
        await moveAppTo(tester, AppLifecycleState.paused);

        backend.heldAtCloud = bought;
        await moveAppTo(tester, AppLifecycleState.resumed);
        await deliver(tester);

        expect(
          [(backend.account as SignedIn).plan, backend.accountWatches],
          ['anywhere', before],
        );
      },
    );

    testWidgets(
      'when a checkout starts on the PC, and Ruddr comes back to the front, '
      'then the server is asked at once whether it bought a plan.',
      (tester) async {
        await goToBrowser(tester, backend, account: checkingOut);

        await moveAppTo(tester, AppLifecycleState.resumed);
        await deliver(tester);

        expect(backend.accountCalls, ['readPlan']);
      },
    );

    testWidgets(
      'when Ruddr comes back to the front, and its PC is lost and reached again 5 s later, '
      'then the server is asked for a plan as it comes back, and not again (S891).',
      (tester) async {
        await goToBrowser(
          tester,
          backend,
          account: const SignedIn(email: 'you@example.com'),
        );

        await moveAppTo(tester, AppLifecycleState.resumed);
        await deliver(tester);
        backend.loseServer(after: const Duration(seconds: 4));
        await tester.pump(const Duration(seconds: 5));
        backend.reachServer();
        await deliver(tester);

        expect(backend.accountCalls, ['readPlan']);
      },
    );
  });

  group(
    'Given a checkout under way on the PC, and Anywhere bought in the browser of the phone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [ChatState.search],
          account: const SignedIn(email: 'you@example.com'),
        )..heldAtCloud = bought;
      });

      testWidgets(
        'when Ruddr comes back to the front, its ask lost with the PC, which is reached again 5 s later, '
        'then the server is asked again, and your account holds Anywhere.',
        (tester) async {
          await goToBrowser(tester, backend, account: checkingOut);

          await comeBackLosingTheAsk(tester, backend);
          await tester.pump(const Duration(seconds: 5));
          backend.reachServer();
          await deliver(tester);

          expect(
            (backend.accountCalls.length, (backend.account as SignedIn).held),
            (2, bought),
          );
        },
      );

      testWidgets(
        'when Ruddr comes back to the front, its ask lost with the PC, which is reached again 2 minutes later, '
        'then the server is asked again, and your account holds Anywhere.',
        (tester) async {
          await goToBrowser(tester, backend, account: checkingOut);

          await comeBackLosingTheAsk(tester, backend);
          await tester.pump(const Duration(minutes: 2));
          backend.reachServer();
          await deliver(tester);

          expect(
            (backend.accountCalls.length, (backend.account as SignedIn).held),
            (2, bought),
          );
        },
      );

      testWidgets(
        'when Ruddr comes back to the front, its ask left hanging as the PC is lost, which is reached again 5 s later, '
        'then the server is asked again, and your account holds Anywhere.',
        (tester) async {
          await goToBrowser(tester, backend, account: checkingOut);

          backend.planReadsWait.add(Completer<void>().future);
          await moveAppTo(tester, AppLifecycleState.resumed);
          await deliver(tester);
          backend.loseServer(after: const Duration(seconds: 4));
          await tester.pump(const Duration(seconds: 5));
          backend.reachServer();
          await deliver(tester);

          expect(
            (backend.accountCalls.length, (backend.account as SignedIn).held),
            (2, bought),
          );
        },
      );

      testWidgets(
        'when Ruddr comes back to the front, its ask lost with the PC, which reads the plan by itself before it is reached again, '
        'then nothing more is asked.',
        (tester) async {
          await goToBrowser(tester, backend, account: checkingOut);

          await comeBackLosingTheAsk(tester, backend);
          backend.account = const SignedIn(
            email: 'you@example.com',
            plan: 'anywhere',
            held: bought,
            looksForPlan: false,
          );
          await tester.pump(const Duration(seconds: 30));
          backend.reachServer();
          await deliver(tester);

          expect(backend.accountCalls, ['readPlan']);
        },
      );

      testWidgets(
        'when Ruddr comes back to the front and is answered, and the PC is lost and reached again 5 s later, '
        'then nothing more is asked.',
        (tester) async {
          await goToBrowser(tester, backend, account: checkingOut);

          await moveAppTo(tester, AppLifecycleState.resumed);
          await deliver(tester);
          backend.loseServer(after: const Duration(seconds: 4));
          await tester.pump(const Duration(seconds: 5));
          backend.reachServer();
          await deliver(tester);

          expect(backend.accountCalls, ['readPlan']);
        },
      );

      testWidgets(
        'when Ruddr comes back to the front twice while the PC is lost, each ask lost, and the PC is reached again, '
        'then the server is asked once more, for the last return alone.',
        (tester) async {
          await goToBrowser(tester, backend, account: checkingOut);

          await comeBackLosingTheAsk(tester, backend);
          await moveAppTo(tester, AppLifecycleState.paused);
          await comeBackLosingTheAsk(tester, backend);
          await tester.pump(const Duration(seconds: 5));
          backend.reachServer();
          await deliver(tester);

          expect(backend.accountCalls, ['readPlan', 'readPlan', 'readPlan']);
        },
      );

      testWidgets(
        "when Ruddr comes back to the front, and the server, older than the app, doesn't know its ask, "
        'then it asks nothing more in the 2 minutes after.',
        (tester) async {
          await goToBrowser(tester, backend, account: checkingOut);

          final ask = Completer<void>();
          backend.planReadsWait.add(ask.future);
          await moveAppTo(tester, AppLifecycleState.resumed);
          await deliver(tester);
          ask.completeError(const ServerLacks('account.readPlan'));
          await tester.pump(const Duration(minutes: 2));

          expect(backend.accountCalls, ['readPlan']);
        },
      );
    },
  );

  group(
    'Given a sign-in under way on the PC, open in the browser of the phone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [ChatState.search],
          account: const SignedOut(),
        );
      });

      testWidgets(
        'when Ruddr comes back to the front, its ask lost with the PC, which is reached again 5 s later, '
        'then the server is asked again.',
        (tester) async {
          await goToBrowser(tester, backend, account: signingIn);

          await comeBackLosingTheAsk(tester, backend);
          await tester.pump(const Duration(seconds: 5));
          backend.reachServer();
          await deliver(tester);

          expect(backend.accountCalls, ['readPlan', 'readPlan']);
        },
      );

      testWidgets(
        'when Ruddr comes back to the front, its ask lost with the PC, which another device signs in to an account that holds Anywhere before it is reached again, '
        'then nothing more is asked.',
        (tester) async {
          await goToBrowser(tester, backend, account: signingIn);

          await comeBackLosingTheAsk(tester, backend);
          backend.account = const SignedIn(
            email: 'you@example.com',
            plan: 'anywhere',
            held: bought,
            looksForPlan: false,
          );
          await tester.pump(const Duration(seconds: 5));
          backend.reachServer();
          await deliver(tester);

          expect(backend.accountCalls, ['readPlan']);
        },
      );
    },
  );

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
