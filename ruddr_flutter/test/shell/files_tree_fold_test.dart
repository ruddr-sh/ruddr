import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart' show FilesFile;
import 'package:ruddr_flutter/src/shell/code_path.dart' show CodePathBar;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesRow;
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/list_beside.dart' show ListToggle;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;

import '../support/app.dart' show FakeFrame, halfScreenWindow;
import '../support/code_cursor.dart' show pathSegment;
import '../support/files_fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show inPanel, openCodeDoor, showDoorsFiles;
import 'files_test.dart' show ctrlClickLine, showKestrelFiles;

// A file open beside a chat has the panel, Files' tree folded into the
// button at the left of its path, as a review's list is (L623; review.md,
// *Its head*): the button shows the tree in the code's place, under the
// path, and puts it away, as a pick or Escape does, both kept as they
// stood; and where the room holds both, by the review's own measure, both
// stand.

/// A window wide enough for a panel dragged wide to hold both.
const wideWindow = Size(1920, 1080);

/// The way to hc's files in the tree, and to socket_path.dart.
const hcFolders = ['ruddr_server', 'lib', 'hc'];
const toSocketPath = [...hcFolders, 'socket_path.dart'];

/// A line of socket_path.dart's and one of gateway.dart's.
const socketLine = "  final socket = environment['HC_SOCKET'];";
const gatewayLine = 'final socket = hcSocketPath(environment);';

/// A file longer than the panel, and its line [number].
const longPath = 'ruddr_server/lib/src/hc/steps.dart';
String stepLine(int number) => 'final step$number = $number;';
FilesFile get longFile => CodeFiles.dart(
  longPath,
  [for (var at = 1; at <= 300; at++) '${stepLine(at)}\n'].join(),
);

/// The most the panel's line at its left takes, at the app's zoom.
const edge = 2 * SidePanelView.edgeWidth;

/// The row of Files' column that names [label], in the tree or as Find
/// found it.
Finder rowNamed(String label) => find.byWidgetPredicate(
  (widget) => widget is FilesRow && widget.label == label,
);

/// The tree's button, at the left of the file's path.
Finder get treeButton => find.byType(ListToggle);

/// Clicks the tree's button, and waits out what that moves.
Future<void> clickTreeButton(WidgetTester tester) async {
  await tester.tap(treeButton);
  await letPageSettle(tester);
}

/// How far under Find, in the panel, the row [row] finds stands.
double underFind(WidgetTester tester, Finder row) =>
    tester.getRect(row).top -
    tester.getRect(inPanel(find.byType(FindField))).bottom;

/// Whether Files' tree and the code's line reading [line] are in sight.
({bool tree, bool code}) inSight(WidgetTester tester, String line) => (
  tree: filesTree.evaluate().isNotEmpty,
  code: filesLineText(line).evaluate().isNotEmpty,
);

/// Opens Design pages' Code door on its Files beside the chat, in a
/// [size] window, and clicks each of [rows] of its tree.
Future<void> openDoorsFiles(
  WidgetTester tester,
  FakeBackend backend, {
  List<String> rows = const [],
  Size? size,
}) async {
  await startOnKestrel(tester, backend, frame: FakeFrame());
  if (size != null) {
    tester.view.physicalSize = size;
    await letPageSettle(tester);
  }
  await openCodeDoor(tester, CodeWork.designPages.id);
  await showDoorsFiles(tester);
  await openInTree(tester, rows);
}

/// Drags the line between the chat and the panel [by] across, and waits out
/// what that moves.
Future<void> dragPanel(WidgetTester tester, double by) async {
  await dragMouse(tester, panelLineOf(tester), by);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Design pages' Code door on its Files beside the chat, no file open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: [...CodeFiles.files, longFile],
        ),
      );

      testWidgets('when it opens, '
          'then the tree has the panel, side to side.', (tester) async {
        await openDoorsFiles(tester, backend);

        final panel = tester.getRect(find.byType(SidePanelView));
        final tree = tester.getRect(filesTree);
        expect(
          (
            from: tree.left - panel.left < edge,
            to: panel.right - tree.right < edge,
          ),
          (from: true, to: true),
        );
      });

      testWidgets('when socket_path.dart is clicked in the tree, '
          'then its code shows and the tree folds.', (tester) async {
        await openDoorsFiles(tester, backend, rows: hcFolders);

        await openInTree(tester, ['socket_path.dart']);

        expect(inSight(tester, socketLine), (tree: false, code: true));
      });

      testWidgets('when socket_path.dart is clicked in the tree, '
          'then its code has the panel, side to side.', (tester) async {
        await openDoorsFiles(tester, backend, rows: hcFolders);

        await openInTree(tester, ['socket_path.dart']);

        final panel = tester.getRect(find.byType(SidePanelView));
        final code = tester.getRect(filesCode);
        expect(
          (
            from: code.left - panel.left < edge,
            to: panel.right - code.right < edge,
          ),
          (from: true, to: true),
        );
      });

      testWidgets('when socket_path.dart is clicked in the tree, '
          'then midway the tree is fading out over its code.', (tester) async {
        await openDoorsFiles(tester, backend, rows: hcFolders);

        await tester.tap(rowNamed('socket_path.dart'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(opacityOf(tester, filesTree), inExclusiveRange(0, 1));
      });

      testWidgets(
        'when gateway is looked for in Find and gateway.dart clicked in what it found, '
        'then its code shows and the tree folds.',
        (tester) async {
          await openDoorsFiles(tester, backend);

          await findInFiles(tester, 'gateway');
          await tester.tap(rowNamed('gateway.dart').first);
          await letPageSettle(tester);

          expect(inSight(tester, gatewayLine), (tree: false, code: true));
        },
      );

      testWidgets(
        'when step240 is looked for in Find and its line clicked in what it found, '
        'then the tree folds and line 240 stands inside the code.',
        (tester) async {
          await openDoorsFiles(tester, backend);

          await findInFiles(tester, 'step240');
          await tester.tap(rowNamed(stepLine(240)));
          await letPageSettle(tester);

          final code = tester.getRect(filesCode);
          final line = tester.getRect(filesLineText(stepLine(240)));
          expect(
            (
              tree: filesTree.evaluate().isNotEmpty,
              inside: line.top > code.top && line.bottom < code.bottom,
            ),
            (tree: false, inside: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given socket_path.dart open in Design pages' Code door beside the chat, its tree folded, and reduced motion, "
    "when the tree's button is clicked, "
    "then the next frame has the tree in the code's place, and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      await openDoorsFiles(
        tester,
        CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
        rows: toSocketPath,
      );

      await tester.tap(treeButton);
      await tester.pump();
      await tester.pump();

      expect(
        (sight: inSight(tester, socketLine), moving: moving(tester)),
        (sight: (tree: true, code: false), moving: false),
      );
    },
  );

  group(
    "Given socket_path.dart open in Design pages' Code door beside the chat, its tree folded,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      testWidgets(
        'when it shows, '
        "then the tree's button stands level with the file's path, before it.",
        (tester) async {
          await openDoorsFiles(tester, backend, rows: toSocketPath);

          final button = tester.getRect(treeButton);
          final path = tester.getRect(find.byType(CodePathBar));
          expect(
            (
              before: button.right <= path.left,
              level: (button.center.dy - path.center.dy).abs() < 1,
            ),
            (before: true, level: true),
          );
        },
      );

      testWidgets("when the tree's button is clicked, "
          "then the tree takes the code's place.", (tester) async {
        await openDoorsFiles(tester, backend, rows: toSocketPath);

        await clickTreeButton(tester);

        expect(inSight(tester, socketLine), (tree: true, code: false));
      });

      testWidgets("when the tree's button is clicked, "
          "then the file's path and the button stay, over the tree.", (
        tester,
      ) async {
        await openDoorsFiles(tester, backend, rows: toSocketPath);

        await clickTreeButton(tester);

        final tree = tester.getRect(filesTree);
        expect(
          (
            path: tester.getRect(find.byType(CodePathBar)).bottom <= tree.top,
            button: tester.getRect(treeButton).bottom <= tree.top,
          ),
          (path: true, button: true),
        );
      });

      testWidgets("when the tree's button is clicked, "
          'then midway the tree is fading in over the code.', (tester) async {
        await openDoorsFiles(tester, backend, rows: toSocketPath);

        await tester.tap(treeButton);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          (
            tree: opacityOf(tester, filesTree) > 0,
            whole: opacityOf(tester, filesTree) == 1,
            code: inSight(tester, socketLine).code,
          ),
          (tree: true, whole: false, code: true),
        );
      });

      testWidgets("when the tree's button is clicked twice, "
          'then the code is back and the tree folded.', (tester) async {
        await openDoorsFiles(tester, backend, rows: toSocketPath);

        await clickTreeButton(tester);
        await clickTreeButton(tester);

        expect(inSight(tester, socketLine), (tree: false, code: true));
      });

      testWidgets("when the tree's button is clicked and Escape pressed, "
          'then the code is back, the panel still open.', (tester) async {
        await openDoorsFiles(tester, backend, rows: toSocketPath);
        await clickTreeButton(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(inSight(tester, socketLine), (tree: false, code: true));
      });

      testWidgets(
        "when the tree's button is clicked and gateway.dart picked in the tree, "
        "then gateway.dart's code shows and the tree folds.",
        (tester) async {
          await openDoorsFiles(tester, backend, rows: toSocketPath);
          await clickTreeButton(tester);

          await openInTree(tester, ['gateway.dart']);

          expect(inSight(tester, gatewayLine), (tree: false, code: true));
        },
      );

      testWidgets(
        "when the tree's button is clicked and socket_path.dart itself picked in the tree, "
        'then its code is back and the tree folds.',
        (tester) async {
          await openDoorsFiles(tester, backend, rows: toSocketPath);
          await clickTreeButton(tester);

          await openInTree(tester, ['socket_path.dart']);

          expect(inSight(tester, socketLine), (tree: false, code: true));
        },
      );
    },
  );

  group(
    "Given a file of 300 lines open in Design pages' Code door beside the chat, its code scrolled 2,000 px down,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: [...CodeFiles.files, longFile],
        ),
      );

      Future<void> openScrolled(WidgetTester tester) async {
        await openDoorsFiles(
          tester,
          backend,
          rows: [...hcFolders, 'steps.dart'],
        );
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: tester.getCenter(filesCode),
            scrollDelta: const Offset(0, 2000),
          ),
        );
        await settle(tester);
      }

      /// The first line of the code in sight, and how far down it stands.
      (String, double) firstLine(WidgetTester tester) {
        final from = tester.getRect(treeButton).bottom;
        for (var at = 1; at <= 300; at++) {
          final line = filesLineText(stepLine(at));
          if (line.evaluate().isEmpty) continue;
          final top = tester.getRect(line).top;
          if (top > from) return (stepLine(at), top);
        }
        throw StateError('no line of steps.dart shows');
      }

      testWidgets("when the tree's button is clicked twice, "
          'then the code stands where it was scrolled to.', (tester) async {
        await openScrolled(tester);
        final was = firstLine(tester);
        expect(was.$1, isNot(stepLine(1)));

        await clickTreeButton(tester);
        await clickTreeButton(tester);

        expect(firstLine(tester), was);
      });
    },
  );

  group(
    "Given step looked for in Find in Design pages' Code door, its lines found, scrolled down, and one opened,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: [
            ...CodeFiles.files,
            longFile,
            // More names than Find's column shows at once.
            for (var at = 0; at < 10; at++)
              CodeFiles.dart('ruddr_server/hooks/step_$at.dart', '// $at\n'),
          ],
        ),
      );

      testWidgets("when the tree's button is clicked, "
          'then what Find found stands where it was scrolled to.', (
        tester,
      ) async {
        await openDoorsFiles(tester, backend);
        await findInFiles(tester, 'step');
        final hit = rowNamed(stepLine(10));
        await tester.ensureVisible(hit);
        await letPageSettle(tester);
        final was = underFind(tester, hit);
        await tester.tap(hit);
        await letPageSettle(tester);

        await clickTreeButton(tester);

        expect(underFind(tester, hit), was);
      });
    },
  );

  group(
    "Given a note being written on socket_path.dart in Design pages' Code door, It throws on a Mac typed in its box,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      Future<void> writeNote(WidgetTester tester) async {
        await openDoorsFiles(
          tester,
          backend,
          rows: toSocketPath,
          size: wideWindow,
        );
        await ctrlClickLine(tester, '    throw StateError(');
        await tester.enterText(newNoteBox, 'It throws on a Mac');
        await letPageSettle(tester);
      }

      testWidgets("when the tree's button is clicked, "
          "then the tree has the code's place alone, the note's margin away.", (
        tester,
      ) async {
        await writeNote(tester);

        await clickTreeButton(tester);

        expect(
          (
            tree: filesTree.evaluate().isNotEmpty,
            note: newNoteCard.evaluate().isNotEmpty,
          ),
          (tree: true, note: false),
        );
      });

      testWidgets("when the tree's button is clicked twice, "
          'then the note is back with its words.', (tester) async {
        await writeNote(tester);

        await clickTreeButton(tester);
        await clickTreeButton(tester);

        expect(
          tester.widget<EditableText>(newNoteBox).controller.text,
          'It throws on a Mac',
        );
      });
    },
  );

  testWidgets(
    "Given threads.md open in Design pages' Code door beside the chat, the tree shown in its place, "
    'when Markdown is clicked in its switch, '
    'then its lines show and the tree folds.',
    (tester) async {
      await openDoorsFiles(
        tester,
        CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: [
            ...CodeFiles.files,
            CodeFiles.markdown(CodeFiles.threadsDoc, CodeFiles.threadsDocText),
          ],
        ),
        rows: ['docs', 'features', 'threads.md'],
        size: wideWindow,
      );
      await clickTreeButton(tester);

      await chooseMode(tester, 'Markdown');

      expect(inSight(tester, '- The chat shows its line alone.'), (
        tree: false,
        code: true,
      ));
    },
  );

  group(
    "Given Design pages' Code door on its Files in a 1920 window, its panel dragged as wide as it goes, socket_path.dart open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      Future<void> openWide(WidgetTester tester) async {
        await openDoorsFiles(tester, backend, size: wideWindow);
        await dragPanel(tester, -wideWindow.width / 2);
        await openInTree(tester, toSocketPath);
      }

      testWidgets('when it shows, '
          'then the tree stands at the left of its code.', (tester) async {
        await openWide(tester);

        expect(
          (
            sight: inSight(tester, socketLine),
            beside:
                tester.getRect(filesTree).right <=
                tester.getRect(filesCode).left,
          ),
          (sight: (tree: true, code: true), beside: true),
        );
      });

      testWidgets(
        "when the tree's button is clicked, "
        'then midway the tree is folding across, the code gliding beside it.',
        (tester) async {
          await openWide(tester);
          final was = tester.getRect(filesCode).left;
          final panel = tester.getRect(find.byType(SidePanelView)).left;

          await tester.tap(treeButton);
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            tester.getRect(filesCode).left,
            inExclusiveRange(panel + 1, was),
          );
        },
      );

      testWidgets(
        "when the tree's button is clicked and gateway.dart picked from its path, "
        'then the tree stays folded.',
        (tester) async {
          await openWide(tester);
          await clickTreeButton(tester);

          await tester.tap(pathSegment('socket_path.dart'));
          await letPageSettle(tester);
          await tester.tap(find.text('gateway.dart').last);
          await letPageSettle(tester);

          expect(inSight(tester, gatewayLine), (tree: false, code: true));
        },
      );

      testWidgets('when the panel is dragged back to where it was, '
          'then the tree folds into its button, its code alone.', (
        tester,
      ) async {
        await openWide(tester);

        await dragPanel(tester, wideWindow.width / 2);

        expect(inSight(tester, socketLine), (tree: false, code: true));
      });

      testWidgets(
        "when the tree's button is clicked and the panel dragged back to where it was and as wide as it goes again, "
        'then the tree stands beside its code again.',
        (tester) async {
          await openWide(tester);
          await clickTreeButton(tester);

          await dragPanel(tester, wideWindow.width / 2);
          await dragPanel(tester, -wideWindow.width / 2);

          expect(inSight(tester, socketLine), (tree: true, code: true));
        },
      );
    },
  );

  group(
    "Given kestrel's Files given a desktop window, socket_path.dart open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      Future<void> openGiven(WidgetTester tester) async {
        await showKestrelFiles(tester, backend, frame: FakeFrame());
        await openInTree(tester, toSocketPath);
      }

      testWidgets('when it shows, '
          'then the tree stands beside its code.', (tester) async {
        await openGiven(tester);

        expect(inSight(tester, socketLine), (tree: true, code: true));
      });

      testWidgets("when the tree's button is clicked, "
          'then the tree folds and its code starts where the tree did.', (
        tester,
      ) async {
        await openGiven(tester);
        final from = tester.getRect(filesTree).left;

        await clickTreeButton(tester);

        expect(
          (
            sight: inSight(tester, socketLine),
            from: tester.getRect(filesCode).left,
          ),
          (sight: (tree: false, code: true), from: from),
        );
      });

      testWidgets(
        "when the tree's button is clicked and another worktree picked, no file open, "
        'then the tree stands again.',
        (tester) async {
          await openGiven(tester);
          await clickTreeButton(tester);

          await tester.tap(worktreeChip);
          await letPageSettle(tester);
          await tester.tap(find.text('kestrel-optimizer').last);
          await letPageSettle(tester);

          expect(filesTree.evaluate(), isNotEmpty);
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's Files in a window half a screen wide, a file of 300 lines open and the tree shown in its code's place, "
    "when a thread's lines take it to line 240, "
    'then the tree folds and line 240 stands inside the code.',
    (tester) async {
      await showKestrelFiles(
        tester,
        CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: [...CodeFiles.files, longFile],
        ),
        frame: FakeFrame(),
      );
      tester.view.physicalSize = halfScreenWindow;
      await letPageSettle(tester);
      await openFileInFiles(tester, longPath);
      await clickTreeButton(tester);

      await openFileInFilesAt(tester, longPath, 240);

      final code = tester.getRect(filesCode);
      final line = tester.getRect(filesLineText(stepLine(240)));
      expect(
        (
          tree: filesTree.evaluate().isNotEmpty,
          inside: line.top > code.top && line.bottom < code.bottom,
        ),
        (tree: false, inside: true),
      );
    },
  );
}
