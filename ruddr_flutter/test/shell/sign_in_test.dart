import 'dart:async';
import 'dart:ui' show ViewFocusState;

import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/shell/machine_panel.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart' show WholeImage;
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show LinkWay, PageKey, SiteKey, SiteLink;
import 'package:ruddr_flutter/src/shell/providers_panel.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart';
import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/images.dart' show searchScreen;
import '../support/kept_chats.dart' show payments;
import '../support/links.dart';
import '../support/machine.dart' show barFigure, claudeMark, onBar;
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart' show MarkdownPage;
import '../support/pages.dart' show FakePageWeb, openPageIn;
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/sign_in.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/threads.dart' show iconNamed, restOn;
import 'call_toast_test.dart' show callIn, readSearchOnDesktop, toastOpen;
import 'message_images_test.dart' show openWhole;
import 'new_page_test.dart'
    show drift, livePagesOf, openPages, transactions, withSaid;
import 'page_edit_test.dart' show changeFirstItem, openInEdit;
import 'opens_where_left_test.dart'
    show openFromRow, releaseNotes, repliesOf, scrollUpTo, topOf;
import 'quick_note_test.dart' show noteDialog, pressNewNote;
import 'team_lines_test.dart' show clipboardOf;
import 'warm_chat_test.dart' show rowOf;
import 'web_view_focus_test.dart' show tellWindowFocus;
import 'window_keys_test.dart' show openDesignPages, withAllDoors;

// Ruddr runs signed in, or asks you to sign in, with nothing lost
// (sign-in/p1 C; payments.md, *Signed in, or asked to sign in*; design page
// 79, #r-gate, #r-gwait and #r-in): signed out, the window holds only the
// sign-in and the bar only its figures; Sign in waits with the link to
// copy and goes on by itself once you're in; the R at the bar's right end
// names your plan and signs you out.

/// The link a sign-in opens, the fake server's.
const link = FakeBackend.signInLink;

/// A clock at 14:30 that day, so that a sign-in's link works until 14:45.
Clock halfPastTwo() => drawingClock(DateTime(2026, 12, 10, 14, 30));

void main() {
  group(
    'Given Ruddr signed out as the window opens, Search and Payments its chats,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, payments],
          account: const SignedOut(),
        ),
      );

      testWidgets(
        'when nothing more happens, '
        'then the window holds the sign-in: "Sign in to go on", your things as you left them, Sign in, and how your browser signs you in.',
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await settle(tester);

          expect(
            [
              for (final words in [
                'Sign in to go on',
                'Your chats, pages and agents are here, as you left them.',
                'Sign in',
                'Your browser opens on ruddr.sh, where an email code signs you in.',
              ])
                inSignIn(find.text(words)).evaluate().length,
            ],
            [1, 1, 1, 1],
          );
        },
      );

      testWidgets('when nothing more happens, '
          "then no chat's row, Pause all, note button or R shows.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await settle(tester);

        expect(
          [
            rowOf(ChatState.search.id),
            find.text('Pause all'),
            onBar(findGlyph(Glyphs.note)),
            theR,
          ].map((finder) => finder.evaluate().length),
          [0, 0, 0, 0],
        );
      });

      testWidgets("when nothing more happens, "
          "then the bar holds its figures: Claude's, CPU, RAM and Disk.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await settle(tester);

        expect(
          [
            claudeMark,
            Glyphs.cpu,
            Glyphs.ram,
            Glyphs.disk,
          ].map((glyph) => onBar(findGlyph(glyph)).evaluate().length),
          [1, 1, 1, 1],
        );
      });

      testWidgets(
        "when the pointer rests on Claude's figure in the bar, "
        'then its tip names Claude, and says nothing of Shift+click, which opens nothing here (A284).',
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await settle(tester);

          await restOn(tester, barFigure(claudeMark));

          final tip = find
              .ancestor(
                of: barFigure(claudeMark),
                matching: find.byType(Tooltip),
                matchRoot: true,
              )
              .first;
          expect(
            (
              claude: find
                  .descendant(of: tip, matching: find.textContaining('Claude'))
                  .evaluate()
                  .length,
              shift: find
                  .descendant(
                    of: tip,
                    matching: find.textContaining('Shift+click'),
                  )
                  .evaluate()
                  .length,
            ),
            (claude: 1, shift: 0),
          );
        },
      );

      testWidgets(
        'when CPU and then Claude are clicked in the bar, '
        'then neither Machine nor Providers opens (the coordinator on A285, 4).',
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await settle(tester);

          await tester.tap(onBar(findGlyph(Glyphs.cpu)), warnIfMissed: false);
          await settle(tester);
          await tester.tap(onBar(findGlyph(claudeMark)), warnIfMissed: false);
          await settle(tester);

          expect(
            (
              find.byType(MachinePanel).evaluate().length,
              find.byType(ProvidersPanel).evaluate().length,
            ),
            (0, 0),
          );
        },
      );

      testWidgets(
        'when Sign in is clicked, '
        "then the server is asked to sign in, and your browser opens at its link.",
        (tester) async {
          final links = OpenedLinks();
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            overrides: [links.override],
          );
          await settle(tester);

          await clickAndSettle(tester, inSignIn(find.text('Sign in')));

          expect(backend.accountCalls, ['signIn']);
          expect(links.opened, [
            (Uri.parse(link), LaunchMode.externalApplication),
          ]);
        },
      );

      testWidgets(
        'when the server refuses Sign in, "Ruddr\'s cloud can\'t be reached: try again", and Sign in is clicked, '
        'then its words stand in place of how your browser signs you in.',
        (tester) async {
          backend.signInRefusal = "Ruddr's cloud can't be reached: try again";
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await settle(tester);

          await clickAndSettle(tester, inSignIn(find.text('Sign in')));

          expect(
            (
              inSignIn(
                find.text("Ruddr's cloud can't be reached: try again"),
              ).evaluate().length,
              inSignIn(
                find.text(
                  'Your browser opens on ruddr.sh, where an email code signs you in.',
                ),
              ).evaluate().length,
            ),
            (1, 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Ruddr signed out, its Sign in refused once, "Ruddr\'s cloud can\'t be reached: try again", '
    'when Sign in is clicked again, the server slow to answer, '
    'then how your browser signs you in stands again in place of the words.',
    (tester) async {
      final backend = HeldSignIn(
        chats: [ChatState.search],
        account: const SignedOut(),
      )..signInRefusal = "Ruddr's cloud can't be reached: try again";
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await settle(tester);
      await clickAndSettle(tester, inSignIn(find.text('Sign in')));
      backend
        ..signInRefusal = null
        ..held = Completer();

      await clickAndSettle(tester, inSignIn(find.text('Sign in')));

      expect(
        (
          inSignIn(
            find.text(
              'Your browser opens on ruddr.sh, where an email code signs you in.',
            ),
          ).evaluate().length,
          inSignIn(
            find.text("Ruddr's cloud can't be reached: try again"),
          ).evaluate().length,
        ),
        (1, 0),
      );
    },
  );

  group('Given Ruddr signed out at 14:30, Search its chat, and Sign in clicked,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
        clock: halfPastTwo(),
      ),
    );

    Future<void> signInClicked(WidgetTester tester) async {
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        clock: halfPastTwo(),
        overrides: [OpenedLinks().override],
      );
      await settle(tester);
      await tester.tap(inSignIn(find.text('Sign in')));
      await tester.pump();
      await tester.pump(motionLimit);
    }

    testWidgets(
      'when nothing more happens, '
      'then the window waits: "Finish in your browser", the link with Copy link, and "The link works until 14:45".',
      (tester) async {
        await signInClicked(tester);

        expect(
          [
            for (final words in [
              'Finish in your browser',
              "Ruddr goes on by itself once you're in.",
              link,
              'Copy link',
              'The link works until 14:45',
            ])
              inSignIn(find.text(words)).evaluate().length,
          ],
          [1, 1, 1, 1, 1],
        );
      },
    );

    testWidgets(
      'when nothing more happens, '
      "then the wait has faded in over motion's short time in the sign-in's place, a step at each frame.",
      (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: halfPastTwo(),
          overrides: [OpenedLinks().override],
        );
        await settle(tester);
        final waits = inSignIn(find.text('Finish in your browser'));
        double shown() =>
            waits.evaluate().isEmpty ? 0 : opacityOver(tester, waits);

        await tester.tap(inSignIn(find.text('Sign in')));
        await deliver(tester);
        final fades = [shown(), ...await eachFrame(tester, motionLimit, shown)];

        expect(fades, stepsEachFrameTo(1));
      },
    );

    testWidgets('when Copy link is clicked, '
        'then the clipboard holds the link.', (tester) async {
      await signInClicked(tester);
      final copied = clipboardOf(tester);

      await tester.tap(inSignIn(find.text('Copy link')));
      await tester.pump();

      expect(copied, [link]);
    });

    testWidgets(
      'when Cancel is clicked, '
      'then the server is asked to cancel it, and the sign-in comes back with Sign in.',
      (tester) async {
        await signInClicked(tester);

        await clickAndSettle(tester, inSignIn(find.text('Cancel')));

        expect(backend.accountCalls, ['signIn', 'cancelSignIn']);
        expect(inSignIn(find.text('Sign in to go on')), findsOneWidget);
      },
    );

    testWidgets(
      'when Cancel is pressed, your browser finishes it, the server reading it signed in, '
      'and the press is let go as the sign-in fades out, '
      'then the server is asked to sign in and nothing more.',
      (tester) async {
        await signInClicked(tester);

        final press = await tester.startGesture(
          tester.getCenter(inSignIn(find.text('Cancel'))),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        backend.account = const SignedIn(plan: 'anywhere');
        await deliver(tester);
        await tester.pump(midMotion);
        await press.up();
        await settle(tester);

        expect(backend.accountCalls, ['signIn']);
      },
    );

    testWidgets(
      'when its link ends unfinished, the server reading it signed out, '
      'then the sign-in comes back with Sign in.',
      (tester) async {
        await signInClicked(tester);

        backend.account = const SignedOut();
        await settle(tester);

        expect(
          (
            inSignIn(find.text('Sign in to go on')).evaluate().length,
            inSignIn(find.text('Finish in your browser')).evaluate().length,
          ),
          (1, 0),
        );
      },
    );

    testWidgets(
      'when your browser finishes it, the server reading it signed in, '
      "then the window holds Search's row and no sign-in.",
      (tester) async {
        await signInClicked(tester);

        backend.account = const SignedIn(plan: 'anywhere');
        await settle(tester);

        expect(
          (
            rowOf(ChatState.search.id).evaluate().length,
            signInView.evaluate().length,
          ),
          (1, 0),
        );
      },
    );
  });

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
        'when the server reads it signed out, as its credential was refused, '
        'then the window holds the sign-in, and no chat.',
        (tester) async {
          await leaveReleaseNotes(tester);

          backend.account = const SignedOut();
          await settle(tester);

          expect(
            (
              signInView.evaluate().length,
              rowOf(releaseNotes.id).evaluate().length,
              composerField.evaluate().length,
            ),
            (1, 0, 0),
          );
        },
      );

      testWidgets(
        'when the server reads it signed out, then signed in again, '
        'then Release notes shows as you left it: "Reply 8:" where it stood, its box holding "Half a thought".',
        (tester) async {
          final stood = await leaveReleaseNotes(tester);

          backend.account = const SignedOut();
          await settle(tester);
          backend.account = const SignedIn(plan: 'anywhere');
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
        'when the server reads it signed out, '
        "then the sign-in fades in over motion's medium time as the chat fades out, each a step at each frame.",
        (tester) async {
          await leaveReleaseNotes(tester);
          double shownOf(Finder finder) =>
              finder.evaluate().isEmpty ? 0 : opacityOver(tester, finder);
          (double, double) shown() =>
              (shownOf(signInView), shownOf(composerField));

          backend.account = const SignedOut();
          await deliver(tester);
          final frames = [
            shown(),
            ...await eachFrame(tester, motionLimit, shown),
          ];

          expect([
            for (final (signIn, _) in frames) signIn,
          ], stepsEachFrameTo(1));
          expect([for (final (_, chat) in frames) chat], stepsEachFrameTo(0));
        },
      );

      testWidgets(
        'when the server reads it signed out, and Ctrl+Enter is pressed as the chat fades out, '
        'then Release notes is sent nothing.',
        (tester) async {
          await leaveReleaseNotes(tester);

          backend.account = const SignedOut();
          await deliver(tester);
          await tester.pump(midMotion);
          await ctrlEnter(tester);
          await tester.pump();

          expect(backend.sent, isEmpty);
        },
      );

      testWidgets('when Send is pressed, the server reads it signed out, '
          'and the press is let go as the chat fades out, '
          'then Release notes is sent nothing.', (tester) async {
        await leaveReleaseNotes(tester);

        final press = await tester.startGesture(
          tester.getCenter(find.bySemanticsLabel('Send')),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        backend.account = const SignedOut();
        await deliver(tester);
        await tester.pump(midMotion);
        await press.up();
        await tester.pump();

        expect(backend.sent, isEmpty);
      });
    },
  );

  group("Given Ruddr signed in, Design pages' page open in its panel,", () {
    late FakeBackend backend;

    setUp(() => backend = withAllDoors());

    testWidgets(
      'when the server reads it signed out, Ctrl+Shift+N is pressed as the window fades out, '
      'and the server reads it signed in again, '
      'then no note dialog shows.',
      (tester) async {
        await openDesignPages(tester, backend);
        await openPageIn(tester);

        backend.account = const SignedOut();
        await deliver(tester);
        await tester.pump(midMotion);
        await pressNewNote(tester);
        backend.account = const SignedIn(plan: 'anywhere');
        await settle(tester);

        expect(noteDialog, findsNothing);
      },
    );

    testWidgets(
      'when the server reads it signed out, the page hands on Ctrl+Shift+N as the window fades out, '
      'and the server reads it signed in again, '
      'then no note dialog shows.',
      (tester) async {
        final web = await openDesignPages(tester, backend);
        await openPageIn(tester);

        backend.account = const SignedOut();
        await deliver(tester);
        await tester.pump(midMotion);
        web.shown.tell(const PageKey(SiteKey.newNote));
        backend.account = const SignedIn(plan: 'anywhere');
        await settle(tester);

        expect(noteDialog, findsNothing);
      },
    );

    testWidgets(
      'when the server reads it signed out, the page hands on Ctrl+N as the window fades out, '
      'and the server reads it signed in again, '
      'then no new chat opens.',
      (tester) async {
        final web = await openDesignPages(tester, backend);
        await openPageIn(tester);

        backend.account = const SignedOut();
        await deliver(tester);
        await tester.pump(midMotion);
        web.shown.tell(const PageKey(SiteKey.newChat));
        backend.account = const SignedIn(plan: 'anywhere');
        await settle(tester);

        expect(inChatArea('New chat'), findsNothing);
      },
    );
  });

  testWidgets(
    "Given Ruddr signed in, Design pages' page open in its panel, its view holding the platform's keyboard, "
    'when the server reads it signed out, '
    "then the window asks the platform for the keyboard's focus back.",
    (tester) async {
      final backend = withAllDoors();
      await openDesignPages(tester, backend);
      await openPageIn(tester);
      tellWindowFocus(tester, focused: true);
      tellWindowFocus(tester, focused: false);
      await tester.pump();
      tester.binding.platformDispatcher.resetFocusedViewTestValues();

      backend.account = const SignedOut();
      await deliver(tester);
      await settle(tester);

      expect(
        [
          for (final asked in tester.binding.platformDispatcher.testFocusEvents)
            (asked.viewId, asked.state),
        ],
        [(tester.view.viewId, ViewFocusState.focused)],
      );
    },
  );

  group(
    "Given Ruddr signed in, Design pages' Markdown page at v1 open given the window, in Edit,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = MarkdownPage.backend();
        web = FakePageWeb();
      });

      testWidgets(
        "when the server reads it signed out, the page hands on a click of its list's first item as the window fades out, "
        'and the server reads it signed in again, '
        'then no block of it opens.',
        (tester) async {
          await openInEdit(tester, backend, web);

          backend.account = const SignedOut();
          await deliver(tester);
          await tester.pump(midMotion);
          web.shown.clickBlock(5, 5, item: true);
          backend.account = const SignedIn(plan: 'anywhere');
          await settle(tester);

          expect(web.shown.opened, isEmpty);
        },
      );

      testWidgets(
        "when its list's first item is changed, the server reads it signed out, the page hands on Ctrl+S as the window fades out, "
        'and the server reads it signed in again, '
        'then the server is sent no save.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);

          backend.account = const SignedOut();
          await deliver(tester);
          await tester.pump(midMotion);
          web.shown.pressSave();
          backend.account = const SignedIn(plan: 'anywhere');
          await settle(tester);

          expect(backend.markdownSaves, isEmpty);
        },
      );
    },
  );

  group("Given Ruddr signed in, drift's page live in Design pages' panel,", () {
    late FakeBackend backend;

    setUp(() => backend = withSaid());

    testWidgets(
      'when the server reads it signed out, the page hands on Ctrl+W as the window fades out, '
      'and the server reads it signed in again, '
      "then drift's page is still open.",
      (tester) async {
        final web = await openPages(tester, [drift], backend: backend);

        backend.account = const SignedOut();
        await deliver(tester);
        await tester.pump(midMotion);
        web.shownSite.press(SiteKey.close);
        backend.account = const SignedIn(plan: 'anywhere');
        await settle(tester);

        expect(livePagesOf(tester), [drift]);
      },
    );

    testWidgets(
      'when the server reads it signed out, the page asks to open its transactions page behind as the window fades out, '
      'and the server reads it signed in again, '
      "then drift's page is still the only one open.",
      (tester) async {
        final web = await openPages(tester, [drift], backend: backend);

        backend.account = const SignedOut();
        await deliver(tester);
        await tester.pump(midMotion);
        web.shownSite.asks(SiteLink(transactions, LinkWay.behind));
        backend.account = const SignedIn(plan: 'anywhere');
        await settle(tester);

        expect(livePagesOf(tester), [drift]);
      },
    );
  });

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
      'when Sign out is clicked in the R\'s menu, '
      'then the server is asked to read the plan as the R opens, then to sign out, and the window holds the sign-in.',
      (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await settle(tester);

        await clickAndSettle(tester, theR);
        await clickAndSettle(tester, inAccountMenu(find.text('Sign out')));

        expect(backend.accountCalls, ['readPlan', 'signOut']);
        expect(signInView, findsOneWidget);
      },
    );

    testWidgets(
      'when Sign out is clicked in the R\'s menu, and Ruddr signed in again, '
      "then both chats' rows are there.",
      (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await settle(tester);

        await clickAndSettle(tester, theR);
        await clickAndSettle(tester, inAccountMenu(find.text('Sign out')));
        backend.account = const SignedIn(plan: 'anywhere');
        await settle(tester);

        expect(
          (
            rowOf(ChatState.search.id).evaluate().length,
            rowOf(payments.id).evaluate().length,
          ),
          (1, 1),
        );
      },
    );
  });

  testWidgets(
    'Given Ruddr signed in on "team", a plan the app doesn\'t know, '
    'when the R is clicked, '
    'then its head reads "team", as the pass words it (the coordinator on A285, 1).',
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

  testWidgets('Given Ruddr signed in, holding no pass yet, '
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
    "when the window opens, "
    "then it shows as it does signed in: Search's row and Pause all, and no sign-in (the coordinator on A285, 3).",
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
          signInView.evaluate().length,
        ),
        (1, 1, 0),
      );
    },
  );

  testWidgets(
    'Given a server telling a stage the app does not know, Search its chat, '
    "when the window opens, "
    "then it shows as it does signed in: Search's row and Pause all, and no sign-in (the coordinator on A285, 3).",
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
          signInView.evaluate().length,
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
        'when Sign in is clicked twice before it answers, and it answers, '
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

          await tester.tap(inSignIn(find.text('Sign in')));
          await tester.pump();
          await tester.tap(inSignIn(find.text('Sign in')));
          await tester.pump();
          answer.complete();
          await settle(tester);

          expect(links.opened, [
            (Uri.parse(link), LaunchMode.externalApplication),
          ]);
        },
      );

      testWidgets(
        "when Sign in is clicked, the window narrowed to a phone's before it answers, and it answers, "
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

          await tester.tap(inSignIn(find.text('Sign in')));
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

  testWidgets("Given Ruddr signed out, Windows' figures stopped, "
      'when the window opens, '
      'then the bar under the sign-in offers no Start again.', (tester) async {
    final backend = FakeBackend(
      account: const SignedOut(),
      machine: MachineDrawn.stopped,
    );

    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await settle(tester);

    expect(onBar(iconNamed('Start again')), findsNothing);
  });

  testWidgets(
    "Given Ruddr signed in, Search its chat, the system's motion reduced once the window shows, "
    'when the server reads it signed out, '
    'then the sign-in holds the window from the next frame, no chat left and nothing moving.',
    (tester) async {
      final backend = FakeBackend(chats: [ChatState.search]);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await settle(tester);
      setReducedMotion(tester);
      await settle(tester);

      backend.account = const SignedOut();
      await deliver(tester);

      expect(
        (
          signInView.evaluate().length,
          rowOf(ChatState.search.id).evaluate().length,
          moving(tester),
        ),
        (1, 0, false),
      );
    },
  );

  testWidgets('Given Ruddr signed out once Search was read on the desktop, '
      'when another chat calls, '
      'then no call shows over the sign-in.', (tester) async {
    final backend = callsBackend();
    await readSearchOnDesktop(tester, backend);
    backend.account = const SignedOut();
    await settle(tester);

    await callIn(tester, backend, CallsPage.screenCheck);
    await settle(tester);

    expect(toastOpen, findsNothing);
  });

  testWidgets("Given Search's screenshot open at its full size, "
      'when the server reads Ruddr signed out, '
      'then the screenshot goes with the chat, and Sign in takes a click.', (
    tester,
  ) async {
    final screen = searchScreen();
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThreadWithShot},
      images: {(ChatState.search.id, ChatState.searchShotId): screen},
    );
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await showChat(tester, ChatState.search.id);
    await openWhole(tester, screen);

    backend.account = const SignedOut();
    await settle(tester);

    expect(
      (
        find.byType(WholeImage).evaluate().length,
        inSignIn(find.text('Sign in')).hitTestable().evaluate().length,
      ),
      (0, 1),
    );
  });
}

/// How strong what [finder] finds is drawn, of the fades over it.
double opacityOver(WidgetTester tester, Finder finder) => tester
    .widgetList<FadeTransition>(
      find.ancestor(of: finder, matching: find.byType(FadeTransition)),
    )
    .fold(1.0, (strong, fade) => strong * fade.opacity.value);
