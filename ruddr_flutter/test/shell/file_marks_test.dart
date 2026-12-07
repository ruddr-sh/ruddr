import 'dart:ui' show Brightness, Color;

import 'package:flutter/widgets.dart' show CustomPaint;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/code_path.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart';
import 'package:ruddr_flutter/src/shell/review_go_to.dart' show GoToRow;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/code_cursor.dart' show thePathBar;
import '../support/files_fixtures.dart';
import '../support/go_to.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show showHerdrFiles;
import 'review_go_to_test.dart' show openInCode;

// Each file's language's mark (A243; review.md, *Code*; round 4's `.lg`):
// Dart's diamond and YAML's square, by the grammar the file's colours come
// from, before its name in Code's tree, the path bar's file and Go to's
// rows; none for any other file, its room kept, so that names line up.

/// The mark in [finder]: its kind and its colour; none when it draws none.
({FileMarkKind kind, Color colour})? markIn(
  WidgetTester tester,
  Finder finder,
) {
  final paints = find.descendant(
    of: find.descendant(of: finder, matching: find.byType(FileMark)),
    matching: find.byType(CustomPaint),
  );
  for (final paint in tester.widgetList<CustomPaint>(paints)) {
    if (paint.painter case final FileMarkPainter mark) {
      return (kind: mark.kind, colour: mark.colour);
    }
  }
  return null;
}

/// Files' tree's row named [name].
Finder treeRow(String name) => find.widgetWithText(FilesRow, name);

/// herdr's Files, its worktree holding [files] at its root alone.
FakeBackend rootFiles(List<String> files) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [for (final path in files) CodeFiles.dart(path, 'x\n')],
);

void main() {
  group(
    "Given herdr's Files on the desktop, its worktree holding main.dart, protocol.spy.yaml, pubspec.yaml and README.md at its root,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = rootFiles([
          'main.dart',
          'protocol.spy.yaml',
          'pubspec.yaml',
          'README.md',
        ]),
      );

      testWidgets(
        'when it shows, '
        "then its tree leads main.dart with Dart's mark, protocol.spy.yaml and pubspec.yaml with YAML's, and README.md with none.",
        (tester) async {
          await showHerdrFiles(tester, backend);

          expect(
            [
              for (final name in [
                'main.dart',
                'protocol.spy.yaml',
                'pubspec.yaml',
                'README.md',
              ])
                markIn(tester, treeRow(name))?.kind,
            ],
            [FileMarkKind.dart, FileMarkKind.yaml, FileMarkKind.yaml, null],
          );
        },
      );

      testWidgets('when it shows, '
          "then its four files' names line up, README.md's mark's room kept.", (
        tester,
      ) async {
        await showHerdrFiles(tester, backend);

        expect({
          for (final name in [
            'main.dart',
            'protocol.spy.yaml',
            'pubspec.yaml',
            'README.md',
          ])
            tester
                .getTopLeft(
                  find.descendant(of: treeRow(name), matching: find.text(name)),
                )
                .dx,
        }, hasLength(1));
      });

      testWidgets('when it shows, '
          "then its marks take the light theme's colours.", (tester) async {
        await showHerdrFiles(tester, backend);

        expect(
          (
            dart: markIn(tester, treeRow('main.dart'))?.colour,
            yaml: markIn(tester, treeRow('pubspec.yaml'))?.colour,
          ),
          (dart: CodeInks.light.dartMark, yaml: CodeInks.light.yamlMark),
        );
      });

      testWidgets('when main.dart is opened, '
          "then the path bar leads its file with Dart's mark.", (tester) async {
        await showHerdrFiles(tester, backend);

        await openFileInFiles(tester, 'main.dart');

        expect(markIn(tester, thePathBar)?.kind, FileMarkKind.dart);
      });

      testWidgets('when protocol.spy.yaml is opened, '
          "then the path bar leads its file with YAML's mark.", (tester) async {
        await showHerdrFiles(tester, backend);

        await openFileInFiles(tester, 'protocol.spy.yaml');

        expect(markIn(tester, thePathBar)?.kind, FileMarkKind.yaml);
      });

      testWidgets('when README.md is opened, '
          'then the path bar leads its file with no mark.', (tester) async {
        await showHerdrFiles(tester, backend);

        await openFileInFiles(tester, 'README.md');

        expect(markIn(tester, thePathBar), isNull);
      });
    },
  );

  testWidgets(
    "Given herdr's Files on the desktop, its worktree's lib holding main.dart, protocol.spy.yaml and README.md, main.dart open, "
    "when main.dart's segment is clicked in the path bar, "
    "then its menu of lib's files leads main.dart with Dart's mark, protocol.spy.yaml with YAML's, and README.md with an empty mark's room.",
    (tester) async {
      await showHerdrFiles(
        tester,
        rootFiles(['lib/main.dart', 'lib/protocol.spy.yaml', 'lib/README.md']),
      );
      await openFileInFiles(tester, 'lib/main.dart');

      await tester.tap(
        find.descendant(of: thePathBar, matching: find.text('main.dart')),
      );
      await letPageSettle(tester);

      String markOf(String name) {
        final item = find.widgetWithText(MenuItem, name);
        return markIn(tester, item)?.kind.name ??
            (find
                    .descendant(of: item, matching: find.byType(FileMark))
                    .evaluate()
                    .isEmpty
                ? 'no room'
                : 'room');
      }

      expect(
        [
          for (final name in ['main.dart', 'protocol.spy.yaml', 'README.md'])
            markOf(name),
        ],
        ['dart', 'yaml', 'room'],
      );
    },
  );

  testWidgets(
    "Given herdr's Files on the desktop in the dark theme, its worktree holding main.dart and pubspec.yaml at its root, "
    'when it shows, '
    "then its marks take the dark theme's colours.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await showHerdrFiles(tester, rootFiles(['main.dart', 'pubspec.yaml']));

      expect(
        (
          dart: markIn(tester, treeRow('main.dart'))?.colour,
          yaml: markIn(tester, treeRow('pubspec.yaml'))?.colour,
        ),
        (dart: CodeInks.dark.dartMark, yaml: CodeInks.dark.yamlMark),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, the picker's line 12 clicked, "
    'when Ctrl K is pressed and pick typed, '
    "then Go to leads the picker and its test under Files with Dart's mark.",
    (tester) async {
      await openInCode(tester, ReviewPage.backend());

      await pressCtrlK(tester);
      await typeInGoTo(tester, 'pick');

      expect(
        [
          for (final name in ['picker.dart', 'picker_test.dart'])
            markIn(
              tester,
              inGoTo(
                find.byWidgetPredicate(
                  (widget) => widget is GoToRow && widget.entry.name == name,
                ),
              ),
            )?.kind,
        ],
        [FileMarkKind.dart, FileMarkKind.dart],
      );
    },
  );
}
