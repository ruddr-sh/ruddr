import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show
        LinePaint,
        RenderCodeLine,
        ReviewCode,
        ReviewPhoneCode,
        ReviewPhoneLine,
        codeLineHeight;

import '../support/files_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart' show wordIn;
import '../support/side_lines.dart' show mouseCursor;
import '../phone/files_test.dart' show fileScreen, showFilesOnPhone;
import '../support/work_fixtures.dart';
import 'files_editor_test.dart' show gatewayCall, openUntilDrawn;
import 'files_test.dart' show showHerdrFiles;

// The code's long lines wrap as an editor's word wrap does, or stand in one
// row each, the code scrolling sideways (review-speed/p4 n3; A134): Wrap in
// the code's head, or Alt+Z from the code, for every code view of the
// device, which keeps it, on until you turn it off.

/// A row of [columns] of a type whose columns are 7.5 wide, as the code's
/// is, wrapped.
CodeWrap wrappedAt(int columns) =>
    CodeWrap(wraps: true, width: columns * 7.5, advance: 7.5);

/// herdr's wide_rows.dart, made up: 120 lines, each a list of 40 words,
/// longer than the code is wide, and its line [n].
const widePath = 'ruddr_server/lib/src/hc/wide_rows.dart';
String wideLine(int n) =>
    '  final row$n = [${[for (var k = 1; k <= 40; k++) "'w${n}_$k'"].join(', ')}];';
final wideText = [for (var n = 1; n <= 120; n++) wideLine(n)].join('\n');

/// herdr's Files, wide_rows.dart among its files.
FakeBackend wideBackend() => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [
    ...CodeFiles.files,
    FilesFile(
      worktree: CodeFiles.herdr,
      path: widePath,
      full: '${CodeFiles.herdr}/$widePath',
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
/// file screen ([within]).
List<String> rowsOfLine(WidgetTester tester, int n, {Finder? within}) => [
  for (final text in tester.widgetList<RichText>(
    find.descendant(
      of: lineNumberedAs(n, within: within),
      matching: find.byType(RichText),
    ),
  ))
    text.text.toPlainText(),
];

/// Wrap, in Files' head.
Finder get wrapButton => find.bySemanticsLabel(CodeWrapButton.label);

void main() {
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
    "Given herdr's Files on the desktop, its wide_rows.dart among its files,",
    () {
      late FakeBackend backend;

      setUp(() => backend = wideBackend());

      testWidgets('when wide_rows.dart opens, '
          'then its line 1 stands in the rows its text wraps into, '
          'and its line 2 starts under the last of them.', (tester) async {
        await showHerdrFiles(tester, backend);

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

      testWidgets('when wide_rows.dart opens, '
          'and the code is scrolled until its line 60 stands at its top, '
          'and Wrap is clicked, '
          'then line 60 stands where it stood, each line in one row.', (
        tester,
      ) async {
        await showHerdrFiles(tester, backend);
        await openUntilDrawn(tester, widePath, wideLine(1).substring(0, 20));
        await letPageSettle(tester);
        final view = tester.getRect(
          find.descendant(
            of: find.byType(ReviewCode),
            matching: find.byType(CustomScrollView),
          ),
        );
        final mouse = TestPointer(1, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(mouse.hover(view.center));
        Future<void> wheel(double by) async {
          await tester.sendEventToBinding(mouse.scroll(Offset(0, by)));
          await letPageSettle(tester);
        }

        // A screen at a time toward line 60, then by what's left until
        // it stands at the top.
        for (var step = 0; step < 12; step++) {
          final shown = tester
              .renderObjectList<RenderCodeLine>(
                inFilesCode(find.byType(LinePaint)),
              )
              .toList();
          final line60 = shown
              .where((line) => line.numberShown == '60')
              .firstOrNull;
          if (line60 == null) {
            final first = int.parse(shown.first.numberShown);
            await wheel(first < 60 ? view.height : -view.height);
            continue;
          }
          final by = topOf(line60) - view.top;
          if (by.abs() < .5) break;
          await wheel(by);
        }
        final before = topOf(lineNumbered(tester, 60));

        await tester.tap(wrapButton);
        await letPageSettle(tester);

        expect(
          (
            at: (topOf(lineNumbered(tester, 60)) - before).abs() < .5,
            rows: rowsOfLine(tester, 60).length,
          ),
          (at: true, rows: 1),
        );
      });

      testWidgets('when wide_rows.dart opens, Wrap is clicked, '
          'and the code is scrolled 300 across, '
          'then its line 1 stands in one row, '
          'and its text stands 300 further left, its gutter where it stood.', (
        tester,
      ) async {
        await showHerdrFiles(tester, backend);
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
          await showHerdrFiles(tester, backend);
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
    "Given herdr's Files on the phone, its wide_rows.dart among its files,",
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
    'Given herdr\'s Files on the desktop, its arabic.md a paragraph of 80 Arabic phrases, '
    'when arabic.md opens, '
    'then the paragraph stands in more rows than one, all of its words in them in order.',
    (tester) async {
      const path = 'docs/arabic.md';
      final paragraph = List.filled(80, 'مرحبا بالعالم').join(' ');
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [...CodeFiles.files, CodeFiles.dart(path, paragraph)],
      );
      await showHerdrFiles(tester, backend);

      await openUntilDrawn(tester, path, paragraph.substring(0, 20));
      await letPageSettle(tester);

      final rows = rowsOfLine(tester, 1);
      expect(
        (wraps: rows.length > 1, text: rows.join()),
        (wraps: true, text: paragraph),
      );
    },
  );

  testWidgets(
    'Given herdr\'s Files on the desktop, its gateway.dart calling hcSocketPath on a line wider than the code, '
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
      await showHerdrFiles(tester, backend);
      await openUntilDrawn(tester, CodeFiles.gateway, gatewayCall);
      await letPageSettle(tester);
      await tester.tap(wrapButton);
      await letPageSettle(tester);
      final name = wordIn(tester, filesLineText(call), 'hcSocketPath');
      final gutter = Offset(
        lineNumbered(tester, 3).localToGlobal(Offset.zero).dx + 20,
        name.dy,
      );
      final across = tester
          .state<ScrollableState>(
            find.descendant(
              of: filesCode,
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
