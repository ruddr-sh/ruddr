import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show
        LinePaint,
        NotePlus,
        RenderCodeLine,
        ReviewCode,
        ReviewLineRow,
        ReviewPeek,
        ReviewPeekLine,
        ReviewPhoneCode,
        ReviewPhoneLine,
        codeLineHeight;

import '../support/buttons.dart' show pressedFace, toggleFaceOf;
import '../support/files_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/semantics.dart';
import '../support/reviews.dart'
    show codeFootIn, codeRowsIn, rectInCode, wordIn;
import '../support/side_lines.dart' show mouseCursor;
import '../phone/files_test.dart' show fileScreen, showFilesOnPhone;
import '../support/work_fixtures.dart';
import 'files_editor_test.dart' show gatewayCall, openUntilDrawn;
import 'files_test.dart' show showKestrelFiles;

// The code's long lines wrap as an editor's word wrap does, or stand in one
// row each, the code scrolling sideways (review-speed/p4 n3; A134): Wrap in
// the code's head, or Alt+Z from the code, for every code view of the
// device, which keeps it, on until you turn it off.

/// A row of [columns] of a type whose columns are 7.5 wide, as the code's
/// is, wrapped.
CodeWrap wrappedAt(int columns) =>
    CodeWrap(wraps: true, width: columns * 7.5, advance: 7.5);

/// kestrel's wide_rows.dart, made up: 120 lines, each a list of 40 words,
/// longer than the code is wide, and its line [n].
const widePath = 'ruddr_server/lib/src/hc/wide_rows.dart';
String wideLine(int n) =>
    '  final row$n = [${[for (var k = 1; k <= 40; k++) "'w${n}_$k'"].join(', ')}];';
final wideText = [for (var n = 1; n <= 120; n++) wideLine(n)].join('\n');

/// kestrel's Files, wide_rows.dart among its files, gateway.dart reading
/// [gateway], and where the names on their lines are defined,
/// [definitions].
FakeBackend wideBackend({
  String gateway = CodeFiles.gatewayText,
  Map<FilesPosition, List<ReviewDefinition>> definitions = const {},
}) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  definitions: definitions,
  files: [
    ...CodeFiles.files.where((file) => file.path != CodeFiles.gateway),
    CodeFiles.dart(CodeFiles.gateway, gateway),
    FilesFile(
      worktree: CodeFiles.kestrel,
      path: widePath,
      full: '${CodeFiles.kestrel}/$widePath',
      size: wideText.length,
      text: wideText,
      hash: CodeFiles.hashOf(wideText),
    ),
  ],
);

/// Files' code's line numbered [n], drawn as one piece, on the desktop or
/// in the phone's file screen ([within]).
RenderCodeLine lineNumbered(WidgetTester tester, int n, {Finder? within}) =>
    tester
        .renderObjectList<RenderCodeLine>(
          find.descendant(
            of: within ?? filesCode,
            matching: find.byType(LinePaint),
          ),
        )
        .singleWhere((line) => line.numberShown == '$n');

/// How far down the window [line] starts.
double topOf(RenderCodeLine line) => line.localToGlobal(Offset.zero).dy;

/// Files' code's line numbered [n], on the desktop or in the phone's file
/// screen ([within]).
Finder lineNumberedAs(int n, {Finder? within}) => find.descendant(
  of: within ?? filesCode,
  matching: find.byElementPredicate(
    (element) =>
        element.widget is LinePaint &&
        (element.renderObject! as RenderCodeLine).numberShown == '$n',
  ),
);

/// The texts of line [n]'s rows, in order, on the desktop or in the phone's
/// file screen ([within]), the + in its gutter under the pointer aside.
List<String> rowsOfLine(WidgetTester tester, int n, {Finder? within}) {
  Finder textsIn(Finder of) =>
      find.descendant(of: of, matching: find.byType(RichText));
  final line = lineNumberedAs(n, within: within);
  final plus = textsIn(
    find.descendant(of: line, matching: find.byType(NotePlus)),
  ).evaluate().toSet();
  return [
    for (final text in textsIn(line).evaluate())
      if (!plus.contains(text)) (text.widget as RichText).text.toPlainText(),
  ];
}

/// Rests [mouse] in the middle of Files' code and turns its wheel until its
/// line [line] stands at the view's top: a screen at a time toward it, then
/// by what's left.
Future<void> scrollToTop(
  WidgetTester tester,
  TestPointer mouse, {
  required int line,
}) async {
  final view = tester.getRect(
    find.descendant(
      of: find.byType(ReviewCode),
      matching: find.byType(CustomScrollView),
    ),
  );
  await tester.sendEventToBinding(mouse.hover(view.center));
  for (var step = 0; step < 12; step++) {
    final shown = tester
        .renderObjectList<RenderCodeLine>(inFilesCode(find.byType(LinePaint)))
        .toList();
    final it = shown.where((each) => each.numberShown == '$line').firstOrNull;
    final by = switch (it) {
      final it? => topOf(it) - view.top,
      null when int.parse(shown.first.numberShown) < line => view.height,
      null => -view.height,
    };
    if (by.abs() < .5) return;
    await tester.sendEventToBinding(mouse.scroll(Offset(0, by)));
    await letPageSettle(tester);
  }
  fail('Line $line never came to the top.');
}

/// Takes [mouse] to [at] and clicks there, and waits out what that moves.
Future<void> clickWith(
  WidgetTester tester,
  TestPointer mouse, {
  required Offset at,
}) async {
  await tester.sendEventToBinding(mouse.hover(at));
  await tester.sendEventToBinding(mouse.down(at));
  await tester.sendEventToBinding(mouse.up());
  await letPageSettle(tester);
}

/// Wrap, in Files' head; and its button, as drawn.
Finder get wrapButton => find.bySemanticsLabel(CodeWrapButton.label);
Finder get wrapToggle => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == CodeWrapButton.label,
);

/// Where hcSocketPath, called on gateway.dart's line 3, is defined: on
/// wide_rows.dart's line 5, whose definition's card shows its lines 1 to
/// 11, each wider than the code.
final hcSocketPathInWideRows = {
  (worktree: CodeFiles.kestrel, path: CodeFiles.gateway, line: 3, start: 15): [
    (
      path: widePath,
      side: CodeSide.head,
      line: 5,
      start: 8,
      length: 4,
      text: wideLine(5),
    ),
  ],
};

/// The line of a definition's card in Files' code numbered [n].
Finder peekLineNumbered(int n) => inFilesCode(
  find.byWidgetPredicate(
    (widget) => widget is ReviewPeekLine && widget.number == n,
  ),
);

/// The texts of the rows of the definition card's line [n], in order, past
/// its number, the first.
List<String> rowsOfPeekLine(WidgetTester tester, int n) => [
  for (final text
      in tester
          .widgetList<RichText>(
            find.descendant(
              of: peekLineNumbered(n),
              matching: find.byType(RichText),
            ),
          )
          .skip(1))
    text.text.toPlainText(),
];

/// The text of the definition card's line [n], in one row, and its number.
Finder peekTextOf(int n) => find.descendant(
  of: peekLineNumbered(n),
  matching: find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText() == wideLine(n),
  ),
);
Finder peekNumberOf(int n) =>
    find.descendant(of: peekLineNumbered(n), matching: find.text('$n'));

/// Clicks hcSocketPath on gateway.dart's line 3 with Ctrl held, which
/// opens its definition's card, and waits out what that moves.
Future<void> openHcSocketPath(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tapAt(
    wordIn(tester, filesLineText(gatewayCall), 'hcSocketPath'),
  );
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

/// Presses Alt+Z, and waits out what it moves.
Future<void> pressAltZ(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group('Given a line of four words, each of six letters,', () {
    const line = 'alpha1 bravo2 charl3 delta4';

    test(
      'when it is wrapped at 14 columns, '
      'then its second row starts after the space after its second word.',
      () {
        expect(lineRowsOf(line, wrappedAt(14)).starts, [14]);
      },
    );

    test('when it is not wrapped, '
        'then it stands in one row as wide as its 27 columns.', () {
      final rows = lineRowsOf(
        line,
        const CodeWrap(wraps: false, width: double.infinity, advance: 7.5),
      );

      expect((rows: rows.count, width: rows.width), (rows: 1, width: 27 * 7.5));
    });
  });

  test(
    'Given a line of four words indented 4 spaces, '
    'when it is wrapped at 16 columns, '
    'then each row starts after a space, those after its first 4 columns in.',
    () {
      final rows = lineRowsOf('    alpha1 bravo2 charl3 delta4', wrappedAt(16));

      expect(
        (starts: rows.starts.join(' '), hang: rows.hang),
        (starts: '11 18 25', hang: 4 * 7.5),
      );
    },
  );

  test('Given a word of 26 letters, '
      'when it is wrapped at 10 columns, '
      'then it is cut at each row’s end.', () {
    expect(lineRowsOf('abcdefghijklmnopqrstuvwxyz', wrappedAt(10)).starts, [
      10,
      20,
    ]);
  });

  test('Given a chain of three names joined by dots, '
      'when it is wrapped at 12 columns, '
      'then its second row starts after its second dot.', () {
    expect(lineRowsOf('alpha.bravo.charlie', wrappedAt(12)).starts, [12]);
  });

  test('Given a line of 30 emoji, each two code units, '
      'when it is wrapped at 10 columns as its type lays it out, '
      'then no row starts between an emoji’s two halves.', () {
    final rows = lineRowsOf(
      '😀' * 30,
      const CodeWrap(
        wraps: true,
        width: 75,
        advance: 7.5,
        style: TextStyle(fontFamily: 'JetBrains Mono', fontSize: 12.5),
      ),
    );

    expect(
      (
        wraps: rows.starts.isNotEmpty,
        halves: rows.starts.where((at) => at.isOdd).length,
      ),
      (wraps: true, halves: 0),
    );
  });

  group(
    "Given kestrel's Files on the desktop, its wide_rows.dart among its files,",
    () {
      late FakeBackend backend;

      setUp(() => backend = wideBackend());

      testWidgets('when wide_rows.dart opens, '
          'then its line 1 stands in the rows its text wraps into, '
          'and its line 2 starts under the last of them.', (tester) async {
        await showKestrelFiles(tester, backend);

        await openUntilDrawn(tester, widePath, wideLine(1).substring(0, 20));
        await letPageSettle(tester);

        final rows = rowsOfLine(tester, 1);
        expect(
          (
            wraps: rows.length > 1,
            text: rows.join(),
            under:
                (topOf(lineNumbered(tester, 2)) -
                        topOf(lineNumbered(tester, 1)) -
                        rows.length * codeLineHeight)
                    .abs() <
                .01,
          ),
          (wraps: true, text: wideLine(1), under: true),
        );
      });

      testWidgets(
        'when wide_rows.dart opens, '
        'then its line 1 stands across the code, from its left to its right, no character of its rows past it (A365).',
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openUntilDrawn(tester, widePath, wideLine(1).substring(0, 20));
          await letPageSettle(tester);

          final code = find.descendant(
            of: filesCode,
            matching: find.byType(ReviewCode),
          );
          final line = find.ancestor(
            of: lineNumberedAs(1),
            matching: find.byType(ReviewLineRow),
          );
          final across = rectInCode(tester, code, line);
          final rows = codeRowsIn(tester, code, line);
          final width = tester.renderObject<RenderBox>(code).size.width;
          expect(across.left, moreOrLessEquals(0));
          expect(across.right, moreOrLessEquals(width));
          expect(rows, hasLength(greaterThan(1)));
          expect([
            for (final row in rows) row.end,
          ], everyElement(lessThanOrEqualTo(across.right)));
        },
      );

      testWidgets(
        'when wide_rows.dart opens, its lines wrapping, '
        'then Wrap stands pressed, on the raised ground, its icon in ink, never in the accent (page 93, rule 24).',
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openUntilDrawn(tester, widePath, wideLine(1).substring(0, 20));
          await letPageSettle(tester);

          expect(
            toggleFaceOf(tester, wrapToggle),
            pressedFace(Palette.of(tester.element(wrapToggle))),
          );
        },
      );

      testWidgets('when wide_rows.dart opens, '
          'and the code is scrolled until its line 60 stands at its top, '
          'and the pointer goes to Wrap and clicks it, '
          'then line 60 stands where it stood, each line in one row.', (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);
        await openUntilDrawn(tester, widePath, wideLine(1).substring(0, 20));
        await letPageSettle(tester);
        final mouse = TestPointer(1, PointerDeviceKind.mouse);
        await scrollToTop(tester, mouse, line: 60);
        final before = topOf(lineNumbered(tester, 60));

        await clickWith(tester, mouse, at: tester.getCenter(wrapButton));

        expect(
          (
            at: (topOf(lineNumbered(tester, 60)) - before).abs() < .5,
            rows: rowsOfLine(tester, 60).length,
          ),
          (at: true, rows: 1),
        );
      });

      testWidgets(
        'when wide_rows.dart opens, '
        'and the code is scrolled until its line 60 stands at its top, '
        'and Alt+Z is pressed with the pointer at rest on line 61, which it clicked, '
        'then line 61 stands where it stood, each line in one row.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openUntilDrawn(tester, widePath, wideLine(1).substring(0, 20));
          await letPageSettle(tester);
          final mouse = TestPointer(1, PointerDeviceKind.mouse);
          await scrollToTop(tester, mouse, line: 60);
          await clickWith(
            tester,
            mouse,
            at: lineNumbered(tester, 61).localToGlobal(const Offset(200, 10)),
          );
          final before = topOf(lineNumbered(tester, 61));

          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await letPageSettle(tester);

          expect(
            (
              at: (topOf(lineNumbered(tester, 61)) - before).abs() < .5,
              rows: rowsOfLine(tester, 61).length,
            ),
            (at: true, rows: 1),
          );
        },
      );

      testWidgets('when wide_rows.dart opens, Wrap is clicked, '
          'and the code is scrolled 300 across, '
          'then its line 1 stands in one row, '
          'and its text stands 300 further left, its gutter where it stood.', (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);
        await openUntilDrawn(tester, widePath, wideLine(1).substring(0, 20));
        await letPageSettle(tester);
        await tester.tap(wrapButton);
        await letPageSettle(tester);
        final text = inFilesCode(
          find.byWidgetPredicate(
            (widget) =>
                widget is RichText && widget.text.toPlainText() == wideLine(1),
          ),
        );
        final textFrom = tester.getTopLeft(text).dx;
        final gutterFrom = lineNumbered(
          tester,
          1,
        ).localToGlobal(Offset.zero).dx;

        final trackpad = TestPointer(2, PointerDeviceKind.trackpad);
        await tester.sendEventToBinding(
          trackpad.hover(tester.getRect(filesCode).center),
        );
        await tester.sendEventToBinding(trackpad.scroll(const Offset(300, 0)));
        await letPageSettle(tester);

        expect(
          (
            rows: rowsOfLine(tester, 1).length,
            text: (tester.getTopLeft(text).dx - textFrom).round(),
            gutter:
                lineNumbered(tester, 1).localToGlobal(Offset.zero).dx -
                gutterFrom,
          ),
          (rows: 1, text: -300, gutter: 0.0),
        );
      });

      testWidgets(
        'when wide_rows.dart opens, its line 2 is clicked, and Alt+Z is pressed, '
        'then its line 1 stands in one row.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openUntilDrawn(tester, widePath, wideLine(1).substring(0, 20));
          await letPageSettle(tester);

          await tester.tapAt(
            lineNumbered(tester, 2).localToGlobal(const Offset(200, 10)),
          );
          await letPageSettle(tester);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await letPageSettle(tester);

          expect(rowsOfLine(tester, 1), [wideLine(1)]);
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, its gateway.dart's line 3 calling hcSocketPath above a line 4, "
    "and hcSocketPath defined on wide_rows.dart's line 5, its lines wider than the code,",
    () {
      const under = 'final under = socket;';
      late FakeBackend backend;

      setUp(
        () => backend = wideBackend(
          gateway: '${CodeFiles.gatewayText}$under\n',
          definitions: hcSocketPathInWideRows,
        ),
      );

      testWidgets(
        'when gateway.dart opens, hcSocketPath is clicked with Ctrl held, '
        'and the code is scrolled to its end, '
        "then the definition's line 5 stands in the rows its text wraps into, its line 6 under the last of them, "
        "and gateway.dart's line 4 under the definition's card.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);

          await openHcSocketPath(tester);
          // The code's own scroll, the one its peek stands in, which
          // scrolls its lines of its own (L382).
          final down = tester
              .widget<CustomScrollView>(
                find.ancestor(
                  of: inFilesCode(find.byType(ReviewPeek)),
                  matching: inFilesCode(find.byType(CustomScrollView)),
                ),
              )
              .controller!;
          down.jumpTo(codeFootIn(tester, filesCode));
          await letPageSettle(tester);

          final rows = rowsOfPeekLine(tester, 5);
          final card = tester.getRect(inFilesCode(find.byType(ReviewPeek)));
          expect(
            (
              wraps: rows.length > 1,
              text: rows.join(),
              line6:
                  (tester.getTopLeft(peekLineNumbered(6)).dy -
                          tester.getTopLeft(peekLineNumbered(5)).dy -
                          rows.length * codeLineHeight)
                      .abs() <
                  .01,
              inCard:
                  tester.getBottomLeft(peekLineNumbered(11)).dy <= card.bottom,
              line4: topOf(lineNumbered(tester, 4)) >= card.bottom,
            ),
            (
              wraps: true,
              text: wideLine(5),
              line6: true,
              inCard: true,
              line4: true,
            ),
          );
        },
      );

      testWidgets(
        'when gateway.dart opens, Wrap is clicked, hcSocketPath is clicked with Ctrl held, '
        "and the definition's line 5 is scrolled 300 across, "
        'then its line 5 stands in one row, '
        'and its text stands 300 further left, its number where it stood.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          await tester.tap(wrapButton);
          await letPageSettle(tester);
          await openHcSocketPath(tester);
          final textFrom = tester.getTopLeft(peekTextOf(5)).dx;
          final numberFrom = tester.getTopLeft(peekNumberOf(5)).dx;

          final trackpad = TestPointer(2, PointerDeviceKind.trackpad);
          await tester.sendEventToBinding(
            trackpad.hover(tester.getCenter(peekLineNumbered(5))),
          );
          await tester.sendEventToBinding(
            trackpad.scroll(const Offset(300, 0)),
          );
          await letPageSettle(tester);

          expect(
            (
              rows: rowsOfPeekLine(tester, 5).length,
              text: (tester.getTopLeft(peekTextOf(5)).dx - textFrom).round(),
              number: tester.getTopLeft(peekNumberOf(5)).dx - numberFrom,
            ),
            (rows: 1, text: -300, number: 0.0),
          );
        },
      );

      testWidgets(
        'when gateway.dart opens, Wrap is clicked, hcSocketPath is clicked with Ctrl held, '
        'and Alt+Z is pressed, '
        "then the definition's line 5 stands in the rows its text wraps into.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          await tester.tap(wrapButton);
          await letPageSettle(tester);
          await openHcSocketPath(tester);

          await pressAltZ(tester);

          final rows = rowsOfPeekLine(tester, 5);
          expect(
            (wraps: rows.length > 1, text: rows.join()),
            (wraps: true, text: wideLine(5)),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the phone, its wide_rows.dart among its files,",
    () {
      late FakeBackend backend;

      setUp(() => backend = wideBackend());

      testWidgets('when wide_rows.dart is tapped in the tree, '
          'then its line 1 stands past its spaces in the rows its text wraps into, '
          'and its line 2 starts under the last of them.', (tester) async {
        await showFilesOnPhone(tester, backend);

        await openInTree(tester, [
          'ruddr_server',
          'lib',
          'hc',
          'wide_rows.dart',
        ]);

        final rows = rowsOfLine(tester, 1, within: fileScreen);
        final one = lineNumbered(tester, 1, within: fileScreen);
        expect(
          (
            wraps: rows.length > 1,
            text: rows.join(),
            tall: one.size.height - rows.length * ReviewPhoneCode.lineHeight,
            under:
                (topOf(lineNumbered(tester, 2, within: fileScreen)) -
                        one.localToGlobal(Offset(0, one.size.height)).dy)
                    .abs() <
                .01,
          ),
          (wraps: true, text: wideLine(1).trimLeft(), tall: 0, under: true),
        );
      });

      testWidgets(
        'when wide_rows.dart is tapped in the tree, '
        'then its line 1 stands across the code, from its left to its right, no character of its rows past it (A365).',
        (tester) async {
          await showFilesOnPhone(tester, backend);

          await openInTree(tester, [
            'ruddr_server',
            'lib',
            'hc',
            'wide_rows.dart',
          ]);

          final code = find.descendant(
            of: fileScreen,
            matching: find.byType(ReviewPhoneCode),
          );
          final line = find.ancestor(
            of: lineNumberedAs(1, within: fileScreen),
            matching: find.byType(ReviewPhoneLine),
          );
          final across = rectInCode(tester, code, line);
          final rows = codeRowsIn(tester, code, line);
          final width = tester.renderObject<RenderBox>(code).size.width;
          expect(across.left, moreOrLessEquals(0));
          expect(across.right, moreOrLessEquals(width));
          expect(rows, hasLength(greaterThan(1)));
          expect([
            for (final row in rows) row.end,
          ], everyElement(lessThanOrEqualTo(across.right)));
        },
      );

      testWidgets('when wide_rows.dart is tapped in the tree, Wrap is tapped, '
          'and its code is dragged to the left, '
          'then its line 1 runs in one row wider than the screen, '
          'and its text stands further left, its gutter where it stood.', (
        tester,
      ) async {
        await showFilesOnPhone(tester, backend);
        await openInTree(tester, [
          'ruddr_server',
          'lib',
          'hc',
          'wide_rows.dart',
        ]);
        await tester.tap(find.descendant(of: fileScreen, matching: wrapButton));
        await letPageSettle(tester);
        final text = find.descendant(
          of: fileScreen,
          matching: find.text(wideLine(1).trimLeft()),
        );
        final line = find.ancestor(
          of: text,
          matching: find.byType(ReviewPhoneLine),
        );
        final textFrom = tester.getTopLeft(text).dx;
        final lineFrom = tester.getTopLeft(line).dx;

        // From the middle of the screen across the line, the text running
        // far past the screen's edge.
        await tester.dragFrom(
          Offset(tester.getCenter(fileScreen).dx, tester.getCenter(line).dy),
          const Offset(-200, 0),
        );
        await letPageSettle(tester);

        expect(
          (
            row: tester.getSize(text).width > tester.getSize(fileScreen).width,
            text: textFrom - tester.getTopLeft(text).dx > 150,
            gutter: tester.getTopLeft(line).dx - lineFrom,
          ),
          (row: true, text: true, gutter: 0.0),
        );
      });
    },
  );

  testWidgets(
    'Given kestrel\'s Files on the desktop, its arabic.md a paragraph of 80 Arabic phrases, '
    'when arabic.md opens in Markdown, its lines, '
    'then the paragraph stands in more rows than one, all of its words in them in order (A269).',
    (tester) async {
      const path = 'docs/arabic.md';
      final paragraph = List.filled(80, 'مرحبا بالعالم').join(' ');
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [...CodeFiles.files, CodeFiles.dart(path, paragraph)],
      );
      await showKestrelFiles(tester, backend);

      await openFileInFiles(tester, path);
      await tester.tap(inFilesCode(find.text('Markdown')));
      await letPageSettle(tester);

      final rows = rowsOfLine(tester, 1);
      expect(
        (wraps: rows.length > 1, text: rows.join()),
        (wraps: true, text: paragraph),
      );
    },
  );

  testWidgets(
    'Given kestrel\'s Files on the desktop, its gateway.dart calling hcSocketPath on a line wider than the code, '
    'when gateway.dart opens, Wrap is clicked, the code is scrolled until hcSocketPath stands under the gutter, '
    'and Ctrl is held with the pointer on the gutter there, '
    'then the gutter keeps the pointer\'s own arrow, not a link\'s hand.',
    (tester) async {
      final call = '$gatewayCall // ${'a wide file ' * 130}';
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [
          ...CodeFiles.files.where((file) => file.path != CodeFiles.gateway),
          CodeFiles.dart(CodeFiles.gateway, '// init\n\n$call'),
        ],
      );
      await showKestrelFiles(tester, backend);
      await openUntilDrawn(tester, CodeFiles.gateway, gatewayCall);
      await letPageSettle(tester);
      await tester.tap(wrapButton);
      await letPageSettle(tester);
      final name = wordIn(tester, filesLineText(call), 'hcSocketPath');
      final gutter = Offset(
        lineNumbered(tester, 3).localToGlobal(Offset.zero).dx + 20,
        name.dy,
      );
      // The code's own sideways scroll, not the path's over it (A272).
      final across = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.descendant(
                of: filesCode,
                matching: find.byType(CodeSideways),
              ),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Scrollable &&
                    widget.axisDirection == AxisDirection.right,
              ),
            ),
          )
          .position;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: gutter);
      across.jumpTo(name.dx - gutter.dx);
      await tester.pump();

      await mouse.moveTo(gutter);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      final cursor = mouseCursor;
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(cursor, isNot(SystemMouseCursors.click));
    },
  );

  group('Given a folder this device keeps whether code wraps in,', () {
    late Directory folder;
    late CodeWrapFile kept;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('code_wrap.');
      kept = CodeWrapFile(File('${folder.path}/code_wrap.json'));
    });

    tearDown(() {
      folder.deleteSync(recursive: true);
    });

    test('when nothing was kept yet, '
        'then the next window wraps the code.', () async {
      expect(await kept.read(), true);
    });

    test(
      'when Wrap is turned off, '
      "then the device keeps the code unwrapped for the next window.",
      () async {
        final container = ProviderContainer(
          overrides: [codeWrapFileProvider.overrideWithValue(kept)],
        );
        addTearDown(container.dispose);

        container.read(codeWrapsProvider.notifier).toggle();
        await container.read(codeWrapsProvider.notifier).kept();

        expect(await kept.read(), false);
      },
    );
  });
}
