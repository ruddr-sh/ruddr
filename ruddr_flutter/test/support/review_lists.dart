import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListButton;
import 'package:ruddr_flutter/src/shell/path_tree.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/middle_cut.dart';
import 'package:ruddr_flutter/src/widgets/share_bar.dart';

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
            final text => text.data ?? text.textSpan!.toPlainText(),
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
/// order: its first text, a step in for each step its text stands in from
/// the first row's, by the tree's own steps ([TreeSizes.step]), as
/// `  picker.dart`.
List<String> treeShown(WidgetTester tester) {
  final rows = inReviewList(find.byType(PathTreeRow));
  final names = [
    for (var at = 0; at < rows.evaluate().length; at++)
      find
          .descendant(of: rows.at(at), matching: find.byType(Text))
          .evaluate()
          .first,
  ];
  if (names.isEmpty) return const [];
  double leftOf(Element name) =>
      (name.renderObject! as RenderBox).localToGlobal(Offset.zero).dx;
  final top = leftOf(names.first);
  return [
    for (final name in names)
      '${'  ' * ((leftOf(name) - top) / TreeSizes.step).round()}'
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
String markShown(WidgetTester tester, String name) {
  final mark = find.descendant(
    of: treeRowOf(name),
    matching: find.byType(ReviewFileMark),
  );
  final palette = Palette.of(tester.element(mark));
  return [
    for (final fade in tester.widgetList<Opacity>(
      find.descendant(of: mark, matching: find.byType(Opacity)),
    ))
      if (fade.opacity == 1)
        switch (fade.child) {
          final Glyph glyph
              when glyph.data == Glyphs.check &&
                  glyph.color == palette.positive =>
            'green check',
          Container(
            decoration: BoxDecoration(shape: BoxShape.circle, :final color),
          )
              when color == palette.accent =>
            'dot',
          final other => '$other',
        },
  ].join(', ');
}

/// History in the code's place, and what [finder] finds in it.
Finder get reviewHistory => inReview(find.byType(ReviewHistory));
Finder inHistory(Finder finder) =>
    find.descendant(of: reviewHistory, matching: finder);

/// Every text of History, in its order: each commit's subject, its sha,
/// type, date and author, its files, and how many of its changes are left.
List<String> historyListed(WidgetTester tester) =>
    _textsIn(tester, reviewHistory);
