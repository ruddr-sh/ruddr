import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show ThreadsFilterTabs;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart' show mouseIn;
import '../support/captures.dart' show desktopDrawing;
import '../support/heads.dart' show rectOf;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_margin_piles_test.dart'
    show
        allCards,
        elsewhereCard,
        elsewhereCount,
        noteElsewhere,
        noteOn,
        ruleCard,
        ruleCount,
        scrollPage,
        showManyNotes,
        showsWhole;
import 'page_margin_test.dart' show n1Card, n4Card, p9Card;
import 'page_one_margin_test.dart' show marginBackend, p10Card;

// A page's margin in one column (margin/p1 A; page 89, One column; the
// owner, 2026-12-16: "There is enough space for all 6 to be shown"): the
// cards with no place beside the page take the room the others leave, one
// under another from under the tabs, a pile forming only of those that
// don't fit; a pile's count at its end, a step bringing one card in and
// counting the one it pushes out at its other end; a rest on a card in a
// pile growing it as on any other; and rests that never drift the cards
// (threads.md, *Beside a page*).

void main() {
  readsSemantics();

  testWidgets(
    "Given v1 given the window, with six notes of yours on its Try it state, which the page doesn't show, "
    'when its threads open beside it, '
    'then all six show whole from under the tabs, and no pile says it holds more (margin/p1 A).',
    (tester) async {
      await showElsewhere(tester, elsewhereBackend(6));

      final cards = elsewhereCards(6);
      expect(
        (
          whole: cards.every((card) => showsWhole(tester, card)),
          under: cards.every(
            (card) => tester.getRect(card).top >= tabsFoot(tester),
          ),
          counts: countsShown(tester),
        ),
        (whole: true, under: true, counts: ''),
      );
    },
  );

  testWidgets(
    "Given v1 given the window, with fourteen notes of yours on its Try it state, which the page doesn't show, "
    'when its threads open beside it, '
    "then the cards nearest the view show whole under a count at the pile's end of the others, the two as many as the head counts (margin/p1 A).",
    (tester) async {
      await showElsewhere(tester, elsewhereBackend(14));

      final shown = shownOf(tester, 14);
      expect(
        (
          nearest: shown.isNotEmpty && shown.last == 13,
          inOrder: [
            for (var at = 1; at < shown.length; at++)
              shown[at] == shown[at - 1] + 1,
          ].every((each) => each),
          counts: countsShown(tester),
          head: inMargin(find.text('14')).evaluate().length,
        ),
        (nearest: true, inOrder: true, counts: '${14 - shown.length}', head: 1),
      );
    },
  );

  testWidgets(
    "Given v1 given the window, with fourteen notes of yours on its Try it state, which the page doesn't show, "
    "when its threads open beside it and the pile's count is clicked again and again, until it counts none, "
    'then each click brings the next card in and counts the one it pushes out at the pile\'s other end, what shows and the counts always as many as the head counts, and no card stands under the tabs (margin/p1 A).',
    (tester) async {
      await showElsewhere(tester, elsewhereBackend(14));
      final steps = [stepOf(tester)];

      for (var click = 0; click < 14 && farCount(tester) != null; click++) {
        await tester.tap(farRow);
        await letPageSettle(tester);
        steps.add(stepOf(tester));
      }

      expect(
        [
          for (final (at, step) in steps.indexed)
            if (step.total != 14 ||
                step.under ||
                step.near != at ||
                (at > 0 &&
                    (step.shown.first != steps[at - 1].shown.first - 1 ||
                        step.shown.last != steps[at - 1].shown.last - 1)))
              '$at: $step',
        ].join('; '),
        '',
      );
    },
  );

  testWidgets(
    "Given v1 given the window, with fourteen notes of yours on its Try it state, which the page doesn't show, "
    "when its threads open beside it, the pile's count is clicked twice, and then its count at its near end once, "
    'then that click brings back the card it counted and counts again at the far end the one it pushes out, what shows and the counts as many as the head counts (margin/p1 A: a step back toward the view).',
    (tester) async {
      await showElsewhere(tester, elsewhereBackend(14));
      await tester.tap(farRow);
      await letPageSettle(tester);
      await tester.tap(farRow);
      await letPageSettle(tester);
      final before = stepOf(tester);

      await tester.tap(_lowestRow(tester));
      await letPageSettle(tester);

      final after = stepOf(tester);
      expect(
        (
          total: after.total,
          far: after.far,
          near: after.near,
          first: after.shown.first,
          last: after.shown.last,
        ),
        (
          total: 14,
          far: before.far! + 1,
          near: before.near - 1,
          first: before.shown.first + 1,
          last: before.shown.last + 1,
        ),
      );
    },
  );

  testWidgets(
    "Given v1 given the window, with fourteen notes of yours on its Try it state, which the page doesn't show, "
    "when its threads open beside it, the pointer rests on step 12's card until it peeks, moves onto the pile's count and clicks it, "
    'then the pile steps a card, one in at its far end and one counted out at its near end, what shows and the counts as many as the head counts (margin/p1 A: a click on a count steps the pile, the anchor let go as for the wheel).',
    (tester) async {
      await showElsewhere(tester, elsewhereBackend(14));
      final before = stepOf(tester);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(elsewhereCard(12)));
      await tester.pump(Motion.cardRest);
      await settle(tester);
      await mouse.moveTo(tester.getCenter(farRow));
      await settle(tester);

      final at = tester.getCenter(farRow);
      await mouse.down(at);
      await mouse.up();
      await settle(tester);

      final after = stepOf(tester);
      expect(
        (
          total: after.total,
          far: after.far,
          near: after.near,
          first: after.shown.first,
        ),
        (
          total: 14,
          far: before.far! - 1,
          near: before.near + 1,
          first: before.shown.first - 1,
        ),
      );
    },
  );

  testWidgets(
    "Given v1 given the window, with fourteen notes of yours on its Try it state, which the page doesn't show, "
    "when its threads open beside it and the pile's count is clicked, "
    "then in every frame of its glide each of the fourteen cards shows whole or is counted, none drawn cut (decisions.md, *The margin's piles*: whole, never a sliver; page 89, rule 7).",
    (tester) async {
      await showElsewhere(tester, elsewhereBackend(14));

      await tester.tap(farRow);
      final frames = await eachFrame(tester, motionLimit, () {
        final step = stepOf(tester);
        return (
          total: step.total,
          cut: [
            for (var index = 0; index < 14; index++)
              if (elsewhereCard(index).hitTestable().evaluate().isNotEmpty &&
                  !step.shown.contains(index))
                index,
          ],
        );
      });

      expect(
        [
          for (final (at, frame) in frames.indexed)
            if (frame.total != 14 || frame.cut.isNotEmpty) '$at: $frame',
        ].join('; '),
        '',
      );
    },
  );

  testWidgets(
    "Given v1 given the window, with ten notes of yours on its Try it state, which the page doesn't show, six on rules above its view, taller and shorter cards in one pile, and one on a rule in its view, "
    "when its threads open beside it and the pile's count is clicked as many times as it counts, "
    'then each click brings one card in and pushes one out, whatever their heights, what shows and the counts always as many as the head counts (margin/p1 A; page 89, rule 7).',
    (tester) async {
      final web = elsewhereWeb()
        ..notePlaces.addAll({
          for (var index = 0; index < 6; index++)
            'r$index': Rect.fromLTWH(98, -240 + index * 30.0, 400, 22),
          'r6': const Rect.fromLTWH(98, 350, 400, 22),
        });
      await startWithPage(
        tester,
        notesElsewhereBackend([
          for (var index = 0; index < 10; index++) noteElsewhere(index),
          for (var index = 0; index < 7; index++) noteOn(index),
        ]),
        web,
      );
      await openPageExpanded(tester);
      await openThreads(tester);
      await letPageSettle(tester);
      final cards = {
        for (var index = 0; index < 10; index++)
          'step $index': elsewhereCard(index),
        for (var index = 0; index < 7; index++) 'rule $index': ruleCard(index),
      };

      final off = await _stepThrough(tester, cards, row: () => farRow);

      expect(off, '');
    },
  );

  testWidgets(
    "Given v1 given the full-HD window, its threads beside it, twenty-two notes on it: twelve on its rules, one every 100 pixels down a page 1,300 pixels tall, and ten on the Try it state, the page scrolled 500 pixels down, where the top's pile shows one card whole, "
    "when the pile's count is clicked, and clicked again before its glide ends, "
    "then in every frame of both glides what shows whole and what the rows count are as many as the head counts, each card once (decisions.md, *The margin's piles*: every card shows or is counted).",
    (tester) async {
      final web = await showManyNotes(tester);
      await scrollPage(tester, web, 500);
      final at = tester.getCenter(farRow);

      await tester.tapAt(at);
      final first = await eachFrame(
        tester,
        midMotion,
        () => _accounted(tester, allCards),
      );
      await tester.tapAt(at);
      final second = await eachFrame(
        tester,
        motionLimit,
        () => _accounted(tester, allCards),
      );

      expect(
        [
          for (final (at, frame) in [...first, ...second].indexed)
            if (frame.whole + frame.counted != 22) '$at: $frame',
        ].join('; '),
        '',
      );
    },
  );

  testWidgets(
    "Given v1 given the full-HD window, its threads beside it, twenty-two notes on it: twelve on its rules, one every 100 pixels down a page 1,300 pixels tall, and ten on the Try it state, "
    "when the count under the foot's pile is clicked as many times as it counts, "
    'then each click brings one card in from under it and counts the one it pushes out at the pile\'s near end, what shows and the counts always as many as the head counts (margin/p1 A: the foot\'s pile does the same).',
    (tester) async {
      await showManyNotes(tester);
      final cards = {
        for (var index = 0; index < elsewhereCount; index++)
          'step $index': elsewhereCard(index),
        for (var index = 0; index < ruleCount; index++)
          'rule $index': ruleCard(index),
      };

      final off = await _stepThrough(
        tester,
        cards,
        row: () => _lowestRow(tester),
      );

      expect(off, '');
    },
  );

  testWidgets(
    "Given v1 given the window, with fourteen notes of yours on its Try it state, which the page doesn't show, "
    'when its threads open beside it and the pointer rests on the middle card the pile shows, '
    "then the card grows in place, under the pointer, its whole height showing past the pile's room (margin/p1 A: a rest on a card in a pile is a rest as on any other).",
    (tester) async {
      await showElsewhere(tester, elsewhereBackend(14));
      final shown = shownOf(tester, 14);
      final card = elsewhereCard(shown[shown.length ~/ 2]);
      final stood = tester.getRect(card);

      final mouse = await mouseIn(tester);
      await mouse.moveTo(stood.center);
      await tester.pump(Motion.cardRest);
      await settle(tester);

      final peeks = tester.getRect(card);
      expect(
        (
          grew: peeks.height > stood.height,
          around: peeks.top <= stood.top && peeks.bottom >= stood.bottom,
          under: peeks.contains(stood.center),
          whole: showsWhole(tester, card),
        ),
        (grew: true, around: true, under: true, whole: true),
      );
    },
  );

  testWidgets(
    "Given v1 given the window, with fourteen notes of yours on its Try it state, which the page doesn't show, the nearest told in more words than the margin's room under its card holds, "
    'when its threads open beside it and the pointer rests on its card, the lowest the pile shows, '
    "then it shows whole, and what it pushes past the tabs is cut at their foot, nothing drawn under them (threads/p9 B).",
    (tester) async {
      await showElsewhere(
        tester,
        notesElsewhereBackend([
          for (var i = 0; i < 13; i++) noteElsewhere(i),
          noteElsewhere(13, words: _manyWords),
        ]),
      );
      final lowest = elsewhereCard(13);

      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getRect(lowest).center);
      await tester.pump(Motion.cardRest);
      await settle(tester);

      final foot = tabsFoot(tester);
      final parts = [
        for (final card in elsewhereCards(14))
          if (card.evaluate().isNotEmpty) card,
        for (final row in _rows.evaluate())
          find.byElementPredicate((each) => each == row),
      ];
      Rect drawnOf(Finder part) =>
          uncutOf(tester, part).intersect(tester.getRect(part));
      expect(
        (
          whole: showsWhole(tester, lowest),
          cut: parts.any(
            (part) =>
                tester.getRect(part).top < foot - .5 &&
                drawnOf(part).height > 0,
          ),
          under: parts
              .where(
                (part) =>
                    drawnOf(part).height > 0 && drawnOf(part).top < foot - .5,
              )
              .length,
        ),
        (whole: true, cut: true, under: 0),
      );
    },
  );

  testWidgets(
    "Given v1 given the window, P9 and P10 open on it, and your two open notes, none of their elements showing, P9's options told by more words than P10's, "
    'when its threads open beside it, the pointer rests in the middle of P9, then of P10, in turn, twelve times, and then leaves the margin, '
    'then at each rest every other card stands where it stood, pushed by that peek on its side, at each move the card the pointer comes onto stays where it stood, and once it leaves every card stands where it stood (threads.md, *Beside a page*: rests never drift the cards).',
    (tester) async {
      await startWithPage(tester, marginBackend(), elsewhereWeb());
      await openPageExpanded(tester);
      await openThreads(tester);
      await letPageSettle(tester);
      final cards = {'P9': p9Card, 'P10': p10Card, 'n1': n1Card, 'n4': n4Card};

      final off = await _restInTurn(
        tester,
        cards,
        first: 'P9',
        second: 'P10',
        rests: 12,
      );

      expect(off, '');
    },
  );

  testWidgets(
    "Given v1 given the window, with fourteen notes of yours on its Try it state, which the page doesn't show, the one on step 12 told in more words than its card shows at rest, "
    "when its threads open beside it, the pile's count is clicked once, the pointer rests in the middle of step 12's card, then of step 11's, in turn, twelve times, and then leaves the margin, "
    "then at each rest every other card the pile showed stands where it stood, pushed by that peek on its side, at each move the card the pointer comes onto stays where it stood, and once it leaves every card stands where it stood (threads.md, *Beside a page*: rests never drift the cards, those of a pile too; the map's ratchet).",
    (tester) async {
      await showElsewhere(
        tester,
        notesElsewhereBackend([
          for (var i = 0; i < 14; i++)
            noteElsewhere(i, words: i == 12 ? _manyWords : null),
        ]),
      );
      await tester.tap(farRow);
      await settle(tester);
      final cards = {
        for (final index in shownOf(tester, 14))
          'step $index': elsewhereCard(index),
      };

      final off = await _restInTurn(
        tester,
        cards,
        first: 'step 12',
        second: 'step 11',
        rests: 12,
      );

      expect(off, '');
    },
  );
}

/// How many of [cards] show whole, and how many the piles' rows count.
({int whole, int counted}) _accounted(
  WidgetTester tester,
  List<Finder> cards,
) => (
  whole: [
    for (final card in cards)
      if (card.evaluate().length == 1 && showsWhole(tester, card)) card,
  ].length,
  counted: [
    for (final shown in _rowsShown(tester)) shown.count,
  ].fold(0, (sum, count) => sum + count),
);

/// Clicks the pile's [row] as many times as it counts, and reads, by its
/// name, each click that brought in other than one of [cards] or pushed
/// out other than one, or after which what shows and what the rows count
/// came to other than all of them: none for a pile whose every step
/// brings one card in and pushes one out.
Future<String> _stepThrough(
  WidgetTester tester,
  Map<String, Finder> cards, {
  required Finder Function() row,
}) async {
  ({Set<String> shown, int counted}) sight() => (
    shown: {
      for (final MapEntry(:key, value: card) in cards.entries)
        if (card.evaluate().length == 1 && showsWhole(tester, card)) key,
    },
    counted: [
      for (final shown in _rowsShown(tester)) shown.count,
    ].fold(0, (sum, count) => sum + count),
  );
  final counts = int.parse(tester.widget<Text>(row()).data!.split(' ').first);
  final off = <String>[];
  var was = sight();
  if (was.shown.length + was.counted != cards.length) off.add('before: $was');
  for (var click = 0; click < counts; click++) {
    await tester.tap(row());
    await letPageSettle(tester);
    final now = sight();
    if (now.shown.difference(was.shown).length != 1 ||
        was.shown.difference(now.shown).length != 1 ||
        now.shown.length + now.counted != cards.length) {
      off.add('click $click: ${was.shown} -> $now');
    }
    was = now;
  }
  return off.join('; ');
}

/// The piles' row lowest down the margin that counts a card: the top
/// pile's near row, under its cards, in a margin with no pile at its foot;
/// the foot's pile's far row, under its cards, in one with it.
Finder _lowestRow(WidgetTester tester) {
  final rows = [
    for (final element in _rows.hitTestable().evaluate())
      find.byElementPredicate((each) => each == element),
  ]..sort((a, b) => tester.getRect(a).top.compareTo(tester.getRect(b).top));
  return rows.last;
}

/// Rests the pointer in the middle of [cards]' [first], then of [second], in
/// turn, [rests] times, then moves it out of the margin; and reads, by its
/// name, each card that moved as the pointer came onto it, each other card
/// that stood anywhere but where it stood before the first rest, pushed by
/// that peek on its side, and each that stood anywhere but there once the
/// pointer left: none for rests that never drift the cards.
Future<String> _restInTurn(
  WidgetTester tester,
  Map<String, Finder> cards, {
  required String first,
  required String second,
  required int rests,
}) async {
  final stood = {
    for (final MapEntry(:key, value: card) in cards.entries)
      key: tester.getRect(card),
  };
  final mouse = await mouseIn(tester);
  final off = <String>[];
  for (var rest = 0; rest < rests; rest++) {
    final name = rest.isEven ? first : second;
    final card = cards[name]!;
    final came = tester.getRect(card).top;
    await mouse.moveTo(tester.getRect(card).center);
    await tester.pump(Motion.cardRest ~/ 2);
    if (rest > 0 && (tester.getRect(card).top - came).abs() > .01) {
      off.add('move $rest: $name moved');
    }
    await tester.pump(Motion.cardRest);
    await settle(tester);
    final peek = tester.getRect(card);
    final its = stood[name]!;
    if (peek.height <= its.height) off.add('rest $rest on $name: no peek');
    for (final MapEntry(key: other, value: was) in stood.entries) {
      if (other == name) continue;
      final pushed = was.top > its.top
          ? was.top + (peek.bottom - its.bottom).clamp(0, double.infinity)
          : was.top + (peek.top - its.top).clamp(double.negativeInfinity, 0);
      if ((tester.getRect(cards[other]!).top - pushed).abs() > .01) {
        off.add('rest $rest on $name: $other');
      }
    }
  }
  await mouse.moveTo(Offset.zero);
  await settle(tester);
  for (final MapEntry(:key, value: card) in cards.entries) {
    if ((tester.getRect(card).top - stood[key]!.top).abs() > .01) {
      off.add('left: $key');
    }
  }
  return off.join('; ');
}

/// v1 seen, with [count] open notes of yours on its Try it state, which the
/// page doesn't show.
FakeBackend elsewhereBackend(int count) =>
    notesElsewhereBackend([for (var i = 0; i < count; i++) noteElsewhere(i)]);

/// v1 seen, with [notes], yours on its Try it state, which the page doesn't
/// show.
FakeBackend notesElsewhereBackend(List<PageEntry> notes) => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: notes,
  ),
);

/// A note's words, too many for the room under the lowest card of a pile
/// that fills the margin: a dozen sentences.
final _manyWords = List.filled(
  12,
  'This step says more than its card can show at rest.',
).join(' ');

/// A page web whose page shows none of its threads' elements, at its card's
/// state.
FakePageWeb elsewhereWeb() =>
    FakePageWeb()
      ..stateNames.addAll({'#d-card': 'From the card', '#d-tryit': 'Try it'});

/// v1 on [backend] given the window, or one [size], with [elsewhereWeb],
/// its threads beside it.
Future<void> showElsewhere(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = desktopDrawing,
}) async {
  await startWithPage(tester, backend, elsewhereWeb(), size: size);
  await openPageExpanded(tester);
  await openThreads(tester);
  await letPageSettle(tester);
}

/// The cards of the first [count] notes on Try it.
List<Finder> elsewhereCards(int count) => [
  for (var i = 0; i < count; i++) elsewhereCard(i),
];

/// Where the margin's tabs end, down the window.
double tabsFoot(WidgetTester tester) =>
    tester.getRect(inMargin(find.byType(ThreadsFilterTabs))).bottom;

/// The piles' rows that show, top down, each saying how many it counts.
final _rows = inMargin(find.textContaining(RegExp(r'^\d+ more$')));

/// The counts the piles' rows that show say, top down: "3, 1" for two.
String countsShown(WidgetTester tester) =>
    [for (final row in _rowsShown(tester)) row.count].join(', ');

/// The top pile's row at its far end, over its cards, while it shows.
Finder get farRow => _rows.hitTestable().first;

/// How many the top pile's far row says, while it shows; none once it
/// counts none.
int? farCount(WidgetTester tester) =>
    _farOf(_rowsShown(tester), _topOf(tester, shownOf(tester, 14)));

/// Of [rows], what the one over the highest card says: that card's top is
/// at [top].
int? _farOf(List<({double top, int count})> rows, double top) => switch (rows) {
  [final far, ...] when far.top < top => far.count,
  _ => null,
};

/// Of [rows], what the one under the highest card says: that card's top is
/// at [top].
int _nearOf(List<({double top, int count})> rows, double top) => switch (rows) {
  [..., final near] when near.top > top => near.count,
  _ => 0,
};

List<({double top, int count})> _rowsShown(WidgetTester tester) => [
  for (final element in _rows.hitTestable().evaluate())
    (
      top: rectOf(element).top,
      count: int.parse((element.widget as Text).data!.split(' ').first),
    ),
]..sort((a, b) => a.top.compareTo(b.top));

/// Where the highest of the cards of [shown] stands, by their index.
double _topOf(WidgetTester tester, List<int> shown) => [
  for (final index in shown) tester.getRect(elsewhereCard(index)).top,
].fold(double.infinity, (low, top) => top < low ? top : low);

/// The notes on Try it, of the first [count], whose cards show whole, by
/// their index.
List<int> shownOf(WidgetTester tester, int count) => [
  for (var i = 0; i < count; i++)
    if (elsewhereCard(i).evaluate().isNotEmpty &&
        showsWhole(tester, elsewhereCard(i)))
      i,
];

/// The fourteen notes' margin as it stands: which show whole, what the top
/// pile's rows count, all of them together, and whether a card that shows
/// stands under the tabs.
({List<int> shown, int? far, int near, int total, bool under}) stepOf(
  WidgetTester tester,
) {
  final shown = shownOf(tester, 14);
  final top = _topOf(tester, shown);
  final rows = _rowsShown(tester);
  final far = _farOf(rows, top);
  final near = _nearOf(rows, top);
  return (
    shown: shown,
    far: far,
    near: near,
    total: shown.length + (far ?? 0) + near,
    under: top < tabsFoot(tester),
  );
}
