import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/shell/account.dart' show accountProvider;
import 'package:ruddr_flutter/src/shell/call_toast.dart' show CallToastLayer;
import 'package:ruddr_flutter/src/shell/plan.dart';
import 'package:ruddr_flutter/src/shell/time.dart' show clockProvider;
import 'package:ruddr_flutter/src/theme/form_factor.dart' show onPhoneProvider;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart';
import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/sign_in.dart';
import '../support/system.dart' show moveAppTo, setReducedMotion;
import 'call_toast_test.dart' show callIn, readSearchOnDesktop, toastOpen;

// Your plan, behind the R (payments.md, *Your plan, in the app*; design
// page 79's #r-in, rules 6 and 7; the payments page's #paying, rules 1, 2
// and 4): the R's menu names your plan and your account, what it charges
// next and the card, once the plan is read, which the R asks as it opens,
// and opens your plan's page in your browser; its dot turns amber while
// the plan waits on you; and a declined card, or the trial's last day,
// shows its toast once, through a restart.

/// How many of your plan's toasts show.
int planToastsShown(WidgetTester tester) =>
    inPlanToasts(find.byType(ToastFrame)).evaluate().length;

/// The words your plan's toast shows, in order.
List<String> planToastWords(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inPlanToasts(find.byType(Text))))
    ?text.data,
];

/// Starts the window again, as after the app restarts, on [backend] and
/// [clock], with what [kept] kept of the plan's toasts.
Future<void> restart(
  WidgetTester tester,
  FakeBackend backend,
  Clock clock,
  KeptPlanTold kept,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: clock,
    overrides: kept.overrides,
  );
  await settle(tester);
}

void main() {
  // What a plain test's window needs to hear the app come to the front.
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'Given Ruddr signed in on Anywhere as you@example.com at 14:30 on Nov 10, its plan in its 7 days until Nov 26, then \$9.99 a month on the card ending 4242,',
    () {
      late FakeBackend backend;
      late Clock clock;
      late OpenedLinks links;

      setUp(() {
        links = OpenedLinks();
        backend = FakeBackend(
          chats: [ChatState.search],
          clock: clock = drawingClock(DateTime(2026, 11, 10, 14, 30)),
          account: SignedIn(
            plan: 'anywhere',
            email: 'you@example.com',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.trialing,
              trialEndsAt: DateTime(2026, 11, 26, 10),
              nextCharge: dollars('999', at: DateTime(2026, 11, 26, 10)),
              card: '4242',
            ),
          ),
        );
      });

      testWidgets(
        'when the R is clicked, '
        'then its menu reads "Anywhere", "you@example.com", "In its 7 days, until Nov 26", "Then \$9.99 a month · card ending 4242", Manage your plan on ruddr.sh, Keys, Send feedback and Sign out, in that order (small-r2/p4 B, stores/p1 A).',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
          );
          await settle(tester);

          await clickAndSettle(tester, theR);

          expect(accountMenuWords(tester), [
            'Anywhere',
            'you@example.com',
            'In its 7 days, until Nov 26',
            'Then \$9.99 a month · card ending 4242',
            'Manage your plan',
            'ruddr.sh',
            'Keys',
            'Ctrl+/',
            'Send feedback',
            'Sign out',
          ]);
        },
      );

      testWidgets('when the R is clicked, '
          'then the server is asked to read the plan again.', (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        await clickAndSettle(tester, theR);

        expect(backend.accountCalls, ['readPlan']);
      });

      testWidgets(
        'when the R is clicked three times, the last before its menu has sunk back, '
        'then the server is asked to read the plan as it opens, twice.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
          );
          await settle(tester);

          await clickAndSettle(tester, theR);
          await tester.tap(theR);
          await tester.pump();
          await clickAndSettle(tester, theR);

          expect(backend.accountCalls, ['readPlan', 'readPlan']);
        },
      );

      testWidgets(
        "when Manage your plan is clicked in the R's menu, "
        "then your browser opens at the server's link for your plan's page.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: [links.override],
          );
          await settle(tester);

          await clickAndSettle(tester, theR);
          await clickAndSettle(
            tester,
            inAccountMenu(find.text('Manage your plan')),
          );

          expect(links.opened, [
            (Uri.parse(FakeBackend.planPage), LaunchMode.externalApplication),
          ]);
        },
      );

      testWidgets('when the window opens, '
          "then the R's dot takes the colour of its r.", (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        expect(theRDotOf(tester), Palette.light.page);
      });

      testWidgets('when the window opens, '
          'then no toast of your plan shows.', (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        expect((toastPlace.evaluate().length, planToastsShown(tester)), (1, 0));
      });

      testWidgets('when its card ending 4242 is declined, '
          "then the R's dot starts turning amber.", (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        backend.account = SignedIn(
          plan: 'anywhere',
          email: 'you@example.com',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.pastDue,
            nextCharge: dollars('999', at: DateTime(2026, 11, 13, 10)),
            card: '4242',
            declinedAt: DateTime(2026, 11, 10, 14, 30),
          ),
        );
        await deliver(tester);
        final moving = tester.hasRunningAnimations;
        await tester.pump(midMotion);

        expect(moving, isTrue);
        expect(
          theRDotOf(tester),
          isNot(anyOf(Palette.light.page, Palette.light.accent)),
        );
      });

      testWidgets('when its card ending 4242 is declined, '
          "then the R's dot is amber within motion.md's limit.", (
        tester,
      ) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        backend.account = SignedIn(
          plan: 'anywhere',
          email: 'you@example.com',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.pastDue,
            nextCharge: dollars('999', at: DateTime(2026, 11, 13, 10)),
            card: '4242',
            declinedAt: DateTime(2026, 11, 10, 14, 30),
          ),
        );
        await deliver(tester);
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(theRDotOf(tester), Palette.light.accent);
      });

      testWidgets(
        "when the system's motion is reduced, and its card ending 4242 is declined, "
        "then the R's dot is amber from the next frame.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
          );
          await settle(tester);

          setReducedMotion(tester);
          await settle(tester);
          backend.account = SignedIn(
            plan: 'anywhere',
            email: 'you@example.com',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.pastDue,
              nextCharge: dollars('999', at: DateTime(2026, 11, 13, 10)),
              card: '4242',
              declinedAt: DateTime(2026, 11, 10, 14, 30),
            ),
          );
          await deliver(tester);

          expect(theRDotOf(tester), Palette.light.accent);
        },
      );
    },
  );

  group('Given Ruddr signed in on Anywhere as you@example.com, the plan its account holds not read yet, '
      'and none read as the R asks,', () {
    late FakeBackend backend;
    late Clock clock;

    setUp(
      () => backend = FakeBackend(
        chats: [ChatState.search],
        clock: clock = drawingClock(DateTime(2026, 11, 10, 14, 30)),
        account: const SignedIn(plan: 'anywhere', email: 'you@example.com'),
      ),
    );

    testWidgets(
      'when the R is clicked, '
      'then its menu reads "Anywhere" and "you@example.com", then Manage your plan on ruddr.sh, Keys, Send feedback and Sign out, no line of the plan (small-r2/p4 B, stores/p1 A).',
      (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        await clickAndSettle(tester, theR);

        expect(accountMenuWords(tester), [
          'Anywhere',
          'you@example.com',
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
      "when the R is clicked, and the plan then comes, in its 7 days until Nov 26, "
      'then its line opens in place, more of it showing at each frame until it shows whole.',
      (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        await clickAndSettle(tester, theR);
        backend.account = SignedIn(
          plan: 'anywhere',
          email: 'you@example.com',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.trialing,
            trialEndsAt: DateTime(2026, 11, 26, 10),
          ),
        );
        await deliver(tester);
        final line = inAccountMenu(find.text('In its 7 days, until Nov 26'));
        final shown = [
          drawnShareOf(tester, line),
          ...await eachFrame(
            tester,
            motionLimit,
            () => drawnShareOf(tester, line),
          ),
        ];

        expect(shown, stepsEachFrameTo(1));
      },
    );

    testWidgets(
      "when the system's motion is reduced, the R is clicked, and the plan then comes, in its 7 days until Nov 26, "
      'then its line shows whole from the next frame, nothing moving.',
      (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        setReducedMotion(tester);
        await settle(tester);
        await clickAndSettle(tester, theR);
        backend.account = SignedIn(
          plan: 'anywhere',
          email: 'you@example.com',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.trialing,
            trialEndsAt: DateTime(2026, 11, 26, 10),
          ),
        );
        await deliver(tester);
        final line = inAccountMenu(find.text('In its 7 days, until Nov 26'));

        expect((drawnShareOf(tester, line), moving(tester)), (1.0, false));
      },
    );

    testWidgets(
      'when the window opens, '
      "then the R's dot takes the colour of its r, as for a plan the app doesn't know.",
      (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        expect(theRDotOf(tester), Palette.light.page);
      },
    );
  });

  testWidgets(
    'Given Ruddr signed in on Anywhere as you@example.com, its plan read in its 7 days until Nov 26, \$9.99 a month on the card ending 4242, and the card at the cloud changed since to one ending 1881, '
    'when the R is clicked, '
    'then its menu reads "Then \$9.99 a month · card ending 1881".',
    (tester) async {
      final clock = drawingClock(DateTime(2026, 11, 10, 14, 30));

      final backend =
          FakeBackend(
              chats: [ChatState.search],
              clock: clock,
              account: SignedIn(
                plan: 'anywhere',
                email: 'you@example.com',
                held: HeldPlan(
                  plan: PlanName.anywhere,
                  cycle: PlanCycle.monthly,
                  through: PlanHolding.paddle,
                  status: PlanStatus.trialing,
                  trialEndsAt: DateTime(2026, 11, 26, 10),
                  nextCharge: dollars('999', at: DateTime(2026, 11, 26, 10)),
                  card: '4242',
                ),
              ),
            )
            ..heldAtCloud = HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.trialing,
              trialEndsAt: DateTime(2026, 11, 26, 10),
              nextCharge: dollars('999', at: DateTime(2026, 11, 26, 10)),
              card: '1881',
            );
      await pumpApp(tester, backend: backend, frame: FakeFrame(), clock: clock);
      await settle(tester);

      await clickAndSettle(tester, theR);

      expect(
        inAccountMenu(find.text('Then \$9.99 a month · card ending 1881')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in on Anywhere, its account with no email, at 14:30 on Dec 10, its plan renewing on Jan 9 at \$9.99 a month on the card ending 4242, '
    'when the R is clicked, '
    'then its menu reads "Anywhere" alone over "Renews Jan 9 · card ending 4242", Manage your plan on ruddr.sh, Keys, Send feedback and Sign out (small-r2/p4 B, stores/p1 A).',
    (tester) async {
      final clock = drawingClock(DateTime(2026, 12, 10, 14, 30));

      final backend = FakeBackend(
        chats: [ChatState.search],
        clock: clock,
        account: SignedIn(
          plan: 'anywhere',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.active,
            nextCharge: dollars('999', at: DateTime(2027, 1, 9, 10)),
            card: '4242',
          ),
        ),
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame(), clock: clock);
      await settle(tester);

      await clickAndSettle(tester, theR);

      expect(accountMenuWords(tester), [
        'Anywhere',
        'Renews Jan 9 · card ending 4242',
        'Manage your plan',
        'ruddr.sh',
        'Keys',
        'Ctrl+/',
        'Send feedback',
        'Sign out',
      ]);
    },
  );

  group(
    'Given Ruddr signed in on Anywhere as you@example.com at 14:30 on Nov 27, its card ending 4242 declined at 09:12 that day, Creem to try it again,',
    () {
      late FakeBackend backend;
      late Clock clock;
      late OpenedLinks links;
      late KeptPlanTold kept;

      setUp(() {
        links = OpenedLinks();
        kept = KeptPlanTold();
        backend = FakeBackend(
          chats: [ChatState.search],
          clock: clock = drawingClock(DateTime(2026, 11, 27, 14, 30)),
          account: SignedIn(
            id: 'acct-you',
            plan: 'anywhere',
            email: 'you@example.com',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.pastDue,
              nextCharge: dollars('999', at: DateTime(2026, 11, 30, 9, 12)),
              card: '4242',
              declinedAt: DateTime(2026, 11, 27, 9, 12),
            ),
          ),
        );
      });

      testWidgets('when the window opens, '
          "then the R's dot is amber.", (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
          overrides: kept.overrides,
        );
        await settle(tester);

        expect(theRDotOf(tester), Palette.light.accent);
      });

      testWidgets(
        'when the window opens, '
        'then a toast says "Your card was declined", "Creem will try it again. Ruddr keeps working meanwhile.", with Update card.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);

          expect(planToastWords(tester), [
            'Your card was declined',
            'Creem will try it again. Ruddr keeps working meanwhile.',
            'Update card',
          ]);
        },
      );

      testWidgets(
        'when the window opens, '
        'then its toast rises into its place as it fades in, within the motion limit.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await tester.pump();
          await tester.pump(midMotion);
          final toast = inPlanToasts(find.byType(ToastFrame));
          final rising = (
            opacityOf(tester, toast),
            tester.getTopLeft(toast).dy,
          );
          await tester.pump(motionLimit);
          final standing = (
            opacityOf(tester, toast),
            tester.getTopLeft(toast).dy,
          );

          expect(rising.$1, inExclusiveRange(0, 1));
          expect(rising.$2, greaterThan(standing.$2));
          expect(standing.$1, 1);
        },
      );

      testWidgets(
        'when the window opens, and opens again after the app restarts, '
        'then its toast showed the first time alone.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);
          final first = planToastsShown(tester);
          await restart(tester, backend, clock, kept);
          final again = planToastsShown(tester);

          expect((first, again), (1, 0));
        },
      );

      testWidgets(
        'when Update card is clicked in its toast, '
        "then your browser opens at the server's link for your plan's page.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: [...kept.overrides, links.override],
          );
          await settle(tester);

          await clickAndSettle(tester, inPlanToasts(find.text('Update card')));

          expect(links.opened, [
            (Uri.parse(FakeBackend.planPage), LaunchMode.externalApplication),
          ]);
        },
      );

      testWidgets(
        'when the R is clicked, '
        "then its menu reads \"Your card ending 4242 was declined\", Update card on ruddr.sh in Manage your plan's place, Keys, Send feedback and Sign out (small-r2/p4 B, stores/p1 A).",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);

          await clickAndSettle(tester, theR);

          expect(accountMenuWords(tester), [
            'Anywhere',
            'you@example.com',
            'Your card ending 4242 was declined',
            'Update card',
            'ruddr.sh',
            'Keys',
            'Ctrl+/',
            'Send feedback',
            'Sign out',
          ]);
        },
      );

      testWidgets(
        "when Update card is clicked in the R's menu, "
        "then your browser opens at the server's link for your plan's page.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: [...kept.overrides, links.override],
          );
          await settle(tester);

          await clickAndSettle(tester, theR);
          await clickAndSettle(tester, inAccountMenu(find.text('Update card')));

          expect(links.opened, [
            (Uri.parse(FakeBackend.planPage), LaunchMode.externalApplication),
          ]);
        },
      );

      testWidgets('when the card is fixed, and Creem charges it, '
          'then its toast goes before its time is up.', (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
          overrides: kept.overrides,
        );
        await settle(tester);

        backend.account = SignedIn(
          id: 'acct-you',
          plan: 'anywhere',
          email: 'you@example.com',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.active,
            nextCharge: dollars('999', at: DateTime(2026, 12, 27, 14, 31)),
            card: '1881',
          ),
        );
        await deliver(tester);
        await settle(tester);

        expect((toastPlace.evaluate().length, planToastsShown(tester)), (1, 0));
      });

      testWidgets(
        "when Sign out is clicked in the R's menu, and Ruddr is signed in again on an account whose plan renews, "
        'then no toast of your plan shows.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);

          await clickAndSettle(tester, theR);
          await clickAndSettle(tester, inAccountMenu(find.text('Sign out')));
          backend.account = SignedIn(
            id: 'acct-another',
            plan: 'anywhere',
            email: 'another@example.com',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.active,
              nextCharge: dollars('999', at: DateTime(2026, 12, 20, 10)),
              card: '1881',
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            (toastPlace.evaluate().length, planToastsShown(tester)),
            (1, 0),
          );
        },
      );

      testWidgets(
        "when Sign out is clicked in the R's menu, and Ruddr is signed in again on another account whose card was declined, Creem giving no time for it, "
        'then a toast says "Your card was declined".',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);

          await clickAndSettle(tester, theR);
          await clickAndSettle(tester, inAccountMenu(find.text('Sign out')));
          backend.account = const SignedIn(
            id: 'acct-another',
            plan: 'anywhere',
            email: 'another@example.com',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.pastDue,
              card: '1881',
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            inPlanToasts(find.text('Your card was declined')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Sign out is clicked in the R's menu, Ruddr is signed in on another account whose plan renews, and then again as you@example.com, its card still declined at 09:12, "
        'then no toast of your plan shows.',
        (tester) async {
          final yours = backend.account;
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);

          await clickAndSettle(tester, theR);
          await clickAndSettle(tester, inAccountMenu(find.text('Sign out')));
          backend.account = SignedIn(
            id: 'acct-another',
            plan: 'anywhere',
            email: 'another@example.com',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.active,
              nextCharge: dollars('999', at: DateTime(2026, 12, 20, 10)),
              card: '1881',
            ),
          );
          await deliver(tester);
          await settle(tester);
          await clickAndSettle(tester, theR);
          await clickAndSettle(tester, inAccountMenu(find.text('Sign out')));
          backend.account = yours;
          await deliver(tester);
          await settle(tester);

          expect(
            (toastPlace.evaluate().length, planToastsShown(tester)),
            (1, 0),
          );
        },
      );

      testWidgets(
        "when the system's motion is reduced as the window opens, "
        'then its toast stands whole in its place from the first frame it shows, nothing moving.',
        (tester) async {
          setReducedMotion(tester);

          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await deliver(tester);
          final toast = inPlanToasts(find.byType(ToastFrame));
          final first = (opacityOf(tester, toast), tester.getTopLeft(toast));
          await tester.pump();
          final next = (opacityOf(tester, toast), tester.getTopLeft(toast));

          expect(
            (first.$1, next.$1, next.$2 - first.$2),
            (1.0, 1.0, Offset.zero),
          );
        },
      );

      testWidgets('when the card is fixed, and Creem charges it, '
          "then the R's dot takes the colour of its r again.", (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
          overrides: kept.overrides,
        );
        await settle(tester);

        backend.account = SignedIn(
          id: 'acct-you',
          plan: 'anywhere',
          email: 'you@example.com',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.active,
            nextCharge: dollars('999', at: DateTime(2026, 12, 27, 14, 31)),
            card: '1881',
          ),
        );
        await deliver(tester);
        await settle(tester);

        expect(theRDotOf(tester), Palette.light.page);
      });
    },
  );

  group(
    'Given Ruddr signed in on Anywhere as you@example.com at 14:30 on Dec 10, its plan cancelled, to end on Jan 9,',
    () {
      late FakeBackend backend;
      late Clock clock;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search],
          clock: clock = drawingClock(DateTime(2026, 12, 10, 14, 30)),
          account: SignedIn(
            plan: 'anywhere',
            email: 'you@example.com',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.cancelAhead,
              until: DateTime(2027, 1, 9, 10),
              card: '4242',
            ),
          ),
        ),
      );

      testWidgets('when the window opens, '
          "then the R's dot is amber.", (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        expect(theRDotOf(tester), Palette.light.accent);
      });

      testWidgets('when the R is clicked, '
          'then its menu\'s line reads "Cancelled, ends Jan 9".', (
        tester,
      ) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        await clickAndSettle(tester, theR);

        expect(accountMenuWords(tester), [
          'Anywhere',
          'you@example.com',
          'Cancelled, ends Jan 9',
          'Manage your plan',
          'ruddr.sh',
          'Keys',
          'Ctrl+/',
          'Send feedback',
          'Sign out',
        ]);
      });
    },
  );

  group(
    'Given Ruddr signed in on Anywhere as you@example.com, its plan ended,',
    () {
      late FakeBackend backend;
      late Clock clock;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search],
          clock: clock = drawingClock(DateTime(2026, 12, 10, 14, 30)),
          account: const SignedIn(
            plan: 'anywhere',
            email: 'you@example.com',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.ended,
            ),
          ),
        ),
      );

      testWidgets('when the window opens, '
          "then the R's dot is amber.", (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: clock,
        );
        await settle(tester);

        expect(theRDotOf(tester), Palette.light.accent);
      });

      testWidgets(
        'when the R is clicked, '
        "then its menu offers to renew Anywhere, saying its plan ended, over Manage your plan (offer/p1 A).",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
          );
          await settle(tester);

          await clickAndSettle(tester, theR);

          expect(accountMenuWords(tester), [
            'Signed in',
            'you@example.com',
            'Anywhere',
            '\$9.99 a month',
            'Your plan ended. Your phone still reaches this PC on your Wi-Fi '
                'or Tailscale.',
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
    },
  );

  group(
    'Given Ruddr signed in on Anywhere at 12:00 on Nov 25, its plan in its 7 days until 10:00 on Nov 26, then \$9.99 a month on the card ending 4242,',
    () {
      late FakeBackend backend;
      late Clock clock;
      late OpenedLinks links;
      late KeptPlanTold kept;

      setUp(() {
        links = OpenedLinks();
        kept = KeptPlanTold();
        backend = FakeBackend(
          chats: [ChatState.search],
          clock: clock = drawingClock(DateTime(2026, 11, 25, 12)),
          account: SignedIn(
            plan: 'anywhere',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.trialing,
              trialEndsAt: DateTime(2026, 11, 26, 10),
              nextCharge: dollars('999', at: DateTime(2026, 11, 26, 10)),
              card: '4242',
            ),
          ),
        );
      });

      testWidgets(
        'when the window opens, '
        'then a toast says "Your 7 days end tomorrow", "Then \$9.99 a month from Nov 26.", with Manage your plan (the coordinator on A286, 3).',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);

          expect(planToastWords(tester), [
            'Your 7 days end tomorrow',
            'Then \$9.99 a month from Nov 26.',
            'Manage your plan',
          ]);
        },
      );

      testWidgets(
        'when the window opens, and opens again after the app restarts, '
        'then its toast showed the first time alone.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);
          final first = planToastsShown(tester);
          await restart(tester, backend, clock, kept);
          final again = planToastsShown(tester);

          expect((first, again), (1, 0));
        },
      );

      testWidgets(
        'when Manage your plan is clicked in its toast, '
        "then your browser opens at the server's link for your plan's page.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: [...kept.overrides, links.override],
          );
          await settle(tester);

          await clickAndSettle(
            tester,
            inPlanToasts(find.text('Manage your plan')),
          );

          expect(links.opened, [
            (Uri.parse(FakeBackend.planPage), LaunchMode.externalApplication),
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in on Anywhere at 09:00 on Nov 25, its plan in its 7 days until 10:00 on Nov 26, then \$9.99 a month, '
    'when an hour passes, '
    'then the toast saying "Your 7 days end tomorrow" shows then, not before.',
    (tester) async {
      final clock = drawingClock(DateTime(2026, 11, 25, 9));

      final backend = FakeBackend(
        chats: [ChatState.search],
        clock: clock,
        account: SignedIn(
          plan: 'anywhere',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.trialing,
            trialEndsAt: DateTime(2026, 11, 26, 10),
            nextCharge: dollars('999', at: DateTime(2026, 11, 26, 10)),
          ),
        ),
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame(), clock: clock);
      await settle(tester);

      final before = inPlanToasts(
        find.text('Your 7 days end tomorrow'),
      ).evaluate().length;
      await tester.pump(const Duration(hours: 1));
      await settle(tester);
      final after = inPlanToasts(
        find.text('Your 7 days end tomorrow'),
      ).evaluate().length;

      expect((before, after), (0, 1));
    },
  );

  testWidgets(
    'Given the phone, Ruddr signed in on Anywhere, its card ending 4242 declined at 09:12 on Nov 27, '
    'when the app opens at 14:30 that day, '
    'then no toast of your plan shows, as the phone names no plan.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final clock = drawingClock(DateTime(2026, 11, 27, 14, 30));

      final backend = FakeBackend(
        chats: [ChatState.search],
        clock: clock,
        account: SignedIn(
          plan: 'anywhere',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.pastDue,
            card: '4242',
            declinedAt: DateTime(2026, 11, 27, 9, 12),
          ),
        ),
      );

      await pumpApp(tester, backend: backend, clock: clock, onPhone: true);
      await settle(tester);

      expect((toastPlace.evaluate().length, planToastsShown(tester)), (1, 0));
    },
  );

  group(
    'Given Ruddr signed in on Anywhere, Search read on the desktop, its card ending 4242 declined an hour before, its toast showing,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = callsBackend()
          ..account = SignedIn(
            plan: 'anywhere',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.pastDue,
              card: '4242',
              declinedAt: CallsPage.at.subtract(const Duration(hours: 1)),
            ),
          ),
      );

      testWidgets('when a check from another chat calls, '
          "then its toast's Open takes a click.", (tester) async {
        await readSearchOnDesktop(tester, backend);

        await callIn(tester, backend, CallsPage.screenCheck);

        expect(toastOpen.hitTestable(), findsOneWidget);
      });

      testWidgets(
        "when a check from another chat calls, and its toast's time is up, "
        "then your plan's toast shows again, \"Your card was declined\" (the coordinator on A286, round 1, 1).",
        (tester) async {
          await readSearchOnDesktop(tester, backend);

          await callIn(tester, backend, CallsPage.screenCheck);
          await tester.pump(CallToastLayer.stays);
          await settle(tester);

          expect(
            inPlanToasts(find.text('Your card was declined')),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in on Anywhere as you@example.com, Search read on the desktop, a check from another chat calling, '
    "when its card ending 4242 is declined, and the app restarts before the call's toast's time is up, "
    'then a toast says "Your card was declined".',
    (tester) async {
      final kept = KeptPlanTold();
      final clock = drawingClock(CallsPage.at);
      final backend = callsBackend()
        ..account = const SignedIn(plan: 'anywhere', email: 'you@example.com');
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        clock: clock,
        overrides: kept.overrides,
      );
      await readDecisions(tester);
      await showChat(tester, ChatState.search.id);
      await callIn(tester, backend, CallsPage.screenCheck);

      backend.account = SignedIn(
        plan: 'anywhere',
        email: 'you@example.com',
        held: HeldPlan(
          plan: PlanName.anywhere,
          cycle: PlanCycle.monthly,
          through: PlanHolding.paddle,
          status: PlanStatus.pastDue,
          card: '4242',
          declinedAt: CallsPage.at,
        ),
      );
      await deliver(tester);
      await restart(tester, backend, clock, kept);

      expect(inPlanToasts(find.text('Your card was declined')), findsOneWidget);
    },
  );

  testWidgets(
    'Given Ruddr signed in to account acct-you, with no email, at 14:30 on Nov 27, its card ending 4242 declined at 09:12 that day, its toast shown and its time up, '
    'when the server tells its email, you@example.com, '
    'then no toast of your plan shows again.',
    (tester) async {
      final clock = drawingClock(DateTime(2026, 11, 27, 14, 30));
      final declined = HeldPlan(
        plan: PlanName.anywhere,
        cycle: PlanCycle.monthly,
        through: PlanHolding.paddle,
        status: PlanStatus.pastDue,
        card: '4242',
        declinedAt: DateTime(2026, 11, 27, 9, 12),
      );
      final backend = FakeBackend(
        chats: [ChatState.search],
        clock: clock,
        account: SignedIn(
          id: 'acct-you',
          plan: 'anywhere',
          until: DateTime(2026, 12, 10, 14, 30),
          held: declined,
        ),
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame(), clock: clock);
      await settle(tester);
      await tester.pump(toastStays);
      await settle(tester);

      backend.account = SignedIn(
        id: 'acct-you',
        plan: 'anywhere',
        email: 'you@example.com',
        until: DateTime(2026, 12, 11, 14, 30),
        held: declined,
      );
      await deliver(tester);
      await settle(tester);

      expect((toastPlace.evaluate().length, planToastsShown(tester)), (1, 0));
    },
  );

  group(
    'Given Ruddr signed in on Anywhere at 14:30 on Nov 27, its card ending 4242 declined, Creem giving no time for it,',
    () {
      late FakeBackend backend;
      late Clock clock;
      late KeptPlanTold kept;

      setUp(() {
        kept = KeptPlanTold();
        backend = FakeBackend(
          chats: [ChatState.search],
          clock: clock = drawingClock(DateTime(2026, 11, 27, 14, 30)),
          account: const SignedIn(
            plan: 'anywhere',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.pastDue,
              card: '4242',
            ),
          ),
        );
      });

      testWidgets(
        'when the window opens, '
        'then a toast says "Your card was declined", "Creem will try it again. Ruddr keeps working meanwhile.", with Update card.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);

          expect(planToastWords(tester), [
            'Your card was declined',
            'Creem will try it again. Ruddr keeps working meanwhile.',
            'Update card',
          ]);
        },
      );

      testWidgets(
        'when the window opens, and opens again after the app restarts, '
        'then its toast showed the first time alone.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);
          final first = planToastsShown(tester);
          await restart(tester, backend, clock, kept);
          final again = planToastsShown(tester);

          expect((first, again), (1, 0));
        },
      );

      testWidgets(
        "when its toast's time is up, and a read of the plan then gives 09:12 that day as when Creem failed, "
        'then no toast of your plan shows again.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);
          await tester.pump(toastStays);
          await settle(tester);

          backend.account = SignedIn(
            plan: 'anywhere',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.pastDue,
              card: '4242',
              declinedAt: DateTime(2026, 11, 27, 9, 12),
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            (toastPlace.evaluate().length, planToastsShown(tester)),
            (1, 0),
          );
        },
      );

      testWidgets(
        'when the card is fixed, and later declined again, Creem giving no time for it, '
        'then a toast says "Your card was declined" again.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: clock,
            overrides: kept.overrides,
          );
          await settle(tester);

          backend.account = SignedIn(
            plan: 'anywhere',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.active,
              nextCharge: dollars('999', at: DateTime(2026, 12, 27, 10)),
              card: '1881',
            ),
          );
          await deliver(tester);
          await settle(tester);
          backend.account = const SignedIn(
            plan: 'anywhere',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.pastDue,
              card: '1881',
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            inPlanToasts(find.text('Your card was declined')),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in on Anywhere at 09:00 on Nov 25, its plan in its 7 days until 10:00 on Nov 26, and the app sent to the back, '
    'when it comes back to the front at 12:00, '
    'then the toast saying "Your 7 days end tomorrow" shows.',
    (tester) async {
      var now = DateTime(2026, 11, 25, 9);
      final clock = Clock(() => now);
      final backend = FakeBackend(
        chats: [ChatState.search],
        clock: clock,
        account: SignedIn(
          plan: 'anywhere',
          held: HeldPlan(
            plan: PlanName.anywhere,
            cycle: PlanCycle.monthly,
            through: PlanHolding.paddle,
            status: PlanStatus.trialing,
            trialEndsAt: DateTime(2026, 11, 26, 10),
            nextCharge: dollars('999', at: DateTime(2026, 11, 26, 10)),
          ),
        ),
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame(), clock: clock);
      await settle(tester);
      await moveAppTo(tester, AppLifecycleState.paused);

      now = DateTime(2026, 11, 25, 12);
      await moveAppTo(tester, AppLifecycleState.resumed);
      await settle(tester);

      expect(
        inPlanToasts(find.text('Your 7 days end tomorrow')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in at 14:30 on Dec 10, holding no plan yet, its account read granted Anywhere until Jan 9, '
    'when the R is clicked, '
    'then its menu reads "Anywhere" over "Granted until Jan 9", the plan as read (the coordinator on A286, round 1, 2).',
    (tester) async {
      final clock = drawingClock(DateTime(2026, 12, 10, 14, 30));
      final backend = FakeBackend(
        chats: [ChatState.search],
        clock: clock,
        account: SignedIn(
          held: HeldPlan(
            plan: PlanName.anywhere,
            through: PlanHolding.grant,
            status: PlanStatus.active,
            until: DateTime(2027, 1, 9, 10),
          ),
        ),
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame(), clock: clock);
      await settle(tester);

      await clickAndSettle(tester, theR);

      expect(accountMenuWords(tester), [
        'Anywhere',
        'Granted until Jan 9',
        'Manage your plan',
        'ruddr.sh',
        'Keys',
        'Ctrl+/',
        'Send feedback',
        'Sign out',
      ]);
    },
  );

  group(
    "Given a folder this machine keeps what your plan's toasts told in, Ruddr signed in on Anywhere to account acct-you at 14:30 on Nov 27, its card ending 4242 declined at 09:12 that day,",
    () {
      late Directory folder;
      late PlanToldFile file;
      late FakeBackend backend;

      setUp(() {
        folder = Directory.systemTemp.createTempSync('plan_told.');
        file = PlanToldFile(File('${folder.path}/plan_told.json'));
        backend = FakeBackend(
          account: SignedIn(
            id: 'acct-you',
            plan: 'anywhere',
            email: 'you@example.com',
            held: HeldPlan(
              plan: PlanName.anywhere,
              cycle: PlanCycle.monthly,
              through: PlanHolding.paddle,
              status: PlanStatus.pastDue,
              card: '4242',
              declinedAt: DateTime(2026, 11, 27, 9, 12),
            ),
          ),
        );
      });

      tearDown(() => folder.deleteSync(recursive: true));

      test(
        'when a window shows its toast, '
        'then the next window reads the decline at 09:12 told of acct-you.',
        () async {
          await toastOf(backend, file, told: PlanToldFile.nothingTold);

          expect(await file.read(), {
            'acct-you': (
              declined: DateTime(2026, 11, 27, 9, 12),
              trialEnds: null,
            ),
          });
        },
      );

      test(
        'when a window shows its toast, and the next starts on what the folder keeps, '
        'then the next shows none.',
        () async {
          final first = await toastOf(
            backend,
            file,
            told: PlanToldFile.nothingTold,
          );
          final next = await toastOf(backend, file, told: await file.read());

          expect((first?.toast, next), (PlanToast.declined, null));
        },
      );

      test('when nothing was kept yet, '
          'then the next window reads nothing told.', () async {
        expect(await file.read(), PlanToldFile.nothingTold);
      });
    },
  );
}

/// The toast of your plan a window on [backend] at 14:30 on Nov 27 shows,
/// what was [told] as it starts, once it has kept what it tells in [file]:
/// with no window drawn, it takes its place as its toast's would
/// ([PlanToasts.shows]).
Future<PlanToastShown?> toastOf(
  FakeBackend backend,
  PlanToldFile file, {
  required PlansTold told,
}) async {
  final window = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(backend),
      // The desktop's, which shows your plan's toasts.
      onPhoneProvider.overrideWithValue(false),
      clockProvider.overrideWithValue(
        Clock.fixed(DateTime(2026, 11, 27, 14, 30)),
      ),
      planToldFileProvider.overrideWithValue(file),
      planToldAtStartProvider.overrideWithValue(told),
    ],
  );
  addTearDown(window.dispose);
  window.listen(planToastProvider, (_, _) {});
  await window.read(accountProvider.future);
  await pumpEventQueue();
  final toasts = window.read(planToastProvider.notifier);
  final shown = window.read(planToastProvider);
  if (shown != null) toasts.shows(shown);
  await toasts.kept();
  return shown;
}
