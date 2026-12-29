import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/heads.dart' show rectOf;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_margin_test.dart'
    show n1Card, newNoteCard, twoNotesBackend, webWith;
import 'page_one_margin_test.dart' show restOn, turnWheelOver;

// A page's margin with many threads (the owner, 2026-11-14 00:35, with three
// captures of page 17's margin, 16 threads; L113): every card whole, never
// thinner than folded; a pile at each end, of the cards whose elements went
// past the view that way, the cards on other states in the top's; the card
// you write in always in sight; the lowest card readable whole; a card
// rested on moving the others aside.

/// The fixture's notes: twelve on the page's rules at the card's state, one
/// every 100 of the page's pixels from 40 down, and ten on the Try it
/// state, which the page doesn't show.
const ruleCount = 12;
const elsewhereCount = 10;

/// Rule [index]'s element, at the page's top, in its pixels.
Rect ruleAt(int index) => Rect.fromLTWH(98, 40.0 + 100 * index, 592, 22);

/// Your note on rule [index].
PageEntry noteOn(int index) => PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, index),
  id: 'r$index',
  note: 'r$index',
  words: 'About rule $index.',
  version: 1,
  path: '#rules > li:nth-child(${index + 1})',
  text: 'Rule $index of the page',
  address: '#d-card',
);

/// Your note on the Try it state's step [index], told in [words].
PageEntry noteElsewhere(int index, {String? words}) => PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 12, index),
  id: 't$index',
  note: 't$index',
  words: words ?? 'About step $index.',
  version: 1,
  path: '#steps > li:nth-child(${index + 1})',
  text: 'Step $index of Try it',
  address: '#d-tryit',
);

/// v1 seen, with the fixture's twenty-two notes, all open.
FakeBackend manyNotesBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [
      for (var i = 0; i < elsewhereCount; i++) noteElsewhere(i),
      for (var i = 0; i < ruleCount; i++) noteOn(i),
    ],
  ),
);

/// A page web whose page shows the twelve rules' elements, at the card's
/// state, 1,300 of its pixels tall.
FakePageWeb manyNotesWeb() => FakePageWeb()
  ..notePlaces.addAll({for (var i = 0; i < ruleCount; i++) 'r$i': ruleAt(i)})
  ..stateNames.addAll({'#d-card': 'From the card', '#d-tryit': 'Try it'});

/// Shows v1 given the full-HD window, its threads beside it, the page 1,300
/// of its pixels tall.
Future<FakePageWeb> showManyNotes(WidgetTester tester) async {
  final web = manyNotesWeb();
  await startWithPage(tester, manyNotesBackend(), web);
  await openPageExpanded(tester);
  web.shown
    ..height = 1300
    ..tellPlaces();
  await openThreads(tester);
  await letPageSettle(tester);
  return web;
}

/// Scrolls the page [dy] of its pixels down, as it tells the app.
Future<void> scrollPage(WidgetTester tester, FakePageWeb web, double dy) async {
  web.shown.scrollBy(dy);
  await letPageSettle(tester);
}

/// Your note's card on rule [index].
Finder ruleCard(int index) => inPage(
  find.bySemanticsLabel(RegExp('^Your note on Rule $index of the page')),
);

/// Your note's card on the Try it state's step [index].
Finder elsewhereCard(int index) => inPage(
  find.bySemanticsLabel(RegExp('^Your note on Step $index of Try it')),
);

/// Every card the margin holds.
List<Finder> get allCards => [
  for (var i = 0; i < elsewhereCount; i++) elsewhereCard(i),
  for (var i = 0; i < ruleCount; i++) ruleCard(i),
];

/// Whether a pointer at [at] reaches what [card] finds, past every clip and
/// over every card drawn over it.
bool reaches(WidgetTester tester, Finder card, Offset at) =>
    _reached(tester, tester.element(card), at);

bool _reached(WidgetTester tester, Element card, Offset at) => tester
    .hitTestOnBinding(at)
    .path
    .any((entry) => entry.target == card.renderObject);

/// The rows a pointer reaches [card] at, of its top, its middle and its foot,
/// across its middle. The card is looked up by who asks, once: these are read
/// for each of thirty cards in each frame of a glide (A581).
List<bool> _rowsReached(WidgetTester tester, Element card) {
  final rect = rectOf(card);
  return [
    for (final y in [rect.top + 1, rect.center.dy, rect.bottom - 1])
      _reached(tester, card, Offset(rect.center.dx, y)),
  ];
}

/// How each card shows, by its finder's description: the rows a pointer
/// reaches it at, of its top, its middle and its foot, across its middle.
/// A card that shows whole is reached at all three; one out of sight, at
/// none.
Map<String, List<bool>> rowsShown(WidgetTester tester) => {
  for (final card in allCards)
    if (card.evaluate() case final found when found.isNotEmpty)
      card.describeMatch(Plurality.one): _rowsReached(tester, found.single),
};

/// The cards that show cut: reached at some of their rows and not others.
List<String> cutCards(WidgetTester tester) => [
  for (final MapEntry(:key, :value) in rowsShown(tester).entries)
    if (value.contains(true) && value.contains(false)) key,
];

/// Whether [card] shows whole, reached at its top, middle and foot.
bool showsWhole(WidgetTester tester, Finder card) =>
    !_rowsReached(tester, tester.element(card)).contains(false);

/// The cards out of sight past a pile's far edge: above the highest card that
/// shows whole, for the top's pile, or below the lowest, for the foot's.
int outOfSight(WidgetTester tester, {required bool above}) {
  final cards = [
    for (final card in allCards.map(tester.element))
      (rect: rectOf(card), rows: _rowsReached(tester, card)),
  ];
  final shown = [
    for (final card in cards)
      if (!card.rows.contains(false)) card.rect,
  ];
  final edge = above
      ? shown.map((rect) => rect.top).reduce(math.min)
      : shown.map((rect) => rect.bottom).reduce(math.max);
  return cards
      .where(
        (card) =>
            !card.rows.contains(true) &&
            (above ? card.rect.bottom <= edge : card.rect.top >= edge),
      )
      .length;
}

/// The pile rows' words, as many cards more as each says.
Finder get pileRows => inMargin(find.textContaining(RegExp(r'^\d+ more$')));

/// What the row of the top's pile says, or the foot's, while it shows and a
/// pointer reaches it; null while none does.
String? rowSays(WidgetTester tester, {required bool top}) {
  final middle = tester.getRect(theMargin).center.dy;
  for (var i = 0; i < pileRows.evaluate().length; i++) {
    final row = pileRows.at(i);
    final at = tester.getCenter(row);
    if ((at.dy < middle) == top && reaches(tester, row, at)) {
      return tester.widget<Text>(row).data;
    }
  }
  return null;
}

/// The row of the top's pile, the one over the margin's middle.
Finder topRow(WidgetTester tester) => pileRows.at(
  tester.getCenter(pileRows.first).dy < tester.getRect(theMargin).center.dy
      ? 0
      : 1,
);

void main() {
  readsSemantics();

  group(
    'Given v1 given the full-HD window, its threads beside it, twenty-two notes on it: twelve on its rules, one every 100 pixels down a page 1,300 pixels tall, and ten on the Try it state,',
    () {
      testWidgets('when it shows, '
          'then no card shows cut.', (tester) async {
        await showManyNotes(tester);

        expect(cutCards(tester), isEmpty);
      });

      testWidgets('when the page scrolls 300 pixels down, '
          'then no card shows cut.', (tester) async {
        final web = await showManyNotes(tester);

        await scrollPage(tester, web, 300);

        expect(cutCards(tester), isEmpty);
      });

      testWidgets('when the page scrolls 300 pixels down and 150 back up, '
          'then no card shows cut.', (tester) async {
        final web = await showManyNotes(tester);

        await scrollPage(tester, web, 300);
        await scrollPage(tester, web, -150);

        expect(cutCards(tester), isEmpty);
      });

      testWidgets(
        'when it shows, '
        "then a card whose element is below the view stands whole at the margin's foot.",
        (tester) async {
          await showManyNotes(tester);

          final view = tester.getRect(thePage);
          final below = [
            for (var i = 0; i < ruleCount; i++)
              if (view.top + ruleAt(i).top > view.bottom) i,
          ];
          expect([
            for (final i in below)
              if (showsWhole(tester, ruleCard(i)) &&
                  tester.getRect(ruleCard(i)).bottom <=
                      tester.getRect(theMargin).bottom)
                i,
          ], isNotEmpty);
        },
      );

      testWidgets(
        'when it shows, '
        "then the row over the top's pile counts the cards out of sight above it.",
        (tester) async {
          await showManyNotes(tester);

          expect(
            rowSays(tester, top: true),
            '${outOfSight(tester, above: true)} more',
          );
        },
      );

      testWidgets(
        'when it shows, '
        "then the row under the foot's pile counts the cards out of sight below it.",
        (tester) async {
          await showManyNotes(tester);

          expect(
            rowSays(tester, top: false),
            '${outOfSight(tester, above: false)} more',
          );
        },
      );

      testWidgets('when a notch turns up over the top\'s pile, '
          'then its row counts the cards out of sight above it.', (
        tester,
      ) async {
        await showManyNotes(tester);

        await turnWheelOver(tester, elsewhereCard(9), -100);
        await letPageSettle(tester);

        expect(
          rowSays(tester, top: true),
          '${outOfSight(tester, above: true)} more',
        );
      });

      testWidgets(
        "when step 9's card opens on a rest and a notch turns up over it, "
        'then the pile holds as many cards out of sight above it, the page asked to scroll up.',
        (tester) async {
          final web = await showManyNotes(tester);
          await restOn(tester, elsewhereCard(9));
          await letPageSettle(tester);
          final hidden = outOfSight(tester, above: true);

          await turnWheelOver(tester, elsewhereCard(9), -100);
          await letPageSettle(tester);

          expect(
            (
              hidden: outOfSight(tester, above: true),
              asked: web.shown.wheels.length,
              up: web.shown.wheels.lastOrNull?.scrollDelta.dy.isNegative,
            ),
            (hidden: hidden, asked: 1, up: true),
          );
        },
      );

      testWidgets("when the top's pile's row is clicked, "
          'then the pile steps a card, the row counting one fewer.', (
        tester,
      ) async {
        await showManyNotes(tester);
        final before = outOfSight(tester, above: true);

        await tester.tap(topRow(tester));
        await letPageSettle(tester);

        expect(
          (
            out: outOfSight(tester, above: true),
            says: rowSays(tester, top: true),
          ),
          (out: before - 1, says: '${before - 1} more'),
        );
      });

      testWidgets(
        "when the page scrolls 300 pixels down, rule 11's card alone in the foot's pile, "
        "then no row shows under the foot's pile.",
        (tester) async {
          final web = await showManyNotes(tester);

          await scrollPage(tester, web, 300);

          expect(
            (
              whole: showsWhole(tester, ruleCard(11)),
              row: rowSays(tester, top: false),
            ),
            (whole: true, row: null),
          );
        },
      );

      testWidgets(
        'when the page scrolls 500 pixels down, '
        "then the top's pile shows rule 5's card, the nearest above the view, whole over rule 6's, and counts the fifteen farther over it, rule 3's and the Try it state's among them (margin/p1 A: the pile takes the room over the first card beside its element).",
        (tester) async {
          final web = await showManyNotes(tester);

          await scrollPage(tester, web, 500);

          expect(
            (
              whole: showsWhole(tester, ruleCard(5)),
              over:
                  tester.getRect(ruleCard(5)).bottom <
                  tester.getRect(ruleCard(6)).top,
              says: rowSays(tester, top: true),
            ),
            (whole: true, over: true, says: '15 more'),
          );
        },
      );

      testWidgets('when the page scrolls to its end, '
          "then rule 11's card, the lowest, shows whole.", (tester) async {
        final web = await showManyNotes(tester);

        await scrollPage(
          tester,
          web,
          web.shown.height - web.shown.sizes.last.height,
        );

        expect(showsWhole(tester, ruleCard(11)), isTrue);
      });

      testWidgets(
        "when the pointer moves on from step 8's open card to step 9's, "
        "then step 9's card stays under the pointer in every frame as step 8's folds and it opens.",
        (tester) async {
          await showManyNotes(tester);
          final mouse = await restOn(tester, elsewhereCard(8));
          await letPageSettle(tester);
          final pointer = tester.getCenter(elsewhereCard(9));

          await mouse.moveTo(pointer);
          final under = await eachFrame(
            tester,
            Motion.cardRest + motionLimit,
            () => tester.getRect(elsewhereCard(9)).contains(pointer),
          );

          expect(under.toSet(), {true});
        },
      );

      testWidgets(
        "when the pointer leaves step 8's open card for the edge by step 9's, "
        "then step 9's card goes back to where it stood before step 8's opened.",
        (tester) async {
          await showManyNotes(tester);
          final stood = tester.getTopLeft(elsewhereCard(9));
          final mouse = await restOn(tester, elsewhereCard(8));
          await letPageSettle(tester);

          await mouse.moveTo(
            Offset(
              tester.getRect(theMargin).left + 2,
              tester.getCenter(elsewhereCard(9)).dy,
            ),
          );
          await letPageSettle(tester);

          expect(tester.getTopLeft(elsewhereCard(9)), stood);
        },
      );

      testWidgets('when the pointer rests on rule 2\'s card, '
          "then rule 3's card stands below it as it unfolds, not under it.", (
        tester,
      ) async {
        await showManyNotes(tester);

        await restOn(tester, ruleCard(2));
        await letPageSettle(tester);

        expect(
          tester.getRect(ruleCard(3)).top,
          greaterThanOrEqualTo(tester.getRect(ruleCard(2)).bottom),
        );
      });

      testWidgets(
        'when the pointer rests on the lowest card level with its element, '
        "then it opens mostly up, toward the margin's middle, the card above it sliding up out of its way.",
        (tester) async {
          await showManyNotes(tester);
          final view = tester.getRect(thePage);
          final lowest = [
            for (var i = 1; i < ruleCount; i++)
              if (view.top + ruleAt(i).top < view.bottom &&
                  showsWhole(tester, ruleCard(i)) &&
                  showsWhole(tester, ruleCard(i - 1)))
                i,
          ].last;
          final stood = tester.getRect(ruleCard(lowest));
          final above = tester.getRect(ruleCard(lowest - 1));

          await restOn(tester, ruleCard(lowest));
          await letPageSettle(tester);

          final opened = tester.getRect(ruleCard(lowest));
          expect(
            (
              mostlyUp: stood.top - opened.top > opened.bottom - stood.bottom,
              aside:
                  tester.getRect(ruleCard(lowest - 1)).bottom <= opened.top &&
                  tester.getRect(ruleCard(lowest - 1)).top < above.top,
            ),
            (mostlyUp: true, aside: true),
          );
        },
      );

      testWidgets(
        "when the pointer rests on the lowest card level with its element, the foot's pile right under it, "
        'then the card stays under the pointer as it opens whole, never going into the pile.',
        (tester) async {
          await showManyNotes(tester);
          final view = tester.getRect(thePage);
          final lowest = [
            for (var i = 1; i < ruleCount; i++)
              if (view.top + ruleAt(i).top < view.bottom &&
                  showsWhole(tester, ruleCard(i)) &&
                  showsWhole(tester, ruleCard(i - 1)))
                i,
          ].last;
          final pointer = tester.getCenter(ruleCard(lowest));

          await restOn(tester, ruleCard(lowest));
          await letPageSettle(tester);

          expect(
            (
              under: tester.getRect(ruleCard(lowest)).contains(pointer),
              whole: find
                  .descendant(
                    of: ruleCard(lowest),
                    matching: find.byType(CardOn),
                  )
                  .evaluate()
                  .length,
            ),
            (under: true, whole: 1),
          );
        },
      );
    },
  );

  group(
    'Given v1 given the full-HD window, its threads beside it, the twenty-two '
    "notes on it, and your new note's card open on rule 5,",
    () {
      Future<FakePageWeb> showWriting(WidgetTester tester) async {
        final web = await showManyNotes(tester);
        web.shown.tell(
          PageNoteClick(
            path: '#rules > li:nth-child(6)',
            tag: 'li',
            text: 'Rule 5 of the page',
            rect: ruleAt(5),
            viewport: web.shown.sizes.last,
            address: '#d-card',
            name: 'From the card',
          ),
        );
        await letPageSettle(tester);
        return web;
      }

      /// Moves rule 5 [dy] of the page's pixels up as the page scrolls,
      /// telling where its element is now.
      Future<void> scrollWriting(
        WidgetTester tester,
        FakePageWeb web,
        double dy,
      ) async {
        web.shown.tell(
          PageRect(
            rect: ruleAt(5).translate(0, -dy),
            viewport: web.shown.sizes.last,
          ),
        );
        await scrollPage(tester, web, dy);
      }

      testWidgets('when the page scrolls 900 pixels down, '
          'its rule above the view, '
          "then the new note's card shows whole.", (tester) async {
        final web = await showWriting(tester);

        await scrollWriting(tester, web, 900);

        expect(showsWhole(tester, newNoteCard), isTrue);
      });

      testWidgets('when the page scrolls 900 pixels up, '
          'its rule below the view, '
          "then the new note's card shows whole.", (tester) async {
        final web = await showWriting(tester);

        await scrollWriting(tester, web, -900);

        expect(showsWhole(tester, newNoteCard), isTrue);
      });
    },
  );

  testWidgets(
    "Given v1 given the full-HD window, its threads beside it, P9 and your two open notes on a page 1,300 pixels tall, the pointer rested on n1's card and gone for it to fold back, "
    "when the page scrolls 100 pixels down and the pointer rests on n1's card again, "
    'then it opens under the pointer, where it stands now.',
    (tester) async {
      final web = webWith();
      await startWithPage(tester, twoNotesBackend(), web);
      await openPageExpanded(tester);
      web.shown
        ..height = 1300
        ..tellPlaces();
      await openThreads(tester);
      await letPageSettle(tester);
      final mouse = await restOn(tester, n1Card);
      await letPageSettle(tester);
      await mouse.moveTo(Offset.zero);
      await letPageSettle(tester);

      await scrollPage(tester, web, 100);
      final pointer = tester.getCenter(n1Card);
      await mouse.moveTo(pointer);
      await tester.pump();
      await tester.pump(motionLimit);
      await letPageSettle(tester);

      expect(
        (
          under: reaches(tester, n1Card, pointer),
          open: find
              .descendant(of: n1Card, matching: find.byType(CardOn))
              .evaluate()
              .length,
        ),
        (under: true, open: 1),
      );
    },
  );
}
