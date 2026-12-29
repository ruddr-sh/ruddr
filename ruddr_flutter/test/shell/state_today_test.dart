import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/apart.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/leaks.dart';
import '../support/motion.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../support/keys.dart' show shownTip;

/// A window wide enough for the implementer's whole Next.
const wide = Size(1600, 800);

/// Opens Sync v2's state on [backend], in a window the size of a drawing,
/// or [window] when given, at the time page 8 was drawn, or [at].
Future<void> openToday(
  WidgetTester tester,
  FakeBackend backend, {
  Size window = const Size(1280, 800),
  DateTime? at,
  List<Override> overrides = const [],
}) async {
  await showStatePage(
    tester,
    backend,
    StatePage.syncV2.id,
    window: window,
    at: at,
    overrides: overrides,
  );
  await openState(tester);
}

/// Whether [a] and [b] are the same place, within a pixel.
bool near(double a, double b) => (a - b).abs() < 1;

/// A window short enough that the state's panel scrolls, Today and Next
/// whole in it.
const short = Size(1280, 520);

/// The state's panel's scroll, around Today and Next.
ScrollPosition panelScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .ancestor(
            of: find.byType(TodayAndNext),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// Scrolls the state's panel [part] of the way down, as its scrollbar
/// would, and lays it out there.
Future<void> scrollPanel(WidgetTester tester, double part) async {
  final panel = panelScroll(tester);
  panel.jumpTo(panel.maxScrollExtent * part);
  await tester.pump();
}

/// Moves a touchpad's two fingers over [at] along [way], each where they
/// stand from where they came down, as the desktop's embedder tells them,
/// all before a frame, and lets what they move end.
Future<void> moveFingers(
  WidgetTester tester,
  Offset at,
  List<Offset> way,
) async {
  final touchpad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
  await touchpad.panZoomStart(at);
  for (final pan in way) {
    await touchpad.panZoomUpdate(at, pan: pan);
  }
  await touchpad.panZoomEnd();
  await letMotionEnd(tester);
}

/// Sync v2's state on a day when 0.9.2 was released at 15:40, and Export
/// path landed at 16:00, where the release's words would meet the
/// landing's.
final releasedThenExportPath = StatePage.today.copyWith(
  units: [
    StatePage.unit(
      'A1',
      'Export path',
      status: UnitStatus.landed,
      place: 1,
      steps: [StatePage.step(UnitStepKind.landed, 16, 0, 'coordinator')],
    ),
  ],
);

/// Where [words] show in Today and Next: under their mark, and in a tip.
({int under, int tip}) wordsShown(WidgetTester tester, String words) {
  final tips = find
      .descendant(of: shownTip, matching: find.text(words))
      .evaluate()
      .toSet();
  return (
    under: inToday(find.text(words)).evaluate().toSet().difference(tips).length,
    tip: tips.length,
  );
}

/// The ring of the coordinator's mark that says [words].
Finder markOf(String words) => find.byWidgetPredicate(
  (widget) => widget is TodayMarkView && widget.mark.label == words,
);

/// The hour its axis names at 4 h, which [xAgainstNow] reads with the line
/// at now.
final six = StatePage.at(18, 0);

/// How much of the day shows as it cross-fades with Next alone: the fade
/// over its lanes, nearest Batch uploads' wait.
double dayShown(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .ancestor(
            of: barOf('Batch uploads', TodayWork.wait),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

/// How much of Next alone shows as it cross-fades with the day: the fade
/// over its queues, nearest Export to CSV's row.
double nextAloneShown(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .ancestor(
            of: nextRowOf('Export to CSV'),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

/// Batch retries as the implementer starts it at 18:40, out of its queue.
final batchRetriesStarted = StatePage.unit(
  'A5',
  'Batch retries',
  status: UnitStatus.working,
  place: 5,
  item: StatePage.batchRetries.id,
  steps: [
    StatePage.step(UnitStepKind.added, 9, 20, 'coordinator'),
    StatePage.step(UnitStepKind.started, 18, 40, 'implementer'),
  ],
);

/// The repeat's steps as the implementer builds it from 16:30 to 17:00, and
/// its reviewer's third findings park it at 17:30 on a repeat.
final builtAndParkedAtHalfFive = [
  StatePage.step(UnitStepKind.started, 16, 30, 'implementer'),
  StatePage.step(UnitStepKind.done, 17, 0, 'implementer'),
  StatePage.step(UnitStepKind.findings, 17, 30, 'reviewer', round: 3),
  StatePage.step(UnitStepKind.parked, 17, 30, 'reviewer', round: 3),
];

void main() {
  group("Given Sync v2 coming back with its team's units, its state open,", () {
    late FakeBackend backend;

    setUp(() => backend = StatePage.backend(state: StatePage.today));

    testWidgets(
      'when it shows, '
      "then its lanes are the coordinator's, the reviewer's and the implementer's, in its team's order.",
      (tester) async {
        await openToday(tester, backend);

        final tops = [
          for (final lane in ['Sync v2', 'reviewer', 'implementer'])
            tester.getTopLeft(inToday(find.text(lane))).dy,
        ];

        expect(tops, orderedEquals([...tops]..sort()));
      },
    );

    testWidgets(
      'when it shows, '
      "then Batch uploads waits on you, hatched on the implementer's lane up to now, with waits on you under it.",
      (tester) async {
        await openToday(tester, backend);

        final wait = barOf('Batch uploads', TodayWork.wait);

        expect(
          (
            implementer: onLane(tester, wait, 'implementer'),
            toNow: near(
              tester.getRect(wait).right,
              xAgainstNow(tester, StatePage.drawnAt, six, StatePage.drawnAt),
            ),
            under: inToday(find.text('waits on you')).evaluate().length,
          ),
          (implementer: true, toNow: true, under: 1),
        );
      },
    );

    testWidgets(
      'when it shows, '
      "then Conflict resolution's re-review goes on at now on the reviewer's lane, ringed, with re-review under it.",
      (tester) async {
        await openToday(tester, backend);

        final review = barOf('Conflict resolution', TodayWork.review).last;

        expect(
          (
            reviewer: onLane(tester, review, 'reviewer'),
            toNow: near(
              tester.getRect(review).right,
              xAgainstNow(tester, StatePage.drawnAt, six, StatePage.drawnAt),
            ),
            live: tester.widget<TodayBar>(review).live,
            under: inToday(find.text('re-review')).evaluate().length,
          ),
          (reviewer: true, toNow: true, live: true, under: 1),
        );
      },
    );

    testWidgets(
      'when it shows, '
      "then the implementer's Batch uploads stops at 18:12, where Conflict resolution's fixes begin.",
      (tester) async {
        await openToday(tester, backend);

        final batch = tester.getRect(barOf('Batch uploads', TodayWork.build));
        final fixes = tester.getRect(
          barOf('Conflict resolution', TodayWork.fix).last,
        );

        expect(
          (
            stops: near(
              batch.right,
              xAgainstNow(tester, StatePage.at(18, 12), six, StatePage.drawnAt),
            ),
            fixes: near(fixes.left, batch.right),
          ),
          (stops: true, fixes: true),
        );
      },
    );

    testWidgets(
      'when it shows, '
      "then Crash on an empty table's review passed on the reviewer's lane, a ✓ in it.",
      (tester) async {
        await openToday(tester, backend);

        final review = barOf('Crash on an empty table', TodayWork.review);

        expect(
          (
            reviewer: onLane(tester, review, 'reviewer'),
            check: find
                .descendant(of: review, matching: find.text('✓'))
                .evaluate()
                .length,
          ),
          (reviewer: true, check: 1),
        );
      },
    );

    testWidgets(
      'when it shows, '
      "then the coordinator's lane marks 0.9.2 released, Retry backoff landed and two re-reviews, in the order they came.",
      (tester) async {
        await openToday(tester, backend);

        final marks = [
          inToday(find.text('0.9.2 released')),
          inToday(find.text('Retry backoff landed')),
          inToday(find.text('To re-review')).first,
          inToday(find.text('To re-review')).last,
        ];
        final lefts = [for (final mark in marks) tester.getTopLeft(mark).dx];

        expect(
          (
            coordinator: marks.every((mark) => onLane(tester, mark, 'Sync v2')),
            inOrder: listEquals(lefts, [...lefts]..sort()),
          ),
          (coordinator: true, inOrder: true),
        );
      },
    );

    testWidgets(
      'when its strip is clicked and half its opening passes, '
      'then the dashed line is on its way from now to 16:30, sweeping over what came since.',
      (tester) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await tester.tap(stateStrip);
        await tester.pump();
        await tester.pump(Motion.full.medium ~/ 2);
        final midway = readLineX(tester);
        await letMotionEnd(tester);

        expect(
          midway,
          inExclusiveRange(
            xAgainstNow(tester, StatePage.readAt, six, StatePage.drawnAt) + 1,
            xAgainstNow(tester, StatePage.drawnAt, six, StatePage.drawnAt) - 1,
          ),
        );
      },
    );

    testWidgets(
      'when it shows, '
      'then the dashed line stands at 16:30, where you last closed its panel, under its words (state-r3/p1 A).',
      (tester) async {
        await openToday(tester, backend);

        expect(
          (
            line: near(
              readLineX(tester),
              xAgainstNow(tester, StatePage.readAt, six, StatePage.drawnAt),
            ),
            words: near(
              tester.getCenter(inToday(find.text('16:30'))).dx,
              readLineX(tester),
            ),
          ),
          (line: true, words: true),
        );
      },
    );

    testWidgets('when it shows, '
        'then no legend says what the hatch, a block or the dashed line is.', (
      tester,
    ) async {
      await openToday(tester, backend);

      expect(
        [
          for (final words in [
            'waiting on you',
            "next, in its member's order",
            'where you last read it',
          ])
            inToday(find.text(words)).evaluate().length,
        ],
        [0, 0, 0],
      );
    });

    testWidgets('when it shows, '
        'then the selector stands in a row of its own over the axis.', (
      tester,
    ) async {
      await openToday(tester, backend);

      expect(
        tester.getRect(zoomTab('1 h')).bottom,
        lessThanOrEqualTo(tester.getRect(inToday(find.text('16:30'))).top),
      );
    });

    testWidgets(
      'when you choose Next, '
      "then the implementer's four units show as rows in its order, the day gone (state-r3/p2 A).",
      (tester) async {
        await openToday(tester, backend);

        await tapAndLetEnd(tester, zoomTab('Next'));

        expect(
          (
            rows: nextRowsInOrder(tester).join(', '),
            bars: find.byType(TodayBar).evaluate().length,
          ),
          (
            rows:
                'Batch retries, Schema export, Offline banner wraps, '
                'Export to CSV',
            bars: 0,
          ),
        );
      },
    );

    testWidgets(
      'when you choose Next, '
      "then only the implementer's lane shows, the coordinator's gone with the day.",
      (tester) async {
        await openToday(tester, backend);

        await tapAndLetEnd(tester, zoomTab('Next'));

        expect(
          [
            for (final lane in ['Sync v2', 'reviewer', 'implementer'])
              inToday(find.text(lane)).evaluate().length,
          ],
          [0, 0, 1],
        );
      },
    );

    testWidgets('when you choose Next and 4 h after it, '
        "then the day's lanes and bars are back.", (tester) async {
      await openToday(tester, backend);

      await tapAndLetEnd(tester, zoomTab('Next'));
      await tapAndLetEnd(tester, zoomTab('4 h'));

      expect(
        (
          coordinator: inToday(find.text('Sync v2')).evaluate().length,
          wait: barOf('Batch uploads', TodayWork.wait).evaluate().length,
        ),
        (coordinator: 1, wait: 1),
      );
    });

    testWidgets(
      "when you choose Next and motion.md's limit passes, "
      "then none of the selector's words is measured again on the way (A244, A267).",
      (tester) async {
        await openToday(tester, backend);

        final measured = await wordsMeasured(under: zoomTabs, () async {
          await tester.tap(zoomTab('Next'));
          await tester.pump();
          await tester.pump(midMotion);
          await tester.pump(motionLimit);
        });

        expect(measured, isEmpty);
      },
    );

    testWidgets(
      "when you choose 4 h after Next and motion.md's limit passes, "
      "then none of the selector's words is measured again on the way (A244, A267).",
      (tester) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, zoomTab('Next'));

        final measured = await wordsMeasured(under: zoomTabs, () async {
          await tester.tap(zoomTab('4 h'));
          await tester.pump();
          await tester.pump(midMotion);
          await tester.pump(motionLimit);
        });

        expect(measured, isEmpty);
      },
    );

    testWidgets('when you choose Next and half a short motion passes, '
        'then the day is on its way out, half faded.', (tester) async {
      await openToday(tester, backend);

      await tester.tap(zoomTab('Next'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(dayShown(tester), inExclusiveRange(0, 1));
    });

    testWidgets("when you choose Next and motion.md's limit passes, "
        'then the day is gone.', (tester) async {
      await openToday(tester, backend);

      await tester.tap(zoomTab('Next'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(find.byType(TodayBar), findsNothing);
    });

    testWidgets('when you choose Next and half a short motion passes, '
        "then the panel's height is on its way from the day's to Next's.", (
      tester,
    ) async {
      await openToday(tester, backend);
      final day = stateHeight(tester);

      await tester.tap(zoomTab('Next'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = stateHeight(tester);
      await tester.pump(motionLimit);
      final next = stateHeight(tester);

      expect(midway, inExclusiveRange(next, day));
    });

    testWidgets(
      "when you choose Next and motion.md's limit passes, "
      "then the panel's height has come to rest at Next's, shorter than the day's.",
      (tester) async {
        await openToday(tester, backend);
        final day = stateHeight(tester);

        await tester.tap(zoomTab('Next'));
        await tester.pump();
        await tester.pump(motionLimit);
        final atLimit = stateHeight(tester);
        await letMotionEnd(tester);

        expect(
          (shorter: atLimit < day, rested: atLimit == stateHeight(tester)),
          (shorter: true, rested: true),
        );
      },
    );

    testWidgets(
      'when you choose Next, 4 h after it and half a short motion passes, '
      'then Next alone is on its way out, half faded.',
      (tester) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, zoomTab('Next'));

        await tester.tap(zoomTab('4 h'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(nextAloneShown(tester), inExclusiveRange(0, 1));
      },
    );

    testWidgets(
      "when you choose Next, 4 h after it and motion.md's limit passes, "
      'then Next alone is gone.',
      (tester) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, zoomTab('Next'));

        await tester.tap(zoomTab('4 h'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(nextRowOf('Export to CSV'), findsNothing);
      },
    );

    testWidgets('when it shows, '
        "then each unit's bars share its colour, apart from the others'.", (
      tester,
    ) async {
      await openToday(tester, backend);

      Color colourOf(Finder bar) => tester.widget<TodayBar>(bar).colour;
      final conflicts = {
        colourOf(barOf('Conflict resolution', TodayWork.build)),
        colourOf(barOf('Conflict resolution', TodayWork.fix).first),
        colourOf(barOf('Conflict resolution', TodayWork.review).first),
      };
      final others = {
        colourOf(barOf('Batch uploads', TodayWork.build)),
        colourOf(barOf('Crash on an empty table', TodayWork.build)),
        colourOf(barOf('Retry backoff', TodayWork.build)),
      };

      expect(
        (
          conflicts: conflicts.length,
          others: others.length,
          apart: !others.contains(conflicts.first),
        ),
        (conflicts: 1, others: 3, apart: true),
      );
    });

    testWidgets(
      'when it shows, '
      "then the implementer's Next holds Batch retries first, and says how many more of its order there are.",
      (tester) async {
        await openToday(tester, backend);

        final shown = nextOn(tester, 'implementer');
        final more = tester.widget<Text>(inToday(find.textContaining('+')));

        expect(
          (first: shown.first, all: shown.length + int.parse(more.data!)),
          (first: 'Batch retries', all: 4),
        );
      },
    );

    testWidgets(
      'when it shows, '
      'then its strip reads its headline, then 18:40, when it was written, with no count of what is new (state-r3/p1 A).',
      (tester) async {
        await openToday(tester, backend);

        expect(
          (
            written: onStrip(find.text('18:40')).evaluate().length,
            after:
                tester.getTopLeft(onStrip(find.text('18:40'))).dx >=
                tester.getTopRight(stripWordsShown).dx,
            count: onStrip(find.textContaining(' new')).evaluate().length,
          ),
          (written: 1, after: true, count: 0),
        );
      },
    );

    testWidgets(
      "when the mouse rests on Batch retries' block, "
      "then its card shows it, a feature up next, first in the implementer's order.",
      (tester) async {
        await openToday(tester, backend);

        await restMouseOn(tester, nextBlockOf('Batch retries'));

        expect(
          [
            for (final words in [
              'Batch retries',
              'Up next · a feature',
              "First in the implementer's order",
            ])
              onCard(find.text(words)).evaluate().length,
          ],
          [1, 1, 1],
        );
      },
    );

    testWidgets("when the mouse rests on Batch retries' block, "
        "then its card shows only once a hover's wait has passed.", (
      tester,
    ) async {
      await openToday(tester, backend);

      final shown = await restMouseReading(
        tester,
        nextBlockOf('Batch retries'),
        () => onCard(find.text('Batch retries')).evaluate().length,
      );

      expect(shown, (halfway: 0, rested: 1));
    });

    testWidgets("when the mouse rests on Conflict resolution's re-review, "
        "then its card shows only once a hover's wait has passed.", (
      tester,
    ) async {
      await openToday(tester, backend);

      final shown = await restMouseReading(
        tester,
        barOf('Conflict resolution', TodayWork.review).last,
        () => onCard(find.text('In review · a feature')).evaluate().length,
      );

      expect(shown, (halfway: 0, rested: 1));
    });

    testWidgets("when the mouse rests on Conflict resolution's re-review, "
        'then its card says it is in review.', (tester) async {
      await openToday(tester, backend);

      await restMouseOn(
        tester,
        barOf('Conflict resolution', TodayWork.review).last,
      );

      expect(onCard(find.text('In review · a feature')), findsOneWidget);
    });

    testWidgets("when the mouse rests on Retry backoff's landing, "
        'then its card says it landed at 16:50.', (tester) async {
      await openToday(tester, backend);

      await restMouseOn(
        tester,
        find.byWidgetPredicate(
          (widget) =>
              widget is TodayMarkView &&
              widget.mark.label == 'Retry backoff landed',
        ),
      );

      expect(onCard(find.text('Landed at 16:50 · a fix')), findsOneWidget);
    });

    testWidgets("when the mouse rests a second on Batch uploads' wait, "
        'then nothing is read.', (tester) async {
      await openToday(tester, backend);

      await restMouseOn(tester, barOf('Batch uploads', TodayWork.wait));
      await tester.pump(StatePanel.restFor);
      await letMotionEnd(tester);

      expect(backend.statesRead, isEmpty);
    });

    testWidgets("when you click Conflict resolution's re-review, "
        "then its item's row opens under Today and Next, its history open.", (
      tester,
    ) async {
      await openToday(tester, backend);

      await tapAndLetEnd(
        tester,
        barOf('Conflict resolution', TodayWork.review).last,
      );

      expect(
        (
          under:
              tester.getTopLeft(blockRow('Conflict resolution')).dy >=
              tester.getBottomLeft(find.byType(TodayAndNext)).dy,
          history: openedOf(tester, find.byType(StateHistory)),
        ),
        (under: true, history: 1),
      );
    });

    testWidgets("when you click Conflict resolution's re-review, "
        'then Conflict resolution is read.', (tester) async {
      await openToday(tester, backend);

      await tapAndLetEnd(
        tester,
        barOf('Conflict resolution', TodayWork.review).last,
      );

      expect(
        [for (final (_, item, _) in backend.statesRead) item],
        ['conflicts'],
      );
    });

    testWidgets("when you click Batch retries' block, "
        "then its item's row opens under Today and Next.", (tester) async {
      await openToday(tester, backend);

      await tapAndLetEnd(tester, nextBlockOf('Batch retries'));

      expect(
        tester.getTopLeft(blockRow('Batch retries')).dy,
        greaterThanOrEqualTo(
          tester.getBottomLeft(find.byType(TodayAndNext)).dy,
        ),
      );
    });

    testWidgets(
      'when you choose 1 h, '
      'then the day shows the last hour, its half hours on its axis (state-r3/p2 A).',
      (tester) async {
        await openToday(tester, backend);

        await tapAndLetEnd(tester, inToday(find.text('1 h')));

        expect(
          (
            half: inToday(find.text('18:30')).evaluate().length,
            before: inToday(find.text('17:00')).evaluate().length,
          ),
          (half: 1, before: 0),
        );
      },
    );

    testWidgets('when you choose Today, '
        'then the day reaches back to the morning, 06:00 on its axis.', (
      tester,
    ) async {
      await openToday(tester, backend);

      await tapAndLetEnd(tester, inToday(find.text('Today')));

      expect(inToday(find.text('06:00')), findsOneWidget);
    });

    testWidgets('when the wheel turns up over the day, '
        'then the day goes back, the dashed line further right.', (
      tester,
    ) async {
      await openToday(tester, backend);
      final before = readLineX(tester);

      await turnWheel(
        tester,
        tester.getCenter(barOf('Conflict resolution', TodayWork.build)),
        -100,
      );
      await letMotionEnd(tester);

      expect(readLineX(tester), greaterThan(before));
    });

    testWidgets("when the mouse rests on 0.9.2's release mark, "
        'then a tip says 0.9.2 released, beside its words under it.', (
      tester,
    ) async {
      await openToday(tester, backend);

      await restMouseOn(tester, markOf('0.9.2 released'));

      expect(wordsShown(tester, '0.9.2 released'), (under: 1, tip: 1));
    });

    testWidgets(
      'when the wheel turns up over the dashed line with Ctrl held, '
      'then the day zooms in there, the dashed line staying under the pointer.',
      (tester) async {
        await openToday(tester, backend);
        final before = readLineX(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await turnWheel(
          tester,
          Offset(
            before,
            tester.getCenter(barOf('Retry backoff', TodayWork.review)).dy,
          ),
          -100,
        );
        await letMotionEnd(tester);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

        expect(readLineX(tester), moreOrLessEquals(before, epsilon: 1));
      },
    );

    testWidgets('when the wheel turns up over the dashed line with Ctrl held, '
        'then the hours stand further apart.', (tester) async {
      await openToday(tester, backend);
      // From the dashed line, at 16:30, to 18:00 on the axis.
      double hour() =>
          tester.getCenter(inToday(find.text('18:00'))).dx - readLineX(tester);
      final before = hour();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await turnWheel(
        tester,
        Offset(
          readLineX(tester),
          tester.getCenter(barOf('Retry backoff', TodayWork.review)).dy,
        ),
        -100,
      );
      await letMotionEnd(tester);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

      expect(hour(), greaterThan(before));
    });

    testWidgets(
      'when it is closed by its strip, '
      'then the server is told its panel closed in the minute it is now, 18:51 (state-r3/p1 A).',
      (tester) async {
        await openToday(tester, backend);

        await openState(tester);

        final (chat, at) = backend.statesClosed.single;
        expect(
          (chat: chat, minute: at.difference(StatePage.drawnAt).inMinutes),
          (chat: StatePage.syncV2.id, minute: 0),
        );
      },
    );

    testWidgets(
      'when it is closed by its strip and opened again, '
      'then the dashed line stands at 18:51, when you closed it (state-r3/p1 A).',
      (tester) async {
        await openToday(tester, backend);

        await openState(tester);
        await openState(tester);

        expect(
          readLineX(tester),
          moreOrLessEquals(
            xAgainstNow(tester, StatePage.drawnAt, six, StatePage.drawnAt),
            epsilon: 1,
          ),
        );
      },
    );

    testWidgets(
      'when the server says its panel was closed at 17:30 on the other device, '
      'then the dashed line stands at 17:30 once motion.md\'s limit passes.',
      (tester) async {
        await openToday(tester, backend);

        backend.tellState(
          StatePage.syncV2.id,
          backend
              .stateOf(StatePage.syncV2.id)
              .copyWith(closedAt: StatePage.at(17, 30)),
        );
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          readLineX(tester),
          moreOrLessEquals(
            // 18:00 gives way to the dashed line's words, at 17:30.
            xAgainstNow(
              tester,
              StatePage.at(17, 30),
              StatePage.at(16, 0),
              StatePage.drawnAt,
            ),
            epsilon: 1,
          ),
        );
      },
    );

    testWidgets(
      'when the server says its panel was closed at 17:30 on the other device, '
      "then no unit's bar builds again while the dashed line glides there.",
      (tester) async {
        await openToday(tester, backend);
        backend.tellState(
          StatePage.syncV2.id,
          backend
              .stateOf(StatePage.syncV2.id)
              .copyWith(closedAt: StatePage.at(17, 30)),
        );
        await deliver(tester);

        final rebuilt = await buildsOf<TodayBar>(() async {
          await tester.pump(midMotion);
          await tester.pump(midMotion);
        });

        expect(rebuilt, 0);
      },
    );

    testWidgets(
      'when you choose 1 h and half a short motion passes, '
      "then the re-review's start is on its way from its place at 4 h to its place at 1 h.",
      (tester) async {
        await openToday(tester, backend);
        final review = barOf('Conflict resolution', TodayWork.review).last;
        final at4 = tester.getRect(review);
        // A quarter of the span, ending at now as it did.
        final at1 = at4.right - at4.width * 4;

        await tester.tap(inToday(find.text('1 h')));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          tester.getRect(review).left,
          inExclusiveRange(at1 + 1, at4.left - 1),
        );
      },
    );

    testWidgets("when you choose 1 h and motion.md's limit passes, "
        "then the re-review's start stands at its place at 1 h.", (
      tester,
    ) async {
      await openToday(tester, backend);
      final review = barOf('Conflict resolution', TodayWork.review).last;
      final at4 = tester.getRect(review);
      final at1 = at4.right - at4.width * 4;

      await tester.tap(inToday(find.text('1 h')));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tester.getRect(review).left, moreOrLessEquals(at1, epsilon: 1));
    });

    testWidgets(
      'when Batch retries starts, '
      "then of the bars, blocks and marks only Batch retries' new bar builds, and Export to CSV's block, which comes into Next as Batch retries leaves it (state-r3/p2 A).",
      (tester) async {
        await openToday(tester, backend);

        final built = await builtOf<Widget>(() async {
          backend.tellState(
            StatePage.syncV2.id,
            StatePage.today.copyWith(
              units: [
                for (final unit in StatePage.today.units)
                  unit.name == batchRetriesStarted.name
                      ? batchRetriesStarted
                      : unit,
              ],
            ),
          );
          await deliver(tester);
          await letMotionEnd(tester);
        });

        expect(
          {
            for (final widget in built)
              ?switch (widget) {
                TodayBar(:final span) => 'bar ${span.unit.title}',
                NextBlock(:final unit) => 'block ${unit.title}',
                TodayMarkView(:final mark) =>
                  'mark ${mark.unit?.title ?? mark.label}',
                _ => null,
              },
          },
          {'bar Batch retries', 'block Export to CSV'},
        );
      },
    );

    testWidgets(
      'when the wheel glides the day back, '
      'then the leak tracker finds nothing made on the way left undisposed.',
      (tester) async {
        await openToday(tester, backend);

        final leaks = await leaksOf(tester, () async {
          await turnWheel(
            tester,
            tester.getCenter(barOf('Conflict resolution', TodayWork.build)),
            -100,
          );
          await letMotionEnd(tester);
        });

        expect(leaks.notDisposed, isEmpty);
      },
    );

    testWidgets("when the wheel over the reviewer's head pans the day back, "
        'then none of the words it showed is measured again on the way.', (
      tester,
    ) async {
      await openToday(tester, backend);
      final shown = {
        for (final words in tester.widgetList<RichText>(
          inToday(find.byType(RichText)),
        ))
          words.text.toPlainText(),
      };
      // Over a lane's head, where a rest opens no card to measure.
      final reviewer = tester.getCenter(inToday(find.text('reviewer')));

      final measured = await wordsMeasured(() async {
        await turnWheel(tester, reviewer, -100);
        await settle(tester);
      });

      expect(measured.where(shown.contains), isEmpty);
    });

    testWidgets('when the Flaky test chat is renamed, '
        'then Today and Next is neither laid out nor painted again.', (
      tester,
    ) async {
      await openToday(tester, backend);

      final work = await workUnder(find.byType(TodayAndNext), () async {
        backend.chats = [
          for (final chat in backend.chats)
            chat.id == StatePage.flaky.id
                ? chat.copyWith(name: 'Flaky test, renamed')
                : chat,
        ];
        // The frames it takes to come, and no more: a working avatar
        // steps on its own as time goes, whatever changes.
        await deliver(tester);
      });

      expect(
        (laidOut: work.laidOut, painted: work.painted),
        (laidOut: 0, painted: 0),
      );
    });

    testWidgets(
      'when its coordinator writes another line, '
      'then nothing of Today and Next but its face is laid out or painted again.',
      (tester) async {
        await openToday(tester, backend);

        final work = await workUnder(
          find.byType(TodayAndNext),
          apart: find.ancestor(
            of: laneFaceOf(StatePage.syncV2.id),
            matching: find.byType(Apart),
          ),
          () async {
            backend.chats = [
              for (final chat in backend.chats)
                chat.id == StatePage.syncV2.id
                    ? chat.copyWith(
                        latest: 'I am reading the results.',
                        latestAt: StatePage.drawnAt,
                      )
                    : chat,
            ];
            // The frames it takes to come, and no more, as for another
            // chat's.
            await deliver(tester);
          },
        );

        expect(
          (laidOut: work.laidOut, painted: work.painted),
          (laidOut: 0, painted: 0),
        );
      },
    );
  });

  group("Given Sync v2 with its reviewer at work, its state open,", () {
    late FakeBackend backend;

    setUp(
      () => backend = StatePage.backend(
        state: StatePage.today,
        chats: [
          StatePage.syncV2,
          StatePage.reviewer.copyWith(state: AgentState.working),
          StatePage.implementer,
          StatePage.flaky,
        ],
      ),
    );

    testWidgets(
      'when a second passes, '
      "then nothing of Today and Next but the reviewer's face is laid out or painted again.",
      (tester) async {
        await openToday(tester, backend);

        final work = await workUnder(
          find.byType(TodayAndNext),
          apart: find.ancestor(
            of: laneFaceOf(StatePage.reviewer.id),
            matching: find.byType(Apart),
          ),
          // Its face steps as its agent works, every loop's step.
          () async {
            for (
              var passed = Duration.zero;
              passed < const Duration(seconds: 1);
              passed += Motion.loopStep
            ) {
              await tester.pump(Motion.loopStep);
            }
          },
        );

        expect(
          (laidOut: work.laidOut, painted: work.painted),
          (laidOut: 0, painted: 0),
        );
      },
    );
  });

  group(
    "Given Sync v2 with Offline banner wraps done at 18:45 and waiting in the reviewer's Next, its state open,",
    () {
      late StateView waiting;
      late FakeBackend backend;

      setUp(() {
        final view = StatePage.today;
        waiting = view.copyWith(
          units: [
            for (final unit in view.units)
              if (unit.name == StatePage.offlineBannerUnit.name)
                StatePage.unit(
                  unit.name,
                  unit.title,
                  kind: unit.kind,
                  status: UnitStatus.review,
                  place: unit.place,
                  item: unit.item,
                  steps: [
                    ...unit.steps,
                    StatePage.step(UnitStepKind.started, 18, 40, 'implementer'),
                    StatePage.step(UnitStepKind.done, 18, 45, 'implementer'),
                  ],
                )
              else
                unit,
          ],
        );
        backend = StatePage.backend(state: waiting);
      });

      testWidgets('when Batch retries starts, '
          "then nothing of the reviewer's Next builds again.", (tester) async {
        await openToday(tester, backend);

        final work = await workUnder(
          find.byKey(TodayAndNext.nextOf('reviewer')),
          () async {
            backend.tellState(
              StatePage.syncV2.id,
              waiting.copyWith(
                units: [
                  for (final unit in waiting.units)
                    unit.name == batchRetriesStarted.name
                        ? batchRetriesStarted
                        : unit,
                ],
              ),
            );
            await deliver(tester);
            await letMotionEnd(tester);
          },
        );

        expect(work.built, 0);
      });

      testWidgets('when Batch retries starts, '
          "then nothing of the reviewer's lane in the day builds again.", (
        tester,
      ) async {
        await openToday(tester, backend);

        final work = await workUnder(
          find.byKey(TodayAndNext.dayOf('reviewer')),
          () async {
            backend.tellState(
              StatePage.syncV2.id,
              waiting.copyWith(
                units: [
                  for (final unit in waiting.units)
                    unit.name == batchRetriesStarted.name
                        ? batchRetriesStarted
                        : unit,
                ],
              ),
            );
            await deliver(tester);
            await letMotionEnd(tester);
          },
        );

        expect(work.built, 0);
      });
    },
  );

  group(
    'Given Sync v2 with a unit dropped two days back, its state open on Today,',
    () {
      late FakeBackend backend;

      setUp(() {
        final older = StatePage.drawnAt.subtract(const Duration(days: 2));
        backend = StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              ...StatePage.today.units,
              StatePage.unit(
                'A99',
                'Earlier unit',
                status: UnitStatus.dropped,
                place: 99,
                steps: [
                  UnitStep(
                    at: older,
                    kind: UnitStepKind.added,
                    by: 'coordinator',
                  ),
                  UnitStep(
                    at: older,
                    kind: UnitStepKind.dropped,
                    by: 'coordinator',
                  ),
                ],
              ),
            ],
          ),
        );
      });

      testWidgets("when the wheel over the reviewer's head pans the day back, "
          'then none of the words it showed is measured again on the way.', (
        tester,
      ) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, zoomTab('Today'));
        final shown = {
          for (final words in tester.widgetList<RichText>(
            inToday(find.byType(RichText)),
          ))
            words.text.toPlainText(),
        };
        final reviewer = tester.getCenter(inToday(find.text('reviewer')));

        final measured = await wordsMeasured(() async {
          await turnWheel(tester, reviewer, -100);
          await settle(tester);
        });

        expect(measured.where(shown.contains), isEmpty);
      });
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, Installed its one fact, its state open, "
    'when it shows, '
    "then under Today and Next stands Installed's pill alone: no item is a row, nor Done, Flags or how many are new (state-r3/p1 A, p4 A).",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: StatePage.todayInstalled),
      );

      final pill = inState(
        find.text('Installed server b382eea · phone b382eea'),
      );
      expect(
        [
          blockRow('Conflict resolution').evaluate().length,
          for (final words in [
            'Windows CI is twice as slow',
            'DONE',
            'FLAGS',
            'Mark all read',
          ])
            inState(find.text(words)).evaluate().length,
          pill.evaluate().length,
          tester
              .widget<Wrap>(
                find.ancestor(of: pill, matching: find.byType(Wrap)).first,
              )
              .children
              .length,
        ],
        [0, 0, 0, 0, 0, 1, 1],
      );
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, its panel last closed yesterday at 17:30, before any of today's work, its state open, "
    'when the wheel turns the day back as far as it goes, '
    'then the dashed line comes into sight.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          closedAt: StatePage.at(17, 30).subtract(const Duration(days: 1)),
        ),
      );
      await openToday(tester, backend);

      await turnWheel(
        tester,
        tester.getCenter(barOf('Batch uploads', TodayWork.wait)),
        -24000,
      );
      await letMotionEnd(tester);

      expect(inToday(find.byType(ReadLine)), findsOneWidget);
    },
  );

  group(
    "Given reduced motion and Sync v2 coming back with its team's units, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.today));

      testWidgets('when its strip is clicked and a frame passes, '
          'then the dashed line stands at 16:30 at once.', (tester) async {
        setReducedMotion(tester);
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await tester.tap(stateStrip);
        await tester.pump();
        await tester.pump();

        expect(
          readLineX(tester),
          moreOrLessEquals(
            xAgainstNow(tester, StatePage.readAt, six, StatePage.drawnAt),
            epsilon: 1,
          ),
        );
      });

      testWidgets('when you choose 1 h and a frame passes, '
          "then the re-review's start stands at its place at 1 h at once.", (
        tester,
      ) async {
        setReducedMotion(tester);
        await openToday(tester, backend);
        final review = barOf('Conflict resolution', TodayWork.review).last;
        final at4 = tester.getRect(review);
        final at1 = at4.right - at4.width * 4;

        await tester.tap(inToday(find.text('1 h')));
        await tester.pump();
        await tester.pump();

        expect(tester.getRect(review).left, moreOrLessEquals(at1, epsilon: 1));
      });

      testWidgets('when you choose Next and a frame passes, '
          'then the day is gone at once.', (tester) async {
        setReducedMotion(tester);
        await openToday(tester, backend);

        await tester.tap(zoomTab('Next'));
        await tester.pump();
        await tester.pump();

        expect(find.byType(TodayBar), findsNothing);
      });

      testWidgets(
        'when you choose Next and a frame passes, '
        "then the panel's height is Next's at once, shorter than the day's.",
        (tester) async {
          setReducedMotion(tester);
          await openToday(tester, backend);
          final day = stateHeight(tester);

          await tester.tap(zoomTab('Next'));
          await tester.pump();
          await tester.pump();
          final frame = stateHeight(tester);
          await letMotionEnd(tester);

          expect(
            (shorter: frame < day, rested: frame == stateHeight(tester)),
            (shorter: true, rested: true),
          );
        },
      );

      testWidgets('when you choose Next, 4 h after it and a frame passes, '
          'then Next alone is gone at once.', (tester) async {
        setReducedMotion(tester);
        await openToday(tester, backend);
        await tapAndLetEnd(tester, zoomTab('Next'));

        await tester.tap(zoomTab('4 h'));
        await tester.pump();
        await tester.pump();

        expect(nextRowOf('Export to CSV'), findsNothing);
      });
    },
  );

  group(
    "Given Sync v2 with Batch retries the implementer's only queued unit, its state open on Next,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today.copyWith(units: [StatePage.batchRetriesUnit]),
        ),
      );

      testWidgets('when Batch retries starts and half a short motion passes, '
          "then its row is folding away with the implementer's head.", (
        tester,
      ) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, zoomTab('Next'));

        backend.tellState(
          StatePage.syncV2.id,
          StatePage.today.copyWith(units: [batchRetriesStarted]),
        );
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          openedOf(tester, nextRowOf('Batch retries')),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets("when Batch retries starts and motion.md's limit passes, "
          "then the implementer's head is gone with its row.", (tester) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, zoomTab('Next'));

        backend.tellState(
          StatePage.syncV2.id,
          StatePage.today.copyWith(units: [batchRetriesStarted]),
        );
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          (
            head: inToday(find.text('implementer')).evaluate().length,
            row: nextRowOf('Batch retries').evaluate().length,
          ),
          (head: 0, row: 0),
        );
      });
    },
  );

  testWidgets(
    "Given reduced motion and Sync v2 with Batch retries the implementer's only queued unit, its state open on Next, "
    'when Batch retries starts and a frame passes, '
    "then the implementer's head is gone with its row at once.",
    (tester) async {
      setReducedMotion(tester);
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(units: [StatePage.batchRetriesUnit]),
      );
      await openToday(tester, backend);
      await tapAndLetEnd(tester, zoomTab('Next'));

      backend.tellState(
        StatePage.syncV2.id,
        StatePage.today.copyWith(units: [batchRetriesStarted]),
      );
      await deliver(tester);
      await tester.pump();

      expect(
        (
          head: inToday(find.text('implementer')).evaluate().length,
          row: nextRowOf('Batch retries').evaluate().length,
        ),
        (head: 0, row: 0),
      );
    },
  );

  group(
    "Given Sync v2 with nothing in the implementer's queue as it builds Batch uploads, its state open on Next,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today.copyWith(units: [StatePage.batchesUnit]),
        ),
      );

      testWidgets(
        'when Batch retries comes to its queue and half a short motion passes, '
        "then the implementer's head is opening in with its row.",
        (tester) async {
          await openToday(tester, backend);
          await tapAndLetEnd(tester, zoomTab('Next'));

          backend.tellState(
            StatePage.syncV2.id,
            StatePage.today.copyWith(
              units: [StatePage.batchesUnit, StatePage.batchRetriesUnit],
            ),
          );
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            openedOf(tester, nextRowOf('Batch retries')),
            inExclusiveRange(0, 1),
          );
        },
      );

      testWidgets(
        "when Batch retries comes to its queue and motion.md's limit passes, "
        "then the implementer's head stands open with its row.",
        (tester) async {
          await openToday(tester, backend);
          await tapAndLetEnd(tester, zoomTab('Next'));

          backend.tellState(
            StatePage.syncV2.id,
            StatePage.today.copyWith(
              units: [StatePage.batchesUnit, StatePage.batchRetriesUnit],
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(openedOf(tester, nextRowOf('Batch retries')), 1);
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion and Sync v2 with nothing in the implementer's queue as it builds Batch uploads, its state open on Next, "
    'when Batch retries comes to its queue and a frame passes, '
    "then the implementer's head stands open with its row at once.",
    (tester) async {
      setReducedMotion(tester);
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(units: [StatePage.batchesUnit]),
      );
      await openToday(tester, backend);
      await tapAndLetEnd(tester, zoomTab('Next'));

      backend.tellState(
        StatePage.syncV2.id,
        StatePage.today.copyWith(
          units: [StatePage.batchesUnit, StatePage.batchRetriesUnit],
        ),
      );
      await deliver(tester);
      await tester.pump();

      expect(openedOf(tester, nextRowOf('Batch retries')), 1);
    },
  );

  testWidgets(
    "Given Sync v2 with A110 in the implementer's queue, its title longer than a line, in a window 800 wide, its state open, "
    'when you choose Next, '
    'then its row shows its title whole, over more than one line (state-r3/p2 A).',
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(
          state: StatePage.today.copyWith(units: [StatePage.cardsAroundUnit]),
        ),
        window: const Size(800, 800),
      );

      await tapAndLetEnd(tester, zoomTab('Next'));
      final words = StatePage.cardsAroundUnit.title;
      final title = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: nextRowOf(words),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is RichText && widget.text.toPlainText() == words,
          ),
        ),
      );
      final lines = {
        for (final box in title.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: words.length),
        ))
          box.top,
      };

      expect(
        (cut: title.didExceedMaxLines, lines: lines.length > 1),
        (cut: false, lines: true),
      );
    },
  );

  group(
    "Given Sync v2 coming back with its team's units, in a window wide enough for the implementer's Next, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.today));

      testWidgets(
        'when it shows, '
        "then the implementer's Next holds Batch retries, Schema export, Offline banner wraps and Export to CSV, in its order.",
        (tester) async {
          await openToday(tester, backend, window: wide);

          expect(nextOn(tester, 'implementer'), [
            'Batch retries',
            'Schema export',
            'Offline banner wraps',
            'Export to CSV',
          ]);
        },
      );

      testWidgets(
        "when the mouse rests on Schema export's block, "
        "then its card places it second in the implementer's order, after Batch retries.",
        (tester) async {
          await openToday(tester, backend, window: wide);

          await restMouseOn(tester, nextBlockOf('Schema export'));

          expect(
            onCard(
              find.text(
                "Second in the implementer's order, after Batch retries",
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Sync v2 with Offline banner wraps done at 18:45 while the reviewer re-reviews Conflict resolution, '
    'when its state opens, '
    "then Offline banner wraps waits in the reviewer's Next, with no bar of its review.",
    (tester) async {
      final view = StatePage.today;
      final backend = StatePage.backend(
        state: view.copyWith(
          units: [
            for (final unit in view.units)
              if (unit.name == StatePage.offlineBannerUnit.name)
                StatePage.unit(
                  unit.name,
                  unit.title,
                  kind: unit.kind,
                  status: UnitStatus.review,
                  place: unit.place,
                  item: unit.item,
                  steps: [
                    ...unit.steps,
                    StatePage.step(UnitStepKind.started, 18, 40, 'implementer'),
                    StatePage.step(UnitStepKind.done, 18, 45, 'implementer'),
                  ],
                )
              else
                unit,
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        (
          next: nextOn(tester, 'reviewer').join(', '),
          bars: barOf(
            'Offline banner wraps',
            TodayWork.review,
          ).evaluate().length,
        ),
        (next: 'Offline banner wraps', bars: 0),
      );
    },
  );

  group(
    'Given Sync v2 with a unit built from 17:00, done at 17:30 and held in its review at 18:00,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              StatePage.unit(
                'R1',
                'The review',
                status: UnitStatus.held,
                place: 1,
                steps: [
                  StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                  StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                  StatePage.step(UnitStepKind.held, 18, 0, 'coordinator'),
                ],
              ),
            ],
          ),
        ),
      );

      testWidgets('when its state opens, '
          'then its review ends at 18:00.', (tester) async {
        await openToday(tester, backend);

        expect(
          tester
              .widget<TodayBar>(barOf('The review', TodayWork.review))
              .span
              .to,
          StatePage.at(18, 0),
        );
      });

      testWidgets(
        'when its state opens, '
        "then it waits in the reviewer's Next, none of it in the implementer's.",
        (tester) async {
          await openToday(tester, backend);

          expect(
            (
              reviewer: nextOn(tester, 'reviewer').join(', '),
              implementer: nextOn(tester, 'implementer').join(', '),
            ),
            (reviewer: 'The review', implementer: ''),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit done at 17:30, held in its review at 18:00 and released at 18:30, '
    'when its state opens, '
    'then its review shows from 17:30 to 18:00 and again from 18:30, none during the hold.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The review',
              status: UnitStatus.review,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                StatePage.step(UnitStepKind.held, 18, 0, 'coordinator'),
                StatePage.step(UnitStepKind.released, 18, 30, 'coordinator'),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        [
          for (final bar in tester.widgetList<TodayBar>(
            barOf('The review', TodayWork.review),
          ))
            (bar.span.from, bar.span.to),
        ],
        [
          (StatePage.at(17, 30), StatePage.at(18, 0)),
          (StatePage.at(18, 30), null),
        ],
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 18:00 on a repeated finding and released for another fix at 18:30, '
    'when its state opens, '
    "then its fix shows from 18:30 on the implementer's lane.",
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.fixing,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                StatePage.step(
                  UnitStepKind.findings,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.parked,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.released,
                  18,
                  30,
                  'coordinator',
                  round: 3,
                ),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      final fix = barOf('The repeat', TodayWork.fix);
      expect(
        (
          from: tester.widget<TodayBar>(fix).span.from,
          implementer: onLane(tester, fix, 'implementer'),
        ),
        (from: StatePage.at(18, 30), implementer: true),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 18:00 on a repeated finding and released at 18:30 with its repeat kept as a flag, '
    'when its state opens, '
    'then it shows its build and no fix.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.passed,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                StatePage.step(
                  UnitStepKind.findings,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.parked,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.released,
                  18,
                  30,
                  'coordinator',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.passed,
                  18,
                  30,
                  'coordinator',
                  round: 3,
                ),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        (
          builds: barOf('The repeat', TodayWork.build).evaluate().length,
          fixes: barOf('The repeat', TodayWork.fix).evaluate().length,
        ),
        (builds: 1, fixes: 0),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 18:00 on a repeated finding, held at 18:10 and released at 18:20, '
    'when its state opens, '
    'then it shows its build and no fix, as it is parked still.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.parked,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                StatePage.step(
                  UnitStepKind.findings,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.parked,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.held,
                  18,
                  10,
                  'coordinator',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.released,
                  18,
                  20,
                  'coordinator',
                  round: 3,
                ),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        (
          builds: barOf('The repeat', TodayWork.build).evaluate().length,
          fixes: barOf('The repeat', TodayWork.fix).evaluate().length,
        ),
        (builds: 1, fixes: 0),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 18:00 on a repeated finding, held at 18:10, released at 18:20 and released for another fix at 18:30, '
    'when its state opens, '
    'then its fix shows from 18:30.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.fixing,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                StatePage.step(
                  UnitStepKind.findings,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.parked,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.held,
                  18,
                  10,
                  'coordinator',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.released,
                  18,
                  20,
                  'coordinator',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.released,
                  18,
                  30,
                  'coordinator',
                  round: 3,
                ),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        tester.widget<TodayBar>(barOf('The repeat', TodayWork.fix)).span.from,
        StatePage.at(18, 30),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 17:30 on a repeated finding and released at 18:00 with its repeat kept as a flag, '
    'when its state opens, '
    "then it waits on you on the implementer's lane from 17:30 to 18:00.",
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.passed,
              place: 1,
              steps: [
                ...builtAndParkedAtHalfFive,
                StatePage.step(
                  UnitStepKind.released,
                  18,
                  0,
                  'coordinator',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.passed,
                  18,
                  0,
                  'coordinator',
                  round: 3,
                ),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      final wait = barOf('The repeat', TodayWork.wait);
      expect(
        (
          times: timesAgainstNow(tester, wait, six, StatePage.drawnAt),
          implementer: onLane(tester, wait.first, 'implementer'),
        ),
        (times: '17:30 to 18:00', implementer: true),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 17:30 on a repeated finding and released for another fix at 18:00, '
    'when its state opens, '
    'then it waits on you from 17:30 to 18:00, then its fix goes from 18:00 to now.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.fixing,
              place: 1,
              steps: [
                ...builtAndParkedAtHalfFive,
                StatePage.step(
                  UnitStepKind.released,
                  18,
                  0,
                  'coordinator',
                  round: 3,
                ),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        (
          wait: timesAgainstNow(
            tester,
            barOf('The repeat', TodayWork.wait),
            six,
            StatePage.drawnAt,
          ),
          fix: timesAgainstNow(
            tester,
            barOf('The repeat', TodayWork.fix),
            six,
            StatePage.drawnAt,
          ),
        ),
        (wait: '17:30 to 18:00', fix: '18:00 to 18:51'),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 17:30 on a repeated finding and dropped at 18:00, '
    'when its state opens, '
    'then it waits on you from 17:30 to 18:00.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.dropped,
              place: 1,
              steps: [
                ...builtAndParkedAtHalfFive,
                StatePage.step(
                  UnitStepKind.dropped,
                  18,
                  0,
                  'coordinator',
                  round: 3,
                ),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        timesAgainstNow(
          tester,
          barOf('The repeat', TodayWork.wait),
          six,
          StatePage.drawnAt,
        ),
        '17:30 to 18:00',
      );
    },
  );

  group(
    'Given Sync v2 with a unit parked at 17:30 on a repeated finding, still parked at 18:51,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              StatePage.unit(
                'R1',
                'The repeat',
                status: UnitStatus.parked,
                place: 1,
                steps: builtAndParkedAtHalfFive,
              ),
            ],
          ),
        ),
      );

      testWidgets(
        'when its state opens, '
        'then it waits on you from 17:30 to now, with waits on you under it.',
        (tester) async {
          await openToday(tester, backend);

          expect(
            (
              times: timesAgainstNow(
                tester,
                barOf('The repeat', TodayWork.wait),
                six,
                StatePage.drawnAt,
              ),
              under: inToday(find.text('waits on you')).evaluate().length,
            ),
            (times: '17:30 to 18:51', under: 1),
          );
        },
      );

      testWidgets('when the mouse rests on its wait, '
          'then its card says it is parked and waits on you.', (tester) async {
        await openToday(tester, backend);

        await restMouseOn(tester, barOf('The repeat', TodayWork.wait));

        expect(
          onCard(find.text('Parked, waits on you · a feature')),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 17:30 on a repeated finding, and the next one the implementer built from 17:45 to 18:15, '
    'when its state opens, '
    'then the next one shows from 17:45 to 18:15, over the wait, which goes from 17:30 to 17:45 and from 18:15 to now.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.parked,
              place: 1,
              steps: builtAndParkedAtHalfFive,
            ),
            StatePage.unit(
              'N1',
              'The next one',
              status: UnitStatus.review,
              place: 2,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 45, 'implementer'),
                StatePage.step(UnitStepKind.done, 18, 15, 'implementer'),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        (
          next: timesAgainstNow(
            tester,
            barOf('The next one', TodayWork.build),
            six,
            StatePage.drawnAt,
          ),
          wait: timesAgainstNow(
            tester,
            barOf('The repeat', TodayWork.wait),
            six,
            StatePage.drawnAt,
          ),
        ),
        (next: '17:45 to 18:15', wait: '17:30 to 17:45, 18:15 to 18:51'),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 17:30 on a repeated finding, while the implementer built the next one from 17:10 to 18:15, '
    'when its state opens, '
    'then the next one shows whole from 17:10 to 18:15, over the wait, which goes from 18:15 to now.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.parked,
              place: 1,
              steps: builtAndParkedAtHalfFive,
            ),
            StatePage.unit(
              'N1',
              'The next one',
              status: UnitStatus.review,
              place: 2,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 10, 'implementer'),
                StatePage.step(UnitStepKind.done, 18, 15, 'implementer'),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        (
          next: timesAgainstNow(
            tester,
            barOf('The next one', TodayWork.build),
            six,
            StatePage.drawnAt,
          ),
          wait: timesAgainstNow(
            tester,
            barOf('The repeat', TodayWork.wait),
            six,
            StatePage.drawnAt,
          ),
        ),
        (next: '17:10 to 18:15', wait: '18:15 to 18:51'),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 17:30 on a repeated finding, held at 17:45 and released at 18:00, '
    'when its state opens, '
    'then it waits on you from 17:30 to 17:45 and again from 18:00 to now.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.parked,
              place: 1,
              steps: [
                ...builtAndParkedAtHalfFive,
                StatePage.step(
                  UnitStepKind.held,
                  17,
                  45,
                  'coordinator',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.released,
                  18,
                  0,
                  'coordinator',
                  round: 3,
                ),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        timesAgainstNow(
          tester,
          barOf('The repeat', TodayWork.wait),
          six,
          StatePage.drawnAt,
        ),
        '17:30 to 17:45, 18:00 to 18:51',
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a light unit done at 17:30 and passed by its coordinator at 18:00, '
    'when its state opens, '
    "then its review shows on the coordinator's lane from 17:30 to 18:00.",
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StateUnit(
              name: 'L1',
              title: 'A light unit',
              kind: StateKind.fix,
              member: 'implementer',
              status: UnitStatus.passed,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                StatePage.step(UnitStepKind.passed, 18, 0, 'coordinator'),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      final review = barOf('A light unit', TodayWork.review);
      final span = tester.widget<TodayBar>(review).span;
      expect(
        (
          coordinator: onLane(tester, review, 'Sync v2'),
          from: span.from,
          to: span.to,
        ),
        (
          coordinator: true,
          from: StatePage.at(17, 30),
          to: StatePage.at(18, 0),
        ),
      );
    },
  );

  group(
    "Given Sync v2 with a first unit in review since its done at 17:00 and a second done at 17:30, held at 18:00 while it waited behind the first,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              StatePage.unit(
                'R1',
                'The first',
                status: UnitStatus.review,
                place: 1,
                steps: [
                  StatePage.step(UnitStepKind.started, 16, 30, 'implementer'),
                  StatePage.step(UnitStepKind.done, 17, 0, 'implementer'),
                ],
              ),
              StatePage.unit(
                'R2',
                'The second',
                status: UnitStatus.held,
                place: 2,
                steps: [
                  StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                  StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                  StatePage.step(UnitStepKind.held, 18, 0, 'coordinator'),
                ],
              ),
            ],
          ),
        ),
      );

      testWidgets('when its state opens, '
          "then the first's review starts at 17:00.", (tester) async {
        await openToday(tester, backend);

        expect(
          tester
              .widget<TodayBar>(barOf('The first', TodayWork.review))
              .span
              .from,
          StatePage.at(17, 0),
        );
      });

      testWidgets(
        'when its state opens, '
        "then the second shows no review, and waits in the reviewer's Next.",
        (tester) async {
          await openToday(tester, backend);

          expect(
            (
              reviews: barOf('The second', TodayWork.review).evaluate().length,
              next: nextOn(tester, 'reviewer').join(', '),
            ),
            (reviews: 0, next: 'The second'),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit held in its review at 18:00 and dropped at 18:30, '
    'when its state opens, '
    "then it shows its build, and waits in no one's Next.",
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The drop',
              status: UnitStatus.dropped,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                StatePage.step(UnitStepKind.held, 18, 0, 'coordinator'),
                StatePage.step(UnitStepKind.dropped, 18, 30, 'coordinator'),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        (
          builds: barOf('The drop', TodayWork.build).evaluate().length,
          next: [
            ...nextOn(tester, 'reviewer'),
            ...nextOn(tester, 'implementer'),
          ].join(', '),
        ),
        (builds: 1, next: ''),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit passed at 18:00 and held at 18:30 before its land, '
    'when its state opens, '
    "then it shows its build, and waits in no one's Next.",
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The pass',
              status: UnitStatus.held,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                StatePage.step(UnitStepKind.passed, 18, 0, 'reviewer'),
                StatePage.step(UnitStepKind.held, 18, 30, 'coordinator'),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        (
          builds: barOf('The pass', TodayWork.build).evaluate().length,
          next: [
            ...nextOn(tester, 'reviewer'),
            ...nextOn(tester, 'implementer'),
          ].join(', '),
        ),
        (builds: 1, next: ''),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit parked at 18:00 on a repeated finding and held at 18:30 before your answer, '
    'when its state opens, '
    "then it shows its build, and waits in no one's Next.",
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'The repeat',
              status: UnitStatus.held,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
                StatePage.step(
                  UnitStepKind.findings,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.parked,
                  18,
                  0,
                  'reviewer',
                  round: 3,
                ),
                StatePage.step(
                  UnitStepKind.held,
                  18,
                  30,
                  'coordinator',
                  round: 3,
                ),
              ],
            ),
          ],
        ),
      );

      await openToday(tester, backend);

      expect(
        (
          builds: barOf('The repeat', TodayWork.build).evaluate().length,
          next: [
            ...nextOn(tester, 'reviewer'),
            ...nextOn(tester, 'implementer'),
          ].join(', '),
        ),
        (builds: 1, next: ''),
      );
    },
  );

  testWidgets(
    'Given Sync v2 at 00:30 with a unit built from 23:45 yesterday, done at midnight, '
    'when you choose Today, '
    'then the day starts at midnight, its review in it and its build out of it.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'R1',
              'Late work',
              status: UnitStatus.review,
              place: 1,
              steps: [
                UnitStep(
                  at: StatePage.at(0, 0).subtract(const Duration(minutes: 15)),
                  kind: UnitStepKind.started,
                  by: 'implementer',
                ),
                StatePage.step(UnitStepKind.done, 0, 0, 'implementer'),
              ],
            ),
          ],
        ),
      );
      await openToday(tester, backend, at: StatePage.at(0, 30));

      await tapAndLetEnd(tester, inToday(find.text('Today')));

      expect(
        (
          reviews: barOf('Late work', TodayWork.review).evaluate().length,
          builds: barOf('Late work', TodayWork.build).evaluate().length,
        ),
        (reviews: 1, builds: 0),
      );
    },
  );

  testWidgets(
    'Given Sync v2 with a unit under way since midnight and Today chosen, '
    'when an hour passes, '
    "then the day still starts at midnight, the unit's start uncut.",
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'M1',
              'Midnight work',
              status: UnitStatus.working,
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 0, 0, 'implementer'),
              ],
            ),
          ],
        ),
      );
      await openToday(tester, backend);
      await tapAndLetEnd(tester, inToday(find.text('Today')));
      final before = tester
          .widget<TodayBar>(barOf('Midnight work', TodayWork.build))
          .cutStart;

      await tester.pump(const Duration(hours: 1));

      expect(
        (
          before: before,
          after: tester
              .widget<TodayBar>(barOf('Midnight work', TodayWork.build))
              .cutStart,
        ),
        (before: false, after: false),
      );
    },
  );

  group(
    "Given Sync v2 with Batch retries the implementer's only unit, queued, its state open,",
    () {
      late FakeBackend backend;
      late StateView started;

      setUp(() {
        final queued = StatePage.batchRetriesUnit;
        backend = StatePage.backend(
          state: StatePage.today.copyWith(units: [queued]),
        );
        started = StatePage.today.copyWith(
          units: [
            StatePage.unit(
              queued.name,
              queued.title,
              status: UnitStatus.working,
              place: queued.place,
              item: queued.item,
              steps: [
                ...queued.steps,
                StatePage.step(UnitStepKind.started, 18, 40, 'implementer'),
              ],
            ),
          ],
        );
      });

      testWidgets('when it starts and half a short motion passes, '
          'then its block is folding away in its place.', (tester) async {
        await openToday(tester, backend);

        backend.tellState(StatePage.syncV2.id, started);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          openedOf(tester, nextBlockOf('Batch retries')),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets("when it starts and motion.md's limit passes, "
          'then its block is gone, its build under way.', (tester) async {
        await openToday(tester, backend);

        backend.tellState(StatePage.syncV2.id, started);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          (
            blocks: nextBlockOf('Batch retries').evaluate().length,
            builds: barOf('Batch retries', TodayWork.build).evaluate().length,
          ),
          (blocks: 0, builds: 1),
        );
      });
    },
  );

  group(
    "Given reduced motion and Sync v2 with Batch retries the implementer's only unit, queued, its state open,",
    () {
      late FakeBackend backend;
      late StateView started;

      setUp(() {
        final queued = StatePage.batchRetriesUnit;
        backend = StatePage.backend(
          state: StatePage.today.copyWith(units: [queued]),
        );
        started = StatePage.today.copyWith(
          units: [
            StatePage.unit(
              queued.name,
              queued.title,
              status: UnitStatus.working,
              place: queued.place,
              item: queued.item,
              steps: [
                ...queued.steps,
                StatePage.step(UnitStepKind.started, 18, 40, 'implementer'),
              ],
            ),
          ],
        );
      });

      testWidgets('when it starts and a frame passes, '
          'then its block is gone at once, its build under way.', (
        tester,
      ) async {
        setReducedMotion(tester);
        await openToday(tester, backend);

        backend.tellState(StatePage.syncV2.id, started);
        await deliver(tester);
        await tester.pump();

        expect(
          (
            blocks: nextBlockOf('Batch retries').evaluate().length,
            builds: barOf('Batch retries', TodayWork.build).evaluate().length,
          ),
          (blocks: 0, builds: 1),
        );
      });
    },
  );

  testWidgets(
    'Given Sync v2 working alone, with no team, coming back with no units, '
    'when its state opens, '
    'then it shows no Today and Next (A288).',
    (tester) async {
      await showStatePage(
        tester,
        StatePage.backend(chats: StatePage.alone),
        StatePage.syncV2.id,
      );

      await openState(tester);

      expect(find.byType(TodayAndNext), findsNothing);
    },
  );

  group(
    'Given a build from 17:50, still under way, and a fix from 18:12 to 18:38 on one lane,',
    () {
      late List<TodaySpan> spans;

      setUp(
        () => spans = [
          TodaySpan(
            unit: StatePage.batchesUnit,
            lane: 'implementer',
            work: TodayWork.build,
            from: StatePage.at(17, 50),
          ),
          TodaySpan(
            unit: StatePage.conflictsUnit,
            lane: 'implementer',
            work: TodayWork.fix,
            from: StatePage.at(18, 12),
            to: StatePage.at(18, 38),
          ),
        ],
      );

      test(
        'when its pieces are drawn at 18:51, '
        'then the build shows to 18:12 and again from 18:38 to now, the fix between.',
        () {
          final pieces = piecesOf(spans, StatePage.drawnAt);

          expect(
            [
              for (final piece in pieces)
                (piece.span.work, piece.from, piece.to),
            ],
            [
              (TodayWork.build, StatePage.at(17, 50), StatePage.at(18, 12)),
              (TodayWork.build, StatePage.at(18, 38), StatePage.drawnAt),
              (TodayWork.fix, StatePage.at(18, 12), StatePage.at(18, 38)),
            ],
          );
        },
      );
    },
  );

  group(
    "Given Sync v2 coming back with its team's units, two more members idle in it, its state open in a short window, its panel scrolled half way down, and its day ending at now,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today,
          chats: StatePage.widerTeam,
        ),
      );

      testWidgets('when the wheel turns down over the day, '
          'then the day stays at now, the panel staying where it is.', (
        tester,
      ) async {
        await openToday(tester, backend, window: short);
        await scrollPanel(tester, .5);
        final before = (
          line: readLineX(tester),
          panel: panelScroll(tester).pixels,
        );

        await turnWheel(
          tester,
          tester.getCenter(barOf('Conflict resolution', TodayWork.build)),
          100,
        );
        await letMotionEnd(tester);

        expect(
          (
            atNow: near(readLineX(tester), before.line),
            panel: panelScroll(tester).pixels,
          ),
          (atNow: true, panel: before.panel),
        );
      });

      testWidgets(
        "when a touchpad's two fingers move up 50 over the reviewer's lane's head, then back down 25, "
        'then the day goes back, the panel staying where it is.',
        (tester) async {
          await openToday(tester, backend, window: short);
          await scrollPanel(tester, .5);
          final before = (
            line: readLineX(tester),
            panel: panelScroll(tester).pixels,
          );

          await moveFingers(
            tester,
            tester.getCenter(inToday(find.text('reviewer'))),
            [const Offset(0, -50), const Offset(0, -25)],
          );

          expect(
            (
              back: readLineX(tester) > before.line,
              panel: panelScroll(tester).pixels,
            ),
            (back: true, panel: before.panel),
          );
        },
      );

      testWidgets(
        "when a touchpad's two fingers move down 4 over the day, then up 6, before a frame, "
        'then the day stays at now, the panel staying where it is.',
        (tester) async {
          await openToday(tester, backend, window: short);
          await scrollPanel(tester, .5);
          final before = (
            line: readLineX(tester),
            panel: panelScroll(tester).pixels,
          );

          await moveFingers(
            tester,
            tester.getCenter(barOf('Conflict resolution', TodayWork.build)),
            [const Offset(0, 4), const Offset(0, -2)],
          );

          expect(
            (
              atNow: near(readLineX(tester), before.line),
              panel: panelScroll(tester).pixels,
            ),
            (atNow: true, panel: before.panel),
          );
        },
      );

      testWidgets("when the wheel turns up over the reviewer's lane's head, "
          'then the day goes back, the panel staying where it is.', (
        tester,
      ) async {
        await openToday(tester, backend, window: short);
        await scrollPanel(tester, .5);
        final before = (
          line: readLineX(tester),
          panel: panelScroll(tester).pixels,
        );

        await turnWheel(
          tester,
          tester.getCenter(inToday(find.text('reviewer'))),
          -100,
        );
        await letMotionEnd(tester);

        expect(
          (
            back: readLineX(tester) > before.line,
            panel: panelScroll(tester).pixels,
          ),
          (back: true, panel: before.panel),
        );
      });

      testWidgets("when the wheel turns up over Batch retries' block in Next, "
          'then the day goes back, the panel staying where it is.', (
        tester,
      ) async {
        await openToday(tester, backend, window: short);
        await scrollPanel(tester, .5);
        final before = (
          line: readLineX(tester),
          panel: panelScroll(tester).pixels,
        );

        await turnWheel(
          tester,
          tester.getCenter(nextBlockOf('Batch retries')),
          -100,
        );
        await letMotionEnd(tester);

        expect(
          (
            back: readLineX(tester) > before.line,
            panel: panelScroll(tester).pixels,
          ),
          (back: true, panel: before.panel),
        );
      });

      testWidgets("when a touchpad's two fingers move down over the day, "
          'then the day goes back, the panel staying where it is.', (
        tester,
      ) async {
        await openToday(tester, backend, window: short);
        await scrollPanel(tester, .5);
        final before = (
          line: readLineX(tester),
          panel: panelScroll(tester).pixels,
        );

        await moveFingers(
          tester,
          tester.getCenter(barOf('Conflict resolution', TodayWork.build)),
          [const Offset(0, 40)],
        );

        expect(
          (
            back: readLineX(tester) > before.line,
            panel: panelScroll(tester).pixels,
          ),
          (back: true, panel: before.panel),
        );
      });
    },
  );

  group(
    "Given Sync v2 coming back with its team's units, Installed its one fact, two more members idle in it, its state open in a short window, its panel scrolled to its foot,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.todayInstalled,
          chats: StatePage.widerTeam,
        ),
      );

      testWidgets(
        'when the wheel turns up over Installed, its pill under Today and Next, '
        'then the panel scrolls up.',
        (tester) async {
          await openToday(tester, backend, window: short);
          await scrollPanel(tester, 1);
          final before = panelScroll(tester).pixels;

          await turnWheel(
            tester,
            tester.getCenter(
              inState(find.text('Installed server b382eea · phone b382eea')),
            ),
            -100,
          );
          await letMotionEnd(tester);

          expect(panelScroll(tester).pixels, lessThan(before));
        },
      );
    },
  );

  group(
    "Given Sync v2 coming back with its team's units, two more members idle in it, its state open in a short window, its panel scrolled half way down, and its day turned back to its oldest end,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today,
          chats: StatePage.widerTeam,
        ),
      );

      testWidgets(
        'when the wheel turns up over the day at 12:00, '
        'then the day stays at its oldest end, the panel staying where it is.',
        (tester) async {
          await openToday(tester, backend, window: short);
          await scrollPanel(tester, .5);
          await turnWheel(
            tester,
            tester.getCenter(barOf('Conflict resolution', TodayWork.build)),
            -100000,
          );
          await letMotionEnd(tester);
          final before = (
            noon: tester.getCenter(inToday(find.text('12:00'))).dx,
            panel: panelScroll(tester).pixels,
          );

          await turnWheel(
            tester,
            Offset(
              before.noon,
              tester.getCenter(inToday(find.text('reviewer'))).dy,
            ),
            -100,
          );
          await letMotionEnd(tester);

          expect(
            (
              atOldest: near(
                tester.getCenter(inToday(find.text('12:00'))).dx,
                before.noon,
              ),
              panel: panelScroll(tester).pixels,
            ),
            (atOldest: true, panel: before.panel),
          );
        },
      );
    },
  );

  group(
    "Given Sync v2's units Sync log, Retry queue, Pool size, Batch limit and Export path, landed ten minutes apart from 18:00 to 18:40, its state open,",
    () {
      const titles = [
        'Sync log',
        'Retry queue',
        'Pool size',
        'Batch limit',
        'Export path',
      ];
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              for (final (index, title) in titles.indexed)
                StatePage.unit(
                  'A${index + 1}',
                  title,
                  status: UnitStatus.landed,
                  place: index + 1,
                  steps: [
                    StatePage.step(
                      UnitStepKind.landed,
                      18,
                      index * 10,
                      'coordinator',
                    ),
                  ],
                ),
            ],
          ),
        ),
      );

      testWidgets(
        'when it shows, '
        "then their marks' words each stand whole in the day, no two overlapping.",
        (tester) async {
          await openToday(tester, backend);

          final words = [
            for (final title in titles)
              for (final shown in inToday(
                find.text('$title landed'),
              ).evaluate())
                (
                  words: tester.getRect(find.byWidget(shown.widget)),
                  day: tester.getRect(
                    find
                        .ancestor(
                          of: find.byWidget(shown.widget),
                          matching: find.byType(ClipRect),
                        )
                        .first,
                  ),
                ),
          ];

          expect([
            for (final (:words, :day) in words)
              if (words.left < day.left - .5 || words.right > day.right + .5)
                'cut at the day\'s edge: $words',
            for (final (index, one) in words.indexed)
              for (final other in words.skip(index + 1))
                if (one.words.left < other.words.right &&
                    other.words.left < one.words.right)
                  'overlapping: ${one.words} and ${other.words}',
          ], isEmpty);
        },
      );

      testWidgets('when it shows, '
          "then Export path's mark, the latest, says Export path landed.", (
        tester,
      ) async {
        await openToday(tester, backend);

        expect(inToday(find.text('Export path landed')), findsOneWidget);
      });
    },
  );

  group(
    "Given Sync v2's members named server-implementer and server-implementer-2,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today,
          chats: [
            StatePage.syncV2.copyWith(
              members: [
                Member(chat: StatePage.reviewer.id, name: 'server-implementer'),
                Member(
                  chat: StatePage.implementer.id,
                  name: 'server-implementer-2',
                ),
              ],
            ),
            StatePage.reviewer,
            StatePage.implementer,
            StatePage.flaky,
          ],
        ),
      );

      testWidgets('when its state shows, '
          "then their lanes' heads read apart, each shown whole in its head.", (
        tester,
      ) async {
        await openToday(tester, backend);

        final shown = [
          for (final name in tester.renderObjectList<RenderParagraph>(
            inToday(
              find.byWidgetPredicate(
                (widget) =>
                    widget is RichText &&
                    widget.text.toPlainText().startsWith('serv'),
              ),
            ),
          ))
            (
              words: name.text.toPlainText(),
              whole:
                  name.getMaxIntrinsicWidth(double.infinity) <=
                  name.size.width + .5,
            ),
        ];

        expect(
          (
            heads: shown.length,
            apart: shown.first.words != shown.last.words,
            whole: shown.every((head) => head.whole),
          ),
          (heads: 2, apart: true, whole: true),
        );
      });
    },
  );

  group(
    "Given Sync v2 coming back with its team's units, two more members idle in it, its state open in a desktop window 900 wide and 440 tall, its panel scrolled half way down,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today,
          chats: StatePage.widerTeam,
        ),
      );

      testWidgets(
        "when a touchpad's two fingers move down over Batch retries' block in Next, "
        'then the day goes back, the panel staying where it is.',
        (tester) async {
          await openToday(tester, backend, window: const Size(900, 440));
          await scrollPanel(tester, .5);
          final before = (
            line: readLineX(tester),
            panel: panelScroll(tester).pixels,
          );

          await moveFingers(
            tester,
            tester.getCenter(nextBlockOf('Batch retries')),
            [const Offset(0, 40)],
          );

          expect(
            (
              back: readLineX(tester) > before.line,
              panel: panelScroll(tester).pixels,
            ),
            (back: true, panel: before.panel),
          );
        },
      );
    },
  );

  group(
    'Given Sync v2 on a day when 0.9.2 was released at 15:40 and Export path landed at 16:00, its state open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: releasedThenExportPath));

      testWidgets(
        "when the mouse rests on the release's mark, "
        "then a tip says 0.9.2 released, its words under it having given way to Export path's.",
        (tester) async {
          await openToday(tester, backend);

          await restMouseOn(tester, markOf('0.9.2 released'));

          expect(wordsShown(tester, '0.9.2 released'), (under: 0, tip: 1));
        },
      );
    },
  );

  group(
    'Given Sync v2 on a day when 0.9.2 was released at 15:40 and Export path landed at 16:00, its desktop window made 900 wide and 440 tall, its state open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: releasedThenExportPath));

      testWidgets(
        "when the mouse rests on the release's mark, "
        "then a tip says 0.9.2 released, its words under it having given way to Export path's.",
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);
          tester.view.physicalSize = const Size(900, 440);
          await tester.pump();
          await letMotionEnd(tester);
          await openState(tester);

          await restMouseOn(tester, markOf('0.9.2 released').hitTestable());

          expect(wordsShown(tester, '0.9.2 released'), (under: 0, tip: 1));
        },
      );
    },
  );
}
