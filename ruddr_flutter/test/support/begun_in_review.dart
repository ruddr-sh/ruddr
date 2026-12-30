import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;

import 'cut_off.dart' show SendsOnDevice, cutOffStart;
import 'review_fixtures.dart';
import 'reviews.dart';

// A note begun on the picker's lines in its review, and what moves the review
// on before Ruddr is opened again (A639). The picker's second commit put in
// its line 42 and took out line 12 as it was; its line 44 is as it was.

const addedLine42 = '    if (model == state) return;';
const removedLine12 = '    return ModelList(models);';
const unchangedLine44 = '    _keep(model);';

/// What a third commit writes in line 42's place.
const line42Since = '    if (model.id == state.id) return;';

/// The picker's lines before the review's commits.
final _pickerAtBase = [
  ...ReviewPage.pickerAtHead.take(11),
  removedLine12,
  ...ReviewPage.pickerAtHead.skip(13).take(28),
  ...ReviewPage.pickerAtHead.skip(43),
];

/// [change] with [was] lines more over it at its base, [now] at its head, and
/// each line reading [since] in the place of [text].
ReviewChange _change(
  ReviewChange change, {
  int was = 0,
  int now = 0,
  String? text,
  String? since,
}) => ReviewChange(
  id: change.id,
  oldStart: change.oldStart + was,
  oldCount: change.oldCount,
  newStart: change.newStart + now,
  newCount: change.newCount,
  commits: change.commits,
  lines: [
    for (final line in change.lines)
      ReviewLine(
        kind: line.kind,
        oldLine: switch (line.oldLine) {
          final number? => number + was,
          null => null,
        },
        newLine: switch (line.newLine) {
          final number? => number + now,
          null => null,
        },
        text: line.text == text ? since! : line.text,
        commit: line.commit,
      ),
  ],
);

/// The review of the picker alone, from [base] to [head], reading [was] and
/// [now] there, which name its texts.
Review _pickerReview({
  required String base,
  required String head,
  required List<String> was,
  required List<String> now,
  required List<ReviewChange> changes,
}) {
  final old = ReviewPage.reviewOf();
  return Review(
    page: old.page,
    source: old.source,
    branch: old.branch,
    baseBranch: old.baseBranch,
    base: base,
    head: head,
    files: [
      ReviewFile(
        path: ReviewPage.picker,
        oldBlob: 'picker at $base',
        newBlob: 'picker at $head',
        changes: changes,
      ),
    ],
    commits: old.commits,
    state: ReviewState(
      head: head,
      seenHead: ReviewPage.second,
      files: const [],
      commits: old.state.commits,
    ),
  ).withTexts({
    'picker at $base': was.join('\n'),
    'picker at $head': now.join('\n'),
  });
}

/// The review as you begin your note, at its second commit.
Review get pickerAtSecond => _pickerReview(
  base: ReviewPage.base,
  head: ReviewPage.second,
  was: _pickerAtBase,
  now: ReviewPage.pickerAtHead,
  changes: const [ReviewPage.pickChange, ReviewPage.keepChange],
);

/// Once a third commit wrote three lines over its pick, line 41.
Review get threeOverThePick => _pickerReview(
  base: ReviewPage.base,
  head: ReviewPage.third,
  was: _pickerAtBase,
  now: [
    ...ReviewPage.pickerAtHead.take(40),
    '  /// Picks a model, and keeps it,',
    '  /// unless it is the one',
    '  /// picked already.',
    ...ReviewPage.pickerAtHead.skip(40),
  ],
  changes: [ReviewPage.pickChange, _change(ReviewPage.keepChange, now: 3)],
);

/// Once a third commit wrote line 42 anew ([line42Since]).
Review get line42Rewritten => _pickerReview(
  base: ReviewPage.base,
  head: ReviewPage.third,
  was: _pickerAtBase,
  now: [
    for (final line in ReviewPage.pickerAtHead)
      line == addedLine42 ? line42Since : line,
  ],
  changes: [
    ReviewPage.pickChange,
    _change(ReviewPage.keepChange, text: addedLine42, since: line42Since),
  ],
);

/// Once a third commit took the picker's changes back out of the review, whose
/// other files stay.
Review get withoutThePicker {
  final old = ReviewPage.reviewOf();
  return Review(
    page: old.page,
    source: old.source,
    branch: old.branch,
    baseBranch: old.baseBranch,
    base: old.base,
    head: ReviewPage.third,
    files: [
      for (final file in old.files)
        if (file.path != ReviewPage.picker) file,
    ],
    commits: old.commits,
    state: ReviewState(
      head: ReviewPage.third,
      seenHead: ReviewPage.second,
      files: const [],
      commits: old.state.commits,
    ),
  );
}

/// Once main took two lines at the picker's top, and its branch was rebased on
/// it: every line two further down, at both its ends.
Review get rebasedOnTwoLines {
  const two = ['// The picker of models,', '// in a chat of its own.'];
  return _pickerReview(
    base: 'e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5',
    head: ReviewPage.third,
    was: [...two, ..._pickerAtBase],
    now: [...two, ...ReviewPage.pickerAtHead],
    changes: [
      _change(ReviewPage.pickChange, was: 2, now: 2),
      _change(ReviewPage.keepChange, was: 2, now: 2),
    ],
  );
}

/// [review] before the server gave its files' texts.
Review textsToCome(Review review) => Review(
  page: review.page,
  source: review.source,
  branch: review.branch,
  baseBranch: review.baseBranch,
  base: review.base,
  head: review.head,
  files: review.files,
  commits: review.commits,
  state: review.state,
);

/// Opens Ruddr on [backend] with what this device kept in [sends], and the
/// review docked beside its chat.
Future<void> openRuddrOnReview(
  WidgetTester tester,
  FakeBackend backend,
  SendsOnDevice sends,
) async {
  await startWithReview(
    tester,
    backend,
    overrides: cutOffStart(backend, sends: sends),
  );
  await openReviewDocked(tester);
}

/// Opens Ruddr on the phone, as [openRuddrOnReview] does, the review on its
/// list, over which the sheet of a note you'd begun stands.
Future<void> openRuddrOnReviewOnPhone(
  WidgetTester tester,
  FakeBackend backend,
  SendsOnDevice sends,
) async {
  await openReviewOnPhone(
    tester,
    backend,
    overrides: cutOffStart(backend, sends: sends),
  );
}

/// What [card] says it's on.
String saidOn(WidgetTester tester, Finder card) => tester
    .widget<CardOn>(find.descendant(of: card, matching: find.byType(CardOn)))
    .element;
