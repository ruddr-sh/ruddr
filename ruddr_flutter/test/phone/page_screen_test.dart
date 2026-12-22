import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/call_toast_test.dart' show callIn, toastOpen;
import '../shell/page_margin_test.dart'
    show endsBeside, onScreen, twoNotesBackend, webWith;
import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_pane_test.dart' show pageWords, sendNote, threadOn;
import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' show onDecision, openOverChat;
import '../support/keys.dart' show findTip;
import '../support/semantics.dart';

// A page on the phone, full screen (design page 9 v3, *Phone*; L56): from
// its card in the chat, one of its questions, or the chat's Pages in its
// app bar (navigation.md, The phone); its threads in a sheet over its lower
// half, a long press noting.

/// Where n4's element and n1's are in the page's window on the phone: the
/// page's first rule and its third, at the phone's width.
const n4OnPhone = Rect.fromLTWH(24, 30, 300, 22);
const n1OnPhone = Rect.fromLTWH(24, 82, 340, 22);

/// n4's thread, and n1's.
Finder get n4Thread => threadOn(PagesPage.n4.text!);
Finder get n1Thread => threadOn(PagesPage.ruleText);

/// The light line from the sheet's thread, as it paints now: where it
/// starts, at its lowest, and where it ends, in the window, under the
/// phone's zoom too; null while it paints none.
({Offset start, Offset end})? risingLineOf(WidgetTester tester) {
  final line = find.byType(PageThreadLine);
  Rect? bounds;
  Offset? end;
  final painted = paints
    ..something((method, arguments) {
      if (method != #drawPath) return false;
      bounds = (arguments[0] as Path).getBounds();
      return true;
    })
    ..something((method, arguments) {
      if (method != #drawCircle) return false;
      end = arguments[0] as Offset;
      return true;
    });
  if (!(painted as Matcher).matches(line, {})) return null;
  final box = tester.renderObject<RenderBox>(line);
  return (
    start: box.localToGlobal(bounds!.bottomRight),
    end: box.localToGlobal(end!),
  );
}

/// The points the light line from the sheet's thread paints through now,
/// a point apart, in the window; none while it paints none.
List<Offset> risingLinePointsOf(WidgetTester tester) {
  final line = find.byType(PageThreadLine);
  Path? path;
  final painted = paints
    ..something((method, arguments) {
      if (method != #drawPath) return false;
      path = arguments[0] as Path;
      return true;
    });
  if (!(painted as Matcher).matches(line, {})) return const [];
  final box = tester.renderObject<RenderBox>(line);
  return [
    for (final metric in path!.computeMetrics())
      for (var along = 0.0; along <= metric.length; along++)
        box.localToGlobal(metric.getTangentForOffset(along)!.position),
  ];
}

/// The sheet's › in a thread, to the thread after.
Finder get threadAfter => inPage(findTip('The thread after'));

/// Ends on [element]'s foot, under it and within its width.
Matcher endsOnFootOf(Rect element) => predicate<Offset>(
  (end) =>
      end.dx >= element.left &&
      end.dx <= element.right &&
      end.dy > element.bottom &&
      end.dy < element.bottom + 20,
  'ends under $element, within its width',
);

/// The page's ←, in its app bar.
Finder get pageBack => inPage(find.bySemanticsLabel('Back'));

/// The ← of the chat's pages, in their app bar.
Finder get listBack => find.descendant(
  of: find.byType(PagesScreen),
  matching: find.bySemanticsLabel('Back'),
);

/// The decisions page's row in the chat's pages.
Finder get decisionsPageRow => find.descendant(
  of: pagesList,
  matching: find.textContaining(
    RegExp('^Decisions page · '),
    findRichText: true,
  ),
);

/// The page telling the window a long press noted its first rule, at the
/// card's state, the rule 30 points down the page's window.
PageNoteClick firstRulePressed(Size viewport) => PageNoteClick(
  path: PagesPage.n4.path!,
  tag: 'li',
  text: PagesPage.n4.text!,
  rect: n4OnPhone,
  viewport: viewport,
  address: '#d-card',
  name: 'From the card',
);

/// Opens Design pages on the phone, on [backend], and taps the page's
/// card's Open page, which opens the page at P9, the question waiting on
/// you there, whole in the sheet (A67c, A78), and waits out what that
/// moves.
Future<void> openAtQuestion(
  WidgetTester tester,
  FakePageWeb web, {
  required FakeBackend backend,
}) async {
  await startPhoneWithPage(tester, backend, web);
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
}

/// Opens Design pages on the phone, on [backend] or with your two notes,
/// and taps the page's card's Open page, which opens the page at P9 whole
/// in the sheet, and then its ‹ Threads, which takes the sheet to the
/// page's threads, and waits out what that moves.
Future<void> openFromCard(
  WidgetTester tester,
  FakePageWeb web, {
  FakeBackend? backend,
}) async {
  await openAtQuestion(tester, web, backend: backend ?? twoNotesBackend());
  await backToTheList(tester);
}

/// Taps the chat's Pages under its app bar, and waits out what that moves.
Future<void> listPagesFromAppBar(WidgetTester tester) async {
  await tester.tap(pagesButton);
  await letPageSettle(tester);
}

/// Taps Back, as the page's ← does, and waits out what that moves.
Future<void> goBack(WidgetTester tester, Finder back) async {
  await tester.tap(back);
  await letPageSettle(tester);
}

/// Presses Android's Back, which goes up one level as Escape does (L115),
/// and waits out what that moves.
Future<void> pressAndroidBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group("Given Design pages open on the phone, the decisions page's card "
      'in it,', () {
    late FakePageWeb web;

    setUp(() => web = webWith(n4: n4OnPhone, n1: n1OnPhone));

    Future<void> show(WidgetTester tester) async {
      await startPhoneWithPage(tester, twoNotesBackend(), web);
      await showChat(tester, PagesPage.chat.id);
    }

    testWidgets("when its card's Open page is tapped, "
        'then the page takes the whole screen.', (tester) async {
      await show(tester);

      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);

      expect(tester.getRect(find.byType(PagePane)), Offset.zero & phoneDrawing);
    });

    testWidgets("when its card's Open page is tapped, "
        "then the page's bar names it over its version alone, and no chat.", (
      tester,
    ) async {
      await show(tester);

      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);

      expect(
        find.descendant(
          of: inPage(find.byType(PhoneAppBar)),
          matching: find.text('Decisions page'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: inPage(find.byType(PhoneAppBar)),
          matching: find.text('v1'),
        ),
        findsOneWidget,
      );
    });

    testWidgets("when its card's Open page is tapped, "
        "then the page is laid out at the screen's own width.", (tester) async {
      await show(tester);

      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);

      expect(web.shown.sizes.last.width, phoneDrawing.width);
    });

    testWidgets("when its card's Open page is tapped, "
        "then the sheet comes up on P9, whole under its head, 1 of 1.", (
      tester,
    ) async {
      await show(tester);

      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);

      expect(
        find.descendant(of: theSheet, matching: find.text('1 of 1')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: theSheet,
          matching: find.text(PagesPage.p9Question, findRichText: true),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      "when its card's Open page is tapped, "
      "then the page rings P9's element, the question waiting on you there.",
      (tester) async {
        await show(tester);

        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);

        expect(web.shown.layers.last.ring, (
          path: PagesPage.p9.pageOn,
          text: '',
        ));
      },
    );

    testWidgets(
      "when its card's Open page is tapped, "
      "then the sheet stands over the page's lower half, the page in sight above it.",
      (tester) async {
        await show(tester);

        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);

        final page = tester.getRect(thePage);
        final sheet = tester.getRect(theSheet);
        expect(sheet.bottom, page.bottom);
        expect(sheet.top, greaterThanOrEqualTo(page.center.dy));
      },
    );

    testWidgets(
      "when its card's Open page is tapped and then ←, "
      "then ← takes the page up to the chat's pages at once, P9 in the sheet going with it, with no page over them.",
      (tester) async {
        await show(tester);
        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);

        await goBack(tester, pageBack);

        expect(find.byType(PagePane), findsNothing);
        expect(pagesList, findsOneWidget);
      },
    );

    testWidgets(
      "when its card's Open page is tapped and Android's Back pressed three times, "
      "then Back takes P9 back to the sheet's threads, the threads back to the page and the page up to the chat's pages, with no page over them.",
      (tester) async {
        await show(tester);
        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);

        await pressAndroidBack(tester);
        await pressAndroidBack(tester);
        await pressAndroidBack(tester);

        expect(find.byType(PagePane), findsNothing);
        expect(pagesList, findsOneWidget);
      },
    );

    testWidgets(
      "when its card's Open page is tapped, ← and then the chat's pages' ←, "
      'then the chat shows again, with no page or list over it.',
      (tester) async {
        await show(tester);
        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);
        await goBack(tester, pageBack);

        await goBack(tester, listBack);

        expect(pagesList, findsNothing);
        expect(find.text('Open page'), findsOneWidget);
      },
    );

    testWidgets(
      "when its Pages under the app bar is tapped, "
      "then the chat's pages list over it, the decisions page under Waiting on you, its question waiting.",
      (tester) async {
        await show(tester);

        await listPagesFromAppBar(tester);

        expect(pagesListed(tester).take(3), [
          'WAITING ON YOU',
          '1',
          'Decisions page · v1 · 1 question',
        ]);
      },
    );

    testWidgets(
      "when its Pages under the app bar is tapped and the decisions page is picked, "
      'then the page takes the whole screen.',
      (tester) async {
        await show(tester);
        await listPagesFromAppBar(tester);

        await tester.tap(decisionsPageRow);
        await letPageSettle(tester);

        expect(
          tester.getRect(find.byType(PagePane)),
          Offset.zero & phoneDrawing,
        );
      },
    );

    testWidgets(
      "when its Pages under the app bar is tapped, the decisions page picked, and ← tapped, "
      "then the chat's pages show again.",
      (tester) async {
        await show(tester);
        await listPagesFromAppBar(tester);
        await tester.tap(decisionsPageRow);
        await letPageSettle(tester);

        await goBack(tester, pageBack);

        expect(find.byType(PagePane), findsNothing);
        expect(pagesList, findsOneWidget);
      },
    );
  });

  testWidgets(
    "Given Design pages' pages listed on the phone from its app bar, "
    "when the decisions page's row is tapped and then Android's Back twice, "
    "then the stack holds the page over Design pages' Pages, then its Pages, then the chat, one Pages at each step.",
    (tester) async {
      await startPhoneWithPage(
        tester,
        twoNotesBackend(),
        webWith(n4: n4OnPhone, n1: n1OnPhone),
      );
      await showChat(tester, PagesPage.chat.id);
      await listPagesFromAppBar(tester);

      await tester.tap(decisionsPageRow);
      await letPageSettle(tester);
      final opened = phoneStack(tester);
      await pressAndroidBack(tester);
      final once = phoneStack(tester);
      await pressAndroidBack(tester);
      final twice = phoneStack(tester);

      expect(
        [opened, once, twice],
        [
          ['Home', 'ChatScreen', 'PagesScreen', 'PageScreen'],
          ['Home', 'ChatScreen', 'PagesScreen'],
          ['Home', 'ChatScreen'],
        ],
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, your note on the decisions page the one line of the run under the page's card, "
    "when your note's words in its line are tapped, "
    'then the page takes the whole screen.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.page.copyWith(seenVersion: 1),
        view: PagesPage.v1,
        lines: [
          PageLine(
            id: 'page:1:n1:0',
            at: PagesPage.note.at,
            page: PagesPage.id,
            entry: PagesPage.note,
          ),
        ],
      );
      await startPhoneWithPage(
        tester,
        backend,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
      );
      await showChat(tester, PagesPage.chat.id);

      await tester.tapOnText(
        find.textRange.ofSubstring(
          "Can't this integration be too hard",
          descendentOf: find.byWidgetPredicate(
            (widget) =>
                widget is PageLineView && widget.line.id == 'page:1:n1:0',
          ),
        ),
      );
      await letPageSettle(tester);

      expect(tester.getRect(find.byType(PagePane)), Offset.zero & phoneDrawing);
    },
  );

  group(
    'Given P9, a question on the decisions page, waiting on you, Home showing on the phone,',
    () {
      late FakePageWeb web;

      setUp(() => web = webWith(n4: n4OnPhone, n1: n1OnPhone));

      // P9 opened over Design pages' chat, as its call does.
      Future<void> callOpensP9(WidgetTester tester) async {
        await startPhoneWithPage(tester, twoNotesBackend(), web);
        openOverChat(tester, PagesPage.p9.id, PagesPage.chat.id);
        await letPageSettle(tester);
      }

      testWidgets('when its call opens it, '
          'then the page takes the whole screen.', (tester) async {
        await callOpensP9(tester);

        expect(
          tester.getRect(find.byType(PagePane)),
          Offset.zero & phoneDrawing,
        );
      });

      testWidgets('when its call opens it, '
          "then the page rings P9's element.", (tester) async {
        await callOpensP9(tester);

        expect(web.shown.layers.last.ring, (
          path: PagesPage.p9.pageOn,
          text: '',
        ));
      });

      testWidgets("when its call opens it and then Android's Back, "
          "then the sheet shows the page's threads, its questions first.", (
        tester,
      ) async {
        await callOpensP9(tester);

        await pressAndroidBack(tester);

        final texts = [
          for (final text in tester.widgetList<Text>(
            find.descendant(of: theSheet, matching: find.byType(Text)),
          ))
            // Under its title row, whose words are rich (L128).
            ?text.data,
        ];
        expect(texts.first, 'QUESTIONS');
        expect(texts.indexOf('THREADS'), greaterThan(0));
      });

      testWidgets(
        'when its call opens it, '
        "then the page goes to P9's element, at its state, above the sheet.",
        (tester) async {
          await callOpensP9(tester);

          final went = web.shown.wentTo.last;
          expect(
            (went.address, went.path),
            (PagesPage.p9.pageAt, PagesPage.p9.pageOn),
          );
          expect(
            went.covered * tester.getSize(thePage).height,
            greaterThanOrEqualTo(tester.getSize(theSheet).height),
          );
        },
      );

      testWidgets('when its call opens it, '
          'then the sheet comes up on P9, whole under its head.', (
        tester,
      ) async {
        await callOpensP9(tester);

        expect(
          find.descendant(of: theSheet, matching: find.text('1 of 1')),
          findsOneWidget,
        );
        expect(onDecision(find.text(PagesPage.p9Question)), findsNothing);
      });

      testWidgets(
        "when its call opens it, ‹ Threads, and then P9's row in the sheet, "
        'then P9 shows whole in the sheet again, on no screen of its own.',
        (tester) async {
          await callOpensP9(tester);
          await backToTheList(tester);

          await tester.tap(
            find.descendant(
              of: theSheet,
              matching: find.textContaining('P9 · '),
            ),
          );
          await letPageSettle(tester);

          expect(
            find.descendant(of: theSheet, matching: find.text('1 of 1')),
            findsOneWidget,
          );
          expect(onDecision(find.text(PagesPage.p9Question)), findsNothing);
        },
      );

      testWidgets(
        'when its call opens it and then ←, '
        "then ← takes the page up to Design pages' pages at once, the page having stood over them in its chat's own panel, as on the desktop.",
        (tester) async {
          await callOpensP9(tester);

          await goBack(tester, pageBack);

          expect(find.byType(PagePane), findsNothing);
          expect(
            tester.widget<PagesScreen>(find.byType(PagesScreen)).chat,
            PagesPage.chat.id,
          );
        },
      );

      testWidgets("when its call opens it, ← and then the chat's pages' ←, "
          'then Design pages shows, under where its pages stood.', (
        tester,
      ) async {
        await callOpensP9(tester);
        await goBack(tester, pageBack);

        await goBack(tester, listBack);

        expect(pagesList, findsNothing);
        expect(find.text('Open page'), findsOneWidget);
      });
    },
  );

  group(
    "Given the decisions page full screen over Design pages on the phone, and Retry fix's Allow? in a toast over it,",
    () {
      late FakeBackend backend;

      setUp(() => backend = twoNotesBackend());

      Future<void> pageThenCall(WidgetTester tester) async {
        await startPhoneWithPage(
          tester,
          backend,
          webWith(n4: n4OnPhone, n1: n1OnPhone),
        );
        await showChat(tester, PagesPage.chat.id);
        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);
        await callIn(tester, backend, CallsPage.retryPush);
      }

      testWidgets('when its Open is tapped, '
          "then Retry fix's chat shows, with no page over it.", (tester) async {
        await pageThenCall(tester);

        await tester.tap(toastOpen);
        await letPageSettle(tester);

        expect(find.byType(PagePane), findsNothing);
        expect(
          find.descendant(
            of: find.byType(PhoneAppBar),
            matching: find.text(ChatState.retryFix.name),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its Open is tapped and Design pages opens again, '
        'then the decisions page stands full screen over it again, as it was left.',
        (tester) async {
          await pageThenCall(tester);

          await tester.tap(toastOpen);
          await letPageSettle(tester);
          await showChat(tester, PagesPage.chat.id);
          await letPageSettle(tester);

          expect(
            tester.getRect(find.byType(PagePane)),
            Offset.zero & phoneDrawing,
          );
        },
      );
    },
  );

  testWidgets(
    "Given the decisions page full screen over Design pages on the phone, and P8's call in a notification, "
    "when the notification is tapped and then Android's Back, "
    "then Design pages' chat shows in P8's place, with no page or decisions over it.",
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      await startPhoneWithPage(
        tester,
        twoNotesBackend(),
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      push.tap(
        CallItem(
          CallType.decision,
          PagesPage.chat.id,
          decision: DecisionsPage.p8.id,
        ),
      );
      await letPageSettle(tester);

      await tester.binding.handlePopRoute();
      await letPageSettle(tester);

      expect(
        tester.widget<ChatScreen>(find.byType(ChatScreen)).chat.id,
        PagesPage.chat.id,
      );
      expect(find.byType(DecisionsScreen), findsNothing);
      expect(find.byType(PagePane), findsNothing);
    },
  );

  group(
    "Given the decisions page full screen on the phone from its card, its threads up in the sheet, P9 and your two open notes on it, n1 first in page order, n4's element 30 points down the page's window and n1's 82,",
    () {
      late FakePageWeb web;

      setUp(() => web = webWith(n4: n4OnPhone, n1: n1OnPhone));

      testWidgets("when n4's row is picked, "
          "then n4's thread shows in the sheet, the second of the two open.", (
        tester,
      ) async {
        await openFromCard(tester, web);

        await tester.tap(n4Row);
        await letPageSettle(tester);

        expect(
          find.descendant(of: theSheet, matching: n4Thread),
          findsOneWidget,
        );
        expect(
          find.descendant(of: theSheet, matching: find.text('2 of 2')),
          findsOneWidget,
        );
      });

      testWidgets("when n4's row is picked, "
          "then the page rings n4's element.", (tester) async {
        await openFromCard(tester, web);

        await tester.tap(n4Row);
        await letPageSettle(tester);

        expect(web.shown.layers.last.ring, (
          path: PagesPage.n4.path,
          text: PagesPage.n4.text,
        ));
      });

      testWidgets(
        "when n4's row is picked, "
        "then the light line rises from n4's thread in the sheet to its element, beside the ring.",
        (tester) async {
          await openFromCard(tester, web);

          await tester.tap(n4Row);
          await letPageSettle(tester);

          final line = risingLineOf(tester);
          expect(tester.getRect(theSheet).contains(line!.start), isTrue);
          expect(line.end, endsBeside(onScreen(tester, n4OnPhone)));
        },
      );

      testWidgets("when n4's row is picked, "
          "then the light line and the thread's › don't meet.", (tester) async {
        await openFromCard(tester, web);

        await tester.tap(n4Row);
        await letPageSettle(tester);

        final points = risingLinePointsOf(tester);
        final after = tester.getRect(threadAfter);
        expect(
          (
            painted: points.isNotEmpty,
            meeting: points.where(after.contains).length,
          ),
          (painted: true, meeting: 0),
        );
      });

      testWidgets("when n4's row is picked and then ‹ Threads, "
          'then the sheet shows the list again.', (tester) async {
        await openFromCard(tester, web);
        await tester.tap(n4Row);
        await letPageSettle(tester);

        await tester.tap(inPage(find.bySemanticsLabel('Back to the threads')));
        await letPageSettle(tester);

        expect(n4Thread, findsNothing);
        expect(
          find.descendant(of: theSheet, matching: find.text('THREADS')),
          findsOneWidget,
        );
      });

      testWidgets("when n4's row is picked and then ‹, "
          "then n1's thread shows, the first of the two.", (tester) async {
        await openFromCard(tester, web);
        await tester.tap(n4Row);
        await letPageSettle(tester);

        await tester.tap(inPage(findTip('The thread before')));
        await letPageSettle(tester);

        expect(
          find.descendant(of: theSheet, matching: n1Thread),
          findsOneWidget,
        );
        expect(
          find.descendant(of: theSheet, matching: find.text('1 of 2')),
          findsOneWidget,
        );
      });

      testWidgets(
        "when n4's row is picked and then ›, "
        "then the page goes to n1's element, at its state, above the sheet.",
        (tester) async {
          await openFromCard(tester, web);
          await tester.tap(n4Row);
          await letPageSettle(tester);

          await tester.tap(inPage(findTip('The thread after')));
          await letPageSettle(tester);

          final went = web.shown.wentTo.last;
          expect(
            (went.address, went.path, went.text),
            (PagesPage.note.address, PagesPage.rulePath, PagesPage.ruleText),
          );
          expect(
            went.covered * tester.getSize(thePage).height,
            greaterThanOrEqualTo(tester.getSize(theSheet).height),
          );
        },
      );

      testWidgets("when Android's Back is pressed, "
          'then the sheet goes, the page still there.', (tester) async {
        await openFromCard(tester, web);

        await pressAndroidBack(tester);

        expect(theSheet, findsNothing);
        expect(find.byType(PagePane), findsOneWidget);
      });

      testWidgets(
        "when n4's row is picked and then ←, "
        "then the page goes up to the chat's pages, n4's thread going with it.",
        (tester) async {
          await openFromCard(tester, web);
          await tester.tap(n4Row);
          await letPageSettle(tester);

          await goBack(tester, pageBack);

          expect(find.byType(PagePane), findsNothing);
          expect(pagesList, findsOneWidget);
        },
      );

      testWidgets("when n4's row is picked and then Android's Back, "
          'then the sheet shows the list again, as ‹ Threads does.', (
        tester,
      ) async {
        await openFromCard(tester, web);
        await tester.tap(n4Row);
        await letPageSettle(tester);

        await pressAndroidBack(tester);

        expect(n4Thread, findsNothing);
        expect(
          find.descendant(of: theSheet, matching: find.text('THREADS')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given the decisions page full screen on the phone from its card, its threads up in the sheet, and your two open notes on it, n4's element 30 points down the page's window and nearly as wide as it, its ring reaching the line's side,",
    () {
      const wide = Rect.fromLTWH(24, 30, 364, 22);
      late FakePageWeb web;

      setUp(() => web = webWith(n4: wide, n1: n1OnPhone));

      testWidgets(
        "when n4's row is picked, "
        "then the light line rises from n4's thread in the sheet to the ring's foot, within its element's width.",
        (tester) async {
          await openFromCard(tester, web);

          await tester.tap(n4Row);
          await letPageSettle(tester);

          final line = risingLineOf(tester);
          expect(tester.getRect(theSheet).contains(line!.start), isTrue);
          expect(line.end, endsOnFootOf(onScreen(tester, wide)));
        },
      );

      testWidgets("when n4's row is picked, "
          "then the light line and the thread's › don't meet.", (tester) async {
        await openFromCard(tester, web);

        await tester.tap(n4Row);
        await letPageSettle(tester);

        final points = risingLinePointsOf(tester);
        final after = tester.getRect(threadAfter);
        expect(
          (
            painted: points.isNotEmpty,
            meeting: points.where(after.contains).length,
          ),
          (painted: true, meeting: 0),
        );
      });
    },
  );

  group(
    "Given the decisions page full screen on the phone from its card, its threads up in the sheet, and your note n4 on the page's last block, its element at the foot of the page's window, under where the sheet stands,",
    () {
      late FakePageWeb web;

      setUp(() => web = webWith(n4: const Rect.fromLTWH(24, 760, 300, 22)));

      testWidgets(
        "when n4's row is picked, "
        "then the page goes to n4's element in the room above the sheet, with room as tall as the sheet under its end (L435).",
        (tester) async {
          await openFromCard(tester, web);

          await tester.tap(n4Row);
          await letPageSettle(tester);

          // What the page's script does with them, the last block above
          // the sheet too: page_lines_script_test.dart.
          final went = web.shown.wentTo.last;
          expect(
            (
              went: (went.path, went.text),
              aboveSheet: went.covered > 0,
              underEnd: web.shown.layers.last.under,
            ),
            (
              went: (PagesPage.n4.path, PagesPage.n4.text),
              aboveSheet: true,
              underEnd: went.covered,
            ),
          );
        },
      );

      testWidgets("when n4's row is picked and then Android's Back twice, "
          'then the page keeps no room under its end, the sheet gone (L435).', (
        tester,
      ) async {
        await openFromCard(tester, web);
        await tester.tap(n4Row);
        await letPageSettle(tester);

        await pressAndroidBack(tester);
        await pressAndroidBack(tester);

        expect(
          (
            sheet: theSheet.evaluate().length,
            under: web.shown.layers.last.under,
          ),
          (sheet: 0, under: 0),
        );
      });
    },
  );

  group(
    'Given the decisions page full screen on the phone from its card, its threads up in the sheet,',
    () {
      late FakePageWeb web;

      setUp(() => web = webWith(n4: n4OnPhone, n1: n1OnPhone));

      Future<void> pressFirstRule(WidgetTester tester) async {
        await openFromCard(tester, web);
        web.shown.tell(firstRulePressed(web.shown.sizes.last));
        await letPageSettle(tester);
      }

      testWidgets("when the page tells a long press noted its first rule, "
          'then the sheet comes up on a new note on the rule, at its state.', (
        tester,
      ) async {
        await pressFirstRule(tester);

        expect(
          find.descendant(
            of: theSheet,
            matching: find.text('On “${PagesPage.n4.text}” · From the card'),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when the page tells a long press noted its first rule, "
          'then the page rings the rule.', (tester) async {
        await pressFirstRule(tester);

        expect(web.shown.layers.last.ring, (
          path: PagesPage.n4.path,
          text: PagesPage.n4.text,
        ));
      });

      testWidgets(
        "when the page tells a long press noted its first rule and the keyboard comes up, "
        'then the sheet stands on the keyboard.',
        (tester) async {
          await pressFirstRule(tester);

          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          addTearDown(tester.view.resetViewInsets);
          await letPageSettle(tester);

          expect(
            tester.getRect(theSheet).bottom,
            moreOrLessEquals(phoneDrawing.height - 300),
          );
        },
      );

      testWidgets(
        "when the page tells a long press noted its first rule and words are sent, "
        'then the sheet goes and the page stays where it was.',
        (tester) async {
          await pressFirstRule(tester);
          final went = [...web.shown.wentTo];
          final scrolled = [...web.shown.scrolledTo];

          await sendNote(tester, 'Should it say who opened it?');

          expect(theSheet, findsNothing);
          expect(web.shown.wentTo, went);
          expect(web.shown.scrolledTo, scrolled);
        },
      );

      testWidgets(
        'when the page tells a long press noted its first rule and words are sent, '
        'then Threads still counts P9 alone, the one that waits on you, the new note waiting on its agent.',
        (tester) async {
          await pressFirstRule(tester);

          await sendNote(tester, 'Should it say who opened it?');

          expect(
            find.descendant(of: threadsButton, matching: find.text('1')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the page tells a long press noted its first rule and then Android's Back, "
        'then the new note goes, the sheet back on the threads.',
        (tester) async {
          await pressFirstRule(tester);

          await pressAndroidBack(tester);

          expect(pageWords, findsNothing);
          expect(
            find.descendant(of: theSheet, matching: find.text('THREADS')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the page tells a long press noted its first rule and then ←, "
        "then the page goes up to the chat's pages, the new note going with it.",
        (tester) async {
          await pressFirstRule(tester);

          await goBack(tester, pageBack);

          expect(find.byType(PagePane), findsNothing);
          expect(pagesList, findsOneWidget);
        },
      );

      testWidgets(
        "when the page tells a long press noted its first rule and then Android's Back twice, "
        'then the sheet goes, the page still there.',
        (tester) async {
          await pressFirstRule(tester);

          await pressAndroidBack(tester);
          await pressAndroidBack(tester);

          expect(theSheet, findsNothing);
          expect(find.byType(PagePane), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone, its sheet down, and a new note on its first rule being written, Make the label clearer, '
    "when the page bar's version line is clicked, out of the note's box, and Escape is pressed, "
    'then the new note goes, up a level to the page, which stays.',
    (tester) async {
      final web = FakePageWeb();
      await startPhoneWithPage(tester, PagesPage.backend(), web);
      await openPageIn(tester, id: PagesPage.id);
      web.shown.tell(firstRulePressed(web.shown.sizes.last));
      await letPageSettle(tester);
      await tester.enterText(pageWords, 'Make the label clearer');
      await tester.tap(
        find.descendant(
          of: inPage(find.byType(PhoneAppBar)),
          matching: find.text('v1'),
        ),
        kind: PointerDeviceKind.mouse,
      );
      await letPageSettle(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(pageWords, findsNothing);
      expect(find.byType(PagePane), findsOneWidget);
    },
  );

  // A note on any element starts its own thread, a question's element
  // included (the owner, 2026-11-25; decisions.md).
  group(
    "Given the decisions page's v2 seen, full screen on the phone, P9 open on its Try it rule,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        );
        web = FakePageWeb();
      });

      Future<void> pressTryIt(WidgetTester tester) async {
        await startPhoneWithPage(tester, backend, web);
        await openPageIn(tester, id: PagesPage.id);
        web.shown.tell(
          PageNoteClick(
            path: '#rule-tryit',
            tag: 'li',
            text:
                "Try it opens over the window, in an overlay with the option's "
                'own build (P9).',
            rect: n4OnPhone,
            viewport: web.shown.sizes.last,
            address: '#d-card',
            name: 'From the card',
          ),
        );
        await letPageSettle(tester);
      }

      testWidgets(
        'when the page tells a long press noted the Try it rule and words are sent, '
        "then the note is the page's, on the rule, at v2.",
        (tester) async {
          await pressTryIt(tester);

          await sendNote(tester, 'Should it say who opened it?');

          final (page, entry) = backend.pageNotes.single;
          expect(
            (page, entry.kind, entry.path, entry.version, entry.words),
            (
              PagesPage.id,
              PageEntryKind.note,
              '#rule-tryit',
              2,
              'Should it say who opened it?',
            ),
          );
        },
      );

      testWidgets(
        'when the page tells a long press noted the Try it rule and words are sent, '
        "then P9's thread doesn't gain them.",
        (tester) async {
          await pressTryIt(tester);

          await sendNote(tester, 'Should it say who opened it?');

          expect(backend.decided, isEmpty);
        },
      );
    },
  );
}
