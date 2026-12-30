import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/motion.dart';
import '../support/side_lines.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import 'state_today_test.dart' show openToday;

// Next on Today and Next (state.md, *Today and Next*; design page 47's
// `#next-a` and `#next-alone`; state-r3/p2 A): each lane names its next
// unit, the coordinator's holds the land queue, and Next › over the Next
// column opens the queues alone, a row a unit.

/// Sync v2's state with three units in the implementer's queue: Batch
/// retries, Schema export and Offline banner wraps.
final threeQueued = StatePage.today.copyWith(
  units: [
    for (final unit in StatePage.today.units)
      if (unit.name != StatePage.csvUnit.name) unit,
  ],
);

/// Sync v2's land queue with Crash on an empty table's land waiting its
/// turn, its check not started yet, and the six after it.
final noneChecked = StatePage.landing.copyWith(
  lands: [
    StatePage.land([StatePage.emptyTableUnit], queued: StatePage.at(17, 30)),
    ...StatePage.landing.lands.skip(1),
  ],
);

/// Sync v2's land queue once Crash on an empty table landed, the six after
/// it waiting still.
final emptyTableLanded = StatePage.landing.copyWith(
  lands: StatePage.landing.lands.skip(1).toList(),
);

/// Sync v2's land queue with Crash on an empty table and Retry jitter
/// landing together, checked since 18:40, then the five lands after them,
/// Upload resume's first, waiting their turn: six lands of seven units.
final landingTogether = StatePage.landing.copyWith(
  lands: [
    StatePage.land(
      [StatePage.emptyTableUnit, StatePage.retryJitterUnit],
      queued: StatePage.at(17, 30),
      checking: StatePage.at(18, 40),
    ),
    ...StatePage.landing.lands.skip(2),
  ],
);

/// Sync v2's state with Batch retries alone in the implementer's queue.
final batchRetriesAlone = StatePage.today.copyWith(
  units: [StatePage.batchRetriesUnit],
);

/// Whether [words] in Today and Next are drawn heavier than [than].
bool heavier(WidgetTester tester, String words, {required String than}) =>
    _weightOf(tester, words).value > _weightOf(tester, than).value;

/// The weight [words] in Today and Next are drawn in.
FontWeight _weightOf(WidgetTester tester, String words) {
  final text = tester
      .renderObject<RenderParagraph>(
        inToday(find.text(words, findRichText: true)),
      )
      .text;
  var weight = text.style?.fontWeight;
  text.visitChildren((span) {
    weight = span.style?.fontWeight ?? weight;
    return true;
  });
  return weight ?? FontWeight.normal;
}

/// How far, in points, the line at now stands from the right of Today and
/// Next in design page 47's `#next-a` (round3.html's `.tn`, 120 + 326 + the
/// rest, 190, inside its panel's 12 each side): the app's Today and Next
/// keeps the same 12 at the panel's right.
const drawnNowFromRight = 190.0;

/// The line Next › over the Next column stands in at rest: the colour of
/// the outline drawn over it.
Color? nextOutline(WidgetTester tester) {
  final outline = tester.widget<DecoratedBox>(
    find
        .ancestor(
          of: nextOverColumn,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.position == DecorationPosition.foreground,
          ),
        )
        .first,
  );
  return (outline.decoration as BoxDecoration).border?.top.color;
}

/// The words shown under the bars on the lane headed [lane], asked for fixes
/// and re-review, each by its words and its place among them, with where
/// it stands.
Map<(String, int), Rect> barWordsOn(WidgetTester tester, String lane) {
  final head = tester.getCenter(inToday(find.text(lane))).dy;
  final shown = inToday(
    find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          (widget.data == 'asked for fixes' || widget.data == 're-review'),
    ),
  );
  return {
    for (var each = 0; each < shown.evaluate().length; each++)
      if ((tester.getCenter(shown.at(each)).dy - head).abs() <
          TodayAndNext.lane / 2)
        (tester.widget<Text>(shown.at(each)).data!, each): tester.getRect(
          shown.at(each),
        ),
  };
}

/// How many pairs of [rects] stand over each other.
int overlapping(List<Rect> rects) => [
  for (var one = 0; one < rects.length; one++)
    for (var other = one + 1; other < rects.length; other++)
      if (rects[one].overlaps(rects[other])) (one, other),
].length;

/// The words of the row of the unit titled [title] in Next alone that say
/// [words].
Finder rowSays(String title, String words) =>
    find.descendant(of: nextRowOf(title), matching: find.text(words));

void main() {
  group(
    "Given Sync v2 with three units in the implementer's queue, in a window 1052 wide, where Next has no room for a whole block beside its count, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: threeQueued));

      testWidgets(
        'when it shows, '
        "then the implementer's Next names Batch retries, its first, with +2 (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend, window: const Size(1052, 800));

          expect(
            (
              shown: nextOn(tester, 'implementer').join(', '),
              more: onLane(tester, inToday(find.text('+2')), 'implementer'),
            ),
            (shown: 'Batch retries', more: true),
          );
        },
      );

      testWidgets(
        'when it shows, '
        "then Batch retries' block stands before +2, apart from it, and both stand inside Today and Next (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend, window: const Size(1052, 800));

          final block = tester.getRect(nextBlockOf('Batch retries'));
          final more = tester.getRect(inToday(find.text('+2')));
          final today = tester.getRect(find.byType(TodayAndNext));

          expect(
            (apart: block.right < more.left, inside: more.right <= today.right),
            (apart: true, inside: true),
          );
        },
      );
    },
  );

  group(
    "Given Sync v2 with its land queue, Crash on an empty table's land checked since 18:40 and six more waiting, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.landing));

      testWidgets(
        'when it shows, '
        "then the coordinator's Next holds Crash on an empty table, ringed, and +6 (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend);

          expect(
            (
              shown: nextOn(tester, 'Sync v2').join(', '),
              ringed: tester
                  .widget<NextBlock>(nextBlockOf('Crash on an empty table'))
                  .ringed,
              more: onLane(tester, inToday(find.text('+6')), 'Sync v2'),
            ),
            (shown: 'Crash on an empty table', ringed: true, more: true),
          );
        },
      );

      testWidgets(
        'when you click Next › over the Next column, '
        "then the queues show alone, To land's rows first in their order, then the implementer's, the day gone (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend);

          await tapAndLetEnd(tester, nextOverColumn);

          expect(
            (
              rows: nextRowsInOrder(tester).join(', '),
              bars: find.byType(TodayBar).evaluate().length,
            ),
            (
              rows:
                  'Crash on an empty table, Retry jitter, Upload resume, '
                  'Delta sync, Conflict log, Batch retries, Schema export, '
                  'Offline banner wraps, Export to CSV',
              bars: 0,
            ),
          );
        },
      );

      testWidgets(
        'when you click Next › over the Next column, '
        'then To land counts 7 on its head, and its rows end with and 2 more, the oldest waiting 9 h (state-r3/p2 A).',
        (tester) async {
          await openToday(tester, backend);

          await tapAndLetEnd(tester, nextOverColumn);
          final head = tester.getRect(inToday(find.text('To land')));
          final count = tester.getRect(inToday(find.text('7')));
          final more = tester.getRect(
            inToday(find.text('and 2 more, the oldest waiting 9 h')),
          );
          final fifth = tester.getRect(nextRowOf('Conflict log'));

          expect(
            (
              countOnHead: (count.center.dy - head.center.dy).abs() < 1,
              countAfter: count.left > head.right,
              moreUnderRows: more.top >= fifth.bottom,
            ),
            (countOnHead: true, countAfter: true, moreUnderRows: true),
          );
        },
      );

      testWidgets(
        'when you click Next › over the Next column, '
        "then Crash on an empty table's row says checked since 18:40, and Retry jitter's waits 1 h (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend);

          await tapAndLetEnd(tester, nextOverColumn);

          expect(
            (
              checked: rowSays(
                'Crash on an empty table',
                'checked since 18:40',
              ).evaluate().length,
              waits: rowSays('Retry jitter', 'waits 1 h').evaluate().length,
            ),
            (checked: 1, waits: 1),
          );
        },
      );

      testWidgets(
        'when you click Next › over the Next column, '
        "then Crash on an empty table's row alone is ringed (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend);

          await tapAndLetEnd(tester, nextOverColumn);

          expect(
            [
              for (final row in tester.widgetList<NextRow>(
                find.byType(NextRow),
              ))
                if (row.ringed) row.unit.title,
            ],
            ['Crash on an empty table'],
          );
        },
      );

      testWidgets(
        "when you click Next › over the Next column and Upload resume's row after it, "
        'then its card shows it, passed, to land (state-r3/p2 A).',
        (tester) async {
          await openToday(tester, backend);

          await tapAndLetEnd(tester, nextOverColumn);
          await tapAndLetEnd(tester, nextRowOf('Upload resume'));

          expect(
            [
              for (final words in [
                'Upload resume',
                'Passed, to land · a feature',
              ])
                onCard(find.text(words)).evaluate().length,
            ],
            [1, 1],
          );
        },
      );

      testWidgets('when you choose Next on the selector, '
          "then the queues show alone, To land's first (state-r3/p2 A).", (
        tester,
      ) async {
        await openToday(tester, backend);

        await tapAndLetEnd(tester, zoomTab('Next'));

        expect(nextRowsInOrder(tester).first, 'Crash on an empty table');
      });

      testWidgets(
        'when it shows, '
        "then the implementer's name stands nearer its lane's top line than the line under it.",
        (tester) async {
          await openToday(tester, backend);

          final lane = tester.getRect(
            find.byKey(TodayAndNext.dayOf('implementer')),
          );
          final name = tester.getCenter(inToday(find.text('implementer')));

          expect(name.dy - lane.top < lane.bottom - name.dy, isTrue);
        },
      );

      testWidgets(
        'when you click Next › over the Next column, '
        "then To land's word and the implementer's name are drawn heavier than their counts.",
        (tester) async {
          await openToday(tester, backend);

          await tapAndLetEnd(tester, nextOverColumn);

          expect(
            (
              toLand: heavier(tester, 'To land', than: '7'),
              implementer: heavier(tester, 'implementer', than: '4'),
            ),
            (toLand: true, implementer: true),
          );
        },
      );

      testWidgets(
        'when you click Next › over the Next column, '
        "then Batch retries' marker stands under the implementer's name, its face over them smaller than its lane's was.",
        (tester) async {
          await openToday(tester, backend);
          final onLane = tester.getSize(laneFaceOf(StatePage.implementer.id));

          await tapAndLetEnd(tester, nextOverColumn);
          final face = tester.getSize(laneFaceOf(StatePage.implementer.id));
          final name = tester.getRect(inToday(find.text('implementer')));
          final marker = tester.getRect(
            find
                .descendant(
                  of: nextRowOf('Batch retries'),
                  matching: find.byType(Glyph),
                )
                .first,
          );

          expect(
            (
              under: (marker.left - name.left).abs() < 1,
              smaller: face.width < onLane.width,
            ),
            (under: true, smaller: true),
          );
        },
      );

      testWidgets(
        'when you click Next › over the Next column, '
        "then Retry jitter's row, a line of title, stands a row's least tall, from where Crash on an empty table's ends.",
        (tester) async {
          await openToday(tester, backend);

          await tapAndLetEnd(tester, nextOverColumn);
          final crash = tester.getRect(nextRowOf('Crash on an empty table'));
          final retry = tester.getRect(nextRowOf('Retry jitter'));
          final tall = tester.getSize(nextRowOf('Retry jitter')).height;

          expect(
            (
              tall: (tall - NextRow.least).abs() < .01,
              touching: (retry.top - crash.bottom).abs() < .01,
            ),
            (tall: true, touching: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2 with its land queue, Crash on an empty table's land first and its check not started yet, its state open, "
    'when it shows, '
    "then the coordinator's Next holds Crash on an empty table, not ringed, and +6.",
    (tester) async {
      await openToday(tester, StatePage.backend(state: noneChecked));

      expect(
        (
          shown: nextOn(tester, 'Sync v2').join(', '),
          ringed: tester
              .widget<NextBlock>(nextBlockOf('Crash on an empty table'))
              .ringed,
          more: onLane(tester, inToday(find.text('+6')), 'Sync v2'),
        ),
        (shown: 'Crash on an empty table', ringed: false, more: true),
      );
    },
  );

  testWidgets(
    "Given Sync v2 with Schema export held in the implementer's queue, its state open, "
    'when you click Next › over the Next column, '
    "then Schema export's row says held.",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              for (final unit in StatePage.today.units)
                if (unit.name == StatePage.schemaUnit.name)
                  StatePage.unit(
                    unit.name,
                    unit.title,
                    status: UnitStatus.held,
                    place: unit.place,
                    item: unit.item,
                    steps: unit.steps,
                  )
                else
                  unit,
            ],
          ),
        ),
      );

      await tapAndLetEnd(tester, nextOverColumn);

      expect(rowSays('Schema export', 'held'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Sync v2 with Schema export held in the implementer's queue until A3 lands, its state open, "
    'when you click Next › over the Next column, '
    "then Schema export's row says held until A3 lands (S407).",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              for (final unit in StatePage.today.units)
                if (unit.name == StatePage.schemaUnit.name)
                  StatePage.unit(
                    unit.name,
                    unit.title,
                    status: UnitStatus.held,
                    heldUntil: 'A3',
                    place: unit.place,
                    item: unit.item,
                    steps: unit.steps,
                  )
                else
                  unit,
            ],
          ),
        ),
      );

      await tapAndLetEnd(tester, nextOverColumn);

      expect(rowSays('Schema export', 'held until A3 lands'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Sync v2 with Schema export queued in the implementer's queue after A3's land, its state open, "
    'when you click Next › over the Next column, '
    "then Schema export's row says after A3 lands (S407).",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              for (final unit in StatePage.today.units)
                if (unit.name == StatePage.schemaUnit.name)
                  StatePage.unit(
                    unit.name,
                    unit.title,
                    status: UnitStatus.queued,
                    afterLand: 'A3',
                    place: unit.place,
                    item: unit.item,
                    steps: unit.steps,
                  )
                else
                  unit,
            ],
          ),
        ),
      );

      await tapAndLetEnd(tester, nextOverColumn);

      expect(rowSays('Schema export', 'after A3 lands'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Sync v2 with Schema export queued in the implementer's queue after A3's land, its state open on Next › over the Next column, "
    "when A3's land ends and the state tells Schema export again, waiting for no land, "
    "then Schema export's row says nothing after its title (S407).",
    (tester) async {
      final waiting = StatePage.today.copyWith(
        units: [
          for (final unit in StatePage.today.units)
            if (unit.name == StatePage.schemaUnit.name)
              StatePage.unit(
                unit.name,
                unit.title,
                status: UnitStatus.queued,
                afterLand: 'A3',
                place: unit.place,
                item: unit.item,
                steps: unit.steps,
              )
            else
              unit,
        ],
      );
      final backend = StatePage.backend(state: waiting);
      await openToday(tester, backend);
      await tapAndLetEnd(tester, nextOverColumn);

      backend.tellState(StatePage.syncV2.id, StatePage.today);
      await deliver(tester);
      await letMotionEnd(tester);

      expect(tester.widget<NextRow>(nextRowOf('Schema export')).words, '');
    },
  );

  testWidgets(
    "Given Sync v2 with Schema export held and Batch retries queued in the implementer's queue, neither naming a land, as a server before S407 sends them, its state open, "
    'when you click Next › over the Next column, '
    "then Schema export's row says held and Batch retries' row says nothing after its title.",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              for (final unit in StatePage.today.units)
                if (unit.name == StatePage.schemaUnit.name)
                  StatePage.unit(
                    unit.name,
                    unit.title,
                    status: UnitStatus.held,
                    place: unit.place,
                    item: unit.item,
                    steps: unit.steps,
                  )
                else
                  unit,
            ],
          ),
        ),
      );

      await tapAndLetEnd(tester, nextOverColumn);

      expect(
        (
          schema: tester.widget<NextRow>(nextRowOf('Schema export')).words,
          batch: tester.widget<NextRow>(nextRowOf('Batch retries')).words,
        ),
        (schema: 'held', batch: ''),
      );
    },
  );

  testWidgets(
    "Given Sync v2 with its land queue, the check of Crash on an empty table's land saying nothing new since 14:05, its state open, "
    'when you click Next › over the Next column, '
    "then Crash on an empty table's row, still ringed, says so beside its title, and Retry jitter's still waits (S905).",
    (tester) async {
      await openToday(tester, StatePage.backend(state: StatePage.landingQuiet));

      await tapAndLetEnd(tester, nextOverColumn);
      final title = tester.getRect(
        rowSays('Crash on an empty table', 'Crash on an empty table'),
      );
      final says = tester.getRect(
        rowSays(
          'Crash on an empty table',
          'Nothing new from its check since 14:05',
        ),
      );

      expect(
        (
          ringed: tester
              .widget<NextRow>(nextRowOf('Crash on an empty table'))
              .ringed,
          beside: says.left >= title.right && says.top < title.bottom,
          waits: rowSays('Retry jitter', 'waits 1 h').evaluate().length,
        ),
        (ringed: true, beside: true, waits: 1),
      );
    },
  );

  group("Given Sync v2 with its land queue, its state open on Next,", () {
    late FakeBackend backend;

    setUp(() => backend = StatePage.backend(state: StatePage.landing));

    testWidgets(
      'when Crash on an empty table lands and half a short motion passes, '
      'then its row is folding away.',
      (tester) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, nextOverColumn);

        backend.tellState(StatePage.syncV2.id, emptyTableLanded);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          openedOf(tester, nextRowOf('Crash on an empty table')),
          inExclusiveRange(0, 1),
        );
      },
    );

    testWidgets(
      "when Crash on an empty table lands and motion.md's limit passes, "
      'then its row is gone, Retry jitter first.',
      (tester) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, nextOverColumn);

        backend.tellState(StatePage.syncV2.id, emptyTableLanded);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          (
            gone: nextRowOf('Crash on an empty table').evaluate().length,
            first: nextRowsInOrder(tester).first,
          ),
          (gone: 0, first: 'Retry jitter'),
        );
      },
    );
  });

  group(
    "Given Sync v2 with Crash on an empty table's land alone in its land queue, its state open on Next,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.landing.copyWith(
            lands: StatePage.landing.lands.take(1).toList(),
          ),
        ),
      );

      testWidgets(
        "when Retry jitter's land is queued and half a short motion passes, "
        'then its row is opening in.',
        (tester) async {
          await openToday(tester, backend);
          await tapAndLetEnd(tester, nextOverColumn);

          backend.tellState(
            StatePage.syncV2.id,
            StatePage.landing.copyWith(
              lands: StatePage.landing.lands.take(2).toList(),
            ),
          );
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            openedOf(tester, nextRowOf('Retry jitter')),
            inExclusiveRange(0, 1),
          );
        },
      );

      testWidgets(
        "when Retry jitter's land is queued and motion.md's limit passes, "
        'then its row stands open.',
        (tester) async {
          await openToday(tester, backend);
          await tapAndLetEnd(tester, nextOverColumn);

          backend.tellState(
            StatePage.syncV2.id,
            StatePage.landing.copyWith(
              lands: StatePage.landing.lands.take(2).toList(),
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(openedOf(tester, nextRowOf('Retry jitter')), 1);
        },
      );
    },
  );

  testWidgets(
    'Given reduced motion and Sync v2 with its land queue, its state open on Next, '
    'when Crash on an empty table lands and a frame passes, '
    'then its row is gone at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = StatePage.backend(state: StatePage.landing);
      await openToday(tester, backend);
      await tapAndLetEnd(tester, nextOverColumn);

      backend.tellState(StatePage.syncV2.id, emptyTableLanded);
      await deliver(tester);
      await tester.pump();

      expect(nextRowOf('Crash on an empty table'), findsNothing);
    },
  );

  group("Given Sync v2 with its land queue, its state open,", () {
    late FakeBackend backend;

    setUp(() => backend = StatePage.backend(state: StatePage.landing));

    testWidgets(
      'when Crash on an empty table lands and half a short motion passes, '
      "then its block on the coordinator's lane is folding away.",
      (tester) async {
        await openToday(tester, backend);

        backend.tellState(StatePage.syncV2.id, emptyTableLanded);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          openedOf(tester, nextBlockOf('Crash on an empty table')),
          inExclusiveRange(0, 1),
        );
      },
    );

    testWidgets(
      "when Crash on an empty table lands and motion.md's limit passes, "
      "then the coordinator's Next holds Retry jitter, and +5.",
      (tester) async {
        await openToday(tester, backend);

        backend.tellState(StatePage.syncV2.id, emptyTableLanded);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          (
            shown: nextOn(tester, 'Sync v2').join(', '),
            more: onLane(tester, inToday(find.text('+5')), 'Sync v2'),
          ),
          (shown: 'Retry jitter', more: true),
        );
      },
    );
  });

  testWidgets(
    "Given Sync v2 with its land queue, Crash on an empty table's land checked since 18:40 and six more waiting, in a window 1600 wide, where Next has room for several blocks, its state open, "
    'when it shows, '
    "then the coordinator's Next holds Crash on an empty table alone, and +6 (state-r3/p2 A).",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: StatePage.landing),
        window: const Size(1600, 800),
      );

      expect(
        (
          shown: nextOn(tester, 'Sync v2').join(', '),
          more: onLane(tester, inToday(find.text('+6')), 'Sync v2'),
        ),
        (shown: 'Crash on an empty table', more: true),
      );
    },
  );

  group(
    "Given Sync v2 with Crash on an empty table and Retry jitter landing together, checked since 18:40, then five lands waiting, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: landingTogether));

      testWidgets(
        'when it shows, '
        "then the coordinator's Next holds Crash on an empty table, ringed, and +5, a land each.",
        (tester) async {
          await openToday(tester, backend);

          expect(
            (
              shown: nextOn(tester, 'Sync v2').join(', '),
              ringed: tester
                  .widget<NextBlock>(nextBlockOf('Crash on an empty table'))
                  .ringed,
              more: onLane(tester, inToday(find.text('+5')), 'Sync v2'),
            ),
            (shown: 'Crash on an empty table', ringed: true, more: true),
          );
        },
      );

      testWidgets('when you click Next › over the Next column, '
          'then To land counts 6 on its head, a land each.', (tester) async {
        await openToday(tester, backend);

        await tapAndLetEnd(tester, nextOverColumn);
        final head = tester.getRect(inToday(find.text('To land')));
        final count = tester.getRect(inToday(find.text('6')));

        expect(
          (
            countOnHead: (count.center.dy - head.center.dy).abs() < 1,
            countAfter: count.left > head.right,
          ),
          (countOnHead: true, countAfter: true),
        );
      });

      testWidgets(
        'when you click Next › over the Next column, '
        "then To land shows the rows of five lands, Batch metrics' last, then the implementer's.",
        (tester) async {
          await openToday(tester, backend);

          await tapAndLetEnd(tester, nextOverColumn);

          expect(nextRowsInOrder(tester).take(7), [
            'Crash on an empty table',
            'Retry jitter',
            'Upload resume',
            'Delta sync',
            'Conflict log',
            'Batch metrics',
            'Batch retries',
          ]);
        },
      );

      testWidgets('when you click Next › over the Next column, '
          "then To land's rows end with and 1 more, the oldest waiting 8 h.", (
        tester,
      ) async {
        await openToday(tester, backend);

        await tapAndLetEnd(tester, nextOverColumn);
        final more = tester.getRect(
          inToday(find.text('and 1 more, the oldest waiting 8 h')),
        );
        final fifth = tester.getRect(nextRowOf('Batch metrics'));

        expect(more.top >= fifth.bottom, isTrue);
      });

      testWidgets(
        'when you click Next › over the Next column, '
        "then Crash on an empty table's and Retry jitter's rows alone are ringed, each checked since 18:40.",
        (tester) async {
          await openToday(tester, backend);

          await tapAndLetEnd(tester, nextOverColumn);

          expect(
            [
              for (final row in tester.widgetList<NextRow>(
                find.byType(NextRow),
              ))
                if (row.ringed) '${row.unit.title}: ${row.words}',
            ],
            [
              'Crash on an empty table: checked since 18:40',
              'Retry jitter: checked since 18:40',
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2 with Batch retries alone in the implementer's queue, in a window 800 wide, where Next has no room for a whole block, its state open, "
    'when it shows, '
    "then the implementer's Next names Batch retries, with no count.",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: batchRetriesAlone),
        window: const Size(800, 800),
      );

      expect(
        (
          shown: nextOn(tester, 'implementer').join(', '),
          more: inToday(find.text('+1')).evaluate().length,
        ),
        (shown: 'Batch retries', more: 0),
      );
    },
  );

  testWidgets(
    "Given Sync v2 with Batch retries alone in the implementer's queue, in a window 800 wide, where Next's column has no room for Next › beside now's time whole, its state open, "
    'when you click Next › over the Next column, '
    "then the queues show alone, Batch retries' row among them (state-r3/p2 A).",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: batchRetriesAlone),
        window: const Size(800, 800),
      );

      await tapAndLetEnd(tester, nextOverColumn);

      expect(
        (
          row: nextRowOf('Batch retries').evaluate().length,
          bars: find.byType(TodayBar).evaluate().length,
        ),
        (row: 1, bars: 0),
      );
    },
  );

  testWidgets(
    "Given Sync v2 with Batch retries alone in the implementer's queue, in a window 800 wide, its state open, "
    "when Schema export joins the implementer's queue, "
    "then the implementer's Next still names Batch retries, +1 after its block, level with it (state-r3/p2 A).",
    (tester) async {
      final backend = StatePage.backend(state: batchRetriesAlone);
      await openToday(tester, backend, window: const Size(800, 800));

      backend.tellState(
        StatePage.syncV2.id,
        batchRetriesAlone.copyWith(
          units: [StatePage.batchRetriesUnit, StatePage.schemaUnit],
        ),
      );
      await deliver(tester);
      await letMotionEnd(tester);
      final block = tester.getRect(nextBlockOf('Batch retries'));
      final more = tester.getRect(inToday(find.text('+1')));

      expect(
        (
          shown: nextOn(tester, 'implementer').join(', '),
          after: more.left >= block.right,
          level: (more.center.dy - block.center.dy).abs() < 1,
        ),
        (shown: 'Batch retries', after: true, level: true),
      );
    },
  );

  testWidgets(
    "Given Sync v2 with Batch retries and Schema export in the implementer's queue, in a window 800 wide, its state open, "
    'when you widen the rail 32 px, '
    "then the implementer's Next still names Batch retries, with +1 (state-r3/p2 A).",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(
          state: batchRetriesAlone.copyWith(
            units: [StatePage.batchRetriesUnit, StatePage.schemaUnit],
          ),
        ),
        window: const Size(800, 800),
      );

      await dragMouse(tester, railLineOf(tester), 32);
      await letMotionEnd(tester);

      expect(
        (
          shown: nextOn(tester, 'implementer').join(', '),
          more: onLane(tester, inToday(find.text('+1')), 'implementer'),
        ),
        (shown: 'Batch retries', more: true),
      );
    },
  );

  testWidgets(
    "Given Sync v2 with Batch retries alone in the implementer's queue, in a window 768 wide, where the day takes its least room, its state open, "
    'when it shows, '
    "then the implementer's Next names Batch retries.",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: batchRetriesAlone),
        window: const Size(768, 800),
      );

      expect(nextOn(tester, 'implementer'), ['Batch retries']);
    },
  );

  testWidgets(
    "Given Sync v2 with Batch retries alone in the implementer's queue, in a window 827 wide, where its block takes the lane's room, its state open, "
    "when Schema export joins the implementer's queue and its block's move runs frame by frame, "
    "then +1 stood inside the implementer's Next lane on every frame, after Batch retries' block.",
    (tester) async {
      final backend = StatePage.backend(state: batchRetriesAlone);
      await openToday(tester, backend, window: const Size(827, 800));
      final lane = find.byKey(TodayAndNext.nextOf('implementer'));
      final more = find.descendant(of: lane, matching: find.text('+1'));

      backend.tellState(
        StatePage.syncV2.id,
        batchRetriesAlone.copyWith(
          units: [StatePage.batchRetriesUnit, StatePage.schemaUnit],
        ),
      );
      await deliver(tester);
      final frames = <({bool inside, bool after})>[];
      for (
        var passed = Duration.zero;
        passed <= motionLimit;
        passed += const Duration(milliseconds: 16)
      ) {
        final count = tester.getRect(more);
        frames.add((
          inside: count.right <= tester.getRect(lane).right,
          after:
              count.left >= tester.getRect(nextBlockOf('Batch retries')).right,
        ));
        await tester.pump(const Duration(milliseconds: 16));
      }

      expect(frames.toSet(), {(inside: true, after: true)});
    },
  );

  testWidgets(
    "Given Sync v2 with its land queue and four units in the implementer's queue, in a window 700 wide, the narrowest whose chat lays out its state on the desktop, its state open, "
    'when it shows, '
    "then the coordinator's Next names Crash on an empty table with +6, and the implementer's Batch retries with +3 (state-r3/p2 A).",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: StatePage.landing),
        window: const Size(700, 800),
      );

      expect(
        (
          coordinator: nextOn(tester, 'Sync v2').join(', '),
          landsMore: onLane(tester, inToday(find.text('+6')), 'Sync v2'),
          implementer: nextOn(tester, 'implementer').join(', '),
          unitsMore: onLane(tester, inToday(find.text('+3')), 'implementer'),
        ),
        (
          coordinator: 'Crash on an empty table',
          landsMore: true,
          implementer: 'Batch retries',
          unitsMore: true,
        ),
      );
    },
  );

  testWidgets(
    "Given reduced motion and Sync v2 with Batch retries and Schema export in the implementer's queue, in a window 827 wide, its state open, "
    'when Schema export leaves the queue, a frame passes, then the rest of the motion, '
    "then Batch retries' block stood at its width alone on that frame.",
    (tester) async {
      setReducedMotion(tester);
      final backend = StatePage.backend(
        state: batchRetriesAlone.copyWith(
          units: [StatePage.batchRetriesUnit, StatePage.schemaUnit],
        ),
      );
      await openToday(tester, backend, window: const Size(827, 800));
      final block = nextBlockOf('Batch retries');

      backend.tellState(StatePage.syncV2.id, batchRetriesAlone);
      await deliver(tester);
      await tester.pump();
      final firstFrame = tester.getSize(block).width;
      await letMotionEnd(tester);
      final alone = tester.getSize(block).width;

      expect(firstFrame, alone);
    },
  );

  testWidgets(
    "Given Sync v2 with Batch retries and Schema export in the implementer's queue, in a window 827 wide, where Batch retries' block narrows beside +1, its state open, "
    'when Schema export leaves the queue, half a short motion passes, then the rest of it, '
    "then at half the motion Batch retries' block stood wider than beside +1 and narrower than once alone.",
    (tester) async {
      final both = batchRetriesAlone.copyWith(
        units: [StatePage.batchRetriesUnit, StatePage.schemaUnit],
      );
      final backend = StatePage.backend(state: both);
      await openToday(tester, backend, window: const Size(827, 800));
      final block = nextBlockOf('Batch retries');

      final beside = tester.getSize(block).width;
      backend.tellState(StatePage.syncV2.id, batchRetriesAlone);
      await deliver(tester);
      await tester.pump(midMotion);
      final midway = tester.getSize(block).width;
      await letMotionEnd(tester);
      final alone = tester.getSize(block).width;

      expect(midway, inExclusiveRange(beside, alone));
    },
  );

  testWidgets(
    "Given Sync v2 with three units in the implementer's queue, in a window 1052 wide, its state open, "
    'when it shows, '
    "then Next's head is Next ›, a button.",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: threeQueued),
        window: const Size(1052, 800),
      );

      expect(
        find.ancestor(of: nextOverColumn, matching: find.byType(Button)),
        findsOneWidget,
      );
    },
  );

  group(
    "Given Sync v2 with Batch retries alone in the implementer's queue, in a window 827 wide, where Next has no room for a whole block, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: batchRetriesAlone));

      testWidgets('when Batch retries starts and half a short motion passes, '
          'then its block is folding away.', (tester) async {
        await openToday(tester, backend, window: const Size(827, 800));

        backend.tellState(
          StatePage.syncV2.id,
          batchRetriesAlone.copyWith(
            units: [
              StatePage.unit(
                StatePage.batchRetriesUnit.name,
                StatePage.batchRetriesUnit.title,
                status: UnitStatus.working,
                place: StatePage.batchRetriesUnit.place,
              ),
            ],
          ),
        );
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          openedOf(tester, nextBlockOf('Batch retries')),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets("when Batch retries starts and motion.md's limit passes, "
          'then its block is gone.', (tester) async {
        await openToday(tester, backend, window: const Size(827, 800));

        backend.tellState(
          StatePage.syncV2.id,
          batchRetriesAlone.copyWith(
            units: [
              StatePage.unit(
                StatePage.batchRetriesUnit.name,
                StatePage.batchRetriesUnit.title,
                status: UnitStatus.working,
                place: StatePage.batchRetriesUnit.place,
              ),
            ],
          ),
        );
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(nextBlockOf('Batch retries'), findsNothing);
      });
    },
  );

  testWidgets(
    "Given Sync v2 with Crash on an empty table's land checked since 23:55, at 00:05 the day after, its state open, "
    'when you click Next › over the Next column, '
    'then its row says checked since yesterday 23:55.',
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(
          state: StatePage.landing.copyWith(
            lands: [
              StatePage.land(
                [StatePage.emptyTableUnit],
                queued: StatePage.at(23, 50),
                checking: StatePage.at(23, 55),
              ),
            ],
          ),
        ),
        at: StatePage.at(24, 5),
      );

      await tapAndLetEnd(tester, nextOverColumn);

      expect(
        rowSays('Crash on an empty table', 'checked since yesterday 23:55'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Sync v2 with its land queue, Crash on an empty table's land first and its check not started yet, its state open, "
    "when Crash on an empty table's check starts, the units as they were, "
    "then of the bars, blocks and marks only Crash on an empty table's block builds again, ringed.",
    (tester) async {
      final backend = StatePage.backend(state: noneChecked);
      await openToday(tester, backend);

      final built = await builtOf<Widget>(() async {
        backend.tellState(StatePage.syncV2.id, StatePage.landing);
        await deliver(tester);
        await letMotionEnd(tester);
      });

      expect(
        {
          for (final widget in built)
            ?switch (widget) {
              TodayBar(:final span) => 'bar ${span.unit.title}',
              NextBlock(:final unit, :final ringed) =>
                'block ${unit.title}${ringed ? ', ringed' : ''}',
              TodayMarkView(:final mark) =>
                'mark ${mark.unit?.title ?? mark.label}',
              _ => null,
            },
        },
        {'block Crash on an empty table, ringed'},
      );
    },
  );

  group(
    "Given Sync v2 with its land queue, Crash on an empty table's land checked and six more waiting, its state open where Today and Next is as wide as page 47's #next-a, 660 points,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.landing));

      testWidgets(
        'when it shows, '
        'then the line at now stands within 2 px of where #next-a draws it, 190 points from the right of Today and Next (state-r3/p2 A).',
        (tester) async {
          await openToday(tester, backend, window: next660);

          final today = tester.getRect(find.byType(TodayAndNext));

          expect(
            nowLineX(tester),
            closeTo(today.right - drawnNowFromRight * Shell.zoom, 2),
          );
        },
      );

      testWidgets(
        'when it shows, '
        "then Crash on an empty table's block is #next-a's land, 116 points wide, and Batch retries' a member's, 108 (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend, window: next660);

          double pointsOf(String title) =>
              tester.getSize(nextBlockOf(title)).width;

          expect(
            (
              land: pointsOf('Crash on an empty table'),
              member: pointsOf('Batch retries'),
            ),
            (land: 116.0, member: 108.0),
          );
        },
      );

      testWidgets(
        'when it shows, '
        "then Crash on an empty table's block reads its code, A3, then its title (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend, window: next660);

          expect(
            tester
                .widget<Text>(
                  find.descendant(
                    of: nextBlockOf('Crash on an empty table'),
                    matching: find.byType(Text),
                  ),
                )
                .data,
            'A3 Crash on an empty table',
          );
        },
      );

      testWidgets(
        'when it shows in the light theme, '
        "then Next › stands at rest in the theme's second line (state-r3/p2 A).",
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await openToday(tester, backend, window: next660);

          expect(
            nextOutline(tester),
            Palette.of(tester.element(nextOverColumn)).line2,
          );
        },
      );

      testWidgets(
        'when it shows in the dark theme, '
        "then Next › stands at rest in the theme's second line (state-r3/p2 A).",
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await openToday(tester, backend, window: next660);

          expect(
            nextOutline(tester),
            Palette.of(tester.element(nextOverColumn)).line2,
          );
        },
      );

      testWidgets(
        'when it shows in the light theme, '
        "then the words under the reviewer's bars stand apart, re-review whole, none over another (state-r3/p2 A).",
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await openToday(tester, backend, window: next660);

          final words = barWordsOn(tester, 'reviewer');

          expect(
            (
              reReview: words.keys.where((at) => at.$1 == 're-review').length,
              over: overlapping(words.values.toList()),
            ),
            (reReview: 1, over: 0),
          );
        },
      );

      testWidgets(
        'when it shows in the dark theme, '
        "then the words under the reviewer's bars stand apart, re-review whole, none over another (state-r3/p2 A).",
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await openToday(tester, backend, window: next660);

          final words = barWordsOn(tester, 'reviewer');

          expect(
            (
              reReview: words.keys.where((at) => at.$1 == 're-review').length,
              over: overlapping(words.values.toList()),
            ),
            (reReview: 1, over: 0),
          );
        },
      );
    },
  );
}
