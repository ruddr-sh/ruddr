import 'dart:async';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewPeekLine, ReviewPeekUse, codeLineHeight, peekLines;

import '../support/pages.dart' show letPageSettle;
import '../support/review_details.dart' show clickPeekWord, inPeek;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_details_test.dart'
    show detailsBackend, modelDeclared, openModelPeek, useOn;
import 'review_language_test.dart' show line42, modelAt, openPicker;

// A definition's peek scrolls through its file in the room it opens in,
// opening at the definition's line, reading lines past those it holds as
// they come into sight, a read above keeping the line under the pointer
// where it stands; a list longer than a definition's lines scrolls in their
// room (L382, its ruling A).

/// A file of the review's repository the review doesn't change, 200 lines
/// long, each saying its number.
const longPath = 'lib/long_model.dart';
final longLines = [for (var n = 1; n <= 200; n++) '// long line $n'];

/// `model`, on the picker's line 42, defined on [longPath]'s line 100.
const modelOnLine100 = (
  path: longPath,
  side: CodeSide.head,
  line: 100,
  start: 3,
  length: 5,
  text: '// long line 100',
);

/// The review, its picker's code read by its language, which finds
/// `model`, on the picker's line 42, on [longPath]'s line 100, which the
/// server reads.
FakeBackend longModelBackend() => ReviewPage.backend(
  review: ReviewPage.reviewOf().withCode(
    ReviewPage.picker,
    ReviewPage.pickerCode,
  ),
  definitions: {
    ...ReviewPage.definitions,
    modelAt: [modelOnLine100],
  },
  files: {(ReviewPage.id, longPath, CodeSide.head): longLines},
);

/// Opens the review given the window, the picker picked, then `model`'s
/// peek under its line 42, and lets its lines come.
Future<void> openLongPeek(WidgetTester tester, FakeBackend backend) async {
  await openPicker(tester, backend);
  await ctrlClickWord(tester, line42, 'model');
  await letPageSettle(tester);
}

/// Where the peek's lines scroll.
Finder get peekScroll => inPeek(
  find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  ),
);

/// The code's view the peek stands in, where its lines scroll.
Finder get codeView => find.ancestor(
  of: theDefinition,
  matching: find.descendant(
    of: reviewCode,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    ),
  ),
);

/// The peek's line [number].
Finder peekLine(int number) => inPeek(
  find.byWidgetPredicate(
    (widget) => widget is ReviewPeekLine && widget.number == number,
  ),
);

/// The numbers of the peek's lines its room shows, top to bottom.
List<int> shownNumbers(WidgetTester tester) {
  final room = tester.getRect(peekScroll);
  final shown = [
    for (final element in inPeek(find.byType(ReviewPeekLine)).evaluate())
      if (tester.getRect(find.byWidget(element.widget)).overlaps(room))
        (element.widget as ReviewPeekLine).number,
  ]..sort();
  return shown;
}

/// Turns the wheel over the peek's lines by [down], and lets a frame pass.
Future<void> wheelOverPeek(WidgetTester tester, double down) async {
  tester.binding.handlePointerEvent(
    PointerScrollEvent(
      position: tester.getCenter(peekScroll),
      scrollDelta: Offset(0, down),
    ),
  );
  await tester.pump();
}

/// The server's reads of [longPath]'s lines, in order.
List<String> longReads(FakeBackend backend) => [
  for (final read in backend.reviewLinesRead)
    if (read.startsWith(longPath)) read,
];

void main() {
  setUpAll(startCodeThread);

  group(
    "Given the review given the window, the picker picked, model on line 42 defined on lib/long_model.dart's line 100 of 200, which the server reads,",
    () {
      late FakeBackend backend;

      setUp(() => backend = longModelBackend());

      testWidgets(
        "when model on line 42 is clicked with Ctrl held and its lines come, "
        'then its peek shows lines 96 to 106, line 100 its own, the server asked for those alone.',
        (tester) async {
          await openLongPeek(tester, backend);

          expect(
            (
              shown: shownNumbers(tester).join(', '),
              defined: tester.widget<ReviewPeekLine>(peekLine(100)).defined,
              reads: longReads(backend).join(', '),
            ),
            (
              shown: '96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106',
              defined: true,
              reads: '$longPath head 96–106',
            ),
          );
        },
      );

      testWidgets(
        'when its peek is open and the wheel turns down over its lines, '
        'then its lines move up under it, and the code under it stands still.',
        (tester) async {
          await openLongPeek(tester, backend);
          final line = tester.getTopLeft(peekLine(100)).dy;
          final code = tester.state<ScrollableState>(codeView).position.pixels;

          await wheelOverPeek(tester, 60);
          await letPageSettle(tester);

          expect(
            (
              moved: tester.getTopLeft(peekLine(100)).dy < line,
              code: tester.state<ScrollableState>(codeView).position.pixels,
            ),
            (moved: true, code: code),
          );
        },
      );

      testWidgets(
        'when its peek is open, the wheel turns up over its lines until its bars above show, the server holding its read of lines 56 to 95, and then the read comes, '
        'then line 96, under the pointer, stands where it stood, and line 95 right above it.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLinesHeldAt['$longPath head 56–95'] = held.future;
          await openLongPeek(tester, backend);
          await wheelOverPeek(tester, -40);
          await tester.pump();
          final stood = tester.getTopLeft(peekLine(96)).dy;

          held.complete();
          await letPageSettle(tester);

          expect(
            (
              stands: tester.getTopLeft(peekLine(96)).dy,
              above: tester.getBottomLeft(peekLine(95)).dy,
            ),
            (stands: stood, above: stood),
          );
        },
      );

      testWidgets(
        'when its peek is open and the wheel turns down over its lines until nothing more comes, '
        'then line 200, its file\'s last, stands at the foot of its room, read in windows of 40 lines.',
        (tester) async {
          await openLongPeek(tester, backend);

          for (var turn = 0; turn < 10; turn++) {
            await wheelOverPeek(tester, 400);
            await letPageSettle(tester);
          }

          expect(
            (
              last: shownNumbers(tester).last,
              foot: tester.getBottomLeft(peekLine(200)).dy,
              reads: longReads(backend).join(', '),
            ),
            (
              last: 200,
              foot: tester.getBottomLeft(peekScroll).dy,
              reads:
                  '$longPath head 96–106, $longPath head 107–146, '
                  '$longPath head 147–186, $longPath head 187–226',
            ),
          );
        },
      );

      testWidgets(
        'when its peek is open and the wheel turns up over its lines until nothing more comes, '
        'then line 1, its file\'s first, stands at the top of its room.',
        (tester) async {
          await openLongPeek(tester, backend);

          for (var turn = 0; turn < 10; turn++) {
            await wheelOverPeek(tester, -400);
            await letPageSettle(tester);
          }

          expect(
            (
              first: shownNumbers(tester).first,
              top: tester.getTopLeft(peekLine(1)).dy,
            ),
            (first: 1, top: tester.getTopLeft(peekScroll).dy),
          );
        },
      );
    },
  );

  group(
    "Given model's definition open under the picker's line 42, its language knowing 30 usages of model, on the picker's lines 1 to 30,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = detailsBackend(
          uses: {
            (CodeUses.usages, modelDeclared): [
              for (var line = 1; line <= 30; line++)
                useOn(line, 0, 'model $line'),
            ],
          },
        );
      });

      testWidgets(
        "when model, where it's declared on the peek's line 41, is clicked, and the wheel turns down over its list, "
        "then the list shows as many places as a definition's lines, its first gone up, past its 11th.",
        (tester) async {
          await openModelPeek(tester, backend);
          await clickPeekWord(tester, 41, 'model');

          await wheelOverPeek(tester, 3 * codeLineHeight);
          await letPageSettle(tester);

          final room = tester.getRect(peekScroll);
          final shown = [
            for (final element in inPeek(find.byType(ReviewPeekUse)).evaluate())
              if (tester
                  .getRect(find.byWidget(element.widget))
                  .overlaps(room.deflate(1)))
                (element.widget as ReviewPeekUse).label,
          ];
          expect(
            (
              count: shown.length,
              first: shown.contains('picker.dart:1'),
              past: shown.contains('picker.dart:${peekLines + 1}'),
            ),
            (count: peekLines, first: false, past: true),
          );
        },
      );
    },
  );
}
