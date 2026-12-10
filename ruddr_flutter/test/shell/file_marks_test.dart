import 'dart:ui' show Brightness, Color, Rect;

import 'package:flutter/widgets.dart' show CustomPaint;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart'
    show PageEntry, PageEntryKind;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/seti.dart';
import 'package:ruddr_flutter/src/shell/code_path.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart';
import 'package:ruddr_flutter/src/shell/path_tree.dart' show PathTreeRow;
import 'package:ruddr_flutter/src/shell/review_go_to.dart'
    show GoToRow, GoToThread;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewFileMark;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/code_cursor.dart' show clickWord, thePathBar;
import '../support/files_fixtures.dart';
import '../support/go_to.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show showHerdrFiles;
import 'review_outdated_test.dart' show showThreads;

// Seti marks a file wherever it shows (A276; review.md, *File icons*;
// review-r5/p1 A): VS Code's own set, its mark for each language in its
// colour, picked by its own map, a file it doesn't know taking its plain
// mark and no folder taking one; in Files' tree and its finds, the
// review's tree, the path bar's file and its folders' menus, Go to's rows,
// a thread's row and a commit's files. It replaces round 4's two marks
// (A243), whose files' names still line up.

/// The mark in [finder]: Seti's, and its colour; none when it draws none.
({SetiIcon icon, Color colour})? markIn(WidgetTester tester, Finder finder) {
  final paints = find.descendant(
    of: find.descendant(of: finder, matching: find.byType(FileMark)),
    matching: find.byType(CustomPaint),
  );
  for (final paint in tester.widgetList<CustomPaint>(paints)) {
    if (paint.painter case final FileMarkPainter mark) {
      return (icon: mark.icon, colour: mark.colour);
    }
  }
  return null;
}

/// Files' tree's row named [name].
Finder treeRow(String name) => find.widgetWithText(FilesRow, name);

/// Files' row of the file at [path], in its tree or its finds.
Finder fileRow(String path) => find.byWidgetPredicate(
  (widget) => widget is FilesRow && widget.file == path,
);

/// herdr's Files, its worktree holding [files].
FakeBackend herdrHolding(List<String> files) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [for (final path in files) CodeFiles.dart(path, 'x\n')],
);

/// The review of [paths], each added by one commit, sixty lines long, git
/// reading them from it, with your note on each one's line 1; its code on
/// disk in herdr's worktree, each file there holding pick.
FakeBackend reviewAdding(List<String> paths) {
  final files = [for (final path in paths) ReviewPage.sixtyLines(path)];
  return ReviewPage.backend(
    review: ReviewPage.reviewOf(
      path: ReviewPage.folder,
      files: files,
      commits: [
        ReviewCommit(
          sha: ReviewPage.second,
          subject: 'feat: Pick a model by its name',
          author: 'app-implementer',
          at: DateTime.utc(2026, 11, 6, 16, 30),
          files: paths,
          changes: paths,
          parents: const [ReviewPage.base],
        ),
      ],
    ),
    view: ReviewPage.viewOf([
      for (final (at, path) in paths.indexed)
        PageEntry(
          kind: PageEntryKind.note,
          at: DateTime(2026, 11, 6, 13, 50 + at),
          id: 'n${at + 1}',
          note: 'n${at + 1}',
          words: 'Is this one needed?',
          path: '$path:1',
          text: 'line1',
          address: ReviewPage.second,
        ),
    ]),
    commitDiffs: [
      ReviewCommitDiff(
        key: ReviewPage.second,
        sha: ReviewPage.second,
        parent: ReviewPage.base,
        files: files,
      ),
    ],
    worktreeFiles: [
      for (final path in paths)
        CodeFiles.dart(path, 'pick\n', worktree: ReviewPage.folder),
    ],
  );
}

void main() {
  group(
    "Given herdr's Files on the desktop, its worktree holding picker.dart, pubspec.yaml, protocol.spy.yaml and picker.orig at its root,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = herdrHolding([
          'picker.dart',
          'pubspec.yaml',
          'protocol.spy.yaml',
          'picker.orig',
        ]),
      );

      testWidgets(
        'when it shows, '
        "then its tree leads picker.dart with Seti's Dart mark, pubspec.yaml and protocol.spy.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await showHerdrFiles(tester, backend);

          expect(
            [
              for (final name in [
                'picker.dart',
                'pubspec.yaml',
                'protocol.spy.yaml',
                'picker.orig',
              ])
                markIn(tester, treeRow(name))?.icon,
            ],
            [
              setiIcons['_dart'],
              setiIcons['_yml'],
              setiIcons['_yml'],
              setiIcons['_default'],
            ],
          );
        },
      );

      testWidgets('when it shows, '
          "then its four files' names line up.", (tester) async {
        await showHerdrFiles(tester, backend);

        expect({
          for (final name in [
            'picker.dart',
            'pubspec.yaml',
            'protocol.spy.yaml',
            'picker.orig',
          ])
            tester
                .getTopLeft(
                  find.descendant(of: treeRow(name), matching: find.text(name)),
                )
                .dx,
        }, hasLength(1));
      });

      testWidgets(
        'when it shows, '
        "then its Dart mark and its YAML mark take the light theme's blue and purple (review-r5/p1 A).",
        (tester) async {
          await showHerdrFiles(tester, backend);

          expect(
            (
              dart: markIn(tester, treeRow('picker.dart'))?.colour,
              yaml: markIn(tester, treeRow('pubspec.yaml'))?.colour,
            ),
            (
              dart: CodeInks.light.setiOf(SetiInk.blue),
              yaml: CodeInks.light.setiOf(SetiInk.purple),
            ),
          );
        },
      );

      testWidgets(
        'when picker.dart is opened, '
        "then the path bar leads its file with Seti's Dart mark (review-r5/p1 A).",
        (tester) async {
          await showHerdrFiles(tester, backend);

          await openFileInFiles(tester, 'picker.dart');

          expect(markIn(tester, thePathBar)?.icon, setiIcons['_dart']);
        },
      );

      testWidgets(
        'when pubspec.yaml is opened, '
        "then the path bar leads its file with Seti's YAML mark (review-r5/p1 A).",
        (tester) async {
          await showHerdrFiles(tester, backend);

          await openFileInFiles(tester, 'pubspec.yaml');

          expect(markIn(tester, thePathBar)?.icon, setiIcons['_yml']);
        },
      );

      testWidgets(
        'when picker.orig is opened, '
        "then the path bar leads its file with Seti's plain mark (review-r5/p1 A).",
        (tester) async {
          await showHerdrFiles(tester, backend);

          await openFileInFiles(tester, 'picker.orig');

          expect(markIn(tester, thePathBar)?.icon, setiIcons['_default']);
        },
      );

      testWidgets(
        'when p is found in its Find, '
        "then the files found lead picker.dart with Seti's Dart mark, pubspec.yaml and protocol.spy.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await showHerdrFiles(tester, backend);

          await findInFiles(tester, 'p');

          expect(
            [
              for (final path in [
                'picker.dart',
                'pubspec.yaml',
                'protocol.spy.yaml',
                'picker.orig',
              ])
                markIn(tester, fileRow(path))?.icon,
            ],
            [
              setiIcons['_dart'],
              setiIcons['_yml'],
              setiIcons['_yml'],
              setiIcons['_default'],
            ],
          );
        },
      );
    },
  );

  group(
    "Given herdr's Files on the desktop, its worktree's lib holding picker.dart, pubspec.yaml and picker.orig,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = herdrHolding([
          'lib/picker.dart',
          'lib/pubspec.yaml',
          'lib/picker.orig',
        ]),
      );

      testWidgets('when it shows, '
          'then its tree shows the lib folder with no mark (review-r5/p1 A).', (
        tester,
      ) async {
        await showHerdrFiles(tester, backend);

        expect(
          (
            rows: treeRow('lib').evaluate().length,
            marks: find
                .descendant(of: treeRow('lib'), matching: find.byType(FileMark))
                .evaluate()
                .length,
          ),
          (rows: 1, marks: 0),
        );
      });

      testWidgets(
        "when picker.dart is opened and its segment is clicked in the path bar, "
        "then its menu of lib's files leads picker.dart with Seti's Dart mark, pubspec.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await showHerdrFiles(tester, backend);

          await openFileInFiles(tester, 'lib/picker.dart');
          await tester.tap(
            find.descendant(of: thePathBar, matching: find.text('picker.dart')),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(tester, find.widgetWithText(MenuItem, name))?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );
    },
  );

  testWidgets(
    "Given herdr's Files on the desktop in the dark theme, its worktree holding picker.dart and pubspec.yaml at its root, "
    'when it shows, '
    "then its Dart mark and its YAML mark take the dark theme's blue and purple (review-r5/p1 A).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await showHerdrFiles(
        tester,
        herdrHolding(['picker.dart', 'pubspec.yaml']),
      );

      expect(
        (
          dart: markIn(tester, treeRow('picker.dart'))?.colour,
          yaml: markIn(tester, treeRow('pubspec.yaml'))?.colour,
        ),
        (
          dart: CodeInks.dark.setiOf(SetiInk.blue),
          yaml: CodeInks.dark.setiOf(SetiInk.purple),
        ),
      );
    },
  );

  group(
    'Given the review given the window of ruddr_flutter/lib/src/shell/picker.dart, ruddr_flutter/pubspec.yaml and ruddr_flutter/lib/src/shell/picker.orig, one commit adding all three, your note on each one’s line 1, each holding pick on disk,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = reviewAdding([
          'ruddr_flutter/lib/src/shell/picker.dart',
          'ruddr_flutter/pubspec.yaml',
          'ruddr_flutter/lib/src/shell/picker.orig',
        ]),
      );

      testWidgets(
        'when it opens, '
        "then its tree leads picker.dart with Seti's Dart mark, pubspec.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(tester, treeRowOf(name))?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );

      testWidgets(
        'when it opens, '
        "then picker.dart's mark stands after its dot and before its name (review-r5/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          Rect rectOf(Finder finder) => tester.getRect(
            find.descendant(of: treeRowOf('picker.dart'), matching: finder),
          );
          final mark = rectOf(find.byType(FileMark));
          expect(
            (
              afterDot: mark.left >= rectOf(find.byType(ReviewFileMark)).right,
              beforeName: mark.right <= rectOf(find.text('picker.dart')).left,
            ),
            (afterDot: true, beforeName: true),
          );
        },
      );

      testWidgets(
        'when picker.orig is clicked in its tree, '
        "then the path bar leads its file with Seti's plain mark (review-r5/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('picker.orig')));
          await letPageSettle(tester);

          expect(markIn(tester, thePathBar)?.icon, setiIcons['_default']);
        },
      );

      testWidgets(
        'when picker.dart is clicked in its tree and its segment in the path bar, '
        "then its menu of shell's files leads picker.dart with Seti's Dart mark and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('picker.dart')));
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(of: thePathBar, matching: find.text('picker.dart')),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final name in ['picker.dart', 'picker.orig'])
                markIn(tester, find.widgetWithText(MenuItem, name))?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_default']],
          );
        },
      );

      testWidgets(
        'when its Threads are shown, '
        "then their rows lead picker.dart with Seti's Dart mark, pubspec.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await showThreads(tester);

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(tester, inReviewList(findWords('Line 1  $name')))?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );

      testWidgets(
        'when History opens and its commit is clicked, '
        "then the commit's files lead picker.dart with Seti's Dart mark, pubspec.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(inHistory(find.text('Pick a model by its name')));
          await letPageSettle(tester);

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(
                  tester,
                  find.ancestor(
                    of: find.descendant(
                      of: historyDetail,
                      matching: find.text(name),
                    ),
                    matching: find.byType(PathTreeRow),
                  ),
                )?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );

      testWidgets(
        'when the code is clicked, Ctrl K pressed and p typed, '
        "then Go to's files lead picker.dart with Seti's Dart mark, pubspec.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickWord(tester, reviewCode, 'line1', 'line1');
          await pressCtrlK(tester);
          await typeInGoTo(tester, 'p');

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(
                  tester,
                  inGoTo(
                    find.byWidgetPredicate(
                      (widget) =>
                          widget is GoToRow && widget.entry.name == name,
                    ),
                  ),
                )?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );

      testWidgets(
        'when the code is clicked, Ctrl K pressed and p typed, '
        "then Go to's threads name picker.dart after Seti's Dart mark, pubspec.yaml after its YAML mark, and picker.orig after its plain mark (review-r5/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickWord(tester, reviewCode, 'line1', 'line1');
          await pressCtrlK(tester);
          await typeInGoTo(tester, 'p');

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(
                  tester,
                  inGoTo(
                    find.byWidgetPredicate(
                      (widget) =>
                          widget is GoToRow &&
                          widget.entry.pick is GoToThread &&
                          widget.entry.name == 'Line 1 · $name',
                    ),
                  ),
                )?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );

      testWidgets(
        'when the code is clicked, Ctrl K pressed and #pick typed, '
        "then Go to leads the line holding pick in picker.dart with Seti's Dart mark, in pubspec.yaml with its YAML mark, and in picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickWord(tester, reviewCode, 'line1', 'line1');
          await pressCtrlK(tester);
          await typeInGoTo(tester, '#pick');

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(
                  tester,
                  inGoTo(
                    find.byWidgetPredicate(
                      (widget) =>
                          widget is GoToRow &&
                          widget.entry.where == '$name · 1',
                    ),
                  ),
                )?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );
    },
  );
}
