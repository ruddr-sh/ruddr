import 'dart:async';

import 'package:flutter/widgets.dart' show ClipRect;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show
        FaceLeaves,
        OnItsWayFace,
        OnItsWayLine,
        WaitFace,
        WaitsFor,
        historyRise,
        onItsWayAfter;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewFileReading, ReviewHeadRow;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/motion.dart' show motionLimit, opacityOf;
import '../support/pages.dart' show letPageSettle, wideWindow;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart'
    show historyDetail, historyDiffOf, openHistoryExpanded;
import '../support/reviews.dart';
import '../support/system.dart' show setReducedMotion;
import 'review_fold_test.dart' show theFold;

// What the review shows while what it reads is on its way (A242;
// loading.md, *While it's on its way*; design page 57): the same face as
// a chat's, at its size, in the code's middle while it shows nothing, and
// where a file's lines will come once it shows something, rising out as
// they rise in under it. A fold reading its lines keeps its line.

/// The face standing where a file's lines will come in the code.
Finder get fileFace => inReviewCode(
  find.descendant(
    of: find.byType(ReviewFileReading),
    matching: find.byType(OnItsWayFace),
  ),
);

/// The face as it leaves from where it stood in the review.
Finder get leavingFace => inReview(
  find.descendant(
    of: find.byType(FaceLeaves),
    matching: find.byType(OnItsWayFace),
  ),
);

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
        "then under lib/a.dart's head its chat's agent's face stands at its size across the code's middle, over \"Reading its code…\", and no line of what's on its way stands.",
        (tester) async {
          holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          final avatar = tester.widget<WaitFace>(avatarOf(fileFace));
          final face = tester.getRect(avatarOf(fileFace));
          expect(
            (
              chat: avatar.chat?.id,
              size: avatar.size,
              across:
                  (face.center.dx - tester.getCenter(reviewCode).dx).abs() < 1,
              underHead:
                  face.top >= tester.getBottomLeft(headOf('lib/a.dart')).dy,
              says:
                  tester.getTopLeft(saysIn(fileFace, 'Reading its code…')).dy >=
                  tester.getBottomLeft(avatarOf(fileFace)).dy,
              lines: linesOnItsWay(),
            ),
            (
              chat: ReviewPage.chat.id,
              size: OnItsWayFace.sizeOn(phone: false),
              across: true,
              underHead: true,
              says: true,
              lines: 0,
            ),
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server holding lib/a.dart's lines, Wrap long lines is clicked off, and All changes shows a while, "
        "then lib/b.dart's head stands below what lib/a.dart's face says, the face never over it.",
        (tester) async {
          holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReview(find.bySemanticsLabel('Wrap long lines')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          expect(
            tester.getTopLeft(headOf('lib/b.dart')).dy >=
                tester.getBottomLeft(saysIn(fileFace, 'Reading its code…')).dy,
            isTrue,
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server holding lib/a.dart's lines a while, then they come and half the rise passes, "
        "then its face has risen from where it stood, fading, as lib/a.dart's line rises in under it, part shown, less than its rise below its place.",
        (tester) async {
          final held = holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);
          final stood = tester.getCenter(fileFace);

          held.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump(Motion.full.long ~/ 2);
          final face = (
            shows: opacityOf(tester, leavingFace),
            at: tester.getCenter(leavingFace),
          );
          final line = (
            shows: opacityOf(tester, codeLine('a();')),
            top: tester.getTopLeft(codeLine('a();')).dy,
          );
          await tester.pump(Motion.full.long);
          final rests = tester.getTopLeft(codeLine('a();')).dy;

          expect(
            (
              risen: face.at.dy < stood.dy,
              fading: face.shows > 0 && face.shows < 1,
              line: line.shows > 0 && line.shows < 1,
              below: line.top > rests && line.top - rests < historyRise,
            ),
            (risen: true, fading: true, line: true, below: true),
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server holding lib/a.dart's lines a while as All changes shows, then they come and half the rise passes, "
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
        'then on the next frame lib/a.dart\'s line shows whole where its face stood, and no face stands in the review.',
        (tester) async {
          setReducedMotion(tester);
          final held = holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);
          final stood = fileFace.evaluate().length;

          held.complete();
          await tester.pump();
          await tester.pump();

          expect(
            (
              stood: stood,
              line: opacityOf(tester, codeLine('a();')),
              faces: inReview(find.byType(OnItsWayFace)).evaluate().length,
            ),
            (stood: 1, line: 1.0, faces: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its file lib/a.dart adding "a();", the server refusing its read of lib/a.dart\'s lines, saying "git can\'t read it", '
    'when its review opens given the window, '
    "then where its lines will come its agent's face stands still over \"Couldn't read its code\", and why under that.",
    (tester) async {
      final backend = stagedReview(
        [
          addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
        ],
        commits: [
          stagesCommit(ReviewPage.second, 'feat: Add a', ['a1']),
        ],
      );
      backend.reviewChangesFailures['lib/a.dart'] = const Refused(
        "git can't read it",
        passes: true,
      );
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      expect(
        (
          working: tester.widget<WaitFace>(avatarOf(fileFace)).working,
          why:
              tester.getTopLeft(saysIn(fileFace, "git can't read it")).dy >=
              tester
                  .getBottomLeft(saysIn(fileFace, "Couldn't read its code"))
                  .dy,
          lines: linesOnItsWay(),
        ),
        (working: false, why: true, lines: 0),
      );
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();" and lib/b.dart adding "b();", in one commit, the server refusing its read of lib/a.dart\'s lines, saying "git can\'t read it", '
    "when its review opens given the window, Wrap long lines is clicked off, All changes shows, the server can read them again, and \"git can't read it\" is tapped, "
    "then lib/a.dart's line comes where its face stood.",
    (tester) async {
      final backend = stagedReview(
        [
          addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
          addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
        ],
        commits: [
          stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
        ],
      );
      backend.reviewChangesFailures['lib/a.dart'] = const Refused(
        "git can't read it",
        passes: true,
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReview(find.bySemanticsLabel('Wrap long lines')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('All changes')));
      await letPageSettle(tester);
      backend.reviewChangesFailures.clear();

      await tester.tap(
        saysIn(fileFace, "git can't read it"),
        warnIfMissed: false,
      );
      await letPageSettle(tester);

      expect(codeLine('a();'), findsOneWidget);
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
    'when the fold is clicked and the wait holds, '
    'then the fold says it reads its 26 lines on its line, with no face.',
    (tester) async {
      final backend = ReviewPage.backend();
      final read = Completer<void>();
      addTearDown(() => read.isCompleted ? null : read.complete());
      backend.reviewLinesHeld = read.future;
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tester.tap(theFold);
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
