import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/app.dart' show FakeFrame;
import '../support/files_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show openCode;
import 'review_code_test.dart' show keepBox, marksAsked, pickBox;
import 'review_language_test.dart' show line42;

// The code in the review and in Files at the first design's size, at real size
// in the window's 1.1 (L204; the review's speed page, p2 A): JetBrains Mono at
// 12.5 px on 20.625 px lines, folds 26 px and the gutter as drawn, what isn't
// code at the window's size, and the pointer on the line under it.

/// Starts the app in a desktop window, at its 1.1, on [backend], and gives
/// the review the window, the picker picked.
Future<void> openPickerInWindow(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('picker.dart')));
  await letPageSettle(tester);
}

/// Starts the app in a desktop window, at its 1.1, on [backend], on
/// kestrel's Files, with [rows] opened in its tree.
Future<void> openInFilesInWindow(
  WidgetTester tester,
  FakeBackend backend,
  List<String> rows,
) async {
  await startOnKestrel(tester, backend, frame: FakeFrame());
  await openCode(tester);
  await showFiles(tester);
  await openInTree(tester, rows);
}

/// [value] to a thousandth of a pixel, past the float's last digits.
double _toThousandths(double value) => (value * 1000).round() / 1000;

/// How tall [finder] paints on the screen, through every zoom over it, to
/// a thousandth of a pixel.
double paintedHeight(WidgetTester tester, Finder finder) =>
    _toThousandths(tester.getRect(finder).height);

/// The family and the size on the screen, to a thousandth of a pixel, of
/// the first words of the text [finder] finds, through every zoom over it.
({String? family, double size}) paintedType(
  WidgetTester tester,
  Finder finder,
) {
  final style = _firstWordsStyle(tester.widget<RichText>(finder).text)!;
  return (
    family: style.fontFamily,
    size: _toThousandths(style.fontSize! * _zoomOver(tester, finder)),
  );
}

/// The style [span]'s first words are drawn in, merged from its root.
TextStyle? _firstWordsStyle(InlineSpan span, [TextStyle? around]) {
  if (span is! TextSpan) return null;
  final style = around?.merge(span.style) ?? span.style;
  if (span.text?.isNotEmpty ?? false) return style;
  for (final child in span.children ?? const <InlineSpan>[]) {
    if (_firstWordsStyle(child, style) case final found?) return found;
  }
  return null;
}

/// How many times its size [finder]'s widget is drawn, by every zoom, to a
/// thousandth.
double zoomOf(WidgetTester tester, Finder finder) =>
    _toThousandths(_zoomOver(tester, finder));

/// As it stands on the screen: by how much taller it paints than it's laid
/// out, whatever over it draws it so, a line's own piece too.
double _zoomOver(WidgetTester tester, Finder finder) =>
    tester.getRect(finder).height /
    tester.renderObject<RenderBox>(finder).size.height;

/// The line of Files' code reading [text].
Finder filesLine(String text) => inFilesCode(
  find.ancestor(of: filesLineText(text), matching: find.byType(ReviewLineRow)),
);

/// Drags the mouse down Files' gutter, over the numbers, from the line
/// reading [from] to the one reading [to], and waits out what it moves.
Future<void> dragFilesGutter(
  WidgetTester tester,
  String from,
  String to,
) async {
  Offset numberOf(String text) =>
      tester.getTopLeft(filesLine(text)) + const Offset(45, 10);
  final mouse = await tester.startGesture(
    numberOf(from),
    kind: PointerDeviceKind.mouse,
  );
  await mouse.moveTo(numberOf(to));
  await tester.pump();
  await mouse.up();
  await letPageSettle(tester);
}

/// A long file's line [number], as it reads.
String longLine(int number) => 'final line$number = $number;';

/// kestrel's hc folder with long.dart, 300 lines, beside the drawing's files.
FakeBackend longFileBackend() => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [
    ...CodeFiles.files,
    CodeFiles.dart(
      'ruddr_server/lib/src/hc/long.dart',
      [
        for (var number = 1; number <= 300; number++) '${longLine(number)}\n',
      ].join(),
    ),
  ],
);

/// Whether the new note's card reads [words].
bool cardReads(String words) =>
    find
        .descendant(
          of: newNoteCard,
          matching: find.text(words, findRichText: true),
        )
        .evaluate()
        .length ==
    1;

void main() {
  readsSemantics();

  group(
    "Given the review given a desktop window at its 1.1, the picker's code shown,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        ),
      );

      testWidgets('when it shows, '
          'then line 42 paints 20.625 px tall on the screen.', (tester) async {
        await openPickerInWindow(tester, backend);

        expect(paintedHeight(tester, codeLine(line42)), 20.625);
      });

      testWidgets('when it shows, '
          "then line 42's text is JetBrains Mono at 12.5 px on the screen.", (
        tester,
      ) async {
        await openPickerInWindow(tester, backend);

        final type = paintedType(tester, codeTextOf(line42));
        expect(
          (family: type.family, size: type.size),
          (family: Fonts.code, size: 12.5),
        );
      });

      testWidgets('when it shows, '
          'then the fold of 26 lines between its changes paints 26 px tall.', (
        tester,
      ) async {
        await openPickerInWindow(tester, backend);

        expect(
          paintedHeight(tester, inReviewCode(find.byType(ReviewFoldRow)).first),
          26.0,
        );
      });

      testWidgets(
        'when it shows, '
        "then the review's list keeps the window's size, and the code its own.",
        (tester) async {
          await openPickerInWindow(tester, backend);

          expect(
            (
              list: zoomOf(
                tester,
                inReviewList(find.text('picker.dart')).first,
              ),
              code: zoomOf(tester, codeTextOf(line42)),
            ),
            (list: Shell.zoom, code: 1.0),
          );
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, '
        "then the definition's lines paint 20.625 px tall, in JetBrains Mono at 12.5 px.",
        (tester) async {
          await openPickerInWindow(tester, backend);

          await ctrlClickWord(tester, line42, 'model');

          final line = find
              .descendant(
                of: theDefinition,
                matching: find.byType(ReviewPeekLine),
              )
              .first;
          final type = paintedType(
            tester,
            find.descendant(of: line, matching: find.byType(RichText)).last,
          );
          expect(
            (
              height: paintedHeight(tester, line),
              family: type.family,
              size: type.size,
            ),
            (height: 20.625, family: Fonts.code, size: 12.5),
          );
        },
      );

      testWidgets('when model on line 42 is clicked with Ctrl held, '
          "then the definition's head keeps the window's size.", (
        tester,
      ) async {
        await openPickerInWindow(tester, backend);

        await ctrlClickWord(tester, line42, 'model');

        expect(
          zoomOf(
            tester,
            find.descendant(
              of: theDefinition,
              matching: find.text('this repo'),
            ),
          ),
          Shell.zoom,
        );
      });
    },
  );

  group(
    'Given the review given a desktop window at its 1.1, no change of it reviewed yet,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets("when the first change's box, at the code's top, is clicked, "
          'then the server marks that change reviewed.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
        await openReviewExpanded(tester);

        await tester.tap(boxOn(pickBox));
        await letPageSettle(tester);

        expect(marksAsked(backend), ['c1']);
      });

      testWidgets("when the second change's box, after the fold, is clicked, "
          'then the server marks that change reviewed.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
        await openReviewExpanded(tester);

        await tester.tap(boxOn(keepBox));
        await letPageSettle(tester);

        expect(marksAsked(backend), ['c2']);
      });
    },
  );

  group(
    "Given kestrel's Files in a desktop window at its 1.1, long.dart open, 300 lines,",
    () {
      late FakeBackend backend;

      setUp(() => backend = longFileBackend());

      testWidgets(
        'when it shows, '
        'then its line 1 paints 20.625 px tall, in JetBrains Mono at 12.5 px.',
        (tester) async {
          await openInFilesInWindow(tester, backend, [
            'ruddr_server',
            'lib',
            'hc',
            'long.dart',
          ]);

          final type = paintedType(tester, filesLineText(longLine(1)));
          expect(
            (
              height: paintedHeight(tester, filesLine(longLine(1))),
              family: type.family,
              size: type.size,
            ),
            (height: 20.625, family: Fonts.code, size: 12.5),
          );
        },
      );

      testWidgets(
        'when lines 2 to 3 are dragged down the gutter, '
        "then a new note's card opens on long.dart 2–3, at the window's size.",
        (tester) async {
          await openInFilesInWindow(tester, backend, [
            'ruddr_server',
            'lib',
            'hc',
            'long.dart',
          ]);

          await dragFilesGutter(tester, longLine(2), longLine(3));

          expect(
            (
              reads: cardReads('On “long.dart 2–3”'),
              zoom: zoomOf(tester, newNoteCard),
            ),
            (reads: true, zoom: Shell.zoom),
          );
        },
      );

      testWidgets(
        'when it is scrolled down to line 241 and lines 250 to 251 are dragged down the gutter, '
        "then a new note's card opens on long.dart 250–251.",
        (tester) async {
          await openInFilesInWindow(tester, backend, [
            'ruddr_server',
            'lib',
            'hc',
            'long.dart',
          ]);
          // Its line 241 at the top of the code's list.
          tester
              .state<ScrollableState>(
                find
                    .ancestor(
                      of: filesLine(longLine(1)),
                      matching: find.byType(Scrollable),
                    )
                    .first,
              )
              .position
              .jumpTo(240 * codeLineHeight);
          await letPageSettle(tester);

          await dragFilesGutter(tester, longLine(250), longLine(251));

          expect(cardReads('On “long.dart 250–251”'), isTrue);
        },
      );
    },
  );
}
