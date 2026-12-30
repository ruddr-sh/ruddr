import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';

import '../backend/server_backend_test.dart' show backendOver;
import '../support/app.dart' show deliver;
import '../support/big_review.dart';
import '../support/builds.dart';
import '../support/fake_api.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/review_tests_view.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/told_moves.dart';

// A review's screen as its server tells its state by what moved (A462;
// S626): the same as with the state told whole, as a server from before
// tells it, only the rows that moved building again, of three files or five
// thousand.

const picker = ToldReview.picker;
const menu = ToldReview.menu;
const first = ToldReview.first;
const second = ToldReview.second;
const toReview = wire.ReviewGroup.toReview;
const reviewed = wire.ReviewGroup.reviewed;
const waitingOnYou = wire.ReviewGroup.waitingOnYou;
const row = ToldReview.row;
const moved = ToldReview.moved;
const whole = ToldReview.whole;
const stateOf = ToldReview.stateOf;

/// Your note on the picker's first line, written on the first commit.
final note = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, 30),
  id: 'n1',
  note: 'n1',
  words: 'Why the first?',
  path: '$picker:1',
  text: 'final picked = models.first;',
  address: first,
);

/// Every text the review shows, in its order, and each file's mark in its
/// list.
List<String> screenOf(WidgetTester tester) => [
  for (final element in inReview(find.byType(Text)).evaluate())
    switch (element.widget as Text) {
      final text =>
        text.data ?? text.textSpan!.toPlainText(includePlaceholders: false),
    },
  for (final row in tester.widgetList<ReviewFileRow>(
    inReviewList(find.byType(ReviewFileRow)),
  ))
    '${row.path} ${row.reviewed ? 'reviewed' : 'to review'}',
];

/// The app with [ToldReview] given the window, its page holding [thread],
/// seen at its first commit, [open] clicked in its list, once its server told
/// [events]: what it shows then.
Future<List<String>> shownAfter(
  WidgetTester tester,
  List<wire.ReviewEvent> events, {
  List<PageEntry> thread = const [],
  String open = 'Files',
}) async {
  await _tells(tester, events, thread: thread, open: open);
  return screenOf(tester);
}

/// What the same review's Tests show, once its server told [events].
Future<List<String>> testsAfter(
  WidgetTester tester,
  List<wire.ReviewEvent> events,
) async {
  await _tells(tester, events, open: 'Tests');
  return testsShown(tester);
}

Future<void> _tells(
  WidgetTester tester,
  List<wire.ReviewEvent> events, {
  List<PageEntry> thread = const [],
  required String open,
}) async {
  await tester.pumpWidget(const SizedBox());
  final api = FakeApi();
  await startWithReview(
    tester,
    ReviewOverServer(backendOver(api), thread: thread)
      ..reviewTestsGiven[ReviewPage.id] = ToldReview.tests,
  );
  await openReviewExpanded(tester);
  final stream = api.reviewStreams[ReviewPage.id.value]!.last
    ..add(ToldReview.snapshot(stateOf(seenHead: first)));
  await letPageSettle(tester);
  await tester.tap(
    open == 'Tests' ? inReviewList(find.text(open)) : reviewKey(open),
  );
  await letPageSettle(tester);
  for (final event in events) {
    stream.add(event);
    await letPageSettle(tester);
  }
}

/// The app with [ToldReview] given the window, told with no file's lines, as
/// its server sends it, each asked of [api] as it shows, and the file named
/// [open] clicked in its list: its stream.
Future<StreamController<wire.ReviewEvent>> opensBare(
  WidgetTester tester,
  FakeApi api, {
  required String open,
}) async {
  await startWithReview(tester, ReviewOverServer(backendOver(api)));
  await openReviewExpanded(tester);
  final stream = api.reviewStreams[ReviewPage.id.value]!.last
    ..add(ToldReview.bare());
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text(open)));
  await letPageSettle(tester);
  return stream;
}

/// The paths of the files' and the folders' rows among what [built].
List<String> filesRowsIn(List<StatelessWidget> built) => [
  for (final row in built)
    switch (row) {
      ReviewFileRow(:final path) || ReviewFolderRow(:final path) => path,
      _ => null,
    },
].nonNulls.toList();

/// [review] with [waiting]'s files waiting on you, their agent having
/// answered your notes on them, and nothing else moved.
Review waitingIn(Review review, Set<String> waiting) => review.standing(
  ReviewState(
    head: review.state.head,
    seenHead: review.state.seenHead,
    files: review.state.files.withRows([
      for (final path in waiting)
        ReviewRow(
          key: path,
          group: ReviewGroup.waitingOnYou,
          changes: review.state.files.rowOf(path)!.changes,
        ),
    ]),
    commits: review.state.commits,
  ),
);

void main() {
  readsSemantics();

  group(
    "Given a review of lib/picker.dart's c1 and c2, lib/menu.dart's m1 and test/picker_test.dart's t1, seen at its first commit,",
    () {
      testWidgets(
        'when a move tells the menu marked, '
        'then the review shows what it shows with the state told whole, the menu reviewed and 3 changes left.',
        (tester) async {
          final files = [row(menu, reviewed, marked: 1, of: 1)];
          final commits = [row(first, toReview, marked: 1, of: 2)];

          final asWhole = await shownAfter(tester, [
            whole(
              stateOf(
                seenHead: first,
                marked: ['m1'],
                rows: [...files, ...commits],
              ),
            ),
          ]);
          final asMoved = await shownAfter(tester, [
            moved(
              seenHead: first,
              marked: ['m1'],
              files: files,
              commits: commits,
            ),
          ]);

          expect(asMoved, asWhole);
          expect(
            asMoved,
            containsAll(['3 of 4 changes to review', '$menu reviewed']),
          );
        },
      );

      testWidgets('when moves tell the menu marked, then its mark taken back, '
          'then the review shows the mark, then what it showed before it.', (
        tester,
      ) async {
        final mark = moved(
          seenHead: first,
          marked: ['m1'],
          files: [row(menu, reviewed, marked: 1, of: 1)],
        );
        final takenBack = moved(
          seenHead: first,
          unmarked: ['m1'],
          files: [row(menu, toReview, marked: 0, of: 1)],
        );

        final before = await shownAfter(tester, []);
        final marked = await shownAfter(tester, [mark]);
        final after = await shownAfter(tester, [mark, takenBack]);

        expect(marked, contains('$menu reviewed'));
        expect(after, before);
      });

      testWidgets(
        "when a move tells your note's lines at the head, the picker's line 101 where it was written on line 1, "
        'then the review shows what it shows with the state told whole, your thread on line 101.',
        (tester) async {
          final lines = [
            wire.ReviewNoteLines(
              note: 'n1',
              path: '$picker:101',
              side: wire.ReviewSide.head,
            ),
          ];

          final asWhole = await shownAfter(
            tester,
            thread: [note],
            open: 'Threads',
            [whole(stateOf(seenHead: first, lines: lines))],
          );
          final asMoved = await shownAfter(
            tester,
            thread: [note],
            open: 'Threads',
            [moved(seenHead: first, lines: lines)],
          );

          expect(asMoved, asWhole);
          expect(asMoved, contains(startsWith('Line 101')));
        },
      );

      testWidgets(
        "when a move tells the picker waiting on you, as its agent answered your note, "
        'then the review shows what it shows with the state told whole, the picker under Waiting on you.',
        (tester) async {
          final files = [row(picker, waitingOnYou, marked: 0, of: 2)];

          final asWhole = await shownAfter(tester, [
            whole(stateOf(seenHead: first, rows: files)),
          ]);
          final asMoved = await shownAfter(tester, [
            moved(seenHead: first, files: files),
          ]);

          expect(asMoved, asWhole);
          expect(asMoved, contains('WAITING ON YOU'));
        },
      );

      testWidgets(
        'when a move tells that you saw it at its head, '
        'then the review shows what it shows with the state told whole, with no Since your review.',
        (tester) async {
          final before = await shownAfter(tester, []);

          final asWhole = await shownAfter(tester, [
            whole(stateOf(seenHead: second, since: [])),
          ]);
          final asMoved = await shownAfter(tester, [
            moved(seenHead: second, since: []),
          ]);

          expect(asMoved, asWhole);
          expect(
            [
              before,
              asMoved,
            ].map((shown) => shown.contains('Since your review')),
            [true, false],
          );
        },
      );

      testWidgets(
        "when a move tells the first commit's row counted anew, its list on Commits, "
        'then the review shows what it shows with the state told whole.',
        (tester) async {
          final commits = [row(first, reviewed, marked: 2, of: 2)];
          final before = await shownAfter(tester, open: 'Commits', []);

          final asWhole = await shownAfter(tester, open: 'Commits', [
            whole(stateOf(seenHead: first, rows: commits)),
          ]);
          final asMoved = await shownAfter(tester, open: 'Commits', [
            moved(seenHead: first, commits: commits),
          ]);

          expect(asMoved, asWhole);
          expect(asMoved, isNot(before));
        },
      );

      testWidgets(
        'when moves tell the parts of its tests picks and keeps marked, then that of picks taken back, its Tests open, '
        'then Tests shows what it shows with the state told whole, picks to review and one test reviewed.',
        (tester) async {
          final asWhole = await testsAfter(tester, [
            whole(stateOf(parts: [ToldReview.picksPart, ToldReview.keepsPart])),
            whole(stateOf(parts: [ToldReview.keepsPart])),
          ]);
          final asMoved = await testsAfter(tester, [
            moved(parts: [ToldReview.picksPart, ToldReview.keepsPart]),
            moved(partsGone: [ToldReview.picksPart]),
          ]);

          expect(asMoved, asWhole);
          expect(
            asMoved,
            containsAll([endsWith('picks'), endsWith('1 test reviewed')]),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a review of 5,052 files given the window, desk 1's case 3 waiting on you, "
    "when its case 5 comes to wait on you too, "
    "then case 5's rows alone build among the files'.",
    (tester) async {
      final [_, _, case3, _, case5, ...] = BigReview.paths;
      final review = waitingIn(BigReview.reviewOf(), {case3});
      final backend = ReviewPage.backend(review: review);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      final built = await builtOf<ReviewFileRow>(() async {
        backend.tellReview(waitingIn(review, {case3, case5}));
        await deliver(tester);
        await letPageSettle(tester);
      });

      expect({for (final row in built) row.path}, {case5});
    },
  );

  group(
    "Given a review of three files given the window, its menu.dart open, whose lines are still on their way,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..reviewChangesOf[(ReviewPage.id.value, picker)] = ToldReview.linesOf(
            picker,
          );
      });

      testWidgets(
        "when the lines come, "
        "then the code shows them, and no row of the list's Files builds again.",
        (tester) async {
          final menus = Completer<wire.ReviewChanges>();
          api.reviewChangesAnswers[(ReviewPage.id.value, menu)] = menus.future;
          await opensBare(tester, api, open: 'menu.dart');
          final before = codeShown(tester);

          final built = await builtOf<StatelessWidget>(() async {
            menus.complete(ToldReview.linesOf(menu));
            await letPageSettle(tester);
          });

          expect(
            {
              'before': before,
              'after': codeShown(tester),
              'built': filesRowsIn(built),
            },
            {
              'before': isEmpty,
              'after': ['1 + final open = false;'],
              'built': isEmpty,
            },
          );
        },
      );

      testWidgets(
        "when its server tells the review whole again, as after a drop, and the lines come, "
        "then the code shows them, and no row of the list's Files builds again.",
        (tester) async {
          final menus = Completer<wire.ReviewChanges>();
          api.reviewChangesAnswers[(ReviewPage.id.value, menu)] = menus.future;
          final stream = await opensBare(tester, api, open: 'menu.dart');
          final before = codeShown(tester);

          final built = await builtOf<StatelessWidget>(() async {
            stream.add(ToldReview.bare());
            await letPageSettle(tester);
            menus.complete(ToldReview.linesOf(menu));
            await letPageSettle(tester);
          });

          expect(
            {
              'before': before,
              'after': codeShown(tester),
              'built': filesRowsIn(built),
            },
            {
              'before': isEmpty,
              'after': ['1 + final open = false;'],
              'built': isEmpty,
            },
          );
        },
      );
    },
  );

  group(
    "Given a review of 5,052 files given the window, desk 1's first cases in sight,",
    () {
      testWidgets(
        "when desk 1's case 3 is marked, "
        "then its row alone builds again among the files', and no folder's but its own and those that hold it.",
        (tester) async {
          final backend = BigReview.backend();
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final case3 = BigReview.paths[2];

          final built = await builtOf<StatelessWidget>(() async {
            await backend.markReviewFile(ReviewPage.id, case3, true);
            await deliver(tester);
            await letPageSettle(tester);
          });

          expect(
            {
              'files': {
                for (final row in built.whereType<ReviewFileRow>()) row.path,
              },
              'folders': {
                for (final row in built.whereType<ReviewFolderRow>())
                  '${BigReview.root}/desk_01/answers/'.startsWith(
                    '${row.path}/',
                  ),
              },
            },
            {
              'files': {case3},
              'folders': {true},
            },
          );
        },
      );

      testWidgets("when desk 1's case 3 is marked, "
          'then its row stands reviewed, its folder with 24 changes left.', (
        tester,
      ) async {
        final backend = BigReview.backend();
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await backend.markReviewFile(ReviewPage.id, BigReview.paths[2], true);
        await deliver(tester);
        await letPageSettle(tester);

        expect(
          [markShown(tester, 'case_03.json'), listRowOf(tester, 'answers')],
          [
            'green check',
            ['answers', '24'],
          ],
        );
      });
    },
  );
}
