import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/shell/machine_panel.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/kept_chats.dart' show payments;
import '../support/links.dart';
import '../support/machine.dart' show barFigure;
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/sign_in.dart';
import '../support/system.dart' show setReducedMotion;
import 'opens_where_left_test.dart'
    show openFromRow, releaseNotes, repliesOf, scrollUpTo, topOf;
import 'team_lines_test.dart' show clipboardOf;
import 'warm_chat_test.dart' show rowOf;

// Ruddr on the desk needs no account (go-to-market/p1 A; payments.md,
// *Nothing on the desk waits on a sign-in*; design page 79 v3, #r-out,
// #r-wait, #r-ended and #r-in): signed out, the window is the app as ever,
// and the R's menu offers Sign in, for Anywhere; Sign in waits in the menu
// with the link to copy, and turns into your account once you're in; a
// link that runs out says so, and Cancel goes back to Sign in.

/// The link a sign-in opens, the fake server's.
const link = FakeBackend.signInLink;

/// A clock at 14:30 that day, so that a sign-in's link works until 14:45.
Clock halfPastTwo() => drawingClock(DateTime(2026, 12, 10, 14, 30));

/// What the offer of Anywhere says in the R's menu signed out, at the fake
/// server's price (page 110, #r-out; offer/p1 A).
const offerWords = [
  'Anywhere',
  '\$9.99 a month',
  'Your phone reaches this PC from any network, with a push for what '
      'waits on you.',
  'Start 7 days free',
];

/// What the R's menu says signed out (#r-out), its offer of Anywhere among
/// it (page 110, #r-out; offer/p1 A).
const signedOutMenu = [
  'Not signed in',
  'Ruddr on your machines needs no account',
  ...offerWords,
  'Keys',
  'Ctrl+/',
  'Send feedback',
  'Sign in',
  'ruddr.sh',
];

void main() {
  group(
    'Given Ruddr signed out as the window opens, Search and Payments its chats,',
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        links = OpenedLinks();
        backend = FakeBackend(
          chats: [ChatState.search, payments],
          account: const SignedOut(),
        );
      });

      testWidgets(
        'when nothing more happens, '
        "then the window holds both chats' rows, and the bar Pause all and the R (go-to-market/p1 A).",
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await settle(tester);

          expect(
            [
              rowOf(ChatState.search.id),
              rowOf(payments.id),
              find.text('Pause all'),
              theR,
            ].map((finder) => finder.evaluate().length),
            [1, 1, 1, 1],
          );
        },
      );

      testWidgets(
        'when the R is clicked, '
        'then its menu reads "Not signed in", "Ruddr on your machines needs no account", the offer of Anywhere, then Keys, Send feedback and Sign in on ruddr.sh (small-r2/p4 B, stores/p1 A; offer/p1 A).',
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await settle(tester);

          await clickAndSettle(tester, theR);

          expect(accountMenuWords(tester), signedOutMenu);
        },
      );

      testWidgets(
        "when Sign in is clicked in the R's menu, "
        'then the server is asked to sign in, and your browser opens at its link.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            overrides: [links.override],
          );
          await settle(tester);

          await clickAndSettle(tester, theR);
          await tester.tap(inAccountMenu(find.text('Sign in')));
          await tester.pump();

          expect(backend.accountCalls, ['signIn']);
          expect(links.opened, [
            (Uri.parse(link), LaunchMode.externalApplication),
          ]);
        },
      );
    },
  );

  group("Given Ruddr signed out, its window in front,", () {
    late FakeBackend backend;
    late OpenedLinks links;
    late FakeFrame frame;

    setUp(() {
      links = OpenedLinks();
      frame = FakeFrame()..focused.value = true;
      backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
      );
    });

    testWidgets(
      'when Sign in is clicked, and the window goes behind your browser and comes to the front again, '
      'then the server is asked at once whether your browser finished it (S784).',
      (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: frame,
          overrides: [links.override],
        );
        await settle(tester);
        await clickAndSettle(tester, theR);
        await tester.tap(inAccountMenu(find.text('Sign in')));
        await tester.pump();

        frame.focused.value = false;
        await tester.pump();
        frame.focused.value = true;
        await tester.pump();

        expect(backend.accountCalls, ['signIn', 'readPlan']);
      },
    );

    testWidgets(
      "when Sign in is clicked, and the window, narrowed to a phone's, goes behind your browser and comes to the front again, "
      'then the server is asked at once whether your browser finished it (S784).',
      (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: frame,
          overrides: [links.override],
        );
        await settle(tester);
        await clickAndSettle(tester, theR);
        await tester.tap(inAccountMenu(find.text('Sign in')));
        await tester.pump();
        setPhoneDrawingSize(tester);
        await settle(tester);

        frame.focused.value = false;
        await tester.pump();
        frame.focused.value = true;
        await tester.pump();

        expect(backend.accountCalls, ['signIn', 'readPlan']);
      },
    );

    testWidgets(
      'when the window goes behind another and comes to the front again, '
      'then nothing is asked of ruddr.sh.',
      (tester) async {
        await pumpApp(tester, backend: backend, frame: frame);
        await settle(tester);

        frame.focused.value = false;
        await tester.pump();
        frame.focused.value = true;
        await tester.pump();

        expect(backend.accountCalls, isEmpty);
      },
    );
  });

  group(
    'Given Ruddr signed out, the server refusing a sign-in, "Ruddr\'s cloud can\'t be reached: try again",',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search],
          account: const SignedOut(),
        )..signInRefusal = "Ruddr's cloud can't be reached: try again",
      );

      testWidgets(
        "when Sign in is clicked in the R's menu, "
        "then its words stand in place of the menu's line, over the offer of Anywhere (the coordinator on A299, 1; offer/p1 A).",
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await settle(tester);

          await clickAndSettle(tester, theR);
          await clickAndSettle(tester, inAccountMenu(find.text('Sign in')));

          expect(accountMenuWords(tester), [
            'Not signed in',
            "Ruddr's cloud can't be reached: try again",
            ...offerWords,
            'Keys',
            'Ctrl+/',
            'Send feedback',
            'Sign in',
            'ruddr.sh',
          ]);
        },
      );

      testWidgets(
        "when Sign in is clicked in the R's menu, "
        "then its words are in the warning's ink (the coordinator on A299, 1).",
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await settle(tester);

          await clickAndSettle(tester, theR);
          await clickAndSettle(tester, inAccountMenu(find.text('Sign in')));

          expect(
            tester
                .widget<Text>(
                  inAccountMenu(
                    find.text("Ruddr's cloud can't be reached: try again"),
                  ),
                )
                .style
                ?.color,
            Palette.light.levelWarn,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Ruddr signed out, its Sign in refused once, "Ruddr\'s cloud can\'t be reached: try again", '
    'when Sign in is clicked again, the server slow to answer, '
    "then the menu's line reads again \"Ruddr on your machines needs no account\" (offer/p1 A).",
    (tester) async {
      final backend = HeldSignIn(
        chats: [ChatState.search],
        account: const SignedOut(),
      )..signInRefusal = "Ruddr's cloud can't be reached: try again";
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await settle(tester);
      await clickAndSettle(tester, theR);
      await clickAndSettle(tester, inAccountMenu(find.text('Sign in')));
      backend
        ..signInRefusal = null
        ..held = Completer();

      await clickAndSettle(tester, inAccountMenu(find.text('Sign in')));

      expect(accountMenuWords(tester), signedOutMenu);
    },
  );

  group(
    "Given Ruddr signed out at 14:30, Search its chat, and the R's menu open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search],
          account: const SignedOut(),
          clock: halfPastTwo(),
        ),
      );

      testWidgets(
        'when Sign in is clicked, '
        "then the wait fades in over motion's short time in Sign in's place, a step at each frame.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: halfPastTwo(),
            overrides: [OpenedLinks().override],
          );
          await settle(tester);
          await clickAndSettle(tester, theR);
          final waits = inAccountMenu(find.text('Finish in your browser'));
          double shown() =>
              waits.evaluate().isEmpty ? 0 : opacityOver(tester, waits);

          await tester.tap(inAccountMenu(find.text('Sign in')));
          await deliver(tester);
          final fades = [
            shown(),
            ...await eachFrame(tester, motionLimit, shown),
          ];

          expect(fades, stepsEachFrameTo(1));
        },
      );

      testWidgets(
        "when the system's motion is reduced, and Sign in is clicked, "
        'then the wait stands whole in the menu from the next frame, "Not signed in" gone.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: halfPastTwo(),
            overrides: [OpenedLinks().override],
          );
          await settle(tester);
          await clickAndSettle(tester, theR);

          setReducedMotion(tester);
          await settle(tester);
          await tester.tap(inAccountMenu(find.text('Sign in')));
          await deliver(tester);

          expect(
            (
              inAccountMenu(
                find.text('Finish in your browser'),
              ).evaluate().length,
              opacityOver(
                tester,
                inAccountMenu(find.text('Finish in your browser')),
              ),
              inAccountMenu(find.text('Not signed in')).evaluate().length,
            ),
            (1, 1.0, 0),
          );
        },
      );

      testWidgets(
        'when Sign in is clicked, '
        "then the menu's top glides up to the wait's height, a step at each frame.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: halfPastTwo(),
            overrides: [OpenedLinks().override],
          );
          await settle(tester);
          await clickAndSettle(tester, theR);
          double top() => tester.getTopLeft(accountMenu).dy;
          final from = top();

          await tester.tap(inAccountMenu(find.text('Sign in')));
          await deliver(tester);
          final tops = [top(), ...await eachFrame(tester, motionLimit, top)];
          final to = tops.last;

          expect([
            for (final at in tops) (from - at) / (from - to),
          ], stepsEachFrameTo(1));
        },
      );
    },
  );

  group(
    "Given Ruddr signed out at 14:30, Search its chat, and Sign in clicked in the R's menu,",
    () {
      late HeldSignIn backend;

      setUp(
        () => backend = HeldSignIn(
          chats: [ChatState.search],
          account: const SignedOut(),
          clock: halfPastTwo(),
        ),
      );

      /// Opens the window on [backend], clicks the R, then Sign in, and lets
      /// the menu turn to its wait, whose mark turns as long as it waits.
      Future<void> signInClicked(WidgetTester tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: halfPastTwo(),
          overrides: [OpenedLinks().override],
        );
        await settle(tester);
        await clickAndSettle(tester, theR);
        await tester.tap(inAccountMenu(find.text('Sign in')));
        await tester.pump();
        await tester.pump(motionLimit);
      }

      testWidgets(
        'when nothing more happens, '
        'then the menu waits: "Finish in your browser", "Ruddr continues automatically once you\'re in", the link with Copy link, "The link works until 14:45", Keys, Send feedback and Cancel (small-r2/p4 B, stores/p1 A).',
        (tester) async {
          await signInClicked(tester);

          expect(accountMenuWords(tester), [
            'Finish in your browser',
            "Ruddr continues automatically once you're in",
            link,
            'Copy link',
            'The link works until 14:45',
            'Keys',
            'Ctrl+/',
            'Send feedback',
            'Cancel',
          ]);
        },
      );

      testWidgets('when Copy link is clicked, '
          'then the clipboard holds the link.', (tester) async {
        await signInClicked(tester);
        final copied = clipboardOf(tester);

        await tester.tap(inAccountMenu(find.text('Copy link')));
        await tester.pump();

        expect(copied, [link]);
      });

      testWidgets(
        'when the menu is closed, and the R clicked again, '
        'then it opens on the wait, "Finish in your browser" (design page 79, rule 4).',
        (tester) async {
          await signInClicked(tester);

          await tester.tap(theR);
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.tap(theR);
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            inAccountMenu(find.text('Finish in your browser')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Cancel is clicked, '
        'then the server is asked to cancel it, and the menu offers Sign in again, as signed out (the coordinator on A299, 2).',
        (tester) async {
          await signInClicked(tester);

          await clickAndSettle(tester, inAccountMenu(find.text('Cancel')));

          expect(backend.accountCalls, ['signIn', 'cancelSignIn']);
          expect(accountMenuWords(tester), signedOutMenu);
        },
      );

      testWidgets(
        'when Cancel is clicked, '
        "then the menu's top glides down to Sign in's height, a step at each frame.",
        (tester) async {
          await signInClicked(tester);
          double top() => tester.getTopLeft(accountMenu).dy;
          final from = top();

          await tester.tap(inAccountMenu(find.text('Cancel')));
          await deliver(tester);
          final tops = [top(), ...await eachFrame(tester, motionLimit, top)];
          final to = tops.last;

          expect([
            for (final at in tops) (from - at) / (from - to),
          ], stepsEachFrameTo(1));
        },
      );

      testWidgets(
        'when its link runs out unfinished at 14:45, the server reading it signed out, '
        'then the menu reads "The link ended at 14:45", "You weren\'t signed in, and nothing changed", the offer of Anywhere, then Sign in again on ruddr.sh (offer/p1 A).',
        (tester) async {
          await signInClicked(tester);

          await tester.pump(const Duration(minutes: 15));
          backend.account = const SignedOut();
          await settle(tester);

          expect(accountMenuWords(tester), [
            'The link ended at 14:45',
            "You weren't signed in, and nothing changed",
            ...offerWords,
            'Keys',
            'Ctrl+/',
            'Send feedback',
            'Sign in again',
            'ruddr.sh',
          ]);
        },
      );

      testWidgets(
        'when its link runs out unfinished, the server reading it signed out, '
        "then Search's row still stands in the window.",
        (tester) async {
          await signInClicked(tester);

          backend.account = const SignedOut();
          await settle(tester);

          expect(rowOf(ChatState.search.id), findsOneWidget);
        },
      );

      testWidgets(
        'when its link runs out unfinished, and the menu is closed and opened again, '
        'then it reads "The link ended at 14:45" (the coordinator on A299, 3).',
        (tester) async {
          await signInClicked(tester);

          backend.account = const SignedOut();
          await settle(tester);
          await clickAndSettle(tester, theR);
          await clickAndSettle(tester, theR);

          expect(
            inAccountMenu(find.text('The link ended at 14:45')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when its link runs out unfinished, and Sign in again is clicked, '
        'then the server is asked to sign in again, and the menu waits once more.',
        (tester) async {
          await signInClicked(tester);

          backend.account = const SignedOut();
          await settle(tester);
          await tester.tap(inAccountMenu(find.text('Sign in again')));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(backend.accountCalls, ['signIn', 'signIn']);
          expect(
            inAccountMenu(find.text('Finish in your browser')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when its link runs out unfinished, and Sign in again is clicked, the server slow to answer, '
        'then the menu reads as signed out, "Not signed in", with Sign in (the coordinator on A299, 3).',
        (tester) async {
          await signInClicked(tester);
          backend.account = const SignedOut();
          await settle(tester);

          backend.held = Completer();
          await clickAndSettle(
            tester,
            inAccountMenu(find.text('Sign in again')),
          );

          expect(accountMenuWords(tester), signedOutMenu);
        },
      );

      testWidgets(
        'when your browser finishes it, the server reading it signed in on Anywhere, '
        'then the menu turns into your account: "Anywhere", then Manage your plan on ruddr.sh, Keys, Send feedback and Sign out (small-r2/p4 B, stores/p1 A).',
        (tester) async {
          await signInClicked(tester);

          backend.account = const SignedIn(plan: 'anywhere');
          await settle(tester);

          expect(accountMenuWords(tester), [
            'Anywhere',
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

  testWidgets(
    "Given Ruddr signed out at 14:30, Sign in clicked in the R's menu, the server's watch reading the wait before the server answers the click, "
    "when Cancel is clicked, and the server's answer then comes, "
    'then your browser opens nothing.',
    (tester) async {
      final links = OpenedLinks();
      final backend = LateSignInAnswer(
        chats: [ChatState.search],
        account: const SignedOut(),
        clock: halfPastTwo(),
      );
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        clock: halfPastTwo(),
        overrides: [links.override],
      );
      await settle(tester);
      await clickAndSettle(tester, theR);
      await tester.tap(inAccountMenu(find.text('Sign in')));
      await tester.pump();
      await tester.pump(motionLimit);

      await clickAndSettle(tester, inAccountMenu(find.text('Cancel')));
      backend.signInAnswer.complete();
      await deliver(tester);

      expect(links.opened, isEmpty);
    },
  );

  testWidgets(
    "Given Ruddr signed out at 14:30, the system's motion reduced, and the R's menu open, "
    'when Sign in is clicked, '
    'then the wait stands whole in the menu from the next frame, "Not signed in" gone.',
    (tester) async {
      setReducedMotion(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [ChatState.search],
          account: const SignedOut(),
          clock: halfPastTwo(),
        ),
        frame: FakeFrame(),
        clock: halfPastTwo(),
        overrides: [OpenedLinks().override],
      );
      await settle(tester);
      await clickAndSettle(tester, theR);

      await tester.tap(inAccountMenu(find.text('Sign in')));
      await deliver(tester);

      expect(
        (
          inAccountMenu(find.text('Finish in your browser')).evaluate().length,
          opacityOver(
            tester,
            inAccountMenu(find.text('Finish in your browser')),
          ),
          inAccountMenu(find.text('Not signed in')).evaluate().length,
        ),
        (1, 1.0, 0),
      );
    },
  );

  group(
    'Given Ruddr signed in, Release notes left open scrolled up to "Reply 8:", "Half a thought" in its box,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotes],
          threads: {releaseNotes.id: repliesOf(30)},
          pageSize: 10,
        ),
      );

      /// Opens Release notes, scrolls it up to "Reply 8:" and writes in its
      /// box; gives where "Reply 8:" stood.
      Future<double> leaveReleaseNotes(WidgetTester tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await deliver(tester);
        await openFromRow(tester, releaseNotes);
        await scrollUpTo(tester, releaseNotes, 'Reply 8:');
        await writeInComposer(tester, 'Half a thought');
        await settle(tester);
        return topOf(tester, releaseNotes, 'Reply 8:');
      }

      testWidgets(
        'when the server reads it signed out, as the cloud refused its credential, '
        'then Release notes stays as you left it: "Reply 8:" where it stood, its box holding "Half a thought" (go-to-market/p1 A).',
        (tester) async {
          final stood = await leaveReleaseNotes(tester);

          backend.account = const SignedOut();
          await settle(tester);

          expect(
            (
              (topOf(tester, releaseNotes, 'Reply 8:') - stood).abs() < 1,
              tester.widget<EditableText>(composerField).controller.text,
            ),
            (true, 'Half a thought'),
          );
        },
      );

      testWidgets(
        'when the server reads it signed out, as the cloud refused its credential, and the R is clicked, '
        'then its menu offers Sign in, "Not signed in".',
        (tester) async {
          await leaveReleaseNotes(tester);

          backend.account = const SignedOut();
          await settle(tester);
          await clickAndSettle(tester, theR);

          expect(accountMenuWords(tester), signedOutMenu);
        },
      );
    },
  );

  group('Given Ruddr signed in on Anywhere, Search and Payments its chats,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: [ChatState.search, payments]));

    testWidgets(
      'when the R is clicked, '
      'then its menu rises from it, its head reading "Anywhere", then Sign out.',
      (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await settle(tester);

        await clickAndSettle(tester, theR);

        expect(
          (
            inAccountMenu(find.text('Anywhere')).evaluate().length,
            inAccountMenu(find.text('Sign out')).evaluate().length,
          ),
          (1, 1),
        );
      },
    );

    testWidgets(
      'when the R is clicked, '
      "then its menu rises from behind the bar's top, more of it showing at each frame until all of it shows.",
      (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await settle(tester);

        await tester.tap(theR);
        await tester.pump();
        final shown = [
          drawnShareOf(tester, accountMenu),
          ...await eachFrame(
            tester,
            motionLimit,
            () => drawnShareOf(tester, accountMenu),
          ),
        ];

        expect(shown, stepsEachFrameTo(1));
      },
    );

    testWidgets(
      'when Machine is opened from CPU, Ruddr signed out and in again, and RAM clicked in the bar, '
      'then Machine shows.',
      (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await settle(tester);

        await clickAndSettle(tester, barFigure(Glyphs.cpu));
        backend.account = const SignedOut();
        await settle(tester);
        backend.account = const SignedIn(plan: 'anywhere');
        await settle(tester);
        await clickAndSettle(tester, barFigure(Glyphs.ram));

        expect(find.byType(MachinePanel), findsOneWidget);
      },
    );

    testWidgets(
      "when Sign out is clicked in the R's menu, "
      "then the server is asked to read the plan as the R opens, then to sign out, and both chats' rows stay (go-to-market/p1 A).",
      (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await settle(tester);

        await clickAndSettle(tester, theR);
        await clickAndSettle(tester, inAccountMenu(find.text('Sign out')));

        expect(backend.accountCalls, ['readPlan', 'signOut']);
        expect(
          (
            rowOf(ChatState.search.id).evaluate().length,
            rowOf(payments.id).evaluate().length,
          ),
          (1, 1),
        );
      },
    );

    testWidgets(
      "when Sign out is clicked in the R's menu, and the R clicked again, "
      'then its menu offers Sign in, "Not signed in".',
      (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await settle(tester);

        await clickAndSettle(tester, theR);
        await clickAndSettle(tester, inAccountMenu(find.text('Sign out')));
        await clickAndSettle(tester, theR);

        expect(accountMenuWords(tester), signedOutMenu);
      },
    );
  });

  testWidgets(
    'Given Ruddr signed in on "team", a plan the app doesn\'t know, '
    'when the R is clicked, '
    'then its head reads "team", as the server words it (the coordinator on A285, 1).',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [ChatState.search],
          account: const SignedIn(plan: 'team'),
        ),
        frame: FakeFrame(),
      );
      await settle(tester);

      await clickAndSettle(tester, theR);

      expect(inAccountMenu(find.text('team')), findsOneWidget);
    },
  );

  testWidgets('Given Ruddr signed in, holding no plan yet, '
      'when the R is clicked, '
      'then its head reads "Signed in" (the coordinator on A285, 1).', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [ChatState.search],
        account: const SignedIn(),
      ),
      frame: FakeFrame(),
    );
    await settle(tester);

    await clickAndSettle(tester, theR);

    expect(inAccountMenu(find.text('Signed in')), findsOneWidget);
  });

  testWidgets(
    'Given a server whose account no reading has come from yet, Search its chat, '
    'when the window opens, '
    "then it shows Search's row and Pause all, and no R until the account is read.",
    (tester) async {
      await pumpApp(
        tester,
        backend: UnreadAccount(chats: [ChatState.search]),
        frame: FakeFrame(),
      );
      await settle(tester);

      expect(
        (
          rowOf(ChatState.search.id).evaluate().length,
          find.text('Pause all').evaluate().length,
          theR.evaluate().length,
        ),
        (1, 1, 0),
      );
    },
  );

  testWidgets(
    'Given a server telling a stage the app does not know, Search its chat, '
    'when the window opens, '
    "then it shows Search's row and Pause all, and no R (the coordinator on A285, 3).",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [ChatState.search],
          account: const AccountUnknown(),
        ),
        frame: FakeFrame(),
      );
      await settle(tester);

      expect(
        (
          rowOf(ChatState.search.id).evaluate().length,
          find.text('Pause all').evaluate().length,
          theR.evaluate().length,
        ),
        (1, 1, 0),
      );
    },
  );

  group(
    'Given Ruddr signed out, Search its chat, the server slow to answer a sign-in,',
    () {
      late HeldSignIn backend;
      late OpenedLinks links;

      setUp(() {
        backend = HeldSignIn(
          chats: [ChatState.search],
          account: const SignedOut(),
        );
        links = OpenedLinks();
      });

      testWidgets(
        "when Sign in is clicked twice in the R's menu before it answers, and it answers, "
        'then your browser opens at its link once.',
        (tester) async {
          // Made in the test's own time, which its answer runs in.
          final answer = backend.held = Completer();
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            overrides: [links.override],
          );
          await settle(tester);
          await clickAndSettle(tester, theR);

          await tester.tap(inAccountMenu(find.text('Sign in')));
          await tester.pump();
          await tester.tap(inAccountMenu(find.text('Sign in')));
          await tester.pump();
          answer.complete();
          await tester.pump();
          await tester.pump(motionLimit);

          expect(links.opened, [
            (Uri.parse(link), LaunchMode.externalApplication),
          ]);
        },
      );

      testWidgets(
        "when Sign in is clicked in the R's menu, the window narrowed to a phone's before it answers, and it answers, "
        'then your browser opens at its link.',
        (tester) async {
          // Made in the test's own time, which its answer runs in.
          final answer = backend.held = Completer();
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            overrides: [links.override],
          );
          await settle(tester);
          await clickAndSettle(tester, theR);

          await tester.tap(inAccountMenu(find.text('Sign in')));
          await tester.pump();
          setPhoneDrawingSize(tester);
          await settle(tester);
          answer.complete();
          await settle(tester);

          expect(links.opened, [
            (Uri.parse(link), LaunchMode.externalApplication),
          ]);
        },
      );
    },
  );
}

/// How strong what [finder] finds is drawn, of the fades over it.
double opacityOver(WidgetTester tester, Finder finder) => tester
    .widgetList<FadeTransition>(
      find.ancestor(of: finder, matching: find.byType(FadeTransition)),
    )
    .fold(1.0, (strong, fade) => strong * fade.opacity.value);
