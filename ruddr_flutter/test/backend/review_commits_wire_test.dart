import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'reviews_wire_test.dart'
    show first, pickChange, picker, reviewPage, stateAt, viewAt;
import 'server_backend_test.dart' show backendOver;

// An opened file's lines on the wire, bare, and their commits after them
// (S517; review.md, *Code first*: "Then the open file's code, bare, read for
// that file alone, then its colours and its changes' commits"): the lines
// never wait for the blame their commits come from, which paints them as
// they stand, and one that fails leaves them as they are.

/// The base every event of the review's is at.
const base = 'b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0';

/// The picker's change c1 as the review's list sends it (S224): its
/// counts, none of its lines or commits.
wire.ReviewChange listedChange() =>
    pickChange().copyWith(lines: [], commits: [], removed: 1, added: 1);

/// The picker's change c1 read bare (S517): its line around it, the line
/// it takes out and the one it puts in, none with a commit.
wire.ReviewChanges bareLines() => wire.ReviewChanges(
  base: base,
  head: first,
  path: picker,
  changes: [
    pickChange().copyWith(
      commits: [],
      lines: [
        for (final line in pickChange().lines) line.copyWith(commit: null),
      ],
    ),
  ],
);

/// The commits that wrote c1's lines, as the server's blame reads them:
/// none for the line around it, the first commit for the two it changes.
wire.ReviewChangeCommits commitsRead() => wire.ReviewChangeCommits(
  base: base,
  head: first,
  path: picker,
  changes: [
    wire.ReviewChangeWriters(id: 'c1', lines: [null, first, first]),
  ],
);

/// The picker's lines in [review], each as its kind, its text and the
/// commit that wrote it, as the app knows it.
List<String> writtenOf(Review review) {
  final file = review.fileAt(picker)!;
  return [
    for (final change in file.changes)
      for (final line in change.lines)
        '${line.kind.name} ${line.text.trim()} '
            '${review.writerOf(file, line)}',
  ];
}

void main() {
  group(
    "Given the server watching the review, its snapshot come with the picker's change c1 listed, none of its lines read,",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late Heard<Review> reviews;

      setUp(() async {
        api = FakeApi()..reviewChangesOf[(reviewPage, picker)] = bareLines();
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        final listed = viewAt(first);
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: listed.copyWith(
              files: [
                listed.files.single.copyWith(changes: [listedChange()]),
              ],
            ),
            state: stateAt(first),
          ),
        );
        await reviews.next;
      });

      group(
        "when the review shows the picker, the server's blame holding its commits,",
        () {
          late Review shown;

          setUp(() async {
            final held = Completer<wire.ReviewChangeCommits?>();
            addTearDown(() => held.isCompleted ? null : held.complete(null));
            api.reviewChangeCommitsAnswers[(reviewPage, picker)] = held.future;
            backend.showReviewFile(const PageId(reviewPage), picker);
            shown = await reviews.next;
          });

          test(
            'then the app has its lines, none with a commit (review-open/p1 A).',
            () {
              expect(writtenOf(shown), [
                'context Widget build(BuildContext context) { null',
                'removed return ModelList(models); null',
                'added return ModelList(models, picked: picked); null',
              ]);
            },
          );

          test('then who wrote its lines is not known yet.', () {
            expect(shown.written.knows(shown.fileAt(picker)!), isFalse);
          });
        },
      );

      group(
        'when the review shows the picker, and the server reads its commits after its lines,',
        () {
          late Review bare;
          late Review written;

          setUp(() async {
            api.reviewChangeCommitsOf[(reviewPage, picker)] = commitsRead();
            backend.showReviewFile(const PageId(reviewPage), picker);
            bare = await reviews.next;
            written = await reviews.next;
          });

          test(
            'then the app knows who wrote each line: the first commit the two it changes, none the line around them.',
            () {
              expect(writtenOf(written), [
                'context Widget build(BuildContext context) { null',
                'removed return ModelList(models); $first',
                'added return ModelList(models, picked: picked); $first',
              ]);
            },
          );

          test(
            'then its file is the very file it had with its lines, the commits beside it.',
            () {
              expect(
                identical(written.fileAt(picker), bare.fileAt(picker)),
                isTrue,
              );
            },
          );
        },
      );

      group(
        "when the review shows the picker, and the server's blame of it fails,",
        () {
          late List<Review> said;

          setUp(() async {
            api.reviewChangeCommitsAnswers[(reviewPage, picker)] = Future.error(
              wire.AgentException(
                kind: wire.AgentErrorKind.invalid,
                message: "lib/picker.dart can't be read",
              ),
            );
            backend.showReviewFile(const PageId(reviewPage), picker);
            await reviews.next;
            await pumpEventQueue();
            said = reviews.said;
          });

          test(
            'then the app keeps its lines as they came, says nothing failed, and who wrote them stays unknown.',
            () {
              final last = said.last;
              expect(
                [
                  writtenOf(last).length,
                  last.linesFailed,
                  last.written.knows(last.fileAt(picker)!),
                ],
                [3, isEmpty, false],
              );
            },
          );
        },
      );
    },
  );
}
