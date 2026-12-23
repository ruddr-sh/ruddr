import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;
import 'package:ruddr_flutter/src/shell/review_history.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart' show BarLine;

import '../support/big_review.dart';
import '../support/long_lists.dart';
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'team_review_test.dart' show openTeamReview;

// A review's list keeps its head in sight, and says which folder you're in,
// however far you scroll (L520; review.md, *The list's head stays too*; the
// owner, 2026-12-22, on a review of 4,495 files): what's left, Tests and the
// keys stay over it on every key, then the heading of the part you're in,
// and in Files the folder that holds the first row in sight, by its path.

/// Desk 25's folders, and the desk itself.
final desk25 = BigReview.deskOf(25);
final answers25 = '$desk25/answers';
final calls25 = '$desk25/calls';
final views25 = '$desk25/views';

/// Its part's heading, and its folder's head in it.
Finder get inTheReview => inReviewList(find.text('In the review'));
Finder get branchHead => inReviewList(find.text('kestrel · first-look'));

/// Opens the big review given the window, [tall] as the window is.
Future<void> openBig(
  WidgetTester tester,
  FakeBackend backend, {
  double tall = 800,
}) async {
  await startWithReview(tester, backend, size: Size(1280, tall));
  await openReviewExpanded(tester);
}

/// Clicks the list's key reading [name], and waits out what that moves.
Future<void> clickKey(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(of: listKeys, matching: find.textContaining(name)),
  );
  await letPageSettle(tester);
}

/// Where the first of what [finder] finds in sight stands down the window.
double topOf(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.hitTestable().first).dy;

void main() {
  readsSemantics();

  group(
    "Given a review of 5,052 files on kestrel's branch first-look, its list on Files,",
    () {
      late FakeBackend backend;

      setUp(() => backend = BigReview.backend());

      testWidgets('when it opens, '
          "then no folder's line is kept over its rows.", (tester) async {
        await openBig(tester, backend);

        expect(keptPath(tester), isNull);
      });

      testWidgets(
        'when it scrolls to its middle, '
        'then what is left, Tests, the keys, In the review and its branch stand where they stood.',
        (tester) async {
          await openBig(tester, backend);
          final heads = [
            inReviewList(find.byType(ReviewProgress)),
            inReviewList(find.text('Tests')),
            listKeys,
            inTheReview,
            branchHead,
          ];
          final stood = [for (final head in heads) topOf(tester, head)];

          await scrollToMiddle(tester);

          expect([for (final head in heads) topOf(tester, head)], stood);
        },
      );

      testWidgets('when it scrolls to its middle, '
          'then it builds only the rows on screen and a little past it.', (
        tester,
      ) async {
        await openBig(tester, backend);

        await scrollToMiddle(tester);

        final (:built, :nearScreen) = builtNear(
          tester,
          scroll: reviewList,
          rows: find.byType(ReviewFileRow, skipOffstage: false),
        );
        expect(
          (fewerThanAll: built < BigReview.files, nearScreen: nearScreen),
          (fewerThanAll: true, nearScreen: true),
        );
      });

      testWidgets(
        "when a case of desk 25's calls is the first row in sight, "
        'then the line under its branch names that folder by its whole path, with its 25 changes left.',
        (tester) async {
          await openBig(tester, backend);

          await putRowAt(tester, '$calls25/${BigReview.caseOf(9)}', 300);
          await putRowAt(
            tester,
            '$calls25/${BigReview.caseOf(9)}',
            headFoot(tester),
          );

          expect(keptPath(tester), calls25);
          expect(
            find.descendant(of: keptFolder, matching: find.text('25')),
            findsOneWidget,
          );
          expect(
            tester.getTopLeft(keptFolder).dy,
            greaterThan(topOf(tester, branchHead)),
          );
        },
      );

      testWidgets(
        "when it goes down from desk 25's answers through its calls, a few points at a time, "
        'then the line names the folder of the first file in sight at each step, answers and then calls.',
        (tester) async {
          await openBig(tester, backend);
          await putRowAt(tester, '$answers25/${BigReview.caseOf(20)}', 300);

          final named = await _eachStep(tester, by: 9, steps: 60);

          expect(named.map((step) => step.kept).toSet(), {answers25, calls25});
          expect([
            for (final (:kept, :holds) in named) kept == holds,
          ], everyElement(isTrue));
        },
      );

      testWidgets(
        "when it goes up from desk 25's calls through its answers, a few points at a time, "
        'then the line names the folder of the first file in sight at each step, calls and then answers.',
        (tester) async {
          await openBig(tester, backend);
          await putRowAt(tester, '$calls25/${BigReview.caseOf(9)}', 300);

          final named = await _eachStep(tester, by: -9, steps: 60);

          expect(named.map((step) => step.kept).toSet(), {calls25, answers25});
          expect([
            for (final (:kept, :holds) in named) kept == holds,
          ], everyElement(isTrue));
        },
      );

      testWidgets(
        "when desk 25's notes, after its four folders, is the first row in sight, "
        'then the line names desk 25.',
        (tester) async {
          await openBig(tester, backend);

          await putRowAt(tester, '$desk25/notes.md', 300);
          await putRowAt(tester, '$desk25/notes.md', headFoot(tester));

          expect(keptPath(tester), desk25);
        },
      );

      testWidgets(
        "when desk 25's calls' own line stands first under its branch, "
        'then no line is kept over it.',
        (tester) async {
          await openBig(tester, backend);
          await putRowAt(tester, calls25, 300);

          await putRowAt(
            tester,
            calls25,
            rectsOf(
              tester,
              inReviewList(find.byType(ReviewFolderHead)).hitTestable(),
            ).first.bottom,
          );

          expect(keptPath(tester), isNull);
          expect(treeRowAt(calls25).hitTestable(), findsOneWidget);
        },
      );

      testWidgets(
        "when the line of desk 25's views is clicked, far under its own, "
        "then its own line stands first under its branch, and none is kept over it.",
        (tester) async {
          await openBig(tester, backend);
          await putRowAt(tester, '$views25/${BigReview.caseOf(24)}', 300);
          expect(keptPath(tester), views25);
          final branch = tester.getBottomLeft(
            inReviewList(find.byType(ReviewFolderHead)).hitTestable(),
          );

          await tester.tap(keptFolder);
          await settle(tester);

          expect(keptPath(tester), isNull);
          expect(
            tester.getTopLeft(treeRowAt(views25)).dy,
            moreOrLessEquals(branch.dy, epsilon: 1),
          );
        },
      );

      testWidgets(
        'when it scrolls to its middle and the wheel turns over its keys, '
        'then its rows scroll by as much.',
        (tester) async {
          await openBig(tester, backend);
          await scrollToMiddle(tester);
          final position = positionIn(tester, reviewList);
          final stood = position.pixels;

          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: tester.getCenter(listKeys),
              scrollDelta: const Offset(0, 90),
            ),
          );
          await settle(tester);

          expect(position.pixels, moreOrLessEquals(stood + 90, epsilon: 1));
        },
      );

      testWidgets(
        'when it scrolls to its middle, Threads is clicked, '
        "then its first thread stands under Threads' first heading, in sight.",
        (tester) async {
          await openBig(tester, backend);
          await scrollToMiddle(tester);

          await clickKey(tester, 'Threads');

          final heading = inReviewList(find.text('WAITING ON YOU'));
          expect(
            topOf(tester, heading),
            greaterThanOrEqualTo(tester.getBottomLeft(listKeys).dy),
          );
          expect(
            topOf(tester, inReviewList(find.textContaining('Is case 2 still'))),
            greaterThan(topOf(tester, heading)),
          );
        },
      );

      testWidgets(
        'when it scrolls to its middle, and Threads and then Files are clicked, '
        'then the row that was first in sight is again, where it stood.',
        (tester) async {
          await openBig(tester, backend);
          await scrollToMiddle(tester);
          final first = firstFileUnder(tester, headFoot(tester));
          final stood = tester.getTopLeft(treeRowAt(first)).dy;

          await clickKey(tester, 'Threads');
          await clickKey(tester, 'Files');

          expect(tester.getTopLeft(treeRowAt(first)).dy, stood);
        },
      );

      testWidgets(
        'when Files, Threads and Commits are each scrolled to their middle, and each is clicked again, '
        'then each stands where it was left.',
        (tester) async {
          await openBig(tester, backend);
          double at() => positionIn(tester, reviewList).pixels;
          await scrollToMiddle(tester);
          final files = at();
          await clickKey(tester, 'Threads');
          await scrollToMiddle(tester);
          final threads = at();
          await clickKey(tester, 'Commits');
          await scrollToMiddle(tester);
          final commits = at();
          expect([files, threads, commits], everyElement(greaterThan(100)));

          await clickKey(tester, 'Files');
          final filesAgain = at();
          await clickKey(tester, 'Threads');
          final threadsAgain = at();
          await clickKey(tester, 'Commits');

          expect([filesAgain, threadsAgain, at()], [files, threads, commits]);
        },
      );

      testWidgets('when Threads is clicked and its motion is midway, '
          'then its threads are fading in, where they stand.', (tester) async {
        await openBig(tester, backend);
        await tester.tap(
          find.descendant(
            of: listKeys,
            matching: find.textContaining('Threads'),
          ),
        );
        await tester.pump();

        await tester.pump(midMotion);

        final midway = _rowsShown(tester);
        final heading = topOf(
          tester,
          inReviewList(find.text('WAITING ON YOU')),
        );
        await settle(tester);
        expect(midway, allOf(greaterThan(0), lessThan(1)));
        expect(_rowsShown(tester), 1);
        expect(
          topOf(tester, inReviewList(find.text('WAITING ON YOU'))),
          heading,
        );
      });

      testWidgets('when it opens, '
          'then no line stands under its head, as no row goes beneath.', (
        tester,
      ) async {
        await openBig(tester, backend);

        expect(_lineUnderHead(tester).shown, isFalse);
      });

      testWidgets(
        'when it scrolls to its middle, '
        "then a line stands under its folder's line, over the rows beneath.",
        (tester) async {
          await openBig(tester, backend);

          await scrollToMiddle(tester);

          final (:shown, :top) = _lineUnderHead(tester);
          expect(shown, isTrue);
          expect(top, tester.getBottomLeft(keptFolder).dy);
        },
      );

      testWidgets(
        'when a screen reader goes up to a row that stands under its head, '
        'then the row comes whole into sight under it.',
        (tester) async {
          await openBig(tester, backend);
          await putRowAt(tester, '$calls25/${BigReview.caseOf(9)}', 300);
          final hidden = treeRowAt('$calls25/${BigReview.caseOf(3)}');
          expect(tester.getTopLeft(hidden).dy, lessThan(headFoot(tester)));

          final node = tester.getSemantics(hidden);
          node.owner!.performAction(node.id, SemanticsAction.showOnScreen);
          await settle(tester);

          expect(
            tester.getTopLeft(hidden).dy,
            greaterThanOrEqualTo(headFoot(tester) - .5),
          );
        },
      );
    },
  );

  group(
    "Given a review of 300 commits and 80 threads, half of them answered by its agent,",
    () {
      late FakeBackend backend;

      setUp(() => backend = BigReview.backend());

      testWidgets('when Commits is clicked and scrolls to its middle, '
          'then the keys stand, and Commits over its first commit in sight.', (
        tester,
      ) async {
        await openBig(tester, backend);
        final keys = tester.getTopLeft(listKeys);
        await clickKey(tester, 'Commits');

        await scrollToMiddle(tester);

        final heading = inReviewList(find.text('COMMITS'));
        expect(tester.getTopLeft(listKeys), keys);
        expect(
          topOf(tester, heading),
          greaterThanOrEqualTo(tester.getBottomLeft(listKeys).dy),
        );
        expect(
          topOf(tester, inReviewList(find.byType(HistoryRow))),
          greaterThan(topOf(tester, heading)),
        );
      });

      testWidgets(
        'when Threads is clicked and scrolls through its 40 that wait on you, '
        'then Waiting on you stays over them.',
        (tester) async {
          await openBig(tester, backend);
          await clickKey(tester, 'Threads');

          await scrollReviewList(tester, 800);

          expect(_keptHeading(tester), 'WAITING ON YOU');
        },
      );

      testWidgets(
        'when Threads is clicked and scrolls to its foot, through the answered ones, '
        'then Answered stays over them.',
        (tester) async {
          await openBig(tester, backend);
          await clickKey(tester, 'Threads');

          await takeListToFoot(tester, reviewList);

          expect(_keptHeading(tester), 'ANSWERED');
        },
      );
    },
  );

  group(
    "Given a team's review of what landed, then A110's 40 files, then S128's 40 files,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TeamReview.backend(
          review: TeamReview.reviewOf(
            folders: [
              for (final (key, name, head) in [
                ('', 'pebble_sync', TeamReview.landed),
                ('A110', 'A110', TeamReview.a110),
                ('S128', 'S128', TeamReview.s128),
              ])
                ReviewFolder(
                  key: key,
                  name: name,
                  branch: 'sync-v2',
                  base: TeamReview.base,
                  head: head,
                  started: key.isEmpty,
                ),
            ],
            units: const [
              ReviewUnit(
                key: 'A110',
                name: 'A110',
                title: 'A card opens around your pointer',
                member: 'implementer',
                status: UnitStatus.review,
                round: 2,
              ),
              ReviewUnit(
                key: 'S128',
                name: 'S128',
                title: "The server's timing tests hold",
                member: 'implementer',
                status: UnitStatus.fixing,
                round: 1,
              ),
            ],
            files: [
              for (final (unit, head) in [
                ('A110', TeamReview.a110),
                ('S128', TeamReview.s128),
              ])
                for (var n = 10; n < 50; n++)
                  ReviewFile(
                    path: '$unit/lib/sync/part_$n.dart',
                    folderKey: unit,
                    folderPath: 'lib/sync/part_$n.dart',
                    changes: [
                      FoldersReview.added('$unit$n', ['// $n'], head),
                    ],
                  ),
            ],
            commits: const [],
          ),
        ),
      );

      testWidgets(
        "when Files is clicked and one of S128's files is the first in sight, "
        "then S128's head stands over it, and its folder's line, lib/sync, under that.",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickKey(tester, 'Files');

          await takeListToFoot(tester, reviewList);

          final unit = inReviewList(find.text('S128')).hitTestable();
          expect(unit, findsOneWidget);
          expect(inReviewList(find.text('A110')).hitTestable(), findsNothing);
          expect(keptPath(tester), 'lib/sync');
          expect(
            tester.getTopLeft(keptFolder).dy,
            greaterThan(tester.getTopLeft(unit).dy),
          );
        },
      );
    },
  );

  group(
    'Given a review of 5,052 files in a window 420 tall, too short for the head of its list,',
    () {
      late FakeBackend backend;

      setUp(() => backend = BigReview.backend());

      testWidgets('when it scrolls to its middle, '
          'then the keys alone stay, at its top, over the rows.', (
        tester,
      ) async {
        await openBig(tester, backend, tall: 420);
        final top = tester.getTopLeft(reviewList).dy;

        await scrollToMiddle(tester);

        expect(
          [
            inReviewList(find.byType(ReviewProgress)),
            inReviewList(find.text('Tests')),
            inTheReview,
            keptFolder,
          ].map((each) => each.hitTestable().evaluate().length),
          [0, 0, 0, 0],
        );
        final keys = tester.getRect(listKeys);
        expect(keys.top - top, inInclusiveRange(0, keys.height));
      });
    },
  );
}

/// How far the list's rows have faded in.
double _rowsShown(WidgetTester tester) => tester
    .widget<SliverFadeTransition>(
      inReviewList(find.byType(SliverFadeTransition)),
    )
    .opacity
    .value;

/// The hairline under what stays over the list: whether it shows, and where.
({bool shown, double top}) _lineUnderHead(WidgetTester tester) {
  final line = inReviewList(find.byType(BarLine));
  return (
    shown: tester.widget<BarLine>(line).shown,
    top: tester.getTopLeft(line).dy,
  );
}

/// The part's heading that stands over the list's rows, the last in sight
/// before them.
String _keptHeading(WidgetTester tester) {
  final keys = tester.getBottomLeft(listKeys).dy;
  final headings = [
    for (final name in ['WAITING ON YOU', 'ANSWERED'])
      for (final rect in rectsOf(
        tester,
        inReviewList(find.text(name)).hitTestable(),
      ))
        (name: name, top: rect.top),
  ]..sort((one, other) => one.top.compareTo(other.top));
  expect(headings.first.top, greaterThanOrEqualTo(keys));
  return headings.first.name;
}

/// Scrolls the list [by] points, [steps] times, and gives at each step the
/// folder its line names and the one that holds the first file in sight
/// under it; those where a folder's own line stands there aside, since the
/// line gives way to it.
Future<List<({String? kept, String holds})>> _eachStep(
  WidgetTester tester, {
  required double by,
  required int steps,
}) async {
  final position = positionIn(tester, reviewList);
  final named = <({String? kept, String holds})>[];
  for (var step = 0; step < steps; step++) {
    position.jumpTo(position.pixels + by);
    await tester.pump();
    final foot = headFoot(tester);
    final own = inReviewList(find.byType(ReviewFolderRow)).evaluate().any((
      row,
    ) {
      final box = row.renderObject! as RenderBox;
      final top = box.localToGlobal(Offset.zero).dy;
      return top > foot - box.size.height - 1 && top < foot + 1;
    });
    if (own) continue;
    final file = firstFileUnder(tester, foot);
    named.add((
      kept: keptPath(tester),
      holds: file.substring(0, file.lastIndexOf('/')),
    ));
  }
  return named;
}
