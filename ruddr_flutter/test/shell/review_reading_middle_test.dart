import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/code_layout.dart' show CodeReadingBox;
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show historyRise, onItsWayAfter;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/motion.dart' show opacityOf;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_reading_faces_test.dart'
    show avatarOf, fileFace, holdLines, leavingFace, saysIn;

// A file whose lines are on their way shows its face in the middle of what
// the code's view shows of the room they'll take, both ways, as a view with
// nothing yet shows its face, and keeps it there as the view scrolls: a
// wrapping file's, whose room is the view tall at the least, and a long
// one's, wrapped or not; an unwrapped short file's room as tall as its
// face, which fills it, so that nothing under it moves as its lines come
// (loading.md, *A view with nothing yet shows its face in its middle*;
// A169; L381, its ruling A).

/// The code's view, where its lines scroll down.
Finder get codeView => inReviewCode(
  find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  ),
);

/// How far down the code's view stands scrolled.
double scrolledOf(WidgetTester tester) =>
    tester.state<ScrollableState>(codeView).position.pixels;

/// What the code's view shows of the room where the file's lines will come.
Rect shownRoom(WidgetTester tester) => tester
    .getRect(find.ancestor(of: fileFace, matching: find.byType(CodeReadingBox)))
    .intersect(tester.getRect(codeView));

/// How far the face where the file's lines will come stands off the middle
/// of what the code's view shows of their room ([shownRoom]): its avatar
/// across, and the face with its words down.
Offset offMiddle(WidgetTester tester) {
  final room = shownRoom(tester);
  return Offset(
    tester.getCenter(avatarOf(fileFace)).dx - room.center.dx,
    tester.getCenter(fileFace).dy - room.center.dy,
  );
}

/// Whether what the code's view shows of the room where the file's lines
/// will come reaches the view's foot.
bool roomReachesFoot(WidgetTester tester) =>
    shownRoom(tester).bottom == tester.getRect(codeView).bottom;

/// Clicks Wrap long lines off in the review's bar, and waits out what that
/// moves.
Future<void> unwrap(WidgetTester tester) async {
  await tester.tap(inReview(find.bySemanticsLabel('Wrap long lines')));
  await letPageSettle(tester);
}

/// The review of the branch "stages", sent in stages, its one file
/// lib/a.dart adding [lines], in one commit.
FakeBackend oneFile(List<String> lines) => stagedReview(
  [addedFile('lib/a.dart', 'a1', lines, by: ReviewPage.second)],
  commits: [
    stagesCommit(ReviewPage.second, 'feat: Add a', ['a1']),
  ],
);

/// The 300 lines of a long file, `line 1();` to `line 300();`.
final longLines = [for (var at = 1; at <= 300; at++) 'line $at();'];

void main() {
  setUpAll(startCodeThread);

  group(
    'Given the review of the branch "stages", sent in stages, its one file lib/a.dart adding one line, "a();", the server holding its lines,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = oneFile(['a();']);
        holdLines(backend);
      });

      testWidgets(
        'when its review opens given the window and waits a while, '
        "then its room reaches the code's view's foot, its face in the middle of what the view shows of it, both ways.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          expect(
            (
              foot: roomReachesFoot(tester),
              middle: offMiddle(tester).distance < 1,
            ),
            (foot: true, middle: true),
          );
        },
      );

      testWidgets(
        'when its review opens given the window and waits a while, and the code is dragged up, '
        "then the view has scrolled, its face still in the middle of what it shows of its room.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          await tester.drag(codeView, const Offset(0, -120));
          await letPageSettle(tester);

          expect(
            (
              scrolled: scrolledOf(tester) > 0,
              middle: offMiddle(tester).distance < 1,
            ),
            (scrolled: true, middle: true),
          );
        },
      );

      testWidgets(
        'when its review opens given the window, Wrap long lines is clicked off, and it waits a while, '
        'then its face fills its room, as tall as its one line would stand at the least (L381 A).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await unwrap(tester);
          await tester.pump(onItsWayAfter);

          expect(
            tester.getRect(fileFace),
            tester.getRect(
              find.ancestor(
                of: fileFace,
                matching: find.byType(CodeReadingBox),
              ),
            ),
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its one file lib/a.dart adding 300 lines, "line 1();" to "line 300();", the server holding them,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = oneFile(longLines);
      });

      testWidgets(
        'when its review opens given the window and waits a while, '
        "then its room reaches the code's view's foot, its face in the middle of what the view shows of it, both ways.",
        (tester) async {
          holdLines(backend);
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          expect(
            (
              foot: roomReachesFoot(tester),
              middle: offMiddle(tester).distance < 1,
            ),
            (foot: true, middle: true),
          );
        },
      );

      testWidgets(
        'when its review opens given the window, Wrap long lines is clicked off, it waits a while, and the code is dragged up past its head, '
        "then the view has scrolled into its room, its face still in the middle of what the view shows, both ways.",
        (tester) async {
          holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await unwrap(tester);
          await tester.pump(onItsWayAfter);

          await tester.drag(codeView, const Offset(0, -400));
          await letPageSettle(tester);

          expect(
            (
              scrolled: scrolledOf(tester) > 300,
              middle: offMiddle(tester).distance < 1,
            ),
            (scrolled: true, middle: true),
          );
        },
      );

      testWidgets(
        'when its review opens given the window, Wrap long lines is clicked off, it waits a while, then its lines come and half the rise passes, '
        "then its face has risen from where it stood, fading, as its first line rises in under it, part shown, less than its rise below its place.",
        (tester) async {
          final held = holdLines(backend);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await unwrap(tester);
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
            shows: opacityOf(tester, codeLine('line 1();')),
            top: tester.getTopLeft(codeLine('line 1();')).dy,
          );
          await tester.pump(Motion.full.long);
          final rests = tester.getTopLeft(codeLine('line 1();')).dy;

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
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its one file lib/a.dart adding one line, "a();", the server refusing its read of its lines, saying "git can\'t read it", '
    'when its review opens given the window, '
    "then its face over \"Couldn't read its code\" and why stands in the middle of what the code's view shows of its room, reaching its foot, both ways.",
    (tester) async {
      final backend = oneFile(['a();']);
      backend.reviewChangesFailures['lib/a.dart'] = const Refused(
        "git can't read it",
        passes: true,
      );
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      expect(
        (
          why: saysIn(fileFace, "git can't read it").evaluate().length,
          foot: roomReachesFoot(tester),
          middle: offMiddle(tester).distance < 1,
        ),
        (why: 1, foot: true, middle: true),
      );
    },
  );
}
