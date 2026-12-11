import 'dart:async';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart'
    show PageEntry, PageEntryKind;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/code_layout.dart' show CodeReadingBox;
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show WaitFace, onItsWayAfter;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewFileReading, ReviewHeadRow, codeTop;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;
import 'package:ruddr_flutter/src/shell/review_history.dart' show HistoryRow;
import 'package:ruddr_flutter/src/widgets/shown_fade.dart';

import '../support/motion.dart' show midMotion, settle;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart'
    show
        historyDetail,
        inHistory,
        listRowOf,
        openHistoryExpanded,
        reviewHistory;
import '../support/reviews.dart';
import '../support/system.dart' show setReducedMotion;
import '../phone/review_folders_test.dart' show showDesignPagesOnPhone;
import 'review_folders_test.dart' show inWorkLine;

// A review read in stages (S224; review.md, *Code first*; design page 37,
// What you see): its list first, each file with its counts and each
// change's id, so a mark works at once; then the open file's lines, read
// for it alone, the face of what's on its way standing where they'll come
// until they do; each other file's lines as it's opened.

/// What the code's face of what's on its way says, reading its code.
Finder get readingItsCode => inReviewCode(find.text('Reading its code…'));

/// The sha of the [n]th commit of 40, made up.
String shaOf(int n) => n.toRadixString(16).padLeft(40, 'f');

/// The count of changes left the list's commit row reading [words] shows,
/// null while it shows none, its place empty.
String? commitCountShown(WidgetTester tester, String words) {
  final count = find.descendant(
    of: find.ancestor(
      of: inReviewList(find.text(words)),
      matching: find.byType(HistoryRow),
    ),
    matching: find.byType(ShownFade),
  );
  final fade = tester.widget<ShownFade>(count);
  if (!fade.shown) return null;
  return tester
      .widget<Text>(find.descendant(of: count, matching: find.byType(Text)))
      .data;
}

/// Whether some of the list's commit row reading [words] shows in the
/// list's view; not for one it doesn't show, or builds past its view.
bool commitRowInView(WidgetTester tester, String words) {
  final row = find.ancestor(
    of: inReviewList(find.text(words)),
    matching: find.byType(HistoryRow),
  );
  return row.evaluate().isNotEmpty &&
      tester.getRect(reviewList).overlaps(tester.getRect(row.first));
}

/// Where each file's head shows in the code's view, some of it, by its
/// path, in the code's order: its top left.
Map<String, Offset> headsInView(WidgetTester tester) {
  final code = tester.getRect(reviewCode);
  return {
    for (final element in inReviewCode(find.byType(ReviewHeadRow)).evaluate())
      if (element.renderObject case final RenderBox box
          when code.overlaps(box.localToGlobal(Offset.zero) & box.size))
        (element.widget as ReviewHeadRow).head.file.path: box.localToGlobal(
          Offset.zero,
        ),
  };
}

/// The keys of the commits whose lenses were read, in no order.
Set<String> lensesAsked(FakeBackend backend) => {
  ...backend.reviewLensesRead.expand((keys) => keys),
};

void main() {
  setUpAll(startCodeThread);

  group(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();", lib/b.dart adding "b();" and lib/c.dart adding "c();" and "c2();", all in one commit,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
            addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
            addedFile('lib/c.dart', 'c1', [
              'c();',
              'c2();',
            ], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1', 'c1']),
          ],
        );
      });

      testWidgets(
        'when its review opens given the window, the server holding the lines it reads first, '
        'then its list shows each file with its change left, and its code none of their lines.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            [
              listRowOf(tester, 'a.dart'),
              listRowOf(tester, 'b.dart'),
              listRowOf(tester, 'c.dart'),
              codeShown(tester),
            ],
            [
              ['a.dart', '1'],
              ['b.dart', '1'],
              ['c.dart', '1'],
              <String>[],
            ],
          );
        },
      );

      testWidgets(
        'when its review opens given the window, the server holding the lines it reads first, '
        "then the server is asked for lib/a.dart's lines alone, the file it opens on.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(backend.reviewChangesRead, ['lib/a.dart']);
        },
      );

      testWidgets(
        'when its review opens given the window, the server holding the lines it reads first a while, '
        "then where lib/a.dart's lines will stand, its code says it reads them, with its chat's agent's face.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          expect(
            [
              readingItsCode.evaluate().length,
              tester
                  .widget<WaitFace>(
                    find.descendant(
                      of: find.ancestor(
                        of: readingItsCode,
                        matching: find.byType(ReviewFileReading),
                      ),
                      matching: find.byType(WaitFace),
                    ),
                  )
                  .chat
                  ?.id,
            ],
            [1, ReviewPage.chat.id],
          );
        },
      );

      testWidgets(
        'when its review opens given the window, the server holding the lines it reads first, and then they come, '
        "then its code shows lib/a.dart's line where the face reading it stood.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          held.complete();
          await letPageSettle(tester);

          expect(
            [codeShown(tester), readingItsCode.evaluate().length],
            [
              ['1 + a();'],
              0,
            ],
          );
        },
      );

      testWidgets(
        'when its review opens given the window, the server holding the lines it reads first, and you click Mark and go to the next, '
        "then lib/a.dart's change a1 is marked reviewed.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(
            inReview(find.bySemanticsLabel('Mark and go to the next')),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final mark in backend.reviewMarks)
                [mark.changes, mark.marked],
            ],
            [
              [
                ['a1'],
                true,
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its file lib/b.dart renamed from lib/a.dart, none of its lines changed,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            const ReviewFile(
              path: 'lib/b.dart',
              from: 'lib/a.dart',
              status: ReviewFileStatus.renamed,
              changes: [
                ReviewChange(id: 'r1', lines: [], commits: [ReviewPage.second]),
              ],
            ),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'refactor: Rename a to b', ['r1']),
          ],
        );
      });

      testWidgets(
        'when its review opens given the window, and the server has read its changes, none of them with a line, '
        "then its code doesn't say it reads its code, whatever the time.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.pump(onItsWayAfter);

          expect(
            [backend.reviewChangesRead, readingItsCode.evaluate().length],
            [
              ['lib/b.dart'],
              0,
            ],
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding 800 lines of Dart and lib/b.dart adding "b();", in one commit,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', [
              for (var line = 1; line <= 800; line++)
                "final value$line = 'line $line'; // Its colours on their way.",
            ], by: ReviewPage.second),
            addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
          ],
        );
      });

      testWidgets(
        "when its review opens given the window, lib/a.dart's lines come while their colours are read, and you open lib/b.dart from its list, "
        "then its code shows lib/b.dart's line.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('b.dart')));
          await letPageSettle(tester);

          expect(codeShown(tester), ['1 + b();']);
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();" and lib/b.dart adding "b();", in one commit,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
            addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
          ],
        );
      });

      testWidgets(
        "when its review opens given the window, the server holding lib/a.dart's lines and then lib/b.dart's until their lines reading them show, All changes shows, "
        "and lib/a.dart's lines come and fade in partway before lib/b.dart's come, "
        "then lib/a.dart's line goes on fading in from where it stood, never from none again.",
        (tester) async {
          final heldA = Completer<void>();
          final heldB = Completer<void>();
          addTearDown(() {
            if (!heldA.isCompleted) heldA.complete();
            if (!heldB.isCompleted) heldB.complete();
          });
          backend.reviewChangesWait
            ..add(heldA.future)
            ..add(heldB.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);
          heldA.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final partway = lineOpacityOf(tester, 'a();');

          heldB.complete();
          await tester.pump();
          await tester.pump();

          expect(
            [
              partway > 0 && partway < 1,
              lineOpacityOf(tester, 'a();') >= partway,
            ],
            [true, true],
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();" and lib/b.dart adding "b();", in one commit, lib/a.dart\'s lines read,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
            addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
          ],
        );
      });

      testWidgets(
        'when you open lib/b.dart from its list, '
        "then the server is asked for lib/b.dart's lines alone, and its code shows them.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('b.dart')));
          await letPageSettle(tester);

          expect(
            [backend.reviewChangesRead, codeShown(tester)],
            [
              ['lib/a.dart', 'lib/b.dart'],
              ['1 + b();'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its file lib/a.dart adding "a();", whose lines the server can\'t read, saying "git can\'t read it",',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1']),
          ],
        );
        backend.reviewChangesFailures['lib/a.dart'] = const Refused(
          "git can't read it",
          passes: true,
        );
      });

      testWidgets(
        'when its review opens given the window, '
        "then where its lines will stand, its code says it couldn't read its code, and why.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            [
              inReviewCode(
                find.text("Couldn't read its code"),
              ).evaluate().length,
              inReviewCode(find.text("git can't read it")).evaluate().length,
            ],
            [1, 1],
          );
        },
      );

      testWidgets(
        'when its review opens given the window, the server can read its lines again, and you click the line saying it couldn\'t, '
        'then the server is asked for its lines again, and its code shows them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          backend.reviewChangesFailures.clear();

          await tester.tap(inReviewCode(find.text("Couldn't read its code")));
          await letPageSettle(tester);

          expect(
            [backend.reviewChangesRead, codeShown(tester)],
            [
              ['lib/a.dart', 'lib/a.dart'],
              ['1 + a();'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, of 40 commits, each adding its own file, lib/f1.dart by the oldest to lib/f40.dart by the newest,',
    () {
      late FakeBackend backend;

      setUp(() {
        final commits = [
          for (var n = 1; n <= 40; n++)
            ReviewCommit(
              sha: shaOf(n),
              subject: 'feat: Add f$n',
              author: 'app-implementer',
              at: DateTime.utc(2026, 11, 28, 9, n),
              files: ['lib/f$n.dart'],
              changes: ['f$n'],
            ),
        ];
        backend = stagedReview([
          for (var n = 1; n <= 40; n++)
            addedFile('lib/f$n.dart', 'f$n', ['f$n();'], by: shaOf(n)),
        ], commits: commits);
      });

      testWidgets(
        'when its list turns to Commits, the server holding the lenses it reads, '
        "then the lenses asked are those of the commits whose rows show in the list's view, the newest's among them.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          final asked = lensesAsked(backend);
          expect(
            [
              asked.contains(shaOf(40)),
              [
                for (var n = 1; n <= 40; n++)
                  if (asked.contains(shaOf(n)) &&
                      !commitRowInView(tester, 'Add f$n'))
                    'Add f$n',
              ],
            ],
            [true, <String>[]],
          );
        },
      );

      testWidgets(
        'when its list turns to Commits, motion reduced, the server holding the lenses it reads, and its wheel scrolls it 200 pixels down at once, '
        "then each commit whose row shows in the list's view has its lens asked.",
        (tester) async {
          setReducedMotion(tester);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: tester.getCenter(reviewList),
              scrollDelta: const Offset(0, 200),
            ),
          );
          await letPageSettle(tester);

          final asked = lensesAsked(backend);
          expect([
            for (var n = 1; n <= 40; n++)
              if (commitRowInView(tester, 'Add f$n') &&
                  !asked.contains(shaOf(n)))
                'Add f$n',
          ], <String>[]);
        },
      );

      testWidgets(
        'when its list turns to Commits, and you scroll it to its foot, '
        "then the oldest commit's lens is asked, as its row comes into view.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.drag(reviewList, const Offset(0, -5000));
          await letPageSettle(tester);

          expect(lensesAsked(backend), contains(shaOf(1)));
        },
      );

      testWidgets(
        'when History opens, the newest commit open in it, and you scroll it to its foot, '
        "then the oldest commit's card shows closed, and its lens isn't asked.",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.drag(reviewHistory, const Offset(0, -10000));
          await letPageSettle(tester);

          expect(
            [
              inHistory(find.text('Add f1')).evaluate().length,
              lensesAsked(backend).contains(shaOf(1)),
            ],
            [1, false],
          );
        },
      );

      testWidgets(
        'when its list turns to Commits, the server holding the lenses it reads, '
        "then the newest commit's row shows no count while its lens is on its way.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          expect(commitCountShown(tester, 'Add f40'), isNull);
        },
      );

      testWidgets(
        'when its list turns to Commits, the server holding the lenses it reads, and then they come, '
        "then the newest commit's row counts its 1 change left.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          held.complete();
          await letPageSettle(tester);

          expect(commitCountShown(tester, 'Add f40'), '1');
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();" by its first commit and lib/b.dart adding "b();" by its second, both since your review,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.first),
            addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.first, 'feat: Add a', ['a1']),
            stagesCommit(ReviewPage.second, 'feat: Add b', ['b1']),
          ],
          since: const [ReviewPage.first, ReviewPage.second],
        );
      });

      testWidgets(
        'when its review opens given the window, the server holding the lenses it reads, '
        "then the bar's Since your review shows with no count while their lenses are on their way.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(tester.getSemantics(sinceLens).label, 'Since your review');
        },
      );

      testWidgets(
        'when its review opens given the window, the server holding the lenses it reads, and then they come, '
        "then the bar's Since your review counts the 2 changes they wrote.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          held.complete();
          await letPageSettle(tester);

          expect(tester.getSemantics(sinceLens).label, 'Since your review, 2');
        },
      );

      testWidgets('when its review opens on the phone, on its list of files, '
          "then no commit's lens is asked.", (tester) async {
        await showDesignPagesOnPhone(tester, backend);

        await tester.tap(inWorkLine(find.text('Its work')));
        await letPageSettle(tester);

        expect(backend.reviewLensesRead, isEmpty);
      });

      testWidgets(
        'when its review opens on the phone, the server holding the lenses it reads, and its list turns to Commits and Since your review is tapped there, '
        'then its code says it reads their changes.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await showDesignPagesOnPhone(tester, backend);
          await tester.tap(inWorkLine(find.text('Its work')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('Since your review')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          expect(
            inReview(find.text('Reading its changes…')).evaluate().length,
            1,
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();" by its first commit and lib/b.dart adding "b();" by its second, both since your review, whose lenses the server can\'t read, saying "git can\'t read them",',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.first),
            addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.first, 'feat: Add a', ['a1']),
            stagesCommit(ReviewPage.second, 'feat: Add b', ['b1']),
          ],
          since: const [ReviewPage.first, ReviewPage.second],
        );
        backend.reviewLensesFailures[ReviewPage.first] = const Refused(
          "git can't read them",
          passes: true,
        );
      });

      testWidgets(
        "when its review opens given the window, Since your review is clicked, the server can read them again, and you click the line saying it couldn't read their changes, "
        'then its code shows the changes they wrote.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);
          backend.reviewLensesFailures.clear();

          await tester.tap(inReview(find.text("Couldn't read its changes")));
          await letPageSettle(tester);

          expect(codeShown(tester), [
            'lib/a.dart 1 change',
            '1 + a();',
            'lib/b.dart 1 change',
            '1 + b();',
          ]);
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its file lib/a.dart adding 120 lines, its first commit writing all but line 110, which its second writes, git reading what the second alone changed,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            ReviewFile(
              path: 'lib/a.dart',
              status: ReviewFileStatus.added,
              changes: [
                ReviewChange(
                  id: 'a1',
                  newStart: 1,
                  newCount: 120,
                  commits: const [ReviewPage.first, ReviewPage.second],
                  lines: [
                    for (var n = 1; n <= 120; n++)
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: n,
                        text: n == 110
                            ? 'final line110 = 110; // By the second.'
                            : 'final line$n = $n; // By the first.',
                        commit: n == 110 ? ReviewPage.second : ReviewPage.first,
                      ),
                  ],
                ),
              ],
            ),
          ],
          commits: [
            ReviewCommit(
              sha: ReviewPage.first,
              subject: 'feat: Add a',
              author: 'app-implementer',
              at: DateTime.utc(2026, 11, 28, 9),
              files: const ['lib/a.dart'],
              changes: const ['a1'],
            ),
            ReviewCommit(
              sha: ReviewPage.second,
              subject: 'fix: Say who wrote line 110',
              author: 'app-implementer',
              at: DateTime.utc(2026, 11, 28, 10),
              files: const ['lib/a.dart'],
              changes: const ['a1'],
              parents: const [ReviewPage.first],
            ),
          ],
          commitDiffs: const [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [
                ReviewFile(
                  path: 'lib/a.dart',
                  changes: [
                    ReviewChange(
                      id: 'second-1',
                      oldStart: 109,
                      oldCount: 2,
                      newStart: 109,
                      newCount: 2,
                      commits: [ReviewPage.second],
                      lines: [
                        ReviewLine(
                          kind: ReviewLineKind.context,
                          oldLine: 109,
                          newLine: 109,
                          text: 'final line109 = 109; // By the first.',
                        ),
                        ReviewLine(
                          kind: ReviewLineKind.removed,
                          oldLine: 110,
                          text: 'final line110 = 110; // By the first.',
                        ),
                        ReviewLine(
                          kind: ReviewLineKind.added,
                          newLine: 110,
                          text: 'final line110 = 110; // By the second.',
                          commit: ReviewPage.second,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      });

      testWidgets(
        "when History opens on the second commit, the server holding lib/a.dart's lines, its a.dart and its diff's Go to it in this review are clicked, and then the lines come, "
        'then the code shows line 110, the line the second commit wrote.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await openHistoryExpanded(tester, backend);
          await tester.tap(
            find.descendant(of: historyDetail, matching: find.text('a.dart')),
          );
          await letPageSettle(tester);
          await tester.tap(inHistory(find.text('Go to it in this review')));
          await letPageSettle(tester);

          held.complete();
          await settle(tester);

          final line = codeLine('final line110 = 110; // By the second.');
          expect(
            line.evaluate().isNotEmpty &&
                tester.getRect(reviewCode).overlaps(tester.getRect(line)),
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();", and lib/b.dart adding forty lines, "b1();" to "b40();", in one commit, your note on lib/b.dart\'s lines 2 to 3,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
            addedFile('lib/b.dart', 'b1', [
              for (var n = 1; n <= 40; n++) 'b$n();',
            ], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
          ],
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 28, 13, 50),
              id: 'n1',
              note: 'n1',
              words: 'Split b?',
              path: 'lib/b.dart:2-3',
              text: 'b2();\nb3();',
              address: ReviewPage.second,
            ),
          ]),
        );
      });

      testWidgets(
        "when All changes shows, its long lines wrapping, the server holding lib/a.dart's lines, and Threads and the row of lines 2 to 3 are clicked in its list, "
        "then lib/b.dart's line 2 shows in the code's view.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);

          await tester.tap(threadsKey);
          await letPageSettle(tester);
          await tester.tap(inReviewList(findWords('Lines 2–3  b.dart')));
          await letPageSettle(tester);

          final line = codeLine('b2();');
          expect(
            line.evaluate().isNotEmpty &&
                tester.getRect(reviewCode).overlaps(tester.getRect(line)),
            isTrue,
          );
        },
      );

      testWidgets(
        "when All changes shows, its long lines wrapping, the server holding lib/a.dart's lines, Threads and the row of lines 2 to 3 are clicked in its list, and then lib/a.dart's lines come, "
        "then lib/b.dart's line 2 stands where it stood.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);
          await tester.tap(inReviewList(findWords('Lines 2–3  b.dart')));
          await letPageSettle(tester);
          final before = tester.getTopLeft(codeLine('b2();'));

          held.complete();
          await letPageSettle(tester);

          expect(tester.getTopLeft(codeLine('b2();')), before);
        },
      );

      testWidgets(
        "when All changes shows, its long lines wrapping, motion reduced, the server holding lib/a.dart's lines, Threads and the row of lines 2 to 3 are clicked in its list, lib/a.dart's lines come, and the code's wheel scrolls it a view down and a view back up, "
        "then lib/a.dart's head stands at the code's top.",
        (tester) async {
          setReducedMotion(tester);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);
          await tester.tap(inReviewList(findWords('Lines 2–3  b.dart')));
          await letPageSettle(tester);
          held.complete();
          await letPageSettle(tester);

          final code = tester.getRect(reviewCode);
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: code.center,
              scrollDelta: Offset(0, code.height),
            ),
          );
          await letPageSettle(tester);
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: code.center,
              scrollDelta: Offset(0, -code.height),
            ),
          );
          await letPageSettle(tester);

          expect(headsInView(tester)['lib/a.dart']?.dy, code.top + codeTop);
        },
      );

      testWidgets(
        "when All changes shows, its long lines wrapping, motion reduced, the server holding lib/a.dart's lines, Threads and the row of lines 2 to 3 are clicked in its list, and the code's wheel scrolls it a view up and a view back down, "
        "then lib/b.dart's head doesn't show in the code's view.",
        (tester) async {
          setReducedMotion(tester);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);
          await tester.tap(inReviewList(findWords('Lines 2–3  b.dart')));
          await letPageSettle(tester);

          final code = tester.getRect(reviewCode);
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: code.center,
              scrollDelta: Offset(0, -code.height),
            ),
          );
          await letPageSettle(tester);
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: code.center,
              scrollDelta: Offset(0, code.height),
            ),
          );
          await letPageSettle(tester);

          expect(headsInView(tester).keys, isNot(contains('lib/b.dart')));
        },
      );
    },
  );

  group(
    "Given the long list's review, sent in stages, your note on its lines 40 to 110,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = LongReview.backend(
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 50),
              id: 'n1',
              note: 'n1',
              words: 'Split the list?',
              path: '${LongReview.longList}:40-110',
              text: [
                for (var n = 40; n <= 110; n++) LongReview.listLine(n),
              ].join('\n'),
              address: ReviewPage.second,
            ),
          ]),
        )..sendsStaged = true,
      );

      testWidgets(
        "when its review opens given the window, Threads and the row of lines 40 to 110 are clicked in its list, the server holding the long list's lines, and then they come, "
        "then the note's card opens inside the code's pane.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await tester.tap(threadsKey);
          await letPageSettle(tester);
          await tester.tap(
            inReviewList(findWords('Lines 40–110  long_list.dart')),
          );
          await letPageSettle(tester);

          held.complete();
          await settle(tester);

          final card = inReviewCode(find.byType(NoteCard));
          expect(
            tester
                .getRect(reviewCode)
                .contains(tester.getTopLeft(card) + const Offset(1, 1)),
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a1();", a line far wider than the code, and "a3();", and lib/b.dart adding "b();", in one commit,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', [
              'a1();',
              "a2(); // ${'A line far wider than the code. ' * 16}",
              'a3();',
            ], by: ReviewPage.second),
            addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
          ],
        );
      });

      testWidgets(
        "when All changes shows, its long lines wrapping, the server holding lib/a.dart's lines, "
        "then lib/b.dart's head doesn't show in the code's view.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);

          expect(headsInView(tester).keys, ['lib/a.dart']);
        },
      );

      testWidgets(
        "when All changes shows, its long lines wrapping, the server holding lib/a.dart's lines, and then they come, "
        "then each head shown before stands where it stood, and lib/b.dart's shows under lib/a.dart's lines.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          final before = headsInView(tester);

          held.complete();
          await letPageSettle(tester);

          final after = headsInView(tester);
          expect(
            [
              {for (final path in before.keys) path: after[path]},
              after.containsKey('lib/b.dart') &&
                  tester.getBottomLeft(codeLine('a3();')).dy <=
                      after['lib/b.dart']!.dy,
            ],
            [before, true],
          );
        },
      );

      testWidgets(
        "when All changes shows, its long lines wrapping, motion reduced, the server holding lib/a.dart's lines, and the code's wheel scrolls it half its view down, "
        "then lib/b.dart's head doesn't show in the code's view.",
        (tester) async {
          setReducedMotion(tester);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);

          final code = tester.getRect(reviewCode);
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: code.center,
              scrollDelta: Offset(0, code.height / 2),
            ),
          );
          await letPageSettle(tester);

          expect(headsInView(tester).keys, isNot(contains('lib/b.dart')));
        },
      );

      testWidgets(
        "when All changes shows, its long lines wrapping, motion reduced, the server holding lib/a.dart's lines, the code's wheel scrolls it half its view down, and then they come, "
        "then lib/a.dart's first line stands at the top of the room its face of what's on its way stood in the middle of, and lib/b.dart's head shows (L381 A).",
        (tester) async {
          setReducedMotion(tester);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          final code = tester.getRect(reviewCode);
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: code.center,
              scrollDelta: Offset(0, code.height / 2),
            ),
          );
          await letPageSettle(tester);
          final reading = tester
              .getTopLeft(inReviewCode(find.byType(CodeReadingBox)))
              .dy;

          held.complete();
          await letPageSettle(tester);

          expect(
            [
              tester.getTopLeft(codeLine('a1();')).dy,
              headsInView(tester).containsKey('lib/b.dart'),
            ],
            [reading, true],
          );
        },
      );

      testWidgets(
        "when its long lines are kept whole, Wrap long lines clicked off, All changes shows, the server holding lib/a.dart's lines, and then they come, "
        "then lib/b.dart's head, shown before they came, rises to stand right under lib/a.dart's three lines, shorter than the face that stood for them.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReview(find.bySemanticsLabel('Wrap long lines')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          final before = headsInView(tester)['lib/b.dart']!.dy;

          held.complete();
          await letPageSettle(tester);

          final after = headsInView(tester)['lib/b.dart']!.dy;
          expect(
            (
              risen: after < before,
              under: after >= tester.getBottomLeft(codeLine('a3();')).dy,
            ),
            (risen: true, under: true),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a1();" to "a6();", six lines, and lib/b.dart adding "b();", in one commit, '
    "when its long lines are kept whole, Wrap long lines clicked off, All changes shows, the server holding lib/a.dart's lines, and then they come, "
    "then lib/b.dart's head, shown before they came, stands where it stood, their six lines as tall as the room they kept.",
    (tester) async {
      final backend = stagedReview(
        [
          addedFile('lib/a.dart', 'a1', [
            for (var n = 1; n <= 6; n++) 'a$n();',
          ], by: ReviewPage.second),
          addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
        ],
        commits: [
          stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
        ],
      );
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.reviewChangesWait.add(held.future);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReview(find.bySemanticsLabel('Wrap long lines')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('All changes')));
      await letPageSettle(tester);
      final before = headsInView(tester)['lib/b.dart'];

      held.complete();
      await letPageSettle(tester);

      expect(
        [before != null, headsInView(tester)['lib/b.dart']],
        [true, before],
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its file lib/a.dart adding "a();",',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1']),
          ],
        );
      });

      testWidgets(
        'when its review opens given the window, the server holding its lines until its line reading them shows, and then they come, '
        'then its line fades in where that line stood, starting faded.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          held.complete();
          await tester.pump();
          await tester.pump();

          expect(lineOpacityOf(tester, 'a();'), lessThan(1));
        },
      );

      testWidgets(
        'when its review opens given the window, the server holding its lines until its line reading them shows, and then they come and their fade settles, '
        'then its line stands whole.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          held.complete();
          await letPageSettle(tester);

          expect(lineOpacityOf(tester, 'a();'), 1);
        },
      );

      testWidgets(
        'when its review opens docked, its lines coming before its line reading them shows, '
        'then its line shows whole at once.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewDocked(tester);

          expect(lineOpacityOf(tester, 'a();'), 1);
        },
      );
    },
  );
}
