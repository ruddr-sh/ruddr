import 'dart:async';

import 'package:flutter/widgets.dart' show ClipRect;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show
        OnItsWayFace,
        OnItsWayLine,
        WaitFace,
        WaitsFor,
        historyRise,
        onItsWayAfter;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show CodeRealSize, ReviewCode, ReviewComingRow, ReviewHeadRow;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/still_bars.dart';

import '../support/builds.dart' show rebuildsOf;
import '../support/motion.dart' show motionLimit, opacityOf;
import '../support/pages.dart' show letPageSettle, wideWindow;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart'
    show historyDetail, historyDiffOf, openHistoryExpanded;
import '../support/reviews.dart';
import '../support/system.dart' show setReducedMotion;
import 'review_fold_test.dart' show allOfTheFold;

// What the review shows while what it reads is on its way (A242;
// loading.md, *While it's on its way*; design page 57): the same face as
// a chat's, at its size, in the code's middle while it shows nothing. A
// file whose lines are on their way stands at its full height from the
// start, a still bar in each row its lines will stand in, which they fade
// in over (A273; review.md, *Round 5*'s *Loading*; page 72's #code-d,
// rule 7). A fold reading its lines keeps its line.

/// The rows of the file at [path] whose lines are on their way, in the
/// code, each where one of its lines will stand.
Finder rowsComingOf(String path) => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is ReviewComingRow && widget.row.file.path == path,
  ),
);

/// The still bars standing in the rows of the file at [path] whose lines
/// are on their way.
Finder barsOf(String path) =>
    find.descendant(of: rowsComingOf(path), matching: find.byType(StillBars));

/// The avatar of [face], a face on its way.
Finder avatarOf(Finder face) =>
    find.descendant(of: face, matching: find.byType(WaitFace));

/// What [face], a face on its way, says under it reading [text].
Finder saysIn(Finder face, String text) =>
    find.descendant(of: face, matching: find.text(text));

/// The head of the file at [path] in the review's code.
Finder headOf(String path) => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is ReviewHeadRow && widget.head.file.path == path,
  ),
);

/// How many lines of what's on its way the review draws.
int linesOnItsWay() => inReview(find.byType(OnItsWayLine)).evaluate().length;

/// Holds the server's reads of a file's lines on [backend] until it
/// completes, made in the tester's zone, where they can come while the test
/// runs.
Completer<void> holdLines(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.reviewChangesWait.add(held.future);
  return held;
}

void main() {
  setUpAll(startCodeThread);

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
        "when its review opens given the window, the server holding lib/a.dart's lines, and All changes shows a while, "
        "then right under lib/a.dart's head one still bar stands where its line will, and no face stands in the code (page 72's #code-d, rule 7).",
        (tester) async {
          holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          expect(
            (
              bars: barsOf('lib/a.dart').evaluate().length,
              underHead:
                  tester.getTopLeft(rowsComingOf('lib/a.dart')).dy -
                  tester.getBottomLeft(headOf('lib/a.dart')).dy,
              faces: inReviewCode(find.byType(OnItsWayFace)).evaluate().length,
            ),
            (bars: 1, underHead: 0.0, faces: 0),
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server holding both files' lines, All changes shows and moves no more, and the wait then holds, "
        "then lib/b.dart's bar shows with neither the code nor any of its rows built again (A273's measure: a file's bars showing cost a frame of the view's every row).",
        (tester) async {
          holdLines(backend);
          holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await tester.pump();
          await tester.pump();
          await tester.pump(motionLimit);

          var rows = 0;
          final code = await rebuildsOf<ReviewCode>(() async {
            rows = await rebuildsOf<CodeRealSize>(
              () => tester.pump(onItsWayAfter - motionLimit),
            );
          });

          expect(
            (
              bars: barsOf('lib/b.dart').evaluate().length,
              code: code,
              rows: rows,
            ),
            (bars: 1, code: 0, rows: 0),
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server holding lib/b.dart's lines, All changes shows a while, and lib/a.dart's change is then marked reviewed, "
        "then lib/b.dart's row still stands, built again for none of it (A273's measure: each change of the review built a frame of every row on its way again).",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.addAll([Future.value(), held.future]);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          final rebuilt = await rebuildsOf<ReviewComingRow>(() async {
            await tester.tap(boxOn('a();'));
            await letPageSettle(tester);
          });

          expect(
            (
              rows: rowsComingOf('lib/b.dart').evaluate().length,
              rebuilt: rebuilt,
            ),
            (rows: 1, rebuilt: 0),
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server holding both files' lines, and All changes shows, before the wait has held, "
        "then lib/b.dart's row stands empty, no bar in it yet (loading.md).",
        (tester) async {
          holdLines(backend);
          holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('All changes')));
          await tester.pump();
          await tester.pump();

          expect(
            (
              rows: rowsComingOf('lib/b.dart').evaluate().length,
              bars: barsOf('lib/b.dart').evaluate().length,
            ),
            (rows: 1, bars: 0),
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server holding lib/a.dart's lines, Wrap long lines is clicked off, All changes shows a while, and then they come, "
        "then lib/b.dart's head stands where it stood, as lib/a.dart stood at its full height from the start (page 72's #code-d, rule 7).",
        (tester) async {
          final held = holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReview(find.bySemanticsLabel('Wrap long lines')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);
          final stood = tester.getTopLeft(headOf('lib/b.dart')).dy;

          held.complete();
          await letPageSettle(tester);

          expect(
            (
              line: codeLine('a();').evaluate().length,
              at: tester.getTopLeft(headOf('lib/b.dart')).dy,
            ),
            (line: 1, at: stood),
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server holding lib/a.dart's lines a while, then they come and half the fade passes, "
        "then lib/a.dart's line fades in where its bar stood, part shown, unmoved (page 72's #code-d, rule 7).",
        (tester) async {
          final held = holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);
          final stood = tester.getTopLeft(rowsComingOf('lib/a.dart')).dy;

          held.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump(Motion.full.long ~/ 2);

          final part = opacityOf(tester, codeLine('a();'));
          expect(
            (
              part: part > 0 && part < 1,
              at: tester.getTopLeft(codeLine('a();')).dy,
            ),
            (part: true, at: stood),
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server holding lib/a.dart's lines a while as All changes shows, then they come and half the fade passes, "
        "then lib/a.dart's head stands whole where it stood.",
        (tester) async {
          final held = holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);
          final stood = tester.getTopLeft(headOf('lib/a.dart')).dy;

          held.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump(Motion.full.long ~/ 2);

          expect(
            (
              at: tester.getTopLeft(headOf('lib/a.dart')).dy,
              shows: opacityOf(tester, headOf('lib/a.dart')),
            ),
            (at: stood, shows: 1.0),
          );
        },
      );

      testWidgets(
        "when motion is reduced, its review opens given the window, the server holding lib/a.dart's lines a while, and then they come, "
        "then on the next frame lib/a.dart's line shows whole where its bar stood, and no bar stands in the code.",
        (tester) async {
          setReducedMotion(tester);
          final held = holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);
          final stood = tester.getTopLeft(rowsComingOf('lib/a.dart')).dy;

          held.complete();
          await tester.pump();
          await tester.pump();

          expect(
            (
              line: opacityOf(tester, codeLine('a();')),
              at: tester.getTopLeft(codeLine('a();')).dy,
              bars: inReviewCode(find.byType(StillBars)).evaluate().length,
            ),
            (line: 1.0, at: stood, bars: 0),
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its file lib/a.dart adding "a();", "b();" and "c();", the server refusing its read of lib/a.dart\'s lines, saying "git can\'t read it",',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            addedFile('lib/a.dart', 'a1', [
              'a();',
              'b();',
              'c();',
            ], by: ReviewPage.second),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Add a', ['a1']),
          ],
        );
        backend.reviewChangesFailures['lib/a.dart'] = const Refused(
          "git can't read it",
          passes: true,
        );
      });

      testWidgets(
        'when its review opens given the window, '
        "then lib/a.dart's first row says \"Couldn't read its code\", and why after that, with no face but the line's (page 72's #code-d, rule 7).",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          final first = rowsComingOf('lib/a.dart').first;
          final failed = find.descendant(
            of: first,
            matching: find.byType(OnItsWayLine),
          );
          expect(
            (
              says: find
                  .descendant(
                    of: failed,
                    matching: find.text("Couldn't read its code"),
                  )
                  .evaluate()
                  .length,
              why:
                  tester
                      .getTopLeft(
                        find.descendant(
                          of: failed,
                          matching: find.text("git can't read it"),
                        ),
                      )
                      .dx >
                  tester
                      .getTopRight(
                        find.descendant(
                          of: failed,
                          matching: find.text("Couldn't read its code"),
                        ),
                      )
                      .dx,
              faces: inReviewCode(find.byType(OnItsWayFace)).evaluate().length,
            ),
            (says: 1, why: true, faces: 0),
          );
        },
      );

      testWidgets(
        'when its review opens given the window and the wait holds, '
        "then under lib/a.dart's first row its two other rows stand as still bars (page 72's #code-d, rule 7).",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          expect(
            (
              rows: rowsComingOf('lib/a.dart').evaluate().length,
              bars: barsOf('lib/a.dart').evaluate().length,
            ),
            (rows: 3, bars: 2),
          );
        },
      );

      testWidgets(
        'when its review opens given the window, the server can read them again, and "git can\'t read it" is tapped, '
        "then lib/a.dart's lines come where its rows stood.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final stood = tester.getTopLeft(rowsComingOf('lib/a.dart').first).dy;
          backend.reviewChangesFailures.clear();

          await tester.tap(
            inReviewCode(find.text("git can't read it")),
            warnIfMissed: false,
          );
          await letPageSettle(tester);

          expect(
            (
              lines: codeShown(
                tester,
              ).where((row) => row.contains('();')).join(' / '),
              at: tester.getTopLeft(codeLine('a();')).dy,
            ),
            (lines: '1 + a(); / 2 + b(); / 3 + c();', at: stood),
          );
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
        'when its review opens given the window, the server holding the lenses it reads, and Since your review is clicked and waits a while, '
        "then its chat's agent's face stands in the middle of the code's place, over \"Reading its changes…\", and no line of what's on its way stands.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(sinceLens);
          await tester.pump();
          await tester.pump(onItsWayAfter);

          final face = inReview(find.byType(OnItsWayFace));
          final place = tester.getRect(
            find.ancestor(of: face, matching: find.byType(WaitsFor)).first,
          );
          final stands = tester.getRect(avatarOf(face));
          expect(
            (
              chat: tester.widget<WaitFace>(avatarOf(face)).chat?.id,
              across: (stands.center.dx - place.center.dx).abs() < 1,
              middle:
                  stands.top > place.top + place.height / 4 &&
                  stands.bottom < place.bottom - place.height / 4,
              says: saysIn(face, 'Reading its changes…').evaluate().length,
              lines: linesOnItsWay(),
            ),
            (
              chat: ReviewPage.chat.id,
              across: true,
              middle: true,
              says: 1,
              lines: 0,
            ),
          );
        },
      );

      testWidgets(
        'when its review opens given the window, the server holding the lenses it reads, Since your review is clicked and waits a while, then they come and half the rise passes, '
        "then its face has risen from where it stood, fading, as lib/a.dart's line rises in under it, part shown, less than its rise below its place.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(sinceLens);
          await tester.pump();
          await tester.pump(onItsWayAfter);
          await tester.pump(motionLimit);
          final face = inReview(find.byType(OnItsWayFace));
          final stood = tester.getCenter(avatarOf(face));

          held.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump(Motion.full.long ~/ 2);
          final leaving = (
            shows: opacityOf(tester, face),
            at: tester.getCenter(avatarOf(face)),
          );
          final line = (
            shows: opacityOf(tester, codeLine('a();')),
            top: tester.getTopLeft(codeLine('a();')).dy,
          );
          await tester.pump(Motion.full.long);
          final rests = tester.getTopLeft(codeLine('a();')).dy;

          expect(
            (
              risen: leaving.at.dy < stood.dy,
              fading: leaving.shows > 0 && leaving.shows < 1,
              line: line.shows > 0 && line.shows < 1,
              below: line.top > rests && line.top - rests < historyRise,
            ),
            (risen: true, fading: true, line: true, below: true),
          );
        },
      );

      testWidgets(
        'when its review opens given the window, the server refusing their lenses, saying "git can\'t read them", and Since your review is clicked, '
        "then the face in the code's place stands still over \"Couldn't read its changes\", and why under that.",
        (tester) async {
          backend.reviewLensesFailures[ReviewPage.first] = const Refused(
            "git can't read them",
            passes: true,
          );
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(sinceLens);
          await letPageSettle(tester);

          final face = inReview(find.byType(OnItsWayFace));
          expect(
            (
              working: tester.widget<WaitFace>(avatarOf(face)).working,
              why:
                  tester.getTopLeft(saysIn(face, "git can't read them")).dy >=
                  tester
                      .getBottomLeft(saysIn(face, "Couldn't read its changes"))
                      .dy,
              lines: linesOnItsWay(),
            ),
            (working: false, why: true, lines: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();" by its first commit and lib/b.dart adding "b();" by its second, both since your review, and the line of its second commit landing in Design pages\' chat, '
    "when its review opens beside the chat, the server holding the lenses it reads, Since your review is clicked and waits a while, and the commit's line is clicked, "
    "then within the motion limit its face still stands in the code's place, over \"Reading its changes…\".",
    (tester) async {
      final backend = stagedReview(
        [
          addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.first),
          addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
        ],
        commits: [
          stagesCommit(ReviewPage.first, 'feat: Add a', ['a1']),
          stagesCommit(ReviewPage.second, 'feat: Add b', ['b1']),
        ],
        since: const [ReviewPage.first, ReviewPage.second],
        lines: [ReviewPage.commitLine],
      );
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.reviewLensesWait.addAll(List.filled(4, held.future));
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await tester.tap(sinceLens);
      await tester.pump();
      await tester.pump(onItsWayAfter);

      await tester.tap(find.text('Commit c2c2c2c'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        saysIn(inReview(find.byType(OnItsWayFace)), 'Reading its changes…'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, and a server slow to read them, '
    "when the fold's All 26 lines is clicked and the wait holds, "
    'then the fold says it reads its 26 lines on its line, with no face.',
    (tester) async {
      final backend = ReviewPage.backend();
      final read = Completer<void>();
      addTearDown(() => read.isCompleted ? null : read.complete());
      backend.reviewLinesHeld = read.future;
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tester.tap(allOfTheFold);
      await tester.pump();
      await tester.pump(onItsWayAfter);

      expect(
        (
          line: inReviewCode(
            find.descendant(
              of: find.byType(OnItsWayLine),
              matching: find.text('Reading 26 lines…'),
            ),
          ).evaluate().length,
          faces: inReviewCode(find.byType(OnItsWayFace)).evaluate().length,
        ),
        (line: 1, faces: 0),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, open in History, git reading the second commit's lib/picker.g.dart, generated, as adding one line, \"const generated = true;\", whose lines the server then holds, "
    'when lib/picker.g.dart is clicked in its files and waits a while, and its line then comes, '
    'then on the first frame of its rise the face stands whole above where it stood, none of it cut.',
    (tester) async {
      const path = 'lib/picker.g.dart';
      const read = ReviewFile(
        path: path,
        generated: true,
        folded: true,
        status: ReviewFileStatus.added,
        changes: [
          ReviewChange(
            id: 'generated-1',
            newStart: 1,
            newCount: 1,
            lines: [
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: 1,
                text: 'const generated = true;',
              ),
            ],
          ),
        ],
      );
      final files = [
        read.withChanges(const [
          ReviewChange(id: 'generated-1', newStart: 1, newCount: 1, lines: []),
        ]),
      ];
      final backend = ReviewPage.backend(
        commitDiffs: [
          ReviewCommitDiff(
            key: ReviewPage.second,
            sha: ReviewPage.second,
            parent: ReviewPage.first,
            files: files,
          ),
        ],
      );
      await openHistoryExpanded(tester, backend);
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.reviewCommitDiffHeld = held.future;
      await tester.tap(
        find.descendant(
          of: historyDetail,
          matching: find.text('picker.g.dart'),
        ),
      );
      await tester.pump();
      await tester.pump(onItsWayAfter);
      final face = find.descendant(
        of: historyDiffOf(path),
        matching: find.byType(OnItsWayFace),
      );
      final stood = tester.getRect(avatarOf(face));

      files[0] = read;
      held.complete();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 5));

      final avatar = tester.getRect(avatarOf(face));
      final shown = tester
          .getRect(
            find.ancestor(of: face, matching: find.byType(ClipRect)).first,
          )
          .intersect(avatar);
      expect(
        (risen: avatar.top < stood.top, whole: shown == avatar),
        (risen: true, whole: true),
      );
    },
  );

  group(
    "Given the picker's review given the window, git reading the second commit's test as a file too long to show, open in History,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = ReviewPage.backend(
          commitDiffs: [
            const ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [
                ReviewFile(
                  path: ReviewPage.pickerTest,
                  status: ReviewFileStatus.added,
                  changes: [
                    ReviewChange(id: 'c3', newStart: 1, newCount: 3, lines: []),
                  ],
                ),
              ],
            ),
          ],
        );
      });

      testWidgets(
        "when the server then holds its read of that file's lines, and picker_test.dart is clicked in its files and waits a while, "
        "then in its diff, under its head, Ruddr's face stands across its middle over what it reads, and no line of what's on its way stands.",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewCommitDiffHeld = held.future;

          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker_test.dart'),
            ),
          );
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          final diff = historyDiffOf(ReviewPage.pickerTest);
          final face = find.descendant(
            of: diff,
            matching: find.byType(OnItsWayFace),
          );
          final stands = tester.getRect(avatarOf(face));
          expect(
            (
              chat: tester.widget<WaitFace>(avatarOf(face)).chat,
              underHead:
                  stands.top >=
                  tester
                      .getBottomLeft(
                        find.descendant(of: diff, matching: find.text('Diff')),
                      )
                      .dy,
              across: (stands.center.dx - tester.getCenter(diff).dx).abs() < 1,
              says: saysIn(
                face,
                'Reading ${ReviewPage.pickerTest}…',
              ).evaluate().length,
              lines: find
                  .descendant(of: diff, matching: find.byType(OnItsWayLine))
                  .evaluate()
                  .length,
            ),
            (chat: null, underHead: true, across: true, says: 1, lines: 0),
          );
        },
      );

      testWidgets(
        "when the server fails its read of that file's lines in 20 s, and picker_test.dart is clicked in its files, "
        "then in its diff Ruddr's face stands still over \"Couldn't read\" the file, and why under that.",
        (tester) async {
          backend.reviewCommitDiffFailures[ReviewPage.pickerTest] =
              TimeoutException('Not answered', const Duration(seconds: 20));
          await openHistoryExpanded(tester, backend);

          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker_test.dart'),
            ),
          );
          await letPageSettle(tester);

          final face = find.descendant(
            of: historyDiffOf(ReviewPage.pickerTest),
            matching: find.byType(OnItsWayFace),
          );
          expect(
            (
              working: tester.widget<WaitFace>(avatarOf(face)).working,
              why:
                  tester
                      .getTopLeft(
                        saysIn(face, "The server didn't answer in 20 s"),
                      )
                      .dy >=
                  tester
                      .getBottomLeft(
                        saysIn(face, "Couldn't read ${ReviewPage.pickerTest}"),
                      )
                      .dy,
            ),
            (working: false, why: true),
          );
        },
      );
    },
  );
}
