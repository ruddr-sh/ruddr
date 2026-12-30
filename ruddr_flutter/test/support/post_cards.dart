import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListRowGround;

import 'pages.dart' show letPageSettle;
import 'pull_requests.dart' show buttonIn;
import 'pull_review_fixtures.dart';
import 'pull_reviews.dart';
import 'review_fixtures.dart';

// Post's card on a PR's review long enough to go through (A725): PR #212 with
// two files its second commit added, and comments drafted on their lines. Every
// word is made up.

/// The review's files: harbor.dart, 200 lines reading `line` and its number,
/// and tide.dart, 60 reading so `of tide`.
const harborFile = 'lib/src/harbor.dart';
const tideFile = 'lib/src/tide.dart';

/// PR #212's review of [harborFile] and [tideFile], its own parts as [github]
/// gives them.
Review harborReview({ReviewGitHub? github}) => ReviewPage.reviewOf(
  source: ReviewSource.pr,
  url: PullReview.url,
  title: PullReview.title,
  github: github ?? PullReview.githubOf(threads: const []),
  files: [
    ReviewPage.addedLines(harborFile, 200),
    ReviewPage.addedLines(tideFile, 60, end: ' of tide'),
  ],
);

/// A comment on [file]'s lines [first] to [last] as Post's sheet lists it,
/// drafted in your note [note], or of a review begun on GitHub, by its [id]
/// there.
ReviewPostComment commentOn(
  String file,
  int first,
  int last,
  String words, {
  String? note,
  int? id,
  bool touched = false,
  bool moved = false,
}) => ReviewPostComment(
  note: note,
  id: id,
  path: file,
  line: last,
  startLine: first == last ? null : first,
  side: CodeSide.head,
  body: words,
  touched: touched,
  moved: moved,
);

/// What the page's thread holds for [comment], one drafted here: your Draft
/// comment on its lines, and the draft under it.
List<PageEntry> entriesOf(ReviewPostComment comment) {
  final ReviewPostComment(:note!, :path, :line!, :startLine, :body) = comment;
  final first = startLine ?? line;
  final end = path == tideFile ? ' of tide' : '';
  return [
    PageEntry(
      kind: PageEntryKind.note,
      at: DateTime(2026, 11, 6, 13, 50),
      id: note,
      note: note,
      words: '',
      path: first == line ? '$path:$line' : '$path:$first-$line',
      text: [for (var n = first; n <= line; n++) 'line$n$end'].join('\n'),
      address: ReviewPage.second,
      asksDraft: true,
    ),
    draftOf(note, body),
  ];
}

/// The draft [words] under your note [note].
PageEntry draftOf(String note, String words) => PageEntry(
  kind: PageEntryKind.draft,
  at: DateTime(2026, 11, 6, 13, 55),
  id: 'draft-$note',
  note: note,
  words: words,
);

/// The app's world with [harborReview], each of [comments] with a note
/// drafted under it, and Post's sheet listing them, its summary The harbor
/// reads well., landing [past] commits behind the PR's head; with [pendingId],
/// your review begun on GitHub, [waiting] drafts here behind it.
FakeBackend harborBackend({
  required List<ReviewPostComment> comments,
  ReviewGitHub? github,
  int past = 0,
  int? pendingId,
  int waiting = 0,
}) {
  final backend = ReviewPage.backend(
    view: ReviewPage.viewOf([
      for (final comment in comments)
        if (comment.note != null) ...entriesOf(comment),
    ]),
    review: harborReview(github: github),
  );
  backend.reviewPostSheets[ReviewPage.id] = PullReview.sheetOf(
    comments: comments,
    replies: const [],
    summary: 'The harbor reads well.',
    past: past,
    pendingId: pendingId,
    waiting: waiting,
  );
  return backend;
}

/// A comment on lines 20 to 21, one on line 150, and one on tide.dart's
/// line 30, drafted in your notes n1, n2 and n3.
final threeComments = [
  commentOn(harborFile, 20, 21, 'Say why it waits here.', note: 'n1'),
  commentOn(harborFile, 150, 150, 'Close it on every way out.', note: 'n2'),
  commentOn(tideFile, 30, 30, 'Name the tide it reads.', note: 'n3'),
];

/// Those three and two more on harbor.dart, one on ten lines of words whose
/// file a later commit changed, for a capture.
final fiveComments = [
  ...threeComments.take(2),
  commentOn(
    harborFile,
    171,
    174,
    'Is this still used? It reads the tide once, and the boat reads it '
    'again as it docks, so one of the two is left over from the first cut.',
    note: 'n4',
    touched: true,
  ),
  commentOn(harborFile, 190, 190, 'Say which boat.', note: 'n5'),
  threeComments.last,
];

/// The line of the comment reading [words] on Post's card, its ground and all.
Finder postLine(String words) => find.ancestor(
  of: inPostSheet(find.textContaining(words, findRichText: true)),
  matching: find.byType(ListRowGround),
);

/// Clicks that line, and waits out what it moves.
Future<void> pressPostLine(WidgetTester tester, String words) async {
  await tester.tap(postLine(words));
  await letPageSettle(tester);
}

/// Whether that line is the one lit.
bool isPicked(WidgetTester tester, String words) =>
    tester.widget<ListRowGround>(postLine(words)).selected ?? false;

/// The card's ×.
Finder get postCardClose => buttonIn(postSheet, 'Close');

/// Where the top of the file [name]'s head stands on Post's card.
double postFileTop(WidgetTester tester, String name) =>
    tester.getTopLeft(inPostSheet(find.text(name, findRichText: true))).dy;
