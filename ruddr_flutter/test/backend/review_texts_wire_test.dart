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

// A review's texts on the wire (S172; A134): a file shown asks the server
// for its texts at its ends by the blobs its files name, once, so that its
// folds and definitions open from them, before their colours, rather than
// reading its lines.

/// The picker's blobs at its base and its head.
const baseBlob = '1111111111111111111111111111111111111111';
const headBlob = '2222222222222222222222222222222222222222';

/// The review's snapshot at [first], its picker naming its texts' blobs at
/// its ends.
wire.ReviewEvent namedSnapshot() => wire.ReviewEvent(
  kind: wire.ReviewEventKind.snapshot,
  view: viewAt(
    first,
    files: [
      wire.ReviewFile(
        path: picker,
        status: wire.ReviewFileStatus.changed,
        generated: false,
        binary: false,
        changes: [pickChange()],
        oldBlob: baseBlob,
        newBlob: headBlob,
      ),
    ],
  ),
  state: stateAt(first),
);

void main() {
  group(
    "Given the server watching the review, its snapshot naming the picker's blobs at its ends,",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late Heard<Review> reviews;

      /// The server's `reviews.texts` calls, each as its page and blobs.
      List<List<Object?>> textsAsked() => [
        for (final call in api.calls)
          if (call.first == 'reviewTexts') call.sublist(1),
      ];

      setUp(() async {
        api = FakeApi();
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        api.reviewStreams[reviewPage]!.last.add(namedSnapshot());
        await reviews.next;
      });

      group('and their texts on the server,', () {
        setUp(() {
          api.reviewBlobs
            ..[(reviewPage, baseBlob)] = 'class Picker {\n  void pick() {}'
            ..[(reviewPage, headBlob)] = 'class Picker {\n  void pick(m) {}';
        });

        test(
          'when the review shows the picker, '
          "then the review it gives next holds the picker's lines at its base and at its head.",
          () async {
            backend.showReviewFile(const PageId(reviewPage), picker);
            final shown = await reviews.next;

            final file = shown.fileAt(picker)!;
            expect(
              [
                shown.linesAt(file, CodeSide.base),
                shown.linesAt(file, CodeSide.head),
              ],
              [
                ['class Picker {', '  void pick() {}'],
                ['class Picker {', '  void pick(m) {}'],
              ],
            );
          },
        );

        test('when the review shows the picker twice, '
            'then the server is asked for its two texts once.', () async {
          backend.showReviewFile(const PageId(reviewPage), picker);
          await reviews.next;
          backend.showReviewFile(const PageId(reviewPage), picker);
          await pumpEventQueue();

          expect(textsAsked(), [
            [
              reviewPage,
              [baseBlob, headBlob],
            ],
          ]);
        });
      });

      group('and their texts on the server, each ending in a line break,', () {
        setUp(() {
          api.reviewBlobs
            ..[(reviewPage, baseBlob)] = 'class Picker {}\n'
            ..[(reviewPage, headBlob)] =
                'class Picker {\n  void pick() {}\n}\n';
        });

        test(
          'when the review shows the picker, '
          "then the picker's lines at its head end with its last line, none empty after it.",
          () async {
            backend.showReviewFile(const PageId(reviewPage), picker);
            final shown = await reviews.next;

            expect(shown.linesAt(shown.fileAt(picker)!, CodeSide.head), [
              'class Picker {',
              '  void pick() {}',
              '}',
            ]);
          },
        );
      });

      test(
        'when the server has none of its texts and the review shows the picker twice, '
        'then the server is asked for them each time.',
        () async {
          backend.showReviewFile(const PageId(reviewPage), picker);
          await pumpEventQueue();
          backend.showReviewFile(const PageId(reviewPage), picker);
          await pumpEventQueue();

          expect(textsAsked(), [
            [
              reviewPage,
              [baseBlob, headBlob],
            ],
            [
              reviewPage,
              [baseBlob, headBlob],
            ],
          ]);
        },
      );
    },
  );
}
