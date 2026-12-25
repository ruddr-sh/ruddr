import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import 'review_fixtures.dart';
import 'reviews.dart';

// The review of Design pages' work with a long file of its own, quay.dart,
// for what stands far down a file: where you left it, and where it comes
// back.

/// quay.dart's path.
const quayPath = 'lib/quay.dart';

/// Quay's 200 lines, as the second commit added them.
final quayLines = [for (var n = 1; n <= 200; n++) 'berth$n'];

/// The review with quay.dart, a file added whole, reading [lines] at its
/// head, whose text is [blob].
Review withQuay(List<String> lines, {required String blob, bool at3 = false}) {
  final files = [
    ...ReviewPage.reviewOf().files,
    ReviewFile(
      path: quayPath,
      status: ReviewFileStatus.added,
      newBlob: blob,
      changes: [
        ReviewChange(
          id: quayPath,
          newStart: 1,
          newCount: lines.length,
          commits: const [ReviewPage.second],
          lines: [
            for (final (at, text) in lines.indexed)
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: at + 1,
                text: text,
                commit: ReviewPage.second,
              ),
          ],
        ),
      ],
    ),
  ];
  final review = at3
      ? ReviewPage.atThird(files: files)
      : ReviewPage.reviewOf(files: files);
  return review.withTexts({blob: lines.join('\n')});
}

Review get quayAtSecond => withQuay(quayLines, blob: 'quay-second');

/// The review once a third commit wrote sixty lines over quay.dart's line
/// [n].
Review sixtyOverQuay(int n) => withQuay(
  [
    ...quayLines.take(n - 1),
    for (var each = 1; each <= 60; each++) 'crane$each',
    ...quayLines.skip(n - 1),
  ],
  blob: 'quay-third',
  at3: true,
);

/// [review] as the server sends it before quay.dart's lines and its text.
Review beforeQuaysLines(Review review) => ReviewPage.atThird(
  files: [
    for (final file in review.files)
      if (file.path == quayPath)
        file.withChanges([
          for (final change in file.changes)
            ReviewChange(
              id: change.id,
              newStart: change.newStart,
              newCount: change.newCount,
              commits: change.commits,
              lines: const [],
            ),
        ], linesIn: false)
      else
        file,
  ],
);

/// How far down the window quay.dart's line reading [text] stands.
double topOfCode(WidgetTester tester, String text) =>
    tester.getTopLeft(codeLine(text)).dy;
