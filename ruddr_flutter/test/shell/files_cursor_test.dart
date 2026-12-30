import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSymbol;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewCode;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/code_cursor.dart';
import '../support/files_fixtures.dart';
import '../support/images.dart' show fakeClipboard;
import '../support/nested_code.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart' show colourOf;
import '../support/work_fixtures.dart';
import 'files_test.dart' show showKestrelFiles;

// Files' code at an editor's ease, as the review's (A152; review.md,
// *Round 4*): the path bar over it, with the symbols around the cursor; the
// scopes kept over its top; a cursor that reads; the places of its symbol
// boxed; and its brackets in their depths' colours.

/// kestrel's Files on [backend], the nested picker open.
Future<void> showNestedFile(WidgetTester tester, FakeBackend backend) async {
  await showKestrelFiles(tester, backend);
  await openFileInFiles(tester, NestedCode.path);
}

/// Code's inks in the theme the window draws in.
CodeInks inksOf(WidgetTester tester) =>
    Palette.of(tester.element(filesCode)).codeInks;

void main() {
  group("Given kestrel's Files with the nested picker open,", () {
    testWidgets(
      "when a click puts the cursor in note's body, "
      'then the path bar reads its folders, its file, then Picker, pick, keep and note.',
      (tester) async {
        await showNestedFile(tester, NestedCode.filesBackend());

        await clickWord(tester, filesCode, NestedCode.noteLine(6), 'noted');

        expect(pathBarIn(tester), [
          'lib',
          'src',
          'nested',
          'picker.dart',
          'Picker',
          'pick',
          'keep',
          'note',
        ]);
      },
    );

    testWidgets("when the file's segment picks keeper.dart, "
        "then the path bar reads keeper.dart's path.", (tester) async {
      await showNestedFile(tester, NestedCode.filesBackend());

      await tester.tap(pathSegment('picker.dart'));
      await letPageSettle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(MenuPanel),
          matching: find.text('keeper.dart'),
        ),
      );
      await letPageSettle(tester);

      expect(pathBarIn(tester), ['lib', 'src', 'nested', 'keeper.dart']);
    });

    testWidgets(
      "when the code scrolls into note's body, "
      'then pick, keep and note are kept over it, the class past the three left out.',
      (tester) async {
        await showNestedFile(tester, NestedCode.filesBackend());

        await scrollNotches(tester, tester.getCenter(filesCode), 15);

        expect(keptIn(tester), [
          NestedCode.line(2),
          NestedCode.line(4),
          NestedCode.line(5),
        ]);
      },
    );

    testWidgets("when a click puts the cursor on model, line 3's parameter, "
        'then its two places are boxed, its declaration on line 2 darker.', (
      tester,
    ) async {
      await showNestedFile(
        tester,
        NestedCode.filesBackend(
          places: {NestedCode.modelInFiles: NestedCode.modelPlaces},
        ),
      );
      final inks = inksOf(tester);

      await clickWord(tester, filesCode, NestedCode.line(3), 'model');

      expect(placesIn(tester, filesCode), [
        (place: '2:model', fill: painted(inks.placeWritten)),
        (place: '3:model', fill: painted(inks.place)),
      ]);
    });

    testWidgets('when its text is read, '
        "then its brackets take their depths' colours.", (tester) async {
      await showNestedFile(tester, NestedCode.filesBackend());
      final inks = inksOf(tester);

      expect(
        [
          colourOf(tester, filesLineText(NestedCode.line(1)), '{'),
          colourOf(tester, filesLineText(NestedCode.line(2)), '('),
          colourOf(tester, filesLineText(NestedCode.line(4)), '{'),
        ],
        [inks.bracketAt(0), inks.bracketAt(1), inks.bracketAt(2)],
      );
    });

    testWidgets(
      'when Shift and the down arrow select on from line 3\'s first word and Ctrl C copies it, '
      'then the clipboard holds the selection, a line break between its lines.',
      (tester) async {
        final clipboard = fakeClipboard(tester);
        await showNestedFile(tester, NestedCode.filesBackend());
        await clickWord(tester, filesCode, NestedCode.line(3), 'picked');
        await pressKeys(tester, [LogicalKeyboardKey.home]);

        await pressKeys(tester, [
          LogicalKeyboardKey.arrowDown,
        ], held: LogicalKeyboardKey.shiftLeft);
        await pressKeys(tester, [
          LogicalKeyboardKey.keyC,
        ], held: LogicalKeyboardKey.controlLeft);

        expect(clipboard.text, 'final picked = model;\n    ');
      },
    );
  });

  group(
    "Given kestrel's Files with an if open whose condition wraps onto a second line, its opening brace ending that line,",
    () {
      testWidgets(
        'when a click puts the cursor in its body, '
        "then its guide stands at its closing brace's column, and the line under its opening brace's row runs from there into that brace's box (A355).",
        (tester) async {
          await showKestrelFiles(
            tester,
            GuideCode.filesBackend(GuideCode.wrapped),
          );
          await openFileInFiles(tester, GuideCode.path);
          final colour = painted(inksOf(tester).bracketAt(1));

          await clickWord(tester, filesCode, '    work();', 'work');

          final guide = guidePaintedOn(
            tester,
            filesCode,
            '    work();',
            colour,
          ).down!;
          final under = guidePaintedOn(
            tester,
            filesCode,
            '      second) {',
            colour,
          ).across!;
          final closing = characterIn(tester, filesCode, '  }', 2);
          final opening = characterIn(tester, filesCode, '      second) {', 14);
          expect(
            [guide.left, under.left, under.overlaps(opening)],
            [
              moreOrLessEquals(closing.left),
              moreOrLessEquals(closing.left),
              isTrue,
            ],
          );
        },
      );

      testWidgets(
        'when a click puts the cursor in its body, '
        "then its guide runs on from the row above down into its closing brace's box (A355).",
        (tester) async {
          await showKestrelFiles(
            tester,
            GuideCode.filesBackend(GuideCode.wrapped),
          );
          await openFileInFiles(tester, GuideCode.path);
          final colour = painted(inksOf(tester).bracketAt(1));

          await clickWord(tester, filesCode, '    work();', 'work');

          final body = guidePaintedOn(
            tester,
            filesCode,
            '    work();',
            colour,
          ).down!;
          final closing = guidePaintedOn(
            tester,
            filesCode,
            '  }',
            colour,
          ).down!;
          final brace = characterIn(tester, filesCode, '  }', 2);
          expect(
            [closing.left, closing.top, closing.overlaps(brace)],
            [
              moreOrLessEquals(body.left),
              moreOrLessEquals(body.bottom),
              isTrue,
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's Files with a call open whose arguments run over lines, its closing parenthesis after the last, "
    'when a click puts the cursor on its first argument, '
    "then the parenthesis's row draws a line along its foot from the guide into its box, the guide running down the row to it (A355).",
    (tester) async {
      await showKestrelFiles(tester, GuideCode.filesBackend(GuideCode.call));
      await openFileInFiles(tester, GuideCode.path);
      final colour = painted(inksOf(tester).bracketAt(1));

      await clickWord(tester, filesCode, '    a,', 'a');

      final above = guidePaintedOn(tester, filesCode, '    a,', colour).down!;
      final closing = guidePaintedOn(tester, filesCode, '    b);', colour);
      final parenthesis = characterIn(tester, filesCode, '    b);', 5);
      expect(
        [
          closing.across!.left,
          closing.across!.bottom,
          closing.across!.overlaps(parenthesis),
          closing.down!.top,
          closing.down!.bottom,
        ],
        [
          moreOrLessEquals(above.left),
          moreOrLessEquals(parenthesis.bottom),
          isTrue,
          moreOrLessEquals(above.bottom),
          moreOrLessEquals(closing.across!.bottom),
        ],
      );
    },
  );

  testWidgets(
    "Given kestrel's Files with a Markdown file open, Markdown chosen in its switch, its paragraph on line 3 wrapping into three rows, the cursor clicked on its word decision, "
    'when ↓ is pressed, '
    "then the caret stands on the paragraph's second row, in the column it was clicked in (L390).",
    (tester) async {
      const path = 'docs/notes.md';
      final paragraph =
          "A decision opens from its chat's card, "
          "${List.filled(5, 'and its row in Needs you reads it too,').join(' ')} "
          'at last.';
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [
          ...CodeFiles.files,
          CodeFiles.inLanguage(
            'markdown',
            path,
            '# Decisions\n\n$paragraph\n\nThe end.\n',
          ),
        ],
      );
      await showKestrelFiles(tester, backend);
      await openFileInFiles(tester, path);
      await chooseMode(tester, 'Markdown');
      // Its lines alone: the page, which stands under them, reads the same.
      final lines = inFilesCode(find.byType(ReviewCode));
      await clickWord(tester, lines, paragraph, 'decision');
      final clicked = caretBoxIn(tester, lines);

      await pressKeys(tester, [LogicalKeyboardKey.arrowDown]);

      final caret = caretBoxIn(tester, lines);
      expect(caretIn(tester, lines)!.line, paragraph);
      expect(
        caret.top,
        moreOrLessEquals(rowTopsOf(tester, lines, paragraph)[1]),
      );
      expect((caret.left - clicked.left).abs(), lessThan(clicked.width));
    },
  );

  testWidgets(
    "Given kestrel's Files with a Rust file open, of no grammar, its function declared by its language's server, "
    'when the code scrolls into its body, '
    'then its declaration is kept over it.',
    (tester) async {
      const path = 'src/work.rs';
      const declaration = 'fn work() {';
      final text =
          '$declaration\n${List.filled(60, '    work();\n').join()}}\n';
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [...CodeFiles.files, CodeFiles.inLanguage('rust', path, text)],
        symbols: const {
          (CodeFiles.kestrel, path): [
            CodeSymbol(
              name: 'work',
              kind: 12,
              line: 1,
              endLine: 62,
              end: 1,
              nameLine: 1,
              nameStart: 3,
              nameLength: 4,
            ),
          ],
        },
      );
      await showKestrelFiles(tester, backend);
      await openFileInFiles(tester, path);

      await scrollNotches(tester, tester.getCenter(filesCode), 15);

      expect(keptIn(tester), [declaration]);
    },
  );

  testWidgets(
    "Given kestrel's Files with a Rust file open, of no grammar, its language's server still reading it, "
    "when the cursor stands on its function's name and the server's tokens come, "
    'then the name and its use are boxed, its declaration darker.',
    (tester) async {
      const path = 'src/work.rs';
      const declaration = 'fn work() {';
      final reading = Completer<void>();
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [
          ...CodeFiles.files,
          CodeFiles.inLanguage('rust', path, '$declaration\n    work();\n}\n'),
        ],
        tokens: const {
          (CodeFiles.kestrel, path): {
            1: [CodeToken(3, 4, CodeKind.method)],
            2: [CodeToken(4, 4, CodeKind.method)],
          },
        },
        places: const {
          (worktree: CodeFiles.kestrel, path: path, line: 1, start: 3): [
            (line: 1, start: 3, length: 4, write: true),
            (line: 2, start: 4, length: 4, write: false),
          ],
        },
      )..filesTokensHeld[(CodeFiles.kestrel, path)] = reading.future;
      await showKestrelFiles(tester, backend);
      await openFileInFiles(tester, path);
      final inks = inksOf(tester);

      await clickWord(tester, filesCode, declaration, 'work');
      reading.complete();
      await letPageSettle(tester);

      expect(placesIn(tester, filesCode), [
        (place: '1:work', fill: painted(inks.placeWritten)),
        (place: '2:work', fill: painted(inks.place)),
      ]);
    },
  );
}
