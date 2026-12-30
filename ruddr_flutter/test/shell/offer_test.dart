import 'dart:async';

import 'package:flutter/widgets.dart' show FadeTransition;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show OutOfReach;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/star.dart';
import 'package:ruddr_flutter/src/shell/account.dart'
    show AccountMenu, OfferCard, starRuddrLabel;
import 'package:ruddr_flutter/src/shell/star_ask.dart' show StarCardView;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button, ButtonLook;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart';
import '../support/chat_menu.dart' show inMenuToast;
import '../support/descendant.dart';
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/pair_phone.dart';
import '../support/sign_in.dart';
import '../support/system.dart' show setReducedMotion;
import 'sign_in_test.dart' show halfPastTwo;

// Anywhere offered behind the R (A438; offer/p1 A; design page 110,
// #r-out, #r-in, #r-ended and #r-paired; payments.md, *The paywall*,
// *Starting*): a card in the R's menu names Anywhere, its price by the
// month as ruddr.sh sells it, what it is, and Start 7 days free, the menu's
// one gold button; signed out over Sign in, signed in with no plan in
// Manage your plan's place, and once a plan ended with Renew. With a plan,
// there's none. Start and Renew open ruddr.sh, and the menu waits, as Sign
// in's does, until your account holds a plan. A phone just paired says how
// far it reaches, its Anywhere opening the menu on the card.

/// What the card says of what Anywhere is, on a PC.
const anywhereLine =
    'Your phone reaches this PC from any network, with a push for what '
    'waits on you.';

/// What the card says once a plan ended on Nov 26, on a PC.
const endedLine =
    'It ended on Nov 26. Your phone still reaches this PC on your Wi-Fi or '
    'Tailscale.';

/// Signed in to an account that never held a plan.
const holdsNone = SignedIn(
  id: '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
  email: 'you@example.com',
);

/// Signed in to an account whose plan, Anywhere yearly through its
/// subscription, ended on Nov 26.
final yearlyEnded = SignedIn(
  id: '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
  email: 'you@example.com',
  held: HeldPlan(
    plan: PlanName.anywhere,
    cycle: PlanCycle.yearly,
    through: PlanHolding.subscription,
    status: PlanStatus.ended,
    until: DateTime(2026, 11, 26, 10),
  ),
);

/// Signed in to an account on Anywhere, monthly, in its 7 days.
const trialing = SignedIn(
  id: '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
  plan: 'anywhere',
  held: HeldPlan(
    plan: PlanName.anywhere,
    cycle: PlanCycle.monthly,
    through: PlanHolding.subscription,
    status: PlanStatus.trialing,
  ),
);

/// Starts the window on [backend] in a desktop drawing's size, its links
/// opening into [links], and lets it come to rest.
Future<void> startOn(
  WidgetTester tester,
  FakeBackend backend, {
  OpenedLinks? links,
  FakeFrame? frame,
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: frame ?? FakeFrame(),
    clock: halfPastTwo(),
    overrides: [?links?.override],
  );
  await settle(tester);
}

void main() {
  testWidgets(
    'Given Ruddr signed out, ruddr.sh selling Anywhere at \$9.99 a month, and the server asking for a star you never gave, '
    'when the R is clicked, '
    "then its menu holds one card, Anywhere's offer, and the ask for a star as Star Ruddr on GitHub after Send feedback, never a card of its own (A438; stars.md).",
    (tester) async {
      final backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
        clock: halfPastTwo(),
        starAsk: const StarAsk(asks: true),
      )..price = (amount: '999', currency: 'USD');
      await startOn(tester, backend);

      await clickAndSettle(tester, theR);

      expect(
        [
          find
              .descendant(
                of: find.byType(AccountMenu),
                matching: find.byType(OfferCard),
              )
              .evaluate()
              .length,
          find
              .descendant(
                of: find.byType(AccountMenu),
                matching: find.byType(StarCardView),
              )
              .evaluate()
              .length,
          accountMenuWords(tester),
        ],
        [
          1,
          0,
          [
            'Not signed in',
            'Ruddr on your machines needs no account',
            'Anywhere',
            '\$9.99 a month',
            anywhereLine,
            'Start 7 days free',
            'Keys',
            'Ctrl+/',
            'Send feedback',
            starRuddrLabel,
            'GitHub',
            'Sign in',
            'ruddr.sh',
          ],
        ],
      );
    },
  );

  group('Given Ruddr signed out, ruddr.sh selling Anywhere at \$9.99 a month,', () {
    late FakeBackend backend;
    late OpenedLinks links;

    setUp(() {
      links = OpenedLinks();
      backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
        clock: halfPastTwo(),
      )..price = (amount: '999', currency: 'USD');
    });

    testWidgets(
      'when the R is clicked, '
      'then its menu reads "Not signed in", "Ruddr on your machines needs no account", the card for Anywhere at \$9.99 a month with Start 7 days free, then Keys and Sign in on ruddr.sh (offer/p1 A).',
      (tester) async {
        await startOn(tester, backend);

        await clickAndSettle(tester, theR);

        expect(accountMenuWords(tester), [
          'Not signed in',
          'Ruddr on your machines needs no account',
          'Anywhere',
          '\$9.99 a month',
          anywhereLine,
          'Start 7 days free',
          'Keys',
          'Ctrl+/',
          'Send feedback',
          'Sign in',
          'ruddr.sh',
        ]);
      },
    );

    testWidgets(
      'when the R is clicked, '
      "then Start 7 days free is the menu's one gold button (page 110, #r-out).",
      (tester) async {
        await startOn(tester, backend);

        await clickAndSettle(tester, theR);

        expect(
          [
            for (final button in tester.widgetList<Button>(
              inAccountMenu(find.byType(Button)),
            ))
              if (button.look == ButtonLook.primary) button.label,
          ],
          ['Start 7 days free'],
        );
      },
    );

    testWidgets(
      'when Start 7 days free is clicked, '
      'then the server is asked to sign in for Anywhere each month, and your browser opens at its link.',
      (tester) async {
        await startOn(tester, backend, links: links);
        await clickAndSettle(tester, theR);

        await clickAndSettle(tester, offerButton('Start 7 days free'));

        expect(backend.accountCalls, ['signIn monthly']);
        expect(links.opened, [
          (Uri.parse(FakeBackend.signInLink), LaunchMode.externalApplication),
        ]);
      },
    );

    testWidgets(
      'when Start 7 days free is clicked, and the browser signs you in to an account that holds no plan yet, '
      'then the menu still waits as Sign in does, with the link to copy and Cancel (page 110, rule 2).',
      (tester) async {
        await startOn(tester, backend, links: links);
        await clickAndSettle(tester, theR);
        await tester.tap(offerButton('Start 7 days free'));
        await tester.pump();
        await tester.pump(motionLimit);

        backend.account = holdsNone;
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          [
            for (final words in [
              'Finish in your browser',
              FakeBackend.signInLink,
              'Cancel',
              'Start 7 days free',
            ])
              inAccountMenu(find.text(words)).evaluate().length,
          ],
          [1, 1, 1, 0],
        );
      },
    );

    testWidgets(
      'when Start 7 days free is clicked, the browser signs you in, and your account comes to hold Anywhere in its 7 days, '
      'then the menu turns into your plan by itself, with Manage your plan and no card.',
      (tester) async {
        await startOn(tester, backend, links: links);
        await clickAndSettle(tester, theR);
        await tester.tap(offerButton('Start 7 days free'));
        await tester.pump();
        await tester.pump(motionLimit);
        backend.account = holdsNone;
        await tester.pump();
        await tester.pump(motionLimit);

        backend.account = trialing;
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            manage: inAccountMenu(
              find.text('Manage your plan'),
            ).evaluate().length,
            card: offerCard.evaluate().length,
          ),
          (manage: 1, card: 0),
        );
      },
    );
  });

  group(
    'Given Ruddr signed out, the server holding its answer of Anywhere\'s price back,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [ChatState.search],
          account: const SignedOut(),
          clock: halfPastTwo(),
        );
      });

      /// Holds the server's answer of the price back until the test
      /// completes it: made in the test, so that its answer comes in the
      /// test's own time.
      Completer<void> holdPrice() {
        final answer = Completer<void>();
        backend.priceWaits = answer.future;
        addTearDown(() => answer.isCompleted ? null : answer.complete());
        return answer;
      }

      /// How much of the price in the card shows, from its fade: 0 while
      /// none came.
      double priceShown(WidgetTester tester) {
        final price = descendant(
          of: offerCard,
          matching: find.text('\$9.99 a month'),
        );
        if (price.evaluate().isEmpty) return 0;
        return tester
            .widget<FadeTransition>(
              find
                  .ancestor(of: price, matching: find.byType(FadeTransition))
                  .first,
            )
            .opacity
            .value;
      }

      testWidgets(
        'when the R is clicked, '
        'then the card stands without a price, Anywhere, its line and Start 7 days free in it (page 110, rule 1).',
        (tester) async {
          holdPrice();
          await startOn(tester, backend);

          await clickAndSettle(tester, theR);

          expect(
            [
              for (final words in [
                'Anywhere',
                anywhereLine,
                'Start 7 days free',
                '\$9.99 a month',
              ])
                descendant(
                  of: offerCard,
                  matching: find.text(words),
                ).evaluate().length,
            ],
            [1, 1, 1, 0],
          );
        },
      );

      testWidgets(
        'when the R is clicked, and the price comes, '
        'then \$9.99 a month stands in the card, the card and its button where they stood.',
        (tester) async {
          final answer = holdPrice();
          await startOn(tester, backend);
          await clickAndSettle(tester, theR);
          final card = tester.getRect(offerCard);
          final start = tester.getRect(offerButton('Start 7 days free'));

          answer.complete();
          await settle(tester);

          expect(
            (
              price: descendant(
                of: offerCard,
                matching: find.text('\$9.99 a month'),
              ).evaluate().length,
              card: tester.getRect(offerCard),
              start: tester.getRect(offerButton('Start 7 days free')),
            ),
            (price: 1, card: card, start: start),
          );
        },
      );

      testWidgets(
        'when the R is clicked, and the price comes, '
        "then halfway through its fade the price stands part way in, and whole within motion.md's limit.",
        (tester) async {
          final answer = holdPrice();
          await startOn(tester, backend);
          await clickAndSettle(tester, theR);

          answer.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = priceShown(tester);
          final moved = await settle(tester);

          expect(
            (
              halfway: halfway > 0 && halfway < 1,
              within: moved <= motionLimit,
              shown: priceShown(tester),
            ),
            (halfway: true, within: true, shown: 1.0),
          );
        },
      );

      testWidgets('under reduced motion, '
          'when the R is clicked, and the price comes, '
          'then the price stands whole in the card the frame after.', (
        tester,
      ) async {
        setReducedMotion(tester);
        final answer = holdPrice();
        await startOn(tester, backend);
        await clickAndSettle(tester, theR);

        answer.complete();
        await tester.pump();
        await tester.pump();

        expect(priceShown(tester), 1.0);
      });
    },
  );

  testWidgets(
    'Given Ruddr signed out, the server reading no price of Anywhere, '
    'when the R is clicked, '
    'then the card stands without a price, and Start 7 days free in it.',
    (tester) async {
      final backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
        clock: halfPastTwo(),
      )..price = null;
      await startOn(tester, backend);

      await clickAndSettle(tester, theR);

      expect(
        [
          for (final words in ['Start 7 days free', '\$9.99 a month'])
            descendant(
              of: offerCard,
              matching: find.text(words),
            ).evaluate().length,
        ],
        [1, 0],
      );
    },
  );

  group(
    'Given Ruddr signed in as you@example.com, to an account that holds no plan, ruddr.sh selling Anywhere at \$9.99 a month,',
    () {
      late FakeBackend backend;
      late OpenedLinks links;
      late FakeFrame frame;

      setUp(() {
        links = OpenedLinks();
        frame = FakeFrame();
        backend = FakeBackend(
          chats: [ChatState.search],
          account: holdsNone,
          clock: halfPastTwo(),
        );
      });

      testWidgets(
        'when the R is clicked, '
        'then its menu reads "Signed in" over you@example.com, the card in Manage your plan\'s place, then Keys and Sign out (page 110, rule 4).',
        (tester) async {
          await startOn(tester, backend);

          await clickAndSettle(tester, theR);

          expect(accountMenuWords(tester), [
            'Signed in',
            'you@example.com',
            'Anywhere',
            '\$9.99 a month',
            anywhereLine,
            'Start 7 days free',
            'Keys',
            'Ctrl+/',
            'Send feedback',
            'Sign out',
          ]);
        },
      );

      testWidgets(
        'when Start 7 days free is clicked, '
        "then the server is asked for Anywhere's checkout each month, your browser opens at it, and the menu waits with the link to copy.",
        (tester) async {
          await startOn(tester, backend, links: links);
          // What it asked as it opened, with no plan held (S891).
          backend.accountCalls.clear();
          await clickAndSettle(tester, theR);

          await tester.tap(offerButton('Start 7 days free'));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(backend.accountCalls, ['readPlan', 'checkoutLink monthly']);
          expect(links.opened, [
            (
              Uri.parse(FakeBackend.checkoutPage),
              LaunchMode.externalApplication,
            ),
          ]);
          expect(
            inAccountMenu(find.text(FakeBackend.checkoutPage)),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Start 7 days free is clicked, and your account comes to hold Anywhere in its 7 days, '
        'then the menu turns into your plan by itself, with Manage your plan and no card.',
        (tester) async {
          await startOn(tester, backend, links: links);
          await clickAndSettle(tester, theR);
          await tester.tap(offerButton('Start 7 days free'));
          await tester.pump();
          await tester.pump(motionLimit);

          backend.account = trialing;
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            (
              head: inAccountMenu(find.text('Anywhere')).evaluate().length,
              manage: inAccountMenu(
                find.text('Manage your plan'),
              ).evaluate().length,
              card: offerCard.evaluate().length,
            ),
            (head: 1, manage: 1, card: 0),
          );
        },
      );

      testWidgets(
        'when Start 7 days free is clicked, and the window goes behind your browser and comes to the front again, '
        'then the server is asked to read the plan at once.',
        (tester) async {
          await startOn(tester, backend, links: links, frame: frame);
          await clickAndSettle(tester, theR);
          await tester.tap(offerButton('Start 7 days free'));
          await tester.pump();
          await tester.pump(motionLimit);
          backend.accountCalls.clear();

          frame.focused.value = false;
          await tester.pump();
          frame.focused.value = true;
          await tester.pump();

          expect(backend.accountCalls, ['readPlan']);
        },
      );

      testWidgets(
        'when Start 7 days free is clicked, the server older than the app and not saying that it looks for a plan, and the window goes behind your browser and comes to the front again, '
        'then the server is asked to read the plan at once (A438, S784).',
        (tester) async {
          backend.saysItLooks = false;
          await startOn(tester, backend, links: links, frame: frame);
          await clickAndSettle(tester, theR);
          await tester.tap(offerButton('Start 7 days free'));
          await tester.pump();
          await tester.pump(motionLimit);
          backend.accountCalls.clear();

          frame.focused.value = false;
          await tester.pump();
          frame.focused.value = true;
          await deliver(tester);

          expect(backend.accountCalls, ['readPlan']);
        },
      );

      testWidgets(
        'when Start 7 days free is clicked, and the window comes back from your browser, its ask lost with the server, which is reached again 5 s later, '
        'then the menu turns into your plan by itself (A609).',
        (tester) async {
          await startOn(tester, backend, links: links, frame: frame);
          await clickAndSettle(tester, theR);
          await tester.tap(offerButton('Start 7 days free'));
          await tester.pump();
          await tester.pump(motionLimit);
          frame.focused.value = false;
          await tester.pump();

          backend.heldAtCloud = trialing.held;
          final ask = Completer<void>();
          backend.planReadsWait.add(ask.future);
          frame.focused.value = true;
          await deliver(tester);
          backend.loseServer(after: const Duration(seconds: 4));
          ask.completeError(const OutOfReach());
          await tester.pump(const Duration(seconds: 5));
          backend.reachServer();
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            (
              manage: inAccountMenu(
                find.text('Manage your plan'),
              ).evaluate().length,
              card: offerCard.evaluate().length,
            ),
            (manage: 1, card: 0),
          );
        },
      );

      testWidgets(
        'when a checkout starts in another window, and this one comes to the front, '
        'then the server is asked to read the plan at once (S784).',
        (tester) async {
          await startOn(tester, backend, links: links, frame: frame);
          frame.focused.value = false;
          await tester.pump();

          await backend.checkoutLink(PlanCycle.monthly);
          backend.accountCalls.clear();
          frame.focused.value = true;
          await deliver(tester);

          expect(backend.accountCalls, ['readPlan']);
        },
      );

      testWidgets(
        'when Start 7 days free is clicked, and 30 minutes pass with no plan, '
        'then the menu offers Anywhere again.',
        (tester) async {
          await startOn(tester, backend, links: links);
          await clickAndSettle(tester, theR);
          await tester.tap(offerButton('Start 7 days free'));
          await tester.pump();
          await tester.pump(motionLimit);

          await tester.pump(const Duration(minutes: 30));
          await tester.pump(motionLimit);

          expect(
            (
              waits: inAccountMenu(
                find.text('Finish in your browser'),
              ).evaluate().length,
              start: offerButton('Start 7 days free').evaluate().length,
            ),
            (waits: 0, start: 1),
          );
        },
      );

      testWidgets(
        'when Start 7 days free is clicked, and Cancel, '
        'then the menu offers Anywhere again, and the server is asked nothing more.',
        (tester) async {
          await startOn(tester, backend, links: links);
          // What it asked as it opened, with no plan held (S891).
          backend.accountCalls.clear();
          await clickAndSettle(tester, theR);
          await tester.tap(offerButton('Start 7 days free'));
          await tester.pump();
          await tester.pump(motionLimit);

          await tester.tap(inAccountMenu(find.text('Cancel')));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(backend.accountCalls, ['readPlan', 'checkoutLink monthly']);
          expect(offerButton('Start 7 days free'), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given Ruddr signed in as you@example.com, to an account whose plan, Anywhere each year, ended on Nov 26, ruddr.sh selling Anywhere at \$9.99 a month,',
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        links = OpenedLinks();
        backend = FakeBackend(
          chats: [ChatState.search],
          account: yearlyEnded,
          clock: halfPastTwo(),
        );
      });

      testWidgets(
        'when the R is clicked, '
        'then its menu reads "Signed in" over you@example.com, the card saying it ended on Nov 26 with Renew, then Manage your plan, Keys and Sign out (page 110, rule 5).',
        (tester) async {
          await startOn(tester, backend);

          await clickAndSettle(tester, theR);

          expect(accountMenuWords(tester), [
            'Signed in',
            'you@example.com',
            'Anywhere',
            '\$9.99 a month',
            endedLine,
            'Renew',
            'Manage your plan',
            'ruddr.sh',
            'Keys',
            'Ctrl+/',
            'Send feedback',
            'Sign out',
          ]);
        },
      );

      testWidgets(
        'when Renew is clicked, '
        "then the server is asked for Anywhere's checkout each year, the plan's own cycle, and your browser opens at it.",
        (tester) async {
          await startOn(tester, backend, links: links);
          // What it asked as it opened, with no plan held (S891).
          backend.accountCalls.clear();
          await clickAndSettle(tester, theR);

          await tester.tap(offerButton('Renew'));
          await tester.pump();

          expect(backend.accountCalls, ['readPlan', 'checkoutLink yearly']);
          expect(links.opened, [
            (
              Uri.parse(FakeBackend.checkoutPage),
              LaunchMode.externalApplication,
            ),
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in at 14:30 on Dec 10, 2026 to an account whose plan ended on Dec 20 the year before, '
    'when the R is clicked, '
    'then the card says it ended on Dec 20, 2025.',
    (tester) async {
      final backend = FakeBackend(
        chats: [ChatState.search],
        account: SignedIn(
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.subscription,
            status: PlanStatus.ended,
            until: DateTime(2025, 12, 20, 10),
          ),
        ),
        clock: halfPastTwo(),
      );
      await startOn(tester, backend);

      await clickAndSettle(tester, theR);

      expect(
        accountMenuWords(tester),
        contains(
          'It ended on Dec 20, 2025. Your phone still reaches this PC on your '
          'Wi-Fi or Tailscale.',
        ),
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in on Anywhere, given to you, '
    'when the R is clicked, '
    'then its menu holds no card, and Manage your plan (page 110, what holds for all).',
    (tester) async {
      final backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedIn(
          plan: 'anywhere',
          held: HeldPlan(
            plan: PlanName.anywhere,
            through: PlanHolding.grant,
            status: PlanStatus.active,
          ),
        ),
        clock: halfPastTwo(),
      );
      await startOn(tester, backend);

      await clickAndSettle(tester, theR);

      expect(
        (
          card: offerCard.evaluate().length,
          manage: inAccountMenu(
            find.text('Manage your plan'),
          ).evaluate().length,
          priceAsks: backend.priceAsks,
        ),
        (card: 0, manage: 1, priceAsks: 0),
      );
    },
  );

  group(
    'Given Ruddr signed out, this PC on its Wi-Fi at 192.168.1.23, Pair a phone open,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [ChatState.search],
          account: const SignedOut(),
          clock: halfPastTwo(),
          machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
        );
      });

      Future<void> start(WidgetTester tester) => startPairing(
        tester,
        backend,
        clock: halfPastTwo(),
        network: TableNetwork([
          (address: '127.0.0.1', interface: 1),
          (address: '192.168.1.23', interface: 12),
        ], routed: 12),
      );

      testWidgets(
        'when a phone on Android pairs with its code, '
        'then the toast says it\'s paired, that it reaches Ruddr on this Wi-Fi, with Anywhere at its end (page 110, rule 7).',
        (tester) async {
          await start(tester);
          await openPairPhone(tester);

          backend.phonePairs(system: 'Android');
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            [
              for (final words in [
                'Your Android phone is paired',
                'It reaches Ruddr on this Wi-Fi.',
                'Anywhere',
              ])
                inMenuToast(find.text(words)).evaluate().length,
            ],
            [1, 1, 1],
          );
        },
      );

      testWidgets(
        "when a phone on Android pairs with its code, and the toast's Anywhere is clicked, "
        "then the R's menu stands open on the card, and the toast has gone.",
        (tester) async {
          await start(tester);
          await openPairPhone(tester);
          backend.phonePairs(system: 'Android');
          await tester.pump();
          await tester.pump(motionLimit);

          await tester.tap(inMenuToast(find.text('Anywhere')));
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.pump(motionLimit);

          expect(
            (
              start: offerButton('Start 7 days free').evaluate().length,
              toast: inMenuToast(
                find.text('Your Android phone is paired'),
              ).evaluate().length,
            ),
            (start: 1, toast: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in on Anywhere, this PC on its Wi-Fi at 192.168.1.23, Pair a phone open, '
    'when a phone on Android pairs with its code, '
    'then the toast says it\'s paired and reaches Ruddr on this Wi-Fi, with no button, as before (page 110, rule 7).',
    (tester) async {
      final backend = FakeBackend(
        chats: [ChatState.search],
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
      await openPairPhone(tester);

      backend.phonePairs(system: 'Android');
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          head: inMenuToast(
            find.text('Your Android phone is paired'),
          ).evaluate().length,
          buttons: inMenuToast(find.byType(Button)).evaluate().length,
        ),
        (head: 1, buttons: 0),
      );
    },
  );
}
