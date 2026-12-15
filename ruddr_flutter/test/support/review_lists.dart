import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewLineKind;
import 'package:ruddr_flutter/src/shell/code_path.dart' show FileMark;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListButton;
import 'package:ruddr_flutter/src/shell/path_tree.dart';
import 'package:ruddr_flutter/src/shell/review_history.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/widgets/middle_cut.dart';
import 'package:ruddr_flutter/src/widgets/share_bar.dart';

import 'pages.dart' show letPageSettle;
import 'descendant.dart';
import 'path_trees.dart';
import 'reviews.dart';

// The review's list as page 4 drew it (A135), as its tests read it on
// either device.

/// What the review's progress reads, and how much of its bar its fill
/// covers as laid out now, in whole percent, rounded.
({String words, int filled}) progressShown(WidgetTester tester) {
  final progress = inReviewList(find.byType(ReviewProgress));
  final words = tester.widget<Text>(
    find.descendant(of: progress, matching: find.byType(Text)),
  );
  final bar = find.descendant(of: progress, matching: find.byType(ShareBar));
  final fill = find.descendant(
    of: find.descendant(of: bar, matching: find.byType(FractionallySizedBox)),
    matching: find.byType(DecoratedBox),
  );
  return (
    words: words.data ?? words.textSpan!.toPlainText(),
    filled: (tester.getSize(fill).width / tester.getSize(bar).width * 100)
        .round(),
  );
}

/// Every text of [row]'s, in its order, but the empty ones and a file's
/// folder, which its width cuts, as [reviewListed] reads them.
List<String> _textsIn(WidgetTester tester, Finder row) => [
  for (final element
      in find.descendant(of: row, matching: find.byType(Text)).evaluate())
    if (element.findAncestorWidgetOfExactType<MiddleCut>() == null)
      if (switch (element.widget as Text) {
            final text =>
              text.data ??
                  text.textSpan!.toPlainText(includePlaceholders: false),
          }
          case final words when words.trim().isNotEmpty)
        words,
];

/// Every text of the list's row that reads [name], in its order: a
/// commit's or a unit's, or a file's, a tree's row ([PathTreeRow]).
List<String> listRowOf(WidgetTester tester, String name) => _textsIn(
  tester,
  find
      .ancestor(
        of: inReviewList(find.text(name)),
        matching: find.byWidgetPredicate(
          (widget) => widget is ListButton || widget is PathTreeRow,
        ),
      )
      .first,
);

/// Each row of the review's list that stands as a tree's (A149), in its
/// order: its first text, a step in for each step its words stand in from
/// the first row's, by the tree's own steps ([TreeSizes.step]), as
/// `  picker.dart`. A file's words start at its mark ([FileMark]; A276),
/// as a folder's start at its name.
List<String> treeShown(WidgetTester tester) {
  final rows = inReviewList(find.byType(PathTreeRow));
  final shown = [
    for (var at = 0; at < rows.evaluate().length; at++)
      (
        name: find
            .descendant(of: rows.at(at), matching: find.byType(Text))
            .evaluate()
            .first,
        start:
            find
                .descendant(of: rows.at(at), matching: find.byType(FileMark))
                .evaluate()
                .firstOrNull ??
            find
                .descendant(of: rows.at(at), matching: find.byType(Text))
                .evaluate()
                .first,
      ),
  ];
  if (shown.isEmpty) return const [];
  double leftOf(Element element) =>
      (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dx;
  final top = leftOf(shown.first.start);
  return [
    for (final (:name, :start) in shown)
      '${'  ' * ((leftOf(start) - top) / TreeSizes.step).round()}'
          '${switch (name.widget as Text) {
            final text => text.data ?? text.textSpan!.toPlainText(),
          }}',
  ];
}

/// Each row of the review's tree, in its order, as its first text and the
/// lines of the folders over it it draws, the outermost first
/// ([linesDrawnIn]): `picker.dart runs closes`.
List<String> treeLinesShown(WidgetTester tester) {
  final rows = inReviewList(find.byType(PathTreeRow));
  return [
    for (var at = 0; at < rows.evaluate().length; at++)
      [
        _textsIn(tester, rows.at(at)).first,
        ...linesDrawnIn(tester, rows.at(at)),
      ].join(' '),
  ];
}

/// The review's tree's row reading [name], the first of its rows that
/// does.
Finder treeRowOf(String name) => find
    .ancestor(
      of: inReviewList(find.text(name)),
      matching: find.byType(PathTreeRow),
    )
    .first;

/// What the mark of the review's file row reading [name] shows as it
/// rests ([ReviewFileMark]), what it draws whole: `green check`, the check
/// in the positive's colour, or `dot`, a dot in the accent's; anything
/// else as it is.
String markShown(WidgetTester tester, String name) => checkShownIn(
  tester,
  find.descendant(of: treeRowOf(name), matching: find.byType(ReviewFileMark)),
);

/// History in the code's place, and what [finder] finds in it.
Finder get reviewHistory => inReview(find.byType(ReviewHistory));
Finder inHistory(Finder finder) =>
    descendant(of: reviewHistory, matching: finder);

/// Each row of History's line in [within], in its order, that stands on
/// it with a mark (A154), or holds the commits a force push replaced under
/// your review's flag: its mark's kind, as `left`, `done`, `push` or
/// `flag`, or `replaced`, then each of its texts but the empty ones, as
/// `[left, fix, Keep the picked model once, c2c2c2c, …, 2]`.
List<List<String>> _lineIn(WidgetTester tester, Finder within) {
  final rows = find.descendant(
    of: within,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is HistoryRow &&
          (widget.mark is HistoryMark || widget.child is ReplacedCommits),
    ),
  );
  return [
    for (var at = 0; at < rows.evaluate().length; at++)
      [
        switch (tester.widget<HistoryRow>(rows.at(at)).mark) {
          final HistoryMark mark => mark.kind.name,
          _ => 'replaced',
        },
        ..._textsIn(tester, rows.at(at)),
      ],
  ];
}

/// History's line in the code's place, as [_lineIn] reads it.
List<List<String>> historyShown(WidgetTester tester) =>
    _lineIn(tester, reviewHistory);

/// History's line in the review's list, under its Commits key, as
/// [_lineIn] reads it.
List<List<String>> historyListShown(WidgetTester tester) =>
    _lineIn(tester, reviewList);

/// The open commit's detail in History, and every text of it, in its
/// order: its facts, its message, its buttons, then its files.
Finder get historyDetail => inHistory(find.byType(HistoryCommitDetail));
List<String> historyDetailShown(WidgetTester tester) =>
    _textsIn(tester, historyDetail);

/// Each diff open under History's open commit, in its order: its path,
/// then each of its lines as it reads, its number at the commit's parent,
/// its number at the commit, its sign and its text, with `·` for what it
/// has none of, as `· 13 + return ModelList(models, picked: picked);`.
List<List<String>> historyDiffsShown(WidgetTester tester) {
  final diffs = inHistory(find.byType(HistoryDiff));
  String? or(Object? value) =>
      value == null || '$value'.isEmpty ? '·' : '$value';
  return [
    for (var at = 0; at < diffs.evaluate().length; at++)
      [
        tester.widget<HistoryDiff>(diffs.at(at)).file.path,
        ...[
          for (final drawn in tester.widgetList<HistoryDiffLine>(
            find.descendant(
              of: diffs.at(at),
              matching: find.byType(HistoryDiffLine),
            ),
          ))
            [
              or(drawn.line.oldLine),
              or(drawn.line.newLine),
              or(switch (drawn.line.kind) {
                ReviewLineKind.added => '+',
                ReviewLineKind.removed => '−',
                ReviewLineKind.context => null,
              }),
              drawn.line.text.trim(),
            ].join(' '),
        ],
      ],
  ];
}

/// The diff of the file at [path] open under History's open commit.
Finder historyDiffOf(String path) => inHistory(
  find.byWidgetPredicate(
    (widget) => widget is HistoryDiff && widget.file.path == path,
  ),
);

/// Starts the app on [backend], opens the review given the window, its list
/// on Commits, and History in the code's place, as a click on each does,
/// and waits out what each moves.
Future<void> openHistoryExpanded(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('History')));
  await letPageSettle(tester);
}

/// History's radios in the review's list (A154; round 4's `.rds`), in
/// their order: `on` or `off`, then each of its texts, as
/// `on All changes 3`.
List<String> historyRadiosShown(WidgetTester tester) {
  final radios = find.descendant(
    of: inReviewList(find.byType(HistoryRadios)),
    matching: find.byType(ListButton),
  );
  return [
    for (var at = 0; at < radios.evaluate().length; at++)
      [
        if (tester.widget<ListButton>(radios.at(at)).selected ?? false)
          'on'
        else
          'off',
        ..._textsIn(tester, radios.at(at)),
      ].join(' '),
  ];
}

/// Review its changes in History's open commit, its count of those left
/// after it while any is.
Finder get reviewItsChanges => find.descendant(
  of: historyDetail,
  matching: find.textContaining(RegExp('^Review its changes')),
);

/// Makes the commit whose row in the review's list reads [words] the
/// code's lens, as a click on its row does, opening it in History (A154),
/// then a click on its Review its changes, and waits out what each moves.
/// The list stands on its Commits key.
Future<void> reviewCommitOf(WidgetTester tester, String words) async {
  await tester.tap(inReviewList(find.text(words)));
  await letPageSettle(tester);
  await tester.tap(reviewItsChanges);
  await letPageSettle(tester);
}
