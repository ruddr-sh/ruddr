import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Where the review's code stands as a change's removed lines fold away under
// the row you click (A416): the lines over it stay where they are, however
// little code that leaves under them, as the Tests view's rows do.

/// The first of the lines the change takes out, whose box marks it and
/// whose end folds its diff away, and the line over it, which stays.
const _first = '  log(1);';
const _over = '  keep(15);';

/// The review of a branch whose file lib/trim.dart takes out its forty lines
/// log(1) to log(40), under its first fifteen, keep(1) to keep(15), and over
/// [under] more; the change reviewed, if [reviewed].
FakeBackend _trims({required int under, bool reviewed = false}) => _reviewOf(
  ReviewChange(
    id: 't1',
    oldStart: 1,
    oldCount: 55 + under,
    newStart: 1,
    newCount: 15 + under,
    commits: const [ReviewPage.second],
    lines: [
      for (var n = 1; n <= 15; n++) _kept(n, old: n),
      for (var n = 1; n <= 40; n++)
        ReviewLine(
          kind: ReviewLineKind.removed,
          oldLine: 15 + n,
          text: '  log($n);',
        ),
      for (var n = 16; n <= 15 + under; n++) _kept(n, old: 40 + n),
    ],
  ),
  marked: {if (reviewed) 't1'},
);

/// The review of a branch whose one file, lib/trim.dart, has [change], the
/// changes [marked] reviewed.
FakeBackend _reviewOf(ReviewChange change, {required Set<String> marked}) =>
    ReviewPage.backend(
      review: ReviewPage.reviewOf(
        files: [
          ReviewFile(path: 'lib/trim.dart', changes: [change]),
        ],
        state: ReviewState(
          head: ReviewPage.second,
          seenHead: ReviewPage.second,
          marked: marked,
          files: [
            reviewRowOf(
              'lib/trim.dart',
              [change.id],
              marked: marked,
              generated: const {},
            ),
          ],
          commits: [
            reviewRowOf(
              ReviewPage.second,
              [change.id],
              marked: marked,
              generated: const {},
            ),
          ],
        ),
      ),
    );

ReviewLine _kept(int n, {required int old}) => ReviewLine(
  kind: ReviewLineKind.context,
  oldLine: old,
  newLine: n,
  text: '  keep($n);',
);

/// Opens the review on [backend], given the window.
Future<void> _openCode(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend, size: const Size(1280, 640));
  await openReviewExpanded(tester);
}

/// Scrolls the code [code] finds until the change's first line, [line],
/// stands three lines down its view, and waits out what that moves.
Future<void> _scrollToChange(
  WidgetTester tester,
  Finder code,
  Finder line,
) async {
  final row = rectInCode(tester, code, line);
  final scroll = codeScrollIn(tester, code);
  scroll.jumpTo(scroll.pixels + row.top - 3 * row.height);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given a change that takes out forty lines of a file its view holds whole without them, scrolled down to them, given the window,',
    () {
      testWidgets(
        'when its box is clicked, '
        'then the line over it stands where it was on every frame as they fold away.',
        (tester) async {
          await _openCode(tester, _trims(under: 3));
          await _scrollToChange(tester, reviewCode, codeLine(_first));
          final stood = tester.getRect(codeLine(_over)).top;

          await tester.tap(boxOn(_first));
          final frames = await framesAsItMoves(
            tester,
            codeLine(_over),
            held: codeLine(_first),
          );

          expect(frames, foldsUnderARowAt(stood));
        },
      );

      testWidgets(
        'when you mark it reviewed on your phone, '
        'then the line over it stands where it was on every frame as they fold away.',
        (tester) async {
          final backend = _trims(under: 3);
          await _openCode(tester, backend);
          await _scrollToChange(tester, reviewCode, codeLine(_first));
          final stood = tester.getRect(codeLine(_over)).top;

          await backend.markReview(ReviewPage.id, ['t1'], true);
          final frames = await framesAsItMoves(
            tester,
            codeLine(_over),
            held: codeLine(_first),
          );

          expect(frames, foldsUnderARowAt(stood));
        },
      );

      testWidgets(
        'when its box is clicked under reduced motion, '
        'then the line over it stands where it was on every frame, they gone from the first.',
        (tester) async {
          setReducedMotion(tester);
          await _openCode(tester, _trims(under: 3));
          await _scrollToChange(tester, reviewCode, codeLine(_first));
          final stood = tester.getRect(codeLine(_over)).top;

          await tester.tap(boxOn(_first));
          final frames = await framesAsItMoves(
            tester,
            codeLine(_over),
            held: codeLine(_first),
          );

          expect(frames, foldsUnderARowAt(stood, atOnce: true));
        },
      );
    },
  );

  testWidgets(
    'Given a reviewed change that takes out forty lines of a file its view holds whole without them, its diff shown and scrolled down to, given the window, '
    'when hide diff is clicked, '
    'then the line over it stands where it was on every frame as they fold away.',
    (tester) async {
      await _openCode(tester, _trims(under: 3, reviewed: true));
      await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
      await letPageSettle(tester);
      await _scrollToChange(tester, reviewCode, codeLine(_first));
      final stood = tester.getRect(codeLine(_over)).top;

      await tester.tap(inReviewCode(find.bySemanticsLabel('hide diff')));
      final frames = await framesAsItMoves(
        tester,
        codeLine(_over),
        held: codeLine(_first),
      );

      expect(frames, foldsUnderARowAt(stood));
    },
  );

  testWidgets(
    'Given a change that takes out forty lines in the middle of a long file, scrolled down to them, given the window, '
    'when its box is clicked, '
    'then the line over it stands where it was on every frame as they fold away.',
    (tester) async {
      await _openCode(tester, _trims(under: 90));
      await _scrollToChange(tester, reviewCode, codeLine(_first));
      final stood = tester.getRect(codeLine(_over)).top;

      await tester.tap(boxOn(_first));
      final frames = await framesAsItMoves(
        tester,
        codeLine(_over),
        held: codeLine(_first),
      );

      expect(frames, foldsUnderARowAt(stood));
    },
  );

  testWidgets(
    "Given a reviewed change that turns a file's first line, log(1), into log(2), its diff folded away, given the window, "
    'when the mouse clicks show diff, '
    'then log(1) opens in view, where log(2) stood.',
    (tester) async {
      final backend = _reviewOf(
        ReviewChange(
          id: 't1',
          commits: const [ReviewPage.second],
          lines: [
            const ReviewLine(
              kind: ReviewLineKind.removed,
              oldLine: 1,
              text: 'log(1);',
            ),
            const ReviewLine(
              kind: ReviewLineKind.added,
              newLine: 1,
              text: 'log(2);',
            ),
            for (var n = 2; n <= 9; n++) _kept(n, old: n),
          ],
        ),
        marked: {'t1'},
      );
      await _openCode(tester, backend);
      final stood = tester.getRect(codeLine('log(2);')).top;

      await tester.tap(
        inReviewCode(find.bySemanticsLabel('show diff')),
        kind: PointerDeviceKind.mouse,
      );
      await letPageSettle(tester);

      expect(tester.getRect(codeLine('log(1);')).top, moreOrLessEquals(stood));
    },
  );

  testWidgets(
    'Given a change that takes out forty lines of a file its view holds whole without them, scrolled down to them, on the phone, '
    'when its box is tapped, '
    'then the line over it stands where it was on every frame as they fold away.',
    (tester) async {
      await openReviewOnPhone(tester, _trims(under: 3));
      await openOnPhone(tester, 'trim.dart');
      await _scrollToChange(tester, phoneCode, phoneLine(_first.trimLeft()));
      final stood = tester.getRect(phoneLine(_over.trimLeft())).top;

      await tester.tap(phoneBoxOn(_first.trimLeft()));
      final frames = await framesAsItMoves(
        tester,
        phoneLine(_over.trimLeft()),
        held: phoneLine(_first.trimLeft()),
      );

      expect(frames, foldsUnderARowAt(stood));
    },
  );

  testWidgets(
    'Given a reviewed change that takes out forty lines of a file its view holds whole without them, its diff shown and scrolled down to, on the phone, '
    'when hide diff is tapped, '
    'then the line over it stands where it was on every frame as they fold away.',
    (tester) async {
      await openReviewOnPhone(tester, _trims(under: 3, reviewed: true));
      await openOnPhone(tester, 'trim.dart');
      await tester.tap(inPhoneCode(find.bySemanticsLabel('show diff')));
      await letPageSettle(tester);
      await _scrollToChange(tester, phoneCode, phoneLine(_first.trimLeft()));
      final stood = tester.getRect(phoneLine(_over.trimLeft())).top;

      await tester.tap(inPhoneCode(find.bySemanticsLabel('hide diff')));
      final frames = await framesAsItMoves(
        tester,
        phoneLine(_over.trimLeft()),
        held: phoneLine(_first.trimLeft()),
      );

      expect(frames, foldsUnderARowAt(stood));
    },
  );
}
