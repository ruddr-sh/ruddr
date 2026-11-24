import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListButton;

import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/widgets/middle_cut.dart';
import 'package:ruddr_flutter/src/widgets/share_bar.dart';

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

/// Every text of the list's row that reads [name], in its order.
List<String> listRowOf(WidgetTester tester, String name) => _textsIn(
  tester,
  find.ancestor(
    of: inReviewList(find.text(name)),
    matching: find.byType(ListButton),
  ),
);

/// History in the code's place, and what [finder] finds in it.
Finder get reviewHistory => inReview(find.byType(ReviewHistory));
Finder inHistory(Finder finder) =>
    find.descendant(of: reviewHistory, matching: finder);

/// Every text of History, in its order: each commit's subject, its sha,
/// type, date and author, its files, and how many of its changes are left.
List<String> historyListed(WidgetTester tester) =>
    _textsIn(tester, reviewHistory);
