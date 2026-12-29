import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show ThreadItem;
import 'package:ruddr_flutter/src/shell/page_card.dart' show PageCardView;
import 'package:ruddr_flutter/src/shell/path_tree.dart' show PathTreeRow;
import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/shell/review_state.dart' show ReviewKey;
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;

import 'app.dart' show showChat;
import 'long_lists.dart';
import 'motion.dart';
import 'pages.dart';
import 'review_fixtures.dart';
import 'review_tests_fixtures.dart';
import 'reviews.dart';

/// Design pages' work in kestrel as a review of 5,052 files (L520), made up:
/// 50 desks, `atlas_server/test/desk_01` to `desk_50`, each with a file of
/// its own, `notes.md`, after its four folders, `answers`, `calls`, `replies`
/// and `views`, of 25 cases each; then the two test files of [TestsPage];
/// in 300 commits, with 80 threads on its files, half of them waiting on
/// you.
abstract final class BigReview {
  static const root = 'atlas_server/test';
  static const folders = ['answers', 'calls', 'replies', 'views'];
  static const desks = 50;
  static const cases = 25;
  static const files = desks * (4 * cases + 1) + 2;

  static String deskOf(int desk) => '$root/desk_${'$desk'.padLeft(2, '0')}';
  static String caseOf(int n) => 'case_${'$n'.padLeft(2, '0')}.json';

  /// The desks' files' paths, as the tree lists them.
  static final paths = [
    for (var desk = 1; desk <= desks; desk++) ...[
      for (final folder in folders)
        for (var n = 1; n <= cases; n++) '${deskOf(desk)}/$folder/${caseOf(n)}',
      '${deskOf(desk)}/notes.md',
    ],
  ];

  static Review reviewOf() => reviewInFolders(
    page: ReviewPage.id,
    folders: const [
      ReviewFolder(
        key: '',
        name: 'kestrel',
        branch: 'first-look',
        base: ReviewPage.base,
        head: ReviewPage.second,
        started: true,
      ),
    ],
    files: [
      for (final (at, path) in paths.indexed)
        ReviewFile(
          path: path,
          folderPath: path,
          status: ReviewFileStatus.added,
          changes: [
            FoldersReview.added('c$at', ['{}'], ReviewPage.second),
          ],
        ),
      for (final path in [TestsPage.modelsTest, TestsPage.pickerTest])
        ReviewFile(
          path: path,
          folderPath: path,
          status: ReviewFileStatus.added,
          changes: [
            FoldersReview.added(path, ['void main() {}'], ReviewPage.second),
          ],
        ),
    ],
    commits: LongBranch.of(300).commits,
  );

  /// Your note [n] on case [n]'s first line, in desk 1's answers and on.
  static PageEntry noteOf(int n) => PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13).add(Duration(minutes: n)),
    id: 'n$n',
    note: 'n$n',
    words: 'Is case $n still needed?',
    path: '${paths[n]}:1',
    text: '{}',
    address: ReviewPage.second,
  );

  /// The app with the review, and [lines] in its chat under its page's card.
  static FakeBackend backend({List<ThreadItem> lines = const []}) =>
      ReviewPage.backend(
        lines: lines,
        review: reviewOf(),
        view: ReviewPage.viewOf([
          for (var n = 1; n <= 80; n++) ...[
            noteOf(n),
            if (n.isEven)
              PageEntry(
                kind: PageEntryKind.reply,
                at: DateTime(2026, 11, 6, 16).add(Duration(minutes: n)),
                id: 'r$n',
                note: 'n$n',
                words: 'Yes, case $n is.',
              ),
          ],
        ]),
      )..reviewTestsGiven[ReviewPage.id] = TestsPage.tests;
}

/// Opens [BigReview] on the phone, [size] if given, from its line in Design
/// pages' chat, on its list, and waits out what that moves.
Future<void> openBigReviewOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  Size? size,
}) async {
  await startPhoneWithPage(tester, backend, FakePageWeb(), size: size);
  await showChat(tester, ReviewPage.chat.id);
  await tester.tap(
    find.descendant(
      of: find.byType(PageCardView),
      matching: find.text('Its work'),
    ),
  );
  await letPageSettle(tester);
}

/// The keys of a review's list, over its rows.
Finder get listKeys =>
    inReviewList(find.byWidgetPredicate((widget) => widget is Tabs<ReviewKey>));

/// The folder's line kept over the review's list.
Finder get keptFolder => inReviewList(find.byType(ReviewKeptFolder));

/// The path the folder's line kept over the list names; null for no line.
String? keptPath(WidgetTester tester) => tester
    .widgetList<ReviewKeptFolder>(keptFolder)
    .map((line) => line.folder.path)
    .singleOrNull;

/// Where what stays over the list ends, down the window: under the folder's
/// line, else under the last of [heads], or under the keys for none.
double headFoot(WidgetTester tester, {List<Finder> heads = const []}) =>
    [listKeys, ...heads, keptFolder]
        .expand((each) => rectsOf(tester, each))
        .map((rect) => rect.bottom)
        .reduce((one, other) => one > other ? one : other);

/// Where each of what [finder] finds stands on the window.
List<Rect> rectsOf(WidgetTester tester, Finder finder) => [
  for (final element in finder.evaluate())
    if (element.renderObject case final RenderBox box)
      box.localToGlobal(Offset.zero) & box.size,
];

/// The tree's row at [path], a file's or a folder's own, whether or not it's
/// built.
Finder treeRowAt(String path) => inReviewList(
  find.byWidgetPredicate(
    (widget) => switch (widget) {
      ReviewFileRow(path: final at) => at == path,
      ReviewFolderRow(path: final at) => at == path,
      _ => false,
    },
    skipOffstage: false,
  ),
);

/// The file whose row is the first in sight under what stays over the list,
/// and whose folder its line is to name: the first of its rows to end past
/// [foot].
String firstFileUnder(WidgetTester tester, double foot) {
  final rows = inReviewList(find.byType(ReviewFileRow));
  return [
    for (final element in rows.evaluate())
      (
        path: (element.widget as ReviewFileRow).path,
        rect: MatrixUtils.transformRect(
          element.renderObject!.getTransformTo(null),
          Offset.zero & (element.renderObject! as RenderBox).size,
        ),
      ),
  ].firstWhere((row) => row.rect.bottom > foot + .5).path;
}

/// Scrolls the review's list to [at], and waits out what that moves.
Future<void> scrollReviewList(WidgetTester tester, double at) async {
  positionIn(tester, reviewList).jumpTo(at);
  await settle(tester);
}

/// Scrolls the review's list to its middle.
Future<void> scrollToMiddle(WidgetTester tester) => scrollReviewList(
  tester,
  positionIn(tester, reviewList).maxScrollExtent / 2,
);

/// Scrolls the review's list until the top of the row at [path] stands [down]
/// down the window, whether or not it's built yet.
Future<void> putRowAt(WidgetTester tester, String path, double down) async {
  final position = positionIn(tester, reviewList);
  final row = treeRowAt(path);
  if (row.evaluate().isEmpty) {
    // Every row of the tree is as tall: from its place among them.
    final tall = tester.getSize(inReviewList(find.byType(PathTreeRow)).first);
    position.jumpTo(rowsBefore(path) * tall.height);
    await settle(tester);
  }
  position.jumpTo(position.pixels + tester.getTopLeft(row).dy - down);
  await settle(tester);
}

/// How many rows of [BigReview]'s tree stand before the one at [path].
int rowsBefore(String path) {
  var rows = 1;
  String? desk;
  String? folder;
  for (final file in BigReview.paths) {
    final parts = file.split('/');
    final deskNow = parts.take(3).join('/');
    if (deskNow != desk) {
      desk = deskNow;
      if (desk == path) return rows;
      rows++;
    }
    final folderNow = parts.length > 4 ? parts.take(4).join('/') : null;
    if (folderNow != null && folderNow != folder) {
      folder = folderNow;
      if (folder == path) return rows;
      rows++;
    }
    if (file == path) return rows;
    rows++;
  }
  return rows;
}
