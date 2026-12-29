import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import 'chat_menu.dart' show rightClick;
import 'pages.dart';
import 'review_fixtures.dart';
import 'descendant.dart';
import 'reviews.dart';

// What marks the whole of what a review's code shows, or of what a row of its
// list names (A504): the mark at the end of the code's head, and the rows'
// menus.

final _whole = RegExp(r'^Mark (file|commit|unit) (not )?reviewed$');

/// The mark at the end of the review's code's head, in words or its check
/// alone.
Finder get headMark => inReview(
  find.byWidgetPredicate(
    (widget) => switch (widget) {
      IconButtonGhost(:final label) ||
      Button(:final label) => _whole.hasMatch(label),
      _ => false,
    },
  ),
);

/// What the head's one mark says, and how it stands: `in words`, `a check`,
/// or `a green check`, the positive's colour; null for a head with none.
String? headMarkSays(WidgetTester tester) {
  if (headMark.evaluate().isEmpty) return null;
  switch (tester.widget(headMark)) {
    case Button(:final label):
      return '$label, in words';
    case IconButtonGhost(:final label):
      final check = tester.widget<Glyph>(
        descendant(of: headMark, matching: find.byType(Glyph)),
      );
      final green =
          check.color == Palette.of(tester.element(headMark)).positive;
      return '$label, ${green ? 'a green check' : 'a check'}';
    case final other:
      throw StateError('no mark: $other');
  }
}

/// Clicks or taps the head's mark, and waits out what it moves.
Future<void> pressHeadMark(WidgetTester tester) async {
  await tester.tap(headMark);
  await letPageSettle(tester);
}

/// What the menu of a list's row says, in its order: on the phone, its
/// sheet's title and what stands under it, then its items' words.
List<String> rowMenuSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    descendant(of: find.byType(MenuPanel), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// Long-presses the row of the phone's list reading [name], which opens its
/// menu in a sheet, and waits out what it moves.
Future<void> holdRow(WidgetTester tester, String name) async {
  await tester.longPress(inReviewList(find.text(name)).first);
  await letPageSettle(tester);
}

/// Right-clicks the row [row] finds in the desktop's list, which opens its
/// menu under the pointer, and waits until it stands.
Future<void> askRow(WidgetTester tester, Finder row) async {
  await rightClick(tester, row);
  await letPageSettle(tester);
}

/// The words of the row of the list's reading [name], never those of the
/// chip that stands over the list's keys for the unit it shows.
Finder listedRow(String name) => descendant(
  of: inReviewList(find.byType(GlideList)),
  matching: find.text(name),
);

/// Clicks or taps the heading of the list's group [name], Reviewed's or
/// Generated's, folded until then, which opens it.
Future<void> openListGroup(WidgetTester tester, String name) async {
  await tester.tap(inReviewList(find.text(name)));
  await letPageSettle(tester);
}

/// Picks [item] in the row's menu that shows, and waits out what it moves.
Future<void> pickInRowMenu(WidgetTester tester, String item) async {
  await tester.tap(
    descendant(of: find.byType(MenuPanel), matching: find.text(item)),
  );
  await letPageSettle(tester);
}

/// The file whose [changes] changes, a line each, stand [apart] lines apart.
ReviewFile fileOfChanges(String path, int changes, {int apart = 10}) =>
    ReviewFile(
      path: path,
      changes: [
        for (var at = 1; at <= changes; at++)
          ReviewChange(
            id: 'm$at',
            oldStart: at * apart,
            oldCount: 1,
            newStart: at * apart,
            newCount: 1,
            commits: const [ReviewPage.second],
            lines: [
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: at * apart,
                text: 'step($at);',
                commit: ReviewPage.second,
              ),
            ],
          ),
      ],
    );

/// The review of the file at [path] alone, of [changes] changes, a line each,
/// none of them marked.
Review reviewOfChanges(String path, int changes) {
  final file = fileOfChanges(path, changes);
  final ids = [for (final change in file.changes) change.id];
  return ReviewPage.reviewOf(
    files: [file],
    commits: [
      ReviewCommit(
        sha: ReviewPage.second,
        subject: 'feat: Every step on its own',
        author: 'you',
        at: ReviewPage.secondCommit.at,
        files: [path],
        changes: ids,
      ),
    ],
    state: ReviewState(
      head: ReviewPage.second,
      files: [
        ReviewRow(key: path, group: ReviewGroup.toReview, changes: ids.length),
      ],
      commits: [
        ReviewRow(
          key: ReviewPage.second,
          group: ReviewGroup.toReview,
          changes: ids.length,
        ),
      ],
    ),
  );
}

/// The picker's review with picker.dart moved to where it stands, from
/// old_picker.dart, and not changed, beside its test, whose one change is
/// left to review.
Review movedPicker() => ReviewPage.reviewOf(
  files: const [
    ReviewFile(
      path: ReviewPage.picker,
      from: ReviewPage.oldPicker,
      status: ReviewFileStatus.renamed,
      changes: [],
    ),
    ReviewFile(path: ReviewPage.pickerTest, changes: [ReviewPage.testChange]),
  ],
  commits: const [],
  state: ReviewState(
    head: ReviewPage.second,
    files: const [
      ReviewRow(key: ReviewPage.picker, group: ReviewGroup.reviewed),
      ReviewRow(
        key: ReviewPage.pickerTest,
        group: ReviewGroup.toReview,
        changes: 1,
      ),
    ],
  ),
);

/// What the server was asked to mark, in order: how many changes each asked
/// for named, what it named whole, and whether it took them back.
List<String> wholesAsked(FakeBackend backend) => [
  for (final mark in backend.reviewMarks)
    [
      if (mark.file case final file?)
        'file ${file.split('/').last}'
      else if (mark.commit case final commit?)
        'commit ${shortSha(commit)}'
      else
        mark.changes.join(' '),
      '${mark.changes.length}',
      if (!mark.marked) 'taken back',
    ].join(', '),
];
