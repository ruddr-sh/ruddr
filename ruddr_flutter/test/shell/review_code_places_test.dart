import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show CodeLine, ReviewLineRow;

import '../support/code_cursor.dart'
    show caretIn, clickWord, keptScopes, pathBarIn;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// Every place in the code's view is the layout's (A367): its rows stand
// where the layout places them, at every scroll, so that what the code
// reads under the bar and under a click is the line drawn there, however
// far a file shown whole was scrolled, and the code's scroll ends where its
// rows do.

/// The line of the review's code drawn [y] down the window, the scopes
/// kept over it left out: its row, its number at the head.
CodeLine lineDrawnAt(WidgetTester tester, double y) {
  final kept = find
      .descendant(of: keptScopes, matching: find.byType(ReviewLineRow))
      .evaluate()
      .toSet();
  return [
    for (final element in inReviewCode(find.byType(ReviewLineRow)).evaluate())
      if (!kept.contains(element))
        if (tester.getRect(find.byElementPredicate((e) => e == element))
            case final rect when rect.top <= y && y < rect.bottom)
          (element.widget as ReviewLineRow).row,
  ].single;
}

/// The wheel turned [notches] notches down over the review's code, one a
/// frame, as a wheel turns, and what it moves waited out.
Future<void> wheelDown(WidgetTester tester, int notches) async {
  final at = tester.getCenter(reviewCodeView);
  for (var notch = 0; notch < notches; notch++) {
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: at, scrollDelta: const Offset(0, 100)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  await letPageSettle(tester);
}

/// Two fingers drawn [by] px up the trackpad over the review's code, which
/// scroll it as far down and fling it on as they lift, as a laptop's do:
/// no press, so no cursor put down. What it moves waited out.
Future<void> trackpadDown(WidgetTester tester, double by) async {
  await tester.drag(
    reviewCodeView,
    Offset(0, -by),
    kind: PointerDeviceKind.trackpad,
  );
  await letPageSettle(tester);
}

/// Whether the cursor stands within [word] of the line reading [text].
bool cursorInWord(WidgetTester tester, String text, String word) {
  final caret = caretIn(tester, reviewCode);
  final start = text.indexOf(word);
  return caret != null &&
      caret.line == text &&
      caret.offset >= start &&
      caret.offset <= start + word.length;
}

void main() {
  readsSemantics();

  group(
    'Given the review given a full-HD window, and lib/stops.dart shown whole, its class of 1,000 lines read in ten parts of a hundred lines,',
    () {
      late FakeBackend backend;

      setUp(() => backend = StopsReview.backend(parted: true));

      testWidgets('when the code is scrolled 6,000 px down on the trackpad, '
          'then the path bar names the part of the line drawn under the bar.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        await trackpadDown(tester, 6000);

        final drawn = lineDrawnAt(tester, underTheBar(tester) + 1);
        expect(pathBarIn(tester).last, StopsReview.partOf(drawn.line.newLine!));
      });

      testWidgets(
        'when the code is scrolled 6,000 px down on the trackpad and a word of the line drawn mid-view is clicked, '
        'then the cursor stands in that word.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          await trackpadDown(tester, 6000);
          final text = lineDrawnAt(
            tester,
            tester.getCenter(reviewCodeView).dy,
          ).line.text;
          await clickWord(tester, reviewCode, text, 'line');

          expect(cursorInWord(tester, text, 'line'), isTrue);
        },
      );

      testWidgets('when the wheel turns the code 60 notches down, '
          'then the path bar names the part of the line drawn under the bar.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        await wheelDown(tester, 60);

        final drawn = lineDrawnAt(tester, underTheBar(tester) + 1);
        expect(pathBarIn(tester).last, StopsReview.partOf(drawn.line.newLine!));
      });

      testWidgets(
        'when the wheel turns the code 60 notches down and a word of the line drawn mid-view is clicked, '
        'then the cursor stands in that word.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          await wheelDown(tester, 60);
          final text = lineDrawnAt(
            tester,
            tester.getCenter(reviewCodeView).dy,
          ).line.text;
          await clickWord(tester, reviewCode, text, 'line');

          expect(cursorInWord(tester, text, 'line'), isTrue);
        },
      );

      testWidgets("when the code's scroll jumps halfway down, "
          'then the path bar names the part of the line drawn under the bar.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        final scroll = codeScrollOf(tester);
        scroll.jumpTo(scroll.maxScrollExtent / 2);
        await letPageSettle(tester);

        final drawn = lineDrawnAt(tester, underTheBar(tester) + 1);
        expect(pathBarIn(tester).last, StopsReview.partOf(drawn.line.newLine!));
      });

      testWidgets(
        "when the code's scroll jumps halfway down and a word of the line drawn mid-view is clicked, "
        'then the cursor stands in that word.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          final scroll = codeScrollOf(tester);
          scroll.jumpTo(scroll.maxScrollExtent / 2);
          await letPageSettle(tester);
          final text = lineDrawnAt(
            tester,
            tester.getCenter(reviewCodeView).dy,
          ).line.text;
          await clickWord(tester, reviewCode, text, 'line');

          expect(cursorInWord(tester, text, 'line'), isTrue);
        },
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown whole, its class of 1,000 lines, '
    "when the code's scroll is taken to its end, "
    "then its last line, the class's end, stands at the code's top, as far as the room past it lets the code go.",
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      final scroll = codeScrollOf(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(StopsReview.line(StopsReview.length))).dy,
        moreOrLessEquals(tester.getTopLeft(reviewCodeView).dy),
      );
    },
  );
}
