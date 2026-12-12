import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// This machine's Ruddr account as the window reads it from the server's
// watch (S418; payments.md, *Signing in and the pass*), and its sign-in and
// sign-out as the window asks the server for them.

void main() {
  group("Given the account's stream,", () {
    late FakeApi api;
    late Heard<Account> accounts;

    setUp(() {
      api = FakeApi();
      accounts = Heard(backendOver(api).watchAccount());
    });

    test('when the server tells the machine signed out, '
        'then the window reads it signed out.', () async {
      await api.tellAccount(
        wire.RuddrAccount(stage: wire.RuddrAccountStage.signedOut),
      );

      expect(accounts.said.single, const SignedOut());
    });

    test(
      'when the server tells it signing in, with its link and when that ends, 14:45, '
      'then the window reads it signing in, with that link, until 14:45.',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signingIn,
            link: 'https://ruddr.sh/sign-in#a7Kq',
            linkEndsAt: DateTime.utc(2026, 12, 10, 14, 45),
          ),
        );

        expect(
          accounts.said.single,
          SigningIn(
            link: 'https://ruddr.sh/sign-in#a7Kq',
            endsAt: DateTime.utc(2026, 12, 10, 14, 45),
          ),
        );
      },
    );

    test(
      'when the server tells it signed in, its pass on Anywhere until Dec 24, '
      'then the window reads it signed in, on anywhere, until Dec 24.',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signedIn,
            account: wire.UuidValue.fromString(
              '6f1c3a52-0b7e-4c1d-9a2f-3e5b8d7c4a10',
            ),
            plan: 'anywhere',
            until: DateTime.utc(2026, 12, 24),
          ),
        );

        expect(
          accounts.said.single,
          SignedIn(plan: 'anywhere', until: DateTime.utc(2026, 12, 24)),
        );
      },
    );

    test('when the server tells it signed in, holding no pass yet, '
        'then the window reads it signed in, on no plan.', () async {
      await api.tellAccount(
        wire.RuddrAccount(stage: wire.RuddrAccountStage.signedIn),
      );

      expect(accounts.said.single, const SignedIn());
    });

    test('when the server tells a stage the app does not know, '
        'then the window reads no stage it knows.', () async {
      await api.tellAccount(
        wire.RuddrAccount(stage: wire.RuddrAccountStage.unknown),
      );

      expect(accounts.said.single, const AccountUnknown());
    });
  });

  test('Given a server whose sign-in gives its link, '
      'when the window asks it to sign in, '
      'then it has the link.', () async {
    final api = FakeApi()..signInLink = 'https://ruddr.sh/sign-in#a7Kq';

    final link = await backendOver(api).signIn();

    expect(link, 'https://ruddr.sh/sign-in#a7Kq');
  });

  test("Given a server that can't reach Ruddr's cloud, "
      'when the window asks it to sign in, '
      "then it fails as the server's refusal, in its words.", () async {
    final api = FakeApi()
      ..signInFailure = wire.AgentException(
        kind: wire.AgentErrorKind.unavailable,
        message: "Ruddr's cloud can't be reached: try again",
      );

    final failure = await backendOver(
      api,
    ).signIn().then<Object?>((_) => null, onError: (Object error) => error);

    expect(switch (failure) {
      Refused(:final reason) => reason,
      _ => failure,
    }, "Ruddr's cloud can't be reached: try again");
  });

  test('Given a server signing in, '
      'when the window cancels the sign-in, '
      'then the server is asked to cancel it.', () async {
    final api = FakeApi();

    await backendOver(api).cancelSignIn();

    expect(api.calls, [
      ['cancelSignIn'],
    ]);
  });

  test('Given a server signed in, '
      'when the window signs out, '
      'then the server is asked to sign out.', () async {
    final api = FakeApi();

    await backendOver(api).signOut();

    expect(api.calls, [
      ['signOut'],
    ]);
  });
}
