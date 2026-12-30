import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/theme/palette.dart' show CodeInks;

import '../phone/files_test.dart' show inFileScreen, showFilesOnPhone;
import '../support/captures.dart' show PaintedWindow, paintWindow;
import '../support/code_cursor.dart';
import '../support/files_fixtures.dart' show CodeFiles, filesCode, openInTree;
import '../support/nested_code.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'files_cursor_test.dart' show showNestedFile;
import 'review_fold_test.dart' show foldAt;
import 'review_cursor_test.dart' show showNested;
import 'review_outdated_test.dart' show showThreads;
import 'review_thread_places_test.dart' show clickThreadRow;

// The code's look (A357; review.md, *Round 6*, *Its look*): the code
// stands on its own ground, #121215 in dark and white in light, an added
// line on #16231B (light #E6F4EA) and a removed one on #29181A (light
// #FBE9E7), in every place the one code view shows (review-r6/p1 A); every
// block's guide at a third of today's grey, the cursor's block's in its
// brackets' colour, full (review-r6/p2 B).

/// The picker's first change's lines: one it keeps, one it puts in, and one
/// it takes out.
const _kept = '    final models = ref.watch(modelsProvider);';
const _put = '    final picked = ref.watch(pickedProvider);';
const _taken = '    return ModelList(models);';

/// A line of the picker's that its changes fold away, which Whole file
/// alone shows.
const _folded = "  // The picker's line 20.";

/// The row of the code [code] finds, the desktop's or the phone's, that
/// reads [text]: exactly one, as [WidgetTester.getRect] takes it.
Finder lineRowIn(Finder code, String text) => find.descendant(
  of: code,
  matching: find.byWidgetPredicate(
    (widget) => switch (widget) {
      ReviewLineRow(:final row) ||
      ReviewPhoneLine(:final row) => row.line.text == text,
      _ => false,
    },
  ),
);

/// The grounds [window] shows under the row [row] finds: in its gutter,
/// near its left edge, and past its text, at its right, both under the
/// row's top edge, where the cursor's line draws its own. Two points in
/// from the left, clear of the edge History's box draws over its rows'
/// sides (page 72's `.hcode`), which is no ground; on a change's first
/// line, past its box, clear of the halo it wears in front of you.
({Color gutter, Color code}) groundsUnder(
  WidgetTester tester,
  PaintedWindow window,
  Finder row,
) {
  final rect = tester.getRect(row);
  final y = rect.top + 3;
  final box = find.descendant(of: row, matching: find.byType(ReviewMarkBox));
  final clear = box.evaluate().isEmpty
      ? rect.left + 2
      : tester.getRect(box).right + 5;
  return (
    gutter: window.at(Offset(clear, y)),
    code: window.at(Offset(rect.right - 4, y)),
  );
}

/// The grounds [window] shows under the code [code] finds, at its lines
/// reading [context], [added] and [removed].
({
  ({Color gutter, Color code}) code,
  ({Color gutter, Color code}) added,
  ({Color gutter, Color code}) removed,
})
groundsIn(
  WidgetTester tester,
  PaintedWindow window,
  Finder code, {
  required String context,
  required String added,
  required String removed,
}) => (
  code: groundsUnder(tester, window, lineRowIn(code, context)),
  added: groundsUnder(tester, window, lineRowIn(code, added)),
  removed: groundsUnder(tester, window, lineRowIn(code, removed)),
);

/// [ground] in a row's gutter and past its text alike.
({Color gutter, Color code}) both(Color ground) =>
    (gutter: ground, code: ground);

/// The code that a commit of the review's, [sha], changed in its model
/// list, as git reads its diff alone: [_kept] kept, [_taken] taken out and
/// [_put] put in.
ReviewCommitDiff modelListSwapIn(String sha, {required String parent}) =>
    ReviewCommitDiff(
      key: sha,
      sha: sha,
      parent: parent,
      files: [
        ReviewFile(
          path: _modelList,
          changes: [
            ReviewChange(
              id: 'm1',
              oldStart: 3,
              oldCount: 2,
              newStart: 3,
              newCount: 2,
              commits: [sha],
              lines: [
                const ReviewLine(
                  kind: ReviewLineKind.context,
                  oldLine: 3,
                  newLine: 3,
                  text: _kept,
                ),
                ReviewLine(
                  kind: ReviewLineKind.removed,
                  oldLine: 4,
                  text: _taken,
                  commit: sha,
                ),
                ReviewLine(
                  kind: ReviewLineKind.added,
                  newLine: 4,
                  text: _put,
                  commit: sha,
                ),
              ],
            ),
          ],
        ),
      ],
    );

const _modelList = 'ruddr_flutter/lib/src/shell/model_list.dart';

/// Kestrel's files, as Files lists them, on projects where Design pages
/// works.
FakeBackend _kestrelFiles() => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: CodeFiles.files,
);

/// socket_path.dart's fourth line, its function's.
final _socketLine = CodeFiles.socketPathText.split('\n')[3];

/// Opens the review given the window, its picker shown, the review's
/// change in front of you, with the theme [brightness].
Future<void> showPickerIn(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithReview(tester, ReviewPage.backend()..sendsTexts = true);
  await openReviewExpanded(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given the review given the window, the picker's first change shown, in the dark theme, "
    'when it shows, '
    'then the code stands on #121215, its added line on #16231B and its removed one on #29181A, their gutters too (review-r6/p1 A).',
    (tester) async {
      await showPickerIn(tester, Brightness.dark);
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          reviewCode,
          context: _kept,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFF121215)),
          added: both(const Color(0xFF16231B)),
          removed: both(const Color(0xFF29181A)),
        ),
      );
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change shown, in the dark theme, "
    'when it shows, '
    'then the fold above its change stands on #121215, as its lines do (review-r6/p1 A).',
    (tester) async {
      await showPickerIn(tester, Brightness.dark);
      final window = await paintWindow(tester);

      expect(
        groundsUnder(tester, window, foldAt(CodeFoldAt.above)),
        both(const Color(0xFF121215)),
      );
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change shown, in the light theme, "
    'when it shows, '
    'then the code stands on white, its added line on #E6F4EA and its removed one on #FBE9E7, their gutters too (review-r6/p1 A).',
    (tester) async {
      await showPickerIn(tester, Brightness.light);
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          reviewCode,
          context: _kept,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFFFFFFFF)),
          added: both(const Color(0xFFE6F4EA)),
          removed: both(const Color(0xFFFBE9E7)),
        ),
      );
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change shown, in the dark theme, "
    'when Whole file is clicked, '
    'then a line its change folded away stands on #121215, its added line on #16231B and its removed one on #29181A, their gutters too (review-r6/p1 A).',
    (tester) async {
      await showPickerIn(tester, Brightness.dark);

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          reviewCode,
          context: _folded,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFF121215)),
          added: both(const Color(0xFF16231B)),
          removed: both(const Color(0xFF29181A)),
        ),
      );
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change shown, in the light theme, "
    'when Whole file is clicked, '
    'then a line its change folded away stands on white, its added line on #E6F4EA and its removed one on #FBE9E7, their gutters too (review-r6/p1 A).',
    (tester) async {
      await showPickerIn(tester, Brightness.light);

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          reviewCode,
          context: _folded,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFFFFFFFF)),
          added: both(const Color(0xFFE6F4EA)),
          removed: both(const Color(0xFFFBE9E7)),
        ),
      );
    },
  );

  testWidgets("Given kestrel's Files, in the dark theme, "
      'when the nested picker opens, '
      'then its code stands on #121215, its gutter too (review-r6/p1 A).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);

    await showNestedFile(tester, NestedCode.filesBackend());
    final window = await paintWindow(tester);

    expect(
      groundsUnder(tester, window, lineRowIn(filesCode, NestedCode.line(1))),
      both(const Color(0xFF121215)),
    );
  });

  testWidgets("Given kestrel's Files, in the light theme, "
      'when the nested picker opens, '
      'then its code stands on white, its gutter too (review-r6/p1 A).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);

    await showNestedFile(tester, NestedCode.filesBackend());
    final window = await paintWindow(tester);

    expect(
      groundsUnder(tester, window, lineRowIn(filesCode, NestedCode.line(1))),
      both(const Color(0xFFFFFFFF)),
    );
  });

  testWidgets("Given kestrel's Files on the phone, in the dark theme, "
      'when socket_path.dart is tapped in the tree, '
      'then its code stands on #121215, its gutter too (review-r6/p1 A).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await showFilesOnPhone(tester, _kestrelFiles());

    await openInTree(tester, ['ruddr_server', 'lib', 'hc', 'socket_path.dart']);
    final window = await paintWindow(tester);

    expect(
      groundsUnder(
        tester,
        window,
        lineRowIn(inFileScreen(find.byType(ReviewPhoneCode)), _socketLine),
      ),
      both(const Color(0xFF121215)),
    );
  });

  testWidgets("Given kestrel's Files on the phone, in the light theme, "
      'when socket_path.dart is tapped in the tree, '
      'then its code stands on white, its gutter too (review-r6/p1 A).', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await showFilesOnPhone(tester, _kestrelFiles());

    await openInTree(tester, ['ruddr_server', 'lib', 'hc', 'socket_path.dart']);
    final window = await paintWindow(tester);

    expect(
      groundsUnder(
        tester,
        window,
        lineRowIn(inFileScreen(find.byType(ReviewPhoneCode)), _socketLine),
      ),
      both(const Color(0xFFFFFFFF)),
    );
  });

  testWidgets(
    "Given the review given the window, History in the code's place, the second commit's model list keeping one line, taking one out and putting one in, in the dark theme, "
    'when the model list is clicked in its files, '
    'then its code stands on #121215, its added line on #16231B and its removed one on #29181A, their gutters too (review-r6/p1 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            modelListSwapIn(ReviewPage.second, parent: ReviewPage.first),
          ],
        ),
      );

      await tester.tap(historyFileRow(_modelList));
      await letPageSettle(tester);
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          historyCode,
          context: _kept,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFF121215)),
          added: both(const Color(0xFF16231B)),
          removed: both(const Color(0xFF29181A)),
        ),
      );
    },
  );

  testWidgets(
    "Given the review given the window, History in the code's place, the second commit's model list keeping one line, taking one out and putting one in, in the light theme, "
    'when the model list is clicked in its files, '
    'then its code stands on white, its added line on #E6F4EA and its removed one on #FBE9E7, their gutters too (review-r6/p1 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            modelListSwapIn(ReviewPage.second, parent: ReviewPage.first),
          ],
        ),
      );

      await tester.tap(historyFileRow(_modelList));
      await letPageSettle(tester);
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          historyCode,
          context: _kept,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFFFFFFFF)),
          added: both(const Color(0xFFE6F4EA)),
          removed: both(const Color(0xFFFBE9E7)),
        ),
      );
    },
  );

  testWidgets(
    "Given the review open on the phone, History in the code's place, the second commit's model list keeping one line, taking one out and putting one in, in the dark theme, "
    'when the model list is tapped in its files, '
    'then its code stands on #121215, its added line on #16231B and its removed one on #29181A, their gutters too (review-r6/p1 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            modelListSwapIn(ReviewPage.second, parent: ReviewPage.first),
          ],
        ),
      );

      await tester.tap(historyFileRow(_modelList));
      await letPageSettle(tester);
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          historyCode,
          context: _kept,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFF121215)),
          added: both(const Color(0xFF16231B)),
          removed: both(const Color(0xFF29181A)),
        ),
      );
    },
  );

  testWidgets(
    "Given the review open on the phone, History in the code's place, the second commit's model list keeping one line, taking one out and putting one in, in the light theme, "
    'when the model list is tapped in its files, '
    'then its code stands on white, its added line on #E6F4EA and its removed one on #FBE9E7, their gutters too (review-r6/p1 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            modelListSwapIn(ReviewPage.second, parent: ReviewPage.first),
          ],
        ),
      );

      await tester.tap(historyFileRow(_modelList));
      await letPageSettle(tester);
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          historyCode,
          context: _kept,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFFFFFFFF)),
          added: both(const Color(0xFFE6F4EA)),
          removed: both(const Color(0xFFFBE9E7)),
        ),
      );
    },
  );

  testWidgets(
    'Given the review given the window, its list on Threads, and your note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review, in the dark theme, '
    'when its row is clicked, '
    'then the lines its card quotes alone in the code stand on #121215, their gutter too (review-r6/p1 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        ReviewPage.placedBackend(ReviewPage.goneNote),
      );
      await openReviewExpanded(tester);
      await showThreads(tester);

      await clickThreadRow(tester, 'Lines 5–6  model_list.dart');
      final window = await paintWindow(tester);

      expect(
        groundsUnder(
          tester,
          window,
          inThreadAlone(find.byType(ReviewPeekLine)).first,
        ),
        both(const Color(0xFF121215)),
      );
    },
  );

  testWidgets(
    'Given the review given the window, its list on Threads, and your note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review, in the light theme, '
    'when its row is clicked, '
    'then the lines its card quotes alone in the code stand on white, their gutter too (review-r6/p1 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        ReviewPage.placedBackend(ReviewPage.goneNote),
      );
      await openReviewExpanded(tester);
      await showThreads(tester);

      await clickThreadRow(tester, 'Lines 5–6  model_list.dart');
      final window = await paintWindow(tester);

      expect(
        groundsUnder(
          tester,
          window,
          inThreadAlone(find.byType(ReviewPeekLine)).first,
        ),
        both(const Color(0xFFFFFFFF)),
      );
    },
  );

  testWidgets(
    'Given the review open on the phone, in the dark theme, '
    'when the picker is tapped in its list, '
    'then its code stands on #121215, its added line on #16231B and its removed one on #29181A, their gutters too (review-r6/p1 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, ReviewPage.backend()..sendsTexts = true);

      await openOnPhone(tester, 'picker.dart');
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          find.byType(ReviewPhoneCode),
          context: _kept,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFF121215)),
          added: both(const Color(0xFF16231B)),
          removed: both(const Color(0xFF29181A)),
        ),
      );
    },
  );

  testWidgets(
    'Given the review open on the phone, in the light theme, '
    'when the picker is tapped in its list, '
    'then its code stands on white, its added line on #E6F4EA and its removed one on #FBE9E7, their gutters too (review-r6/p1 A).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, ReviewPage.backend()..sendsTexts = true);

      await openOnPhone(tester, 'picker.dart');
      final window = await paintWindow(tester);

      expect(
        groundsIn(
          tester,
          window,
          find.byType(ReviewPhoneCode),
          context: _kept,
          added: _put,
          removed: _taken,
        ),
        (
          code: both(const Color(0xFFFFFFFF)),
          added: both(const Color(0xFFE6F4EA)),
          removed: both(const Color(0xFFFBE9E7)),
        ),
      );
    },
  );

  testWidgets(
    'Given the nested picker shown in the review, in the dark theme, '
    "when a click puts the cursor in note's body, "
    'then the guides of the blocks around it stand at a third of #404040 (review-r6/p2 B).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNested(tester, NestedCode.reviewBackend());

      await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');

      expect(
        [
          for (final guide in guidesOn(
            tester,
            reviewCode,
            NestedCode.noteLine(10),
          ).take(3))
            painted(guide.colour),
        ],
        List.filled(3, painted(const Color(0xFF404040).withValues(alpha: .33))),
      );
    },
  );

  testWidgets(
    'Given the nested picker shown in the review, in the light theme, '
    "when a click puts the cursor in note's body, "
    'then the guides of the blocks around it stand at a third of #D3D3D3 (review-r6/p2 B).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNested(tester, NestedCode.reviewBackend());

      await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');

      expect(
        [
          for (final guide in guidesOn(
            tester,
            reviewCode,
            NestedCode.noteLine(10),
          ).take(3))
            painted(guide.colour),
        ],
        List.filled(3, painted(const Color(0xFFD3D3D3).withValues(alpha: .33))),
      );
    },
  );

  testWidgets(
    'Given the nested picker shown in the review, in the dark theme, '
    "when a click puts the cursor in note's body, "
    "then note's guide stands in its brackets' colour, wholly opaque (review-r6/p2 B).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNested(tester, NestedCode.reviewBackend());

      await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');

      final guide = guidesOn(
        tester,
        reviewCode,
        NestedCode.noteLine(10),
      ).last.colour;
      expect(
        (colour: painted(guide), opacity: guide.a),
        (colour: painted(CodeInks.dark.bracketAt(3)), opacity: 1.0),
      );
    },
  );

  testWidgets(
    'Given the nested picker shown in the review, in the light theme, '
    "when a click puts the cursor in note's body, "
    "then note's guide stands in its brackets' colour, wholly opaque (review-r6/p2 B).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNested(tester, NestedCode.reviewBackend());

      await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');

      final guide = guidesOn(
        tester,
        reviewCode,
        NestedCode.noteLine(10),
      ).last.colour;
      expect(
        (colour: painted(guide), opacity: guide.a),
        (colour: painted(CodeInks.light.bracketAt(3)), opacity: 1.0),
      );
    },
  );
}
