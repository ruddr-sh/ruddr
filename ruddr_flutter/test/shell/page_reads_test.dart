import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/files.dart' show fileLinesOf;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_reads.dart' show PagesRead;
import 'package:ruddr_flutter/src/shell/review_code.dart' show PageRead;

import '../support/markdown_review.dart';

// The pages a review's code reads its Markdown files into (A705): it asks for
// every file's it shows each time it builds, and each is read once.

void main() {
  group(
    "Given a review's code that shows forty Markdown files, each reading as its page,",
    () {
      const was = 'A copy is kept daily.\n';
      const now = 'A copy is kept hourly.\n';
      late PagesRead pages;
      late List<ReviewFile> files;
      late List<PageRead?> read;

      List<PageRead?> asked() => [
        for (final file in files)
          pages.of(
            file,
            textOf: (side) => fileLinesOf(side == CodeSide.base ? was : now),
            failed: (_) => false,
          ),
      ];

      setUp(() {
        files = [
          for (var n = 1; n <= 40; n++)
            ReviewFile(
              path: 'docs/$n.md',
              status: ReviewFileStatus.changed,
              oldBlob: 'was$n',
              newBlob: 'now$n',
              changes: markdownFile(was: was, now: now, id: '$n').changes,
            ),
        ];
        pages = PagesRead()..shows = files.length;
        addTearDown(pages.dispose);
        read = asked();
      });

      test('when the code builds again, '
          'then each file reads as the very page it was.', () {
        final again = asked();

        expect(read.map((each) => each?.page), everyElement(isNotNull));
        expect([
          for (final (at, each) in again.indexed)
            identical(each?.page, read[at]?.page),
        ], everyElement(isTrue));
      });
    },
  );
}
