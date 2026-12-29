import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// This machine's Ruddr account as the window reads it from the server's
// watch (S418; payments.md, *Signing in and the plan*), and its sign-in and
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
      'when the server tells it signed in to account 6f1c3a52-0b7e-4c1d-9a2f-3e5b8d7c4a10, on Anywhere until Dec 24, '
      'then the window reads it signed in to that account, on anywhere, until Dec 24.',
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
          SignedIn(
            id: '6f1c3a52-0b7e-4c1d-9a2f-3e5b8d7c4a10',
            plan: 'anywhere',
            until: DateTime.utc(2026, 12, 24),
          ),
        );
      },
    );

    test(
      'when the server tells it signed in as you@example.com, on Anywhere until Dec 24, its account holding Anywhere monthly by subscription in its 7 days until Nov 26, \$9.99 charged then, '
      'then the window reads it signed in as you@example.com on anywhere until Dec 24, holding that plan.',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signedIn,
            plan: 'anywhere',
            email: 'you@example.com',
            until: DateTime.utc(2026, 12, 24),
            planHeld: wire.MachinePlan(
              plan: wire.MachinePlanName.anywhere,
              cycle: wire.MachinePlanCycle.monthly,
              through: wire.MachinePlanHolding.subscription,
              status: wire.MachinePlanStatus.trialing,
              trialEndsAt: DateTime.utc(2026, 11, 26, 13),
              nextCharge: wire.NextCharge(
                at: DateTime.utc(2026, 11, 26, 13),
                total: wire.Money(amount: '999', currency: 'USD'),
              ),
            ),
          ),
        );

        expect(
          accounts.said.single,
          SignedIn(
            plan: 'anywhere',
            email: 'you@example.com',
            until: DateTime.utc(2026, 12, 24),
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.subscription,
              status: PlanStatus.trialing,
              trialEndsAt: DateTime.utc(2026, 11, 26, 13),
              nextCharge: (
                at: DateTime.utc(2026, 11, 26, 13),
                amount: '999',
                currency: 'USD',
              ),
            ),
          ),
        );
      },
    );

    test(
      'when the server tells it signed in as you@example.com, its account holding no plan, '
      'then the window reads it signed in as you@example.com on no plan (S678).',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signedIn,
            email: 'you@example.com',
          ),
        );

        expect(accounts.said.single, const SignedIn(email: 'you@example.com'));
      },
    );

    test(
      'when the server tells it signed in, its account having held Anywhere yearly by subscription until it ended on Dec 20, '
      'then the window reads it signed in on no plan, that one ended on Dec 20.',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signedIn,
            planHeld: wire.MachinePlan(
              plan: wire.MachinePlanName.anywhere,
              cycle: wire.MachinePlanCycle.yearly,
              through: wire.MachinePlanHolding.subscription,
              status: wire.MachinePlanStatus.ended,
              until: DateTime.utc(2026, 12, 20, 13),
            ),
          ),
        );

        expect(
          accounts.said.single,
          SignedIn(
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.yearly,
              through: PlanHolding.subscription,
              status: PlanStatus.ended,
              until: DateTime.utc(2026, 12, 20, 13),
            ),
          ),
        );
      },
    );

    test(
      'when the server tells it signed in on Anywhere, its account holding a plan whose word, "team", the app does not know, '
      'then the window reads it signed in on anywhere, holding no plan it knows.',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signedIn,
            plan: 'anywhere',
            planHeld: wire.MachinePlan.fromJson({
              'plan': 'team',
              'cycle': 'monthly',
              'through': 'subscription',
              'status': 'active',
            }),
          ),
        );

        expect(accounts.said.single, const SignedIn(plan: 'anywhere'));
      },
    );

    test(
      'when the server tells it signed in on Anywhere, its account holding Anywhere through a way whose word, "reseller", the app does not know, '
      'then the window reads it signed in on anywhere, holding no plan it knows.',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signedIn,
            plan: 'anywhere',
            planHeld: wire.MachinePlan.fromJson({
              'plan': 'anywhere',
              'cycle': 'monthly',
              'through': 'reseller',
              'status': 'active',
            }),
          ),
        );

        expect(accounts.said.single, const SignedIn(plan: 'anywhere'));
      },
    );

    test(
      'when a server from before subscriptions had their word tells it signed in on Anywhere, its account holding Anywhere through a way that server reads as "unknown", with a card, '
      'then the window reads it signed in on anywhere, holding no plan it knows.',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signedIn,
            plan: 'anywhere',
            planHeld: wire.MachinePlan.fromJson({
              'plan': 'anywhere',
              'cycle': 'monthly',
              'through': 'unknown',
              'status': 'active',
              'card': {'brand': 'visa', 'last4': '0000'},
            }),
          ),
        );

        expect(accounts.said.single, const SignedIn(plan: 'anywhere'));
      },
    );

    test(
      'when the server tells it signed in on Anywhere, its account holding Anywhere in a state whose word, "paused", the app does not know, '
      'then the window reads it signed in on anywhere, holding no plan it knows.',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signedIn,
            plan: 'anywhere',
            planHeld: wire.MachinePlan.fromJson({
              'plan': 'anywhere',
              'cycle': 'monthly',
              'through': 'subscription',
              'status': 'paused',
            }),
          ),
        );

        expect(accounts.said.single, const SignedIn(plan: 'anywhere'));
      },
    );

    test(
      'when a server older than the app tells it signed in, '
      'then the window reads that nothing says whether it looks for a plan (S784).',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(stage: wire.RuddrAccountStage.signedIn),
        );

        expect(accounts.said.single, const SignedIn(looksForPlan: null));
      },
    );

    test(
      'when the server tells it signed in, looking for the plan a checkout buys, '
      'then the window reads that it looks for one (S784).',
      () async {
        await api.tellAccount(
          wire.RuddrAccount(
            stage: wire.RuddrAccountStage.signedIn,
            looksForPlan: true,
          ),
        );

        expect(accounts.said.single, const SignedIn(looksForPlan: true));
      },
    );

    test('when the server tells it signed in, holding no plan yet, '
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
    }, "Ruddr's cloud can't be reached: try again.");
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

  test('Given a server signed in, '
      'when the window reads the plan again, '
      'then the server is asked to read it.', () async {
    final api = FakeApi();

    await backendOver(api).readPlan();

    expect(api.calls, [
      ['readPlan'],
    ]);
  });

  test(
    "Given a server whose link to your plan's page on the site is https://ruddr.sh/account?once=k3Vd, "
    "when the window asks for your plan page's link, "
    'then it has that link.',
    () async {
      final api = FakeApi()
        ..siteLinks[wire.SiteLinkPage.account] =
            'https://ruddr.sh/account?once=k3Vd';

      final link = await backendOver(api).planPageLink();

      expect(link, 'https://ruddr.sh/account?once=k3Vd');
    },
  );

  test(
    'Given a server whose sign-in gives its link, '
    "when the window asks it to sign in for Anywhere's checkout, monthly, "
    'then the server is asked to sign in for Anywhere, monthly (offer/p1 A).',
    () async {
      final api = FakeApi()..signInLink = 'https://ruddr.sh/sign-in#a7Kq';

      await backendOver(api).signIn(checkout: PlanCycle.monthly);

      expect(api.calls, [
        [
          'signIn',
          wire.MachinePlanName.anywhere,
          wire.MachinePlanCycle.monthly,
        ],
      ]);
    },
  );

  test(
    "Given a server whose link to Anywhere's checkout is https://ruddr.sh/checkout?once=p7Wm, "
    "when the window asks for the checkout's link, yearly, "
    "then the server is asked for the checkout's page for Anywhere, yearly, and the window has its link (offer/p1 A).",
    () async {
      final api = FakeApi()
        ..siteLinks[wire.SiteLinkPage.checkout] =
            'https://ruddr.sh/checkout?once=p7Wm';

      final link = await backendOver(api).checkoutLink(PlanCycle.yearly);

      expect(api.calls, [
        [
          'siteLink',
          wire.SiteLinkPage.checkout,
          wire.MachinePlanName.anywhere,
          wire.MachinePlanCycle.yearly,
        ],
      ]);
      expect(link, 'https://ruddr.sh/checkout?once=p7Wm');
    },
  );

  test("Given a server that sells Anywhere at 999 USD a month, "
      "when the window asks Anywhere's price, "
      'then it reads 999 in USD (offer/p1 A).', () async {
    final api = FakeApi()
      ..priceGiven = wire.RuddrPrice(amount: '999', currency: 'USD');

    final price = await backendOver(api).anywherePrice();

    expect(price, (amount: '999', currency: 'USD'));
  });

  test("Given a server that couldn't read Anywhere's price, "
      "when the window asks Anywhere's price, "
      'then it reads none.', () async {
    final api = FakeApi()..priceGiven = null;

    final price = await backendOver(api).anywherePrice();

    expect(price, isNull);
  });
}
