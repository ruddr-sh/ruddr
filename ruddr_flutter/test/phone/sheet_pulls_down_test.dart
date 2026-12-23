import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/widgets/follows_foot.dart' show atFoot;

import '../shell/page_margin_test.dart' show webWith;
import '../support/app.dart' show deliver;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/sheet_pulls.dart';
import 'page_screen_test.dart'
    show firstRulePressed, n1OnPhone, n4OnPhone, openAtQuestion, openFromCard;
import 'page_sheet_test.dart' show sheetGrab;
import 'sheet_pulls_up_test.dart'
    show firstRow, footScroll, pullAndLet, sheetTopOf, theList, toTheTop;

// A419: a pull down on the page's sheet on the phone brings what it holds
// down with it (the owner, 2026-12-22: "scrolling a bottom sheet down should
// always pull the top of the content down instead of pulling the sheet down
// over the top of the content"). By what scrolls in it, that comes to its
// top first, whatever the pull did before; by its grab, the sheet goes down
// with its lines, one to one.

/// The decisions page's server with your ten notes on it, n4's thread with
/// the agent's reply of thirty paragraphs, longer than the sheet pulled up.
FakeBackend longThreadBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: PagesPage.v1LongThread,
  questions: [PagesPage.p9],
);

/// The decisions page's server with your forty notes on it, their list
/// longer than the sheet pulled up.
FakeBackend fortyNotesBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: PagesPage.v1FortyNotes,
  questions: [PagesPage.p9],
);

/// The agent's paragraph [number] in n4's thread.
Finder paragraph(int number) =>
    find.textContaining('Paragraph $number:', findRichText: true);

/// Which of the page's threads shows whole in the sheet, as its head says.
Finder get headOfThread => find.descendant(
  of: theSheet,
  matching: find.textContaining(RegExp(r'^\d+ of \d+$')),
);

/// The page's question at rest in its sheet, with a thread of thirty.
Future<void> showLongQuestion(WidgetTester tester) => openAtQuestion(
  tester,
  webWith(n4: n4OnPhone, n1: n1OnPhone),
  backend: LongSheets.backend(),
);

/// What scrolls in the question whole in the sheet, rather than a code
/// block in it.
Finder get questionScroll => footScroll.first;

/// The first paragraph of the entry [number] in the question's thread.
Finder entry(int number) =>
    find.textContaining('P9 entry $number, paragraph 1:', findRichText: true);

/// Shows the page's threads in its sheet from its card, on [backend].
Future<void> showThreads(WidgetTester tester, FakeBackend backend) =>
    openFromCard(
      tester,
      webWith(n4: n4OnPhone, n1: n1OnPhone),
      backend: backend,
    );

/// Shows n4's thread whole in the page's sheet, on [backend].
Future<void> showN4(WidgetTester tester, FakeBackend backend) async {
  await showThreads(tester, backend);
  await tester.tap(firstRow);
  await letPageSettle(tester);
}

/// Pulls the page's sheet up by its grab to the app bar, and lets it
/// settle there.
Future<void> pullUp(WidgetTester tester) async {
  await pullAndLet(tester, sheetGrab, toTheTop(tester));
  await settle(tester);
}

/// What the page's sheet holds, in the screen's pixels from its top to
/// where it's scrolled, as the phone's zoom draws it.
double pastTop(WidgetTester tester) =>
    scrollIn(tester, theSheet).pixels * PhoneShell.zoom;

void main() {
  readsSemantics();

  group(
    "Given n4's thread of thirty paragraphs in the page's sheet on the phone, pulled up to the app bar and scrolled to its foot,",
    () {
      /// Shows it so, and returns where the sheet rested before.
      Future<double> show(WidgetTester tester) async {
        await showN4(tester, longThreadBackend());
        final rested = sheetTopOf(tester);
        await pullUp(tester);
        await scrollTo(tester, theSheet, 1);
        return rested;
      }

      testWidgets('when the sheet is pulled down 120 px by its grab, '
          'then its lines go down those 120 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, sheetGrab);
        final before = standsOf(tester, theSheet, paragraph(26));

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, paragraph(26));
        await pull.up();

        expect(wentDown(before, after), (sheet: 120.0, line: 120.0));
      });

      testWidgets("when the sheet is pulled down 120 px by its thread's head, "
          'then its lines go down those 120 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, headOfThread);
        final before = standsOf(tester, theSheet, paragraph(26));

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, paragraph(26));
        await pull.up();

        expect(wentDown(before, after), (sheet: 120.0, line: 120.0));
      });

      testWidgets(
        'when the sheet is pulled down by its grab to where it rests and let go, '
        'then its lines have gone down as far as the sheet.',
        (tester) async {
          final rested = await show(tester);
          final before = standsOf(tester, theSheet, paragraph(26));

          await pullAndLet(tester, sheetGrab, rested - before.sheet - 40);
          await settle(tester);

          final went = wentDown(
            before,
            standsOf(tester, theSheet, paragraph(26)),
          );
          expect(
            (rests: sheetTopOf(tester) == rested, line: went.line),
            (rests: true, line: went.sheet),
          );
        },
      );

      testWidgets(
        'when the sheet is pulled down 120 px by its grab and back up those 120 px, '
        'then its lines stand where they stood, the thread on its foot.',
        (tester) async {
          await show(tester);
          final before = standsOf(tester, theSheet, paragraph(26));

          // Which takes the sheet down the first 20.
          final pull = await takeHold(tester, sheetGrab);
          await moveOn(tester, pull, 100);
          await moveOn(tester, pull, -120);
          final after = standsOf(tester, theSheet, paragraph(26));
          final onFoot = atFoot(scrollIn(tester, theSheet));
          await pull.up();

          expect(
            (went: wentDown(before, after), onFoot: onFoot),
            (went: (sheet: 0.0, line: 0.0), onFoot: true),
          );
        },
      );

      testWidgets('when the thread is pulled down 120 px, '
          'then its lines go down those 120 px and the sheet stands.', (
        tester,
      ) async {
        await show(tester);
        final pull = await takeHold(tester, footScroll);
        final before = standsOf(tester, theSheet, paragraph(26));

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, paragraph(26));
        await pull.up();

        expect(wentDown(before, after), (sheet: 0.0, line: 120.0));
      });

      testWidgets('when the thread is flung down, '
          'then it comes to its top and the sheet stands.', (tester) async {
        await show(tester);
        final before = sheetTopOf(tester);

        await tester.fling(footScroll, const Offset(0, 120), 4000);
        await settle(tester);

        expect(
          (sheet: sheetTopOf(tester), pastTop: pastTop(tester)),
          (sheet: before, pastTop: 0.0),
        );
      });

      testWidgets('when the keyboard comes up, '
          'then the thread is still on its foot.', (tester) async {
        await show(tester);
        addTearDown(tester.view.resetViewInsets);

        for (final keyboard in [60.0, 160.0, 300.0]) {
          tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
          await tester.pump();
        }
        await settle(tester);

        expect(atFoot(scrollIn(tester, theSheet)), isTrue);
      });
    },
  );

  group(
    "Given n4's thread of thirty paragraphs in the page's sheet on the phone, pulled up to the app bar and scrolled to its middle,",
    () {
      Future<void> show(WidgetTester tester) async {
        await showN4(tester, longThreadBackend());
        await pullUp(tester);
        await scrollTo(tester, theSheet, .5);
      }

      testWidgets('when the sheet is pulled down 120 px by its grab, '
          'then its lines go down those 120 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, sheetGrab);
        final before = standsOf(tester, theSheet, paragraph(16));

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, paragraph(16));
        await pull.up();

        expect(wentDown(before, after), (sheet: 120.0, line: 120.0));
      });

      testWidgets(
        'when the sheet is pulled down 40 px by its grab and let go and the thread pulled down 60 px while the sheet glides back up, '
        'then the sheet goes on back up, the thread scrolled by those 60 px.',
        (tester) async {
          await show(tester);
          final before = (sheet: sheetTopOf(tester), pastTop: pastTop(tester));
          await pullAndLet(tester, sheetGrab, 20);
          await tester.pump(midMotion);
          final gliding = sheetTopOf(tester) - before.sheet;

          final pull = await takeHold(tester, footScroll);
          await moveOn(tester, pull, 60);
          await pull.up();
          await settle(tester);

          expect(
            [
              gliding,
              sheetTopOf(tester) - before.sheet,
              before.pastTop - pastTop(tester),
            ],
            [
              inExclusiveRange(0, 40),
              moreOrLessEquals(0),
              moreOrLessEquals(60),
            ],
          );
        },
      );

      testWidgets(
        'when the thread is pulled down to its top and 100 px on in the same pull, '
        'then the sheet goes down those 100 px, the thread at its top.',
        (tester) async {
          await show(tester);
          final pull = await takeHold(tester, footScroll);
          final before = sheetTopOf(tester);

          await moveOn(tester, pull, pastTop(tester) + 100);
          final went = sheetTopOf(tester) - before;
          final left = pastTop(tester);
          await pull.up();

          expect([went, left], [moreOrLessEquals(100), moreOrLessEquals(0)]);
        },
      );
    },
  );

  group(
    "Given n4's thread of thirty paragraphs in the page's sheet on the phone, pulled up to the app bar, at its top,",
    () {
      /// Shows it so, and returns where the sheet rested before.
      Future<double> show(WidgetTester tester) async {
        await showN4(tester, longThreadBackend());
        final rested = sheetTopOf(tester);
        await pullUp(tester);
        return rested;
      }

      testWidgets('when the thread is pulled down 120 px, '
          'then the sheet and its lines go down those 120 px.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, footScroll);
        final before = standsOf(tester, theSheet, paragraph(1));

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, paragraph(1));
        await pull.up();

        expect(wentDown(before, after), (sheet: 120.0, line: 120.0));
      });

      testWidgets('when the thread is flung down, '
          'then the sheet rests again, the thread at its top.', (tester) async {
        final rested = await show(tester);

        await tester.fling(footScroll, const Offset(0, 120), 2000);
        await settle(tester);

        expect(
          (sheet: sheetTopOf(tester), pastTop: pastTop(tester)),
          (sheet: rested, pastTop: 0.0),
        );
      });
    },
  );

  group(
    "Given n4's thread of thirty paragraphs at rest in the page's sheet on the phone, scrolled to its foot,",
    () {
      Future<void> show(WidgetTester tester) async {
        await showN4(tester, longThreadBackend());
        await scrollTo(tester, theSheet, 1);
      }

      testWidgets(
        'when the thread is pulled up 12 px and then down 200 px in the same pull, '
        'then its lines go down those 200 px and the sheet stays where the 12 px took it.',
        (tester) async {
          await show(tester);
          final pull = await takeHold(tester, footScroll, up: true);
          final rested = sheetTopOf(tester);
          await moveOn(tester, pull, -12);
          final before = standsOf(tester, theSheet, paragraph(26));

          await moveOn(tester, pull, 200);
          final after = standsOf(tester, theSheet, paragraph(26));
          await pull.up();

          expect(
            [before.sheet - rested, wentDown(before, after)],
            [moreOrLessEquals(-12), (sheet: 0.0, line: 200.0)],
          );
        },
      );

      testWidgets(
        'when the thread is pulled up 12 px and then down 200 px in the same pull and let go, '
        'then the sheet rests again, its lines gone down with it.',
        (tester) async {
          await show(tester);
          final rested = sheetTopOf(tester);
          final pull = await takeHold(tester, footScroll, up: true);
          await moveOn(tester, pull, -12);
          await moveOn(tester, pull, 200);
          // Held still, so that it's let go with no speed.
          await tester.pump(const Duration(seconds: 1));
          final before = standsOf(tester, theSheet, paragraph(26));

          await pull.up();
          await settle(tester);
          final went = wentDown(
            before,
            standsOf(tester, theSheet, paragraph(26)),
          );

          expect(
            [sheetTopOf(tester), went],
            [moreOrLessEquals(rested), (sheet: 12.0, line: 12.0)],
          );
        },
      );

      testWidgets(
        'when the thread is pulled up 12 px and then flung down in the same pull, '
        'then it goes on towards its top, and the sheet rests again.',
        (tester) async {
          await show(tester);
          final rested = sheetTopOf(tester);
          final pull = await takeHold(tester, footScroll, up: true);
          await moveOn(tester, pull, -12);

          for (var frame = 1; frame <= 6; frame++) {
            await pull.moveBy(
              const Offset(0, 24),
              timeStamp: Duration(milliseconds: 100 + 8 * frame),
            );
            await tester.pump(const Duration(milliseconds: 8));
          }
          final letGo = pastTop(tester);
          await pull.up(timeStamp: const Duration(milliseconds: 150));
          await settle(tester);

          expect(
            [sheetTopOf(tester), letGo - pastTop(tester)],
            [moreOrLessEquals(rested), greaterThan(100)],
          );
        },
      );

      testWidgets('when the sheet is pulled down 60 px by its grab, '
          'then its lines go down those 60 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, sheetGrab);
        final before = standsOf(tester, theSheet, paragraph(26));

        await moveOn(tester, pull, 60);
        final after = standsOf(tester, theSheet, paragraph(26));
        await pull.up();

        expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
      });

      testWidgets(
        'when the thread is pulled up 120 px, '
        'then the sheet rises those 120 px, the thread staying on its foot.',
        (tester) async {
          await show(tester);
          final pull = await takeHold(tester, footScroll, up: true);
          final before = standsOf(tester, theSheet, paragraph(26));

          await moveOn(tester, pull, -120);
          final after = standsOf(tester, theSheet, paragraph(26));
          await pull.up();

          expect(wentDown(before, after), (sheet: -120.0, line: 0.0));
        },
      );
    },
  );

  testWidgets(
    "Given n4's thread in the page's sheet on the phone, its agent's reply of nine paragraphs come in as you read it, and the sheet pulled up to the app bar, where all of it fits, "
    'when the thread is pulled down to where the sheet rests and let go, '
    'then its lines have gone down as far as the sheet, from its first on.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.page.copyWith(seenVersion: 1),
        view: PagesPage.v1TenNotes,
        questions: [PagesPage.p9],
      );
      await showN4(tester, backend);
      backend.replyInPageNote(
        PagesPage.id,
        'n4',
        [
          for (var number = 1; number <= 9; number++)
            'Paragraph $number: it could, on its line, say who opened it.',
        ].join('\n\n'),
      );
      await deliver(tester);
      await settle(tester);
      final rested = sheetTopOf(tester);
      await pullUp(tester);
      final before = standsOf(tester, theSheet, paragraph(1));

      await pullAndLet(tester, footScroll, rested - before.sheet - 40);
      await settle(tester);

      final went = wentDown(before, standsOf(tester, theSheet, paragraph(1)));
      expect(
        (
          rests: sheetTopOf(tester) == rested,
          line: went.line,
          pastTop: pastTop(tester),
        ),
        (rests: true, line: went.sheet, pastTop: 0.0),
      );
    },
  );

  group(
    "Given the page's forty threads listed at rest in its sheet on the phone, scrolled to their middle,",
    () {
      final row = find.text('Should rule 20 say when it was written?');

      Future<void> show(WidgetTester tester) async {
        await showThreads(tester, fortyNotesBackend());
        await scrollTo(tester, theSheet, .5);
      }

      testWidgets(
        'when the list is pulled up 12 px and then down 60 px in the same pull, '
        'then its rows go down those 60 px and the sheet stays where the 12 px took it.',
        (tester) async {
          await show(tester);
          final pull = await takeHold(tester, theList, up: true);
          final rested = sheetTopOf(tester);
          await moveOn(tester, pull, -12);
          final before = standsOf(tester, theSheet, row);

          await moveOn(tester, pull, 60);
          final after = standsOf(tester, theSheet, row);
          await pull.up();

          expect(
            [before.sheet - rested, wentDown(before, after)],
            [moreOrLessEquals(-12), (sheet: 0.0, line: 60.0)],
          );
        },
      );

      testWidgets('when the sheet is pulled down 60 px by its grab, '
          'then its rows go down those 60 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, sheetGrab);
        final before = standsOf(tester, theSheet, row);

        await moveOn(tester, pull, 60);
        final after = standsOf(tester, theSheet, row);
        await pull.up();

        expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
      });
    },
  );

  group(
    "Given the page's forty threads listed in its sheet on the phone, pulled up to the app bar and scrolled to their foot,",
    () {
      final row = find.text('Should rule 32 say when it was written?');

      Future<void> show(WidgetTester tester) async {
        await showThreads(tester, fortyNotesBackend());
        await pullUp(tester);
        await scrollTo(tester, theSheet, 1);
      }

      testWidgets('when the sheet is pulled down 120 px by its grab, '
          'then its rows go down those 120 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, sheetGrab);
        final before = standsOf(tester, theSheet, row);

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, row);
        await pull.up();

        expect(wentDown(before, after), (sheet: 120.0, line: 120.0));
      });

      testWidgets('when the list is flung down, '
          'then it scrolls on towards its top and the sheet stands.', (
        tester,
      ) async {
        await show(tester);
        final before = (sheet: sheetTopOf(tester), pastTop: pastTop(tester));

        await tester.fling(theList, const Offset(0, 120), 2000);
        await settle(tester);

        expect(
          [sheetTopOf(tester), before.pastTop - pastTop(tester)],
          [before.sheet, greaterThan(120)],
        );
      });
    },
  );

  group(
    "Given the page's question with a thread of thirty in its sheet on the phone, pulled up to the app bar and scrolled to its foot,",
    () {
      Future<void> show(WidgetTester tester) async {
        await showLongQuestion(tester);
        await pullUp(tester);
        await scrollTo(tester, theSheet, 1);
      }

      testWidgets('when the sheet is pulled down 120 px by its grab, '
          'then its lines go down those 120 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, sheetGrab);
        final before = standsOf(tester, theSheet, entry(29));

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, entry(29));
        await pull.up();

        expect(wentDown(before, after), (sheet: 120.0, line: 120.0));
      });

      testWidgets('when the question is flung down, '
          'then it scrolls on towards its top and the sheet stands.', (
        tester,
      ) async {
        await show(tester);
        final before = (sheet: sheetTopOf(tester), pastTop: pastTop(tester));

        await tester.fling(questionScroll, const Offset(0, 120), 2000);
        await settle(tester);

        expect(
          [sheetTopOf(tester), before.pastTop - pastTop(tester)],
          [before.sheet, greaterThan(120)],
        );
      });
    },
  );

  group(
    "Given the page's question with a thread of thirty in its sheet on the phone, pulled up to the app bar and scrolled to its middle,",
    () {
      Future<void> show(WidgetTester tester) async {
        await showLongQuestion(tester);
        await pullUp(tester);
        await scrollTo(tester, theSheet, .5);
      }

      testWidgets('when the question is pulled down 120 px, '
          'then its lines go down those 120 px and the sheet stands.', (
        tester,
      ) async {
        await show(tester);
        final pull = await takeHold(tester, questionScroll);
        final before = standsOf(tester, theSheet, entry(15));

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, entry(15));
        await pull.up();

        expect(wentDown(before, after), (sheet: 0.0, line: 120.0));
      });

      testWidgets('when the sheet is pulled down 120 px by its grab, '
          'then its lines go down those 120 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, sheetGrab);
        final before = standsOf(tester, theSheet, entry(15));

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, entry(15));
        await pull.up();

        expect(wentDown(before, after), (sheet: 120.0, line: 120.0));
      });
    },
  );

  group(
    "Given the page's question with a thread of thirty in its sheet on the phone, pulled up to the app bar, at its top,",
    () {
      final question = find.textContaining(
        PagesPage.p9Question,
        findRichText: true,
      );

      /// Shows it so, and returns where the sheet rested before.
      Future<double> show(WidgetTester tester) async {
        await showLongQuestion(tester);
        final rested = sheetTopOf(tester);
        await pullUp(tester);
        return rested;
      }

      testWidgets('when the question is pulled down 120 px, '
          'then the sheet and its lines go down those 120 px.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, questionScroll);
        final before = standsOf(tester, theSheet, question);

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, theSheet, question);
        await pull.up();

        expect(wentDown(before, after), (sheet: 120.0, line: 120.0));
      });

      testWidgets('when the question is flung down, '
          'then the sheet rests again, the question at its top.', (
        tester,
      ) async {
        final rested = await show(tester);

        await tester.fling(questionScroll, const Offset(0, 120), 2000);
        await settle(tester);

        expect(
          (sheet: sheetTopOf(tester), pastTop: pastTop(tester)),
          (sheet: rested, pastTop: 0.0),
        );
      });
    },
  );

  testWidgets(
    "Given the page's question P9 at rest in its sheet on the phone, longer than it, scrolled to its foot, "
    'when the question is pulled up 12 px and then down 60 px in the same pull, '
    'then its lines go down those 60 px and the sheet stays where the 12 px took it.',
    (tester) async {
      await openAtQuestion(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: fortyNotesBackend(),
      );
      await scrollTo(tester, theSheet, 1);
      final question = find.textContaining(
        PagesPage.p9Question,
        findRichText: true,
      );
      final pull = await takeHold(tester, footScroll, up: true);
      final rested = sheetTopOf(tester);
      await moveOn(tester, pull, -12);
      final before = standsOf(tester, theSheet, question);

      await moveOn(tester, pull, 60);
      final after = standsOf(tester, theSheet, question);
      await pull.up();

      expect(
        [before.sheet - rested, wentDown(before, after)],
        [moreOrLessEquals(-12), (sheet: 0.0, line: 60.0)],
      );
    },
  );

  group(
    "Given a new note on the page's first rule in its sheet on the phone,",
    () {
      final on = find.text('On “${PagesPage.n4.text}” · From the card');

      Future<void> show(WidgetTester tester) async {
        final web = webWith(n4: n4OnPhone, n1: n1OnPhone);
        await openFromCard(tester, web);
        web.shown.tell(firstRulePressed(web.shown.sizes.last));
        await letPageSettle(tester);
      }

      testWidgets('when the sheet is pulled down 60 px by its grab, '
          'then the note goes down those 60 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, sheetGrab);
        final before = standsOf(tester, theSheet, on);

        await moveOn(tester, pull, 60);
        final after = standsOf(tester, theSheet, on);
        await pull.up();

        expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
      });

      testWidgets('when what it notes on is pulled down 60 px, '
          'then the sheet and the note go down those 60 px.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, on);
        final before = standsOf(tester, theSheet, on);

        await moveOn(tester, pull, 60);
        final after = standsOf(tester, theSheet, on);
        await pull.up();

        expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
      });
    },
  );
}
