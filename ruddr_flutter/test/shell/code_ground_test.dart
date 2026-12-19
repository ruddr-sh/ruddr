import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewCode;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/code_cursor.dart';
import '../support/files_fixtures.dart';
import '../support/nested_code.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart';
import '../support/work_fixtures.dart';
import 'files_cursor_test.dart' show showNestedFile;
import 'files_test.dart' show showKestrelFiles;
import 'review_cursor_test.dart' show showNested;

// The code's ground (A298; review.md, *The path, then the symbols* and
// *The outer scopes stay*): the path bar's symbols change once the code
// stops scrolling, while the kept scopes follow it; those stand on the
// code's own ground under a hairline; the code stands on its own ground in
// Files and in a review alike (review-r6/p1 A, which replaced
// code-ground/p1 A's gray), its path bar on the page's; and Files' bar
// names the path and the symbols alone.

/// The theme's colours, as [code] is drawn in.
Palette paletteIn(WidgetTester tester, Finder code) =>
    Palette.of(tester.element(code));

/// The ground [what] stands on: the colour of the nearest box over it that
/// paints one.
Color groundUnder(WidgetTester tester, Finder what) => tester
    .widgetList(
      find.ancestor(of: what, matching: find.byWidgetPredicate(_paints)),
    )
    .map(_colourOf)
    .first;

bool _paints(Widget widget) => _colourOfOrNull(widget) != null;
Color _colourOf(Widget widget) => _colourOfOrNull(widget)!;
Color? _colourOfOrNull(Widget widget) => switch (widget) {
  ColoredBox(:final color) => color,
  DecoratedBox(decoration: BoxDecoration(:final color?)) => color,
  Container(decoration: BoxDecoration(:final color?)) => color,
  _ => null,
};

/// The box the scopes kept over the code stand in.
BoxDecoration keptBox(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .descendant(
                    of: keptScopes,
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

/// Drags [code] up [by] with two fingers on a trackpad, and holds them
/// there, the scroll under way; the gesture, to let go of.
Future<TestGesture> holdDragged(
  WidgetTester tester,
  Finder code,
  double by,
) async {
  final at = tester.getCenter(code);
  final fingers = await tester.createGesture(kind: PointerDeviceKind.trackpad);
  await fingers.panZoomStart(at);
  await fingers.panZoomUpdate(at, pan: Offset(0, -by / 2));
  await tester.pump(const Duration(milliseconds: 16));
  await fingers.panZoomUpdate(at, pan: Offset(0, -by));
  await tester.pump(const Duration(milliseconds: 16));
  return fingers;
}

/// The path bar's segments as one line.
String barIn(WidgetTester tester) => pathBarIn(tester).join(' › ');

void main() {
  group("Given kestrel's Files with the nested picker open at its top,", () {
    testWidgets(
      "when a trackpad drags the code into note's body and holds it there, "
      'then the path bar still names Picker alone, and pick, keep and note already stand kept over the code.',
      (tester) async {
        await showNestedFile(tester, NestedCode.filesBackend());

        final fingers = await holdDragged(tester, filesCode, 300);
        addTearDown(fingers.panZoomEnd);

        expect(
          (bar: barIn(tester), kept: keptIn(tester).join('\n')),
          (
            bar: 'lib › src › nested › picker.dart › Picker',
            kept: [
              NestedCode.line(2),
              NestedCode.line(4),
              NestedCode.line(5),
            ].join('\n'),
          ),
        );
      },
    );

    testWidgets(
      "when a trackpad drags the code into note's body and lets go, the code coming to rest, "
      'then the path bar names Picker, pick, keep and note.',
      (tester) async {
        await showNestedFile(tester, NestedCode.filesBackend());

        final fingers = await holdDragged(tester, filesCode, 300);
        await fingers.panZoomEnd();
        await letPageSettle(tester);

        expect(
          barIn(tester),
          'lib › src › nested › picker.dart › Picker › pick › keep › note',
        );
      },
    );

    testWidgets(
      "when the code scrolls into note's body, "
      "then the kept scopes stand on the code's own ground, with a hairline in the line's colour under them and no shadow (review-r6/p1 A).",
      (tester) async {
        await showNestedFile(tester, NestedCode.filesBackend());

        await scrollNotches(tester, tester.getCenter(filesCode), 15);

        final palette = paletteIn(tester, filesCode);
        final kept = keptBox(tester);
        expect(
          (
            ground: kept.color,
            hairline: (kept.border as Border?)?.bottom.color,
            shadow: kept.boxShadow,
          ),
          (
            ground: palette.codeInks.ground,
            hairline: palette.line,
            shadow: null,
          ),
        );
      },
    );

    testWidgets('when the code shows at its top, '
        'then no scope is kept, and no hairline runs over the code.', (
      tester,
    ) async {
      await showNestedFile(tester, NestedCode.filesBackend());

      expect(
        find.descendant(of: keptScopes, matching: find.byType(DecoratedBox)),
        findsNothing,
      );
    });

    testWidgets(
      'when it shows, '
      "then its code stands on the code's own ground, and its path bar on the page's (review-r6/p1 A).",
      (tester) async {
        await showNestedFile(tester, NestedCode.filesBackend());

        final palette = paletteIn(tester, filesCode);
        expect(
          (
            code: groundUnder(
              tester,
              lineTextReading(NestedCode.line(1)).first,
            ),
            bar: groundUnder(tester, thePathBar),
          ),
          (code: palette.codeInks.ground, bar: palette.page),
        );
      },
    );

    testWidgets(
      'when it shows, '
      'then its path bar names its folders, its file and Picker, with no count of its lines and no language.',
      (tester) async {
        await showNestedFile(tester, NestedCode.filesBackend());

        expect(
          (
            bar: barIn(tester),
            count: find
                .descendant(
                  of: filesCode,
                  matching: find.textContaining(' lines'),
                )
                .evaluate()
                .length,
            language: find
                .descendant(
                  of: filesCode,
                  matching: find.textContaining('language server'),
                )
                .evaluate()
                .length,
          ),
          (
            bar: 'lib › src › nested › picker.dart › Picker',
            count: 0,
            language: 0,
          ),
        );
      },
    );
  });

  testWidgets("Given kestrel's Files with a binary image among its files, "
      'when it opens, '
      'then its path bar still says Binary after its name.', (tester) async {
    await showKestrelFiles(
      tester,
      CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [
          ...CodeFiles.files,
          const FilesFile(
            worktree: CodeFiles.kestrel,
            path: 'design/logo.png',
            full: '${CodeFiles.kestrel}/design/logo.png',
            size: 2048,
          ),
        ],
      ),
    );

    await openFileInFiles(tester, 'design/logo.png');

    expect(
      find.descendant(of: filesCode, matching: find.text('Binary')),
      findsOneWidget,
    );
  });

  group('Given the nested picker shown in the review, at its top,', () {
    testWidgets(
      "when a trackpad drags the code into note's body and holds it there, "
      'then the path bar still names Picker alone, and pick, keep and note already stand kept over the code.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());

        final fingers = await holdDragged(tester, reviewCode, 300);
        addTearDown(fingers.panZoomEnd);

        expect(
          (bar: barIn(tester), kept: keptIn(tester).join('\n')),
          (
            bar: 'lib › src › nested › picker.dart › Picker',
            kept: [
              NestedCode.line(2),
              NestedCode.line(4),
              NestedCode.line(5),
            ].join('\n'),
          ),
        );
      },
    );

    testWidgets(
      "when a trackpad drags the code into note's body and lets go, the code coming to rest, "
      'then the path bar names Picker, pick, keep and note.',
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());

        final fingers = await holdDragged(tester, reviewCode, 300);
        await fingers.panZoomEnd();
        await letPageSettle(tester);

        expect(
          barIn(tester),
          'lib › src › nested › picker.dart › Picker › pick › keep › note',
        );
      },
    );

    testWidgets(
      "when the code scrolls into note's body, "
      "then the kept scopes stand on the code's own ground, with a hairline in the line's colour under them and no shadow (review-r6/p1 A).",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());

        await scrollNotches(tester, tester.getCenter(reviewCode), 15);

        final palette = paletteIn(tester, reviewCode);
        final kept = keptBox(tester);
        expect(
          (
            ground: kept.color,
            hairline: (kept.border as Border?)?.bottom.color,
            shadow: kept.boxShadow,
          ),
          (
            ground: palette.codeInks.ground,
            hairline: palette.line,
            shadow: null,
          ),
        );
      },
    );

    testWidgets(
      'when it shows, '
      "then its code stands on the code's own ground, as Files' does, and its path bar on the page's (review-r6/p1 A).",
      (tester) async {
        await showNested(tester, NestedCode.reviewBackend());

        final palette = paletteIn(tester, reviewCode);
        expect(
          (
            code: groundUnder(
              tester,
              find
                  .descendant(
                    of: find.byType(ReviewCode),
                    matching: lineTextReading(NestedCode.line(1)),
                  )
                  .first,
            ),
            bar: groundUnder(tester, thePathBar),
          ),
          (code: palette.codeInks.ground, bar: palette.page),
        );
      },
    );
  });
}
