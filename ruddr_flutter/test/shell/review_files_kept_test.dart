import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_state.dart';

import '../support/review_fixtures.dart';

// A review's files kept from version to version (A211): each snapshot or
// head the server sends brings them anew, and a file the same as before
// stays the one the window holds, compared once; a file's code comes with
// the list the server kept, and compares nothing again.

/// How often a [_CountedLine] was compared.
class _Count {
  int comparisons = 0;
}

/// A line that counts how often it's compared, in [count].
class _CountedLine extends ReviewLine {
  _CountedLine(ReviewLine line, this.count)
    : super(kind: line.kind, text: line.text, newLine: line.newLine);

  final _Count count;

  @override
  bool operator ==(Object other) {
    count.comparisons++;
    return super == other;
  }

  @override
  // ignore: unnecessary_overrides, as its equality is overridden
  int get hashCode => super.hashCode;
}

/// The review with the picker's one change, [line] alone.
Review _reviewOf(ReviewLine line, {String? title}) => ReviewPage.reviewOf(
  title: title,
  files: [
    ReviewFile(
      path: ReviewPage.picker,
      changes: [
        ReviewChange(id: '1', newStart: 1, newCount: 1, lines: [line]),
      ],
    ),
  ],
);

void main() {
  test(
    'Given a review shown, and the server\'s snapshot of it again with the same change and a new title, '
    "when the picker's code comes with the snapshot's files, "
    "then the review shows the code, the picker's file still the first one, its lines compared no more.",
    () async {
      const line = ReviewLine(
        kind: ReviewLineKind.added,
        text: 'void pick() {}',
        newLine: 1,
      );
      final count = _Count();
      final first = _reviewOf(_CountedLine(line, count));
      final snapshot = _reviewOf(line, title: 'Review the picker');
      final backend = ReviewPage.backend(review: first);
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      final versions = StreamController<Review>();
      addTearDown(versions.close);
      final shown = StreamIterator(versions.stream);
      addTearDown(shown.cancel);
      container.listen(reviewProvider(ReviewPage.id), (_, next) {
        if (next.value case final version?) versions.add(version);
      });
      await shown.moveNext();
      backend.tellReview(snapshot);
      await shown.moveNext();
      count.comparisons = 0;

      backend.tellReview(
        snapshot.withCode(ReviewPage.picker, ReviewPage.pickerCode),
      );
      await shown.moveNext();

      expect(
        (
          code: shown.current.code[ReviewPage.picker],
          kept: identical(shown.current.files.single, first.files.single),
          compared: count.comparisons,
        ),
        (code: ReviewPage.pickerCode, kept: true, compared: 0),
      );
    },
  );
}
